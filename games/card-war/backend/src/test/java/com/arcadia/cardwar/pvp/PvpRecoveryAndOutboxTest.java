package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.arcadia.cardwar.config.CardWarProperties;
import com.arcadia.cardwar.match.BattleHistoryRepository;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import com.arcadia.cardwar.pvp.combat.PvpCombatEngine;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Random;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class PvpRecoveryAndOutboxTest {

    @Test
    void memoryFallbackBuffersWhenDbDownAndDrainsOnRecovery() {
        PvpRoomRepository roomRepo = mock(PvpRoomRepository.class);
        PvpMatchOutboxRepository outboxRepo = mock(PvpMatchOutboxRepository.class);
        PlayerProgressionRepository progRepo = mock(PlayerProgressionRepository.class);
        BattleHistoryRepository historyRepo = mock(BattleHistoryRepository.class);

        AtomicBoolean dbDown = new AtomicBoolean(true);
        TransactionTemplate txTemplate = new TransactionTemplate() {
            @Override
            public <T> T execute(TransactionCallback<T> action) {
                if (dbDown.get()) {
                    throw new RuntimeException("Simulated DB outage");
                }
                return action.doInTransaction(mock(TransactionStatus.class));
            }
        };

        UUID roomId = UUID.randomUUID();
        UUID hostId = UUID.randomUUID();
        UUID guestId = UUID.randomUUID();
        PvpMatchOutbox entry = new PvpMatchOutbox(
                roomId, "OUTB01", "HOST", hostId, hostId, guestId, UUID.randomUUID(), UUID.randomUUID(), "COMBAT", 35
        );

        when(outboxRepo.findByRoomId(roomId)).thenReturn(Optional.empty());
        when(outboxRepo.findDuePendingForUpdate(any())).thenReturn(List.of());
        when(roomRepo.findById(roomId)).thenReturn(Optional.empty());
        when(historyRepo.findByIdempotencyKey(any())).thenReturn(Optional.empty());
        when(progRepo.findById(any())).thenReturn(Optional.empty());

        PvpMatchPersistenceService svc = new PvpMatchPersistenceService(
                roomRepo, outboxRepo, progRepo, historyRepo, txTemplate
        );

        // 1. DB completely down -> buffered in memory fallback
        Map<String, Map<String, Object>> fallback = svc.persistMatchOrEnqueueOutbox(entry);
        assertThat(fallback.get("HOST").get("syncPending")).isEqualTo(true);
        assertThat(svc.memoryFallbackSize()).isEqualTo(1);

        // 2. DB recovers -> worker drains memory fallback and marks DONE
        dbDown.set(false);
        svc.processPendingOutbox();
        assertThat(svc.memoryFallbackSize()).isEqualTo(0);
        assertThat(entry.getStatus()).isEqualTo(PvpMatchOutbox.STATUS_DONE);
    }

    @Test
    @SuppressWarnings("unchecked")
    void redisLeasePreventsSplitBrainBetweenTwoNodes() {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        ValueOperations<String, String> valueOps = mock(ValueOperations.class);
        when(redis.opsForValue()).thenReturn(valueOps);

        ObjectProvider<StringRedisTemplate> provider = mock(ObjectProvider.class);
        when(provider.getIfAvailable()).thenReturn(redis);

        CardWarProperties propsA = new CardWarProperties(null, null, new CardWarProperties.Pvp(List.of(), 16384, 20, "node-A", true), null, null);
        CardWarProperties propsB = new CardWarProperties(null, null, new CardWarProperties.Pvp(List.of(), 16384, 20, "node-B", true), null, null);

        PvpRedisMatchStore storeA = new PvpRedisMatchStore(provider, new ObjectMapper(), propsA);
        PvpRedisMatchStore storeB = new PvpRedisMatchStore(provider, new ObjectMapper(), propsB);

        UUID roomId = UUID.randomUUID();
        String ownerKey = "pvp:match:" + roomId + ":owner";

        when(valueOps.setIfAbsent(eq(ownerKey), eq("node-A"), any(Duration.class))).thenReturn(true);
        when(valueOps.setIfAbsent(eq(ownerKey), eq("node-B"), any(Duration.class))).thenReturn(false);
        when(valueOps.get(ownerKey)).thenReturn("node-A");

        assertThat(storeA.tryAcquireOwnership(roomId)).isTrue();
        assertThat(storeB.tryAcquireOwnership(roomId)).isFalse();
    }

    @Test
    void deterministicReplayWithTimeoutAndForfeitMatchesOriginalState() {
        CreatureDefinition imp = new CreatureDefinition();
        imp.setCode("flame_imp");
        imp.setName("Flame Imp");
        imp.setFaction("FLAME");
        imp.setBaseHp(32);
        imp.setBaseAtk(12);
        imp.setBaseDef(1);
        imp.setRarity("COMMON");
        imp.setSpriteKey("flame_imp");
        imp.setPassiveCode("BLAZING_AURA");

        CardDefinition monCard = new CardDefinition();
        monCard.setCode("mon_flame_imp");
        monCard.setName("Tiểu Quỷ Lửa");
        monCard.setCardType("CREATURE");
        monCard.setPower(12);
        monCard.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", "flame_imp"));
        monCard.setRarity("COMMON");
        monCard.setArtworkKey("mon_flame_imp");
        monCard.setDescription("Monster");

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 15; i++) {
            deck.add(monCard);
        }

        long seed = 987654321L;
        PvpCombatEngine original = new PvpCombatEngine(
                Map.of("flame_imp", imp), Map.of("mon_flame_imp", monCard), deck, deck, new Random(seed)
        );
        original.startMatch(PvpCombatEngine.TEAM_HOST);
        assertThat(original.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        assertThat(original.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(original.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();
        assertThat(original.attackAll(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(original.forceEndActiveTurn().ok()).isTrue(); // TURN_TIMEOUT
        original.forfeit(PvpCombatEngine.TEAM_GUEST, new ArrayList<>()); // SURRENDER / DISCONNECT_FORFEIT

        // Replay on fresh engine with same seed & frozen deck
        PvpCombatEngine replayed = new PvpCombatEngine(
                Map.of("flame_imp", imp), Map.of("mon_flame_imp", monCard), deck, deck, new Random(seed)
        );
        replayed.startMatch(PvpCombatEngine.TEAM_HOST);
        assertThat(replayed.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        assertThat(replayed.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(replayed.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();
        assertThat(replayed.attackAll(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(replayed.forceEndActiveTurn().ok()).isTrue();
        replayed.forfeit(PvpCombatEngine.TEAM_GUEST, new ArrayList<>());

        assertThat(replayed.computeStateHashFor(PvpCombatEngine.TEAM_HOST))
                .isEqualTo(original.computeStateHashFor(PvpCombatEngine.TEAM_HOST));
        assertThat(replayed.computeStateHashFor(PvpCombatEngine.TEAM_GUEST))
                .isEqualTo(original.computeStateHashFor(PvpCombatEngine.TEAM_GUEST));
        assertThat(replayed.getWinnerTeam()).isEqualTo(original.getWinnerTeam());
        assertThat(replayed.getTurnNumber()).isEqualTo(original.getTurnNumber());
    }
}
