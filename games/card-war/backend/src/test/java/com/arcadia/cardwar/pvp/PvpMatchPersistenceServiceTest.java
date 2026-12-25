package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.match.BattleHistory;
import com.arcadia.cardwar.match.BattleHistoryRepository;
import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class PvpMatchPersistenceServiceTest {

    @Test
    void recordPvpResultIdempotentSkipsExpWhenHistoryAlreadyExists() {
        PvpRoomRepository roomRepo = mock(PvpRoomRepository.class);
        PvpMatchOutboxRepository outboxRepo = mock(PvpMatchOutboxRepository.class);
        PlayerProgressionRepository progRepo = mock(PlayerProgressionRepository.class);
        BattleHistoryRepository historyRepo = mock(BattleHistoryRepository.class);
        TransactionTemplate txTemplate = new NoOpTxTemplate();

        UUID roomId = UUID.randomUUID();
        UUID playerId = UUID.randomUUID();
        UUID opponentId = UUID.randomUUID();
        UUID deckId = UUID.randomUUID();
        UUID idemKey = UUID.nameUUIDFromBytes((roomId + ":" + playerId).getBytes());

        PlayerProgression prog = new PlayerProgression(playerId, "Tester");
        prog.setExp(10);
        prog.setGold(50);

        when(historyRepo.findByIdempotencyKey(idemKey)).thenReturn(Optional.of(mock(BattleHistory.class)));
        when(progRepo.findById(playerId)).thenReturn(Optional.of(prog));

        PvpMatchPersistenceService svc = new PvpMatchPersistenceService(
                roomRepo, outboxRepo, progRepo, historyRepo, txTemplate
        );
        Map<String, Object> reward = svc.recordPvpResultIdempotent(playerId, opponentId, roomId, deckId, true, 30);

        assertThat(reward.get("result")).isEqualTo("WIN");
        assertThat(prog.getExp()).isEqualTo(10);
        assertThat(prog.getGold()).isEqualTo(50);
        verify(progRepo, never()).save(any());
        verify(historyRepo, never()).save(any());
    }

    @Test
    void processPendingOutboxMarksDoneOnSuccess() {
        PvpRoomRepository roomRepo = mock(PvpRoomRepository.class);
        PvpMatchOutboxRepository outboxRepo = mock(PvpMatchOutboxRepository.class);
        PlayerProgressionRepository progRepo = mock(PlayerProgressionRepository.class);
        BattleHistoryRepository historyRepo = mock(BattleHistoryRepository.class);
        TransactionTemplate txTemplate = new NoOpTxTemplate();

        UUID roomId = UUID.randomUUID();
        UUID hostId = UUID.randomUUID();
        UUID guestId = UUID.randomUUID();
        PvpMatchOutbox entry = new PvpMatchOutbox(
                roomId, "ROOM01", "HOST", hostId, hostId, guestId, UUID.randomUUID(), UUID.randomUUID(), "COMBAT", 40
        );

        UUID outboxId = entry.getId();
        when(outboxRepo.findDuePendingIds(any())).thenReturn(List.of(outboxId));
        when(outboxRepo.findPendingByIdForUpdate(outboxId)).thenReturn(Optional.of(entry));
        when(outboxRepo.findByRoomId(roomId)).thenReturn(Optional.of(entry));
        when(roomRepo.findById(roomId)).thenReturn(Optional.empty());
        when(historyRepo.findByIdempotencyKey(any())).thenReturn(Optional.empty());
        when(progRepo.findById(any())).thenReturn(Optional.empty());

        PvpMatchPersistenceService svc = new PvpMatchPersistenceService(
                roomRepo, outboxRepo, progRepo, historyRepo, txTemplate
        );
        svc.processPendingOutbox();

        assertThat(entry.getStatus()).isEqualTo(PvpMatchOutbox.STATUS_DONE);
        verify(outboxRepo).save(entry);
    }

    private static class NoOpTxTemplate extends TransactionTemplate {
        @Override
        public <T> T execute(TransactionCallback<T> action) {
            return action.doInTransaction(mock(TransactionStatus.class));
        }
    }
}
