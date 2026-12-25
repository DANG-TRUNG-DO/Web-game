package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.events.PlatformEventOutboxService;
import com.arcadia.cardwar.match.BattleHistory;
import com.arcadia.cardwar.match.BattleHistoryRepository;
import com.arcadia.cardwar.match.MatchService;
import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import com.arcadia.cardwar.pvp.combat.PvpCombatEngine;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class PvpMatchPersistenceService {

    private static final Logger log = LoggerFactory.getLogger(PvpMatchPersistenceService.class);

    public static final int PVP_WIN_EXP = 120;
    public static final int PVP_WIN_GOLD = 80;
    public static final int PVP_LOSS_EXP = 45;
    public static final int PVP_LOSS_GOLD = 25;
    private static final int MAX_OUTBOX_RETRIES = 10;

    private final PvpRoomRepository roomRepo;
    private final PvpMatchOutboxRepository outboxRepo;
    private final PlayerProgressionRepository progressionRepo;
    private final BattleHistoryRepository historyRepo;
    private final TransactionTemplate txTemplate;
    private final PlatformEventOutboxService platformEventOutboxService;
    private final ConcurrentHashMap<UUID, PvpMatchOutbox> memoryFallbackQueue = new ConcurrentHashMap<>();

    public PvpMatchPersistenceService(
            PvpRoomRepository roomRepo,
            PvpMatchOutboxRepository outboxRepo,
            PlayerProgressionRepository progressionRepo,
            BattleHistoryRepository historyRepo,
            TransactionTemplate txTemplate
    ) {
        this(roomRepo, outboxRepo, progressionRepo, historyRepo, txTemplate, null);
    }

    @Autowired
    public PvpMatchPersistenceService(
            PvpRoomRepository roomRepo,
            PvpMatchOutboxRepository outboxRepo,
            PlayerProgressionRepository progressionRepo,
            BattleHistoryRepository historyRepo,
            TransactionTemplate txTemplate,
            PlatformEventOutboxService platformEventOutboxService
    ) {
        this.roomRepo = roomRepo;
        this.outboxRepo = outboxRepo;
        this.progressionRepo = progressionRepo;
        this.historyRepo = historyRepo;
        this.txTemplate = txTemplate;
        this.platformEventOutboxService = platformEventOutboxService;
    }

    public Map<String, Map<String, Object>> persistMatchOrEnqueueOutbox(PvpMatchOutbox entry) {
        try {
            Map<String, Map<String, Object>> rewards = txTemplate.execute(status -> applyMatchResultTx(entry, true));
            if (rewards != null) {
                return rewards;
            }
        } catch (Exception ex) {
            log.error("Immediate PvP persistence failed for room {}, queuing outbox retry: {}", entry.getRoomCode(), ex.getMessage());
            try {
                txTemplate.executeWithoutResult(status -> {
                    PvpMatchOutbox existing = outboxRepo.findByRoomId(entry.getRoomId()).orElse(entry);
                    existing.setStatus(PvpMatchOutbox.STATUS_PENDING);
                    existing.setLastError(truncate(ex.getMessage(), 500));
                    existing.setNextRetryAt(Instant.now().plusSeconds(10));
                    existing.setUpdatedAt(Instant.now());
                    outboxRepo.save(existing);
                });
            } catch (Exception outboxEx) {
                log.error("DB unavailable for outbox fallback of room {}, buffering in memory: {}", entry.getRoomCode(), outboxEx.getMessage());
                entry.setStatus(PvpMatchOutbox.STATUS_PENDING);
                entry.setLastError(truncate(ex.getMessage(), 500));
                entry.setNextRetryAt(Instant.now().plusSeconds(10));
                memoryFallbackQueue.put(entry.getRoomId(), entry);
            }
        }
        boolean hostWon = PvpCombatEngine.TEAM_HOST.equals(entry.getWinnerTeam());
        return Map.of(
                "HOST", fallbackReward(hostWon),
                "GUEST", fallbackReward(!hostWon)
        );
    }

    public int memoryFallbackSize() {
        return memoryFallbackQueue.size();
    }

    public void processPendingOutbox() {
        // 1. Drain in-memory fallback entries (buffered when DB was completely down)
        for (Map.Entry<UUID, PvpMatchOutbox> mem : memoryFallbackQueue.entrySet()) {
            PvpMatchOutbox entry = mem.getValue();
            try {
                txTemplate.executeWithoutResult(status -> applyMatchResultTx(entry, true));
                memoryFallbackQueue.remove(mem.getKey(), entry);
            } catch (Exception ex) {
                log.warn("Memory fallback outbox retry failed for room {}: {}", entry.getRoomCode(), ex.getMessage());
            }
        }

        // 2. Process each due DB outbox row in its own isolated transaction so one failure
        // never rolls back sibling entries or its own retry/FAILED state update.
        List<UUID> dueIds = outboxRepo.findDuePendingIds(Instant.now());
        for (UUID outboxId : dueIds) {
            try {
                txTemplate.executeWithoutResult(status -> {
                    PvpMatchOutbox entry = outboxRepo.findPendingByIdForUpdate(outboxId).orElse(null);
                    if (entry != null) {
                        applyMatchResultTx(entry, true);
                    }
                });
            } catch (Exception ex) {
                try {
                    txTemplate.executeWithoutResult(status -> outboxRepo.findById(outboxId).ifPresent(entry -> {
                        int retries = entry.getRetryCount() + 1;
                        entry.setRetryCount(retries);
                        entry.setLastError(truncate(ex.getMessage(), 500));
                        entry.setUpdatedAt(Instant.now());
                        if (retries >= MAX_OUTBOX_RETRIES) {
                            entry.setStatus(PvpMatchOutbox.STATUS_FAILED);
                        } else {
                            long backoffSec = Math.min(300, 5L * (1L << Math.min(retries, 6)));
                            entry.setNextRetryAt(Instant.now().plusSeconds(backoffSec));
                        }
                        outboxRepo.save(entry);
                    }));
                } catch (Exception updateEx) {
                    log.warn("Failed to record retry state for PvP outbox {}: {}", outboxId, updateEx.getMessage());
                }
            }
        }
    }

    private Map<String, Map<String, Object>> applyMatchResultTx(PvpMatchOutbox entry, boolean markDoneInOutbox) {
        PvpRoom room = roomRepo.findById(entry.getRoomId()).orElse(null);
        if (room != null && !PvpRoom.STATUS_FINISHED.equals(room.getStatus())) {
            room.setStatus(PvpRoom.STATUS_FINISHED);
            room.setWinnerPlayerId(entry.getWinnerPlayerId());
            room.setUpdatedAt(Instant.now());
            roomRepo.save(room);
        }

        boolean hostWon = PvpCombatEngine.TEAM_HOST.equals(entry.getWinnerTeam());
        Map<String, Object> hostReward = recordPvpResultIdempotent(
                entry.getHostPlayerId(), entry.getGuestPlayerId(), entry.getRoomId(),
                entry.getHostDeckId(), hostWon, entry.getDurationSeconds()
        );
        Map<String, Object> guestReward = entry.getGuestPlayerId() == null
                ? fallbackReward(!hostWon)
                : recordPvpResultIdempotent(
                        entry.getGuestPlayerId(), entry.getHostPlayerId(), entry.getRoomId(),
                        entry.getGuestDeckId(), !hostWon, entry.getDurationSeconds()
                );

        PvpMatchOutbox outbox = outboxRepo.findByRoomId(entry.getRoomId()).orElse(entry);
        if (markDoneInOutbox || !PvpMatchOutbox.STATUS_DONE.equals(outbox.getStatus())) {
            outbox.setStatus(PvpMatchOutbox.STATUS_DONE);
            outbox.setUpdatedAt(Instant.now());
            outboxRepo.save(outbox);
        }
        return Map.of("HOST", hostReward, "GUEST", guestReward);
    }

    public Map<String, Object> recordPvpResultIdempotent(
            UUID playerId, UUID opponentId, UUID roomId, UUID deckId, boolean won, int durationSec
    ) {
        int exp = won ? PVP_WIN_EXP : PVP_LOSS_EXP;
        int gold = won ? PVP_WIN_GOLD : PVP_LOSS_GOLD;
        int score = won ? (250 + Math.max(0, 120 - Math.min(120, durationSec))) : 60;

        UUID idemKey = UUID.nameUUIDFromBytes((roomId + ":" + playerId).getBytes());
        Optional<BattleHistory> existingHistory = historyRepo.findByIdempotencyKey(idemKey);
        PlayerProgression prog = progressionRepo.findById(playerId).orElse(null);

        if (existingHistory.isEmpty()) {
            if (prog != null) {
                prog.setExp(prog.getExp() + exp);
                prog.setGold(prog.getGold() + gold);
                while (prog.getExp() >= MatchService.expNeededForNextLevel(prog.getLevel())) {
                    prog.setExp(prog.getExp() - MatchService.expNeededForNextLevel(prog.getLevel()));
                    prog.setLevel(prog.getLevel() + 1);
                }
                prog.setUpdatedAt(Instant.now());
                progressionRepo.save(prog);
            }
            BattleHistory savedHistory = historyRepo.save(BattleHistory.forPvp(
                    idemKey, playerId, opponentId, roomId, deckId,
                    won ? "WIN" : "LOSS", score, exp, gold, durationSec
            ));
            if (platformEventOutboxService != null) {
                platformEventOutboxService.enqueueMatchCompleted(
                        savedHistory.getId() != null ? savedHistory.getId() : idemKey,
                        playerId,
                        "PVP",
                        won ? "WIN" : "LOSS",
                        score,
                        exp,
                        durationSec,
                        Instant.now()
                );
            }
        }

        Map<String, Object> reward = new LinkedHashMap<>();
        reward.put("result", won ? "WIN" : "LOSS");
        reward.put("expGained", exp);
        reward.put("goldGained", gold);
        reward.put("newLevel", prog != null ? prog.getLevel() : 1);
        reward.put("newExp", prog != null ? prog.getExp() : exp);
        reward.put("newGold", prog != null ? prog.getGold() : gold);
        return reward;
    }

    public static Map<String, Object> fallbackReward(boolean won) {
        Map<String, Object> reward = new LinkedHashMap<>();
        reward.put("result", won ? "WIN" : "LOSS");
        reward.put("expGained", won ? PVP_WIN_EXP : PVP_LOSS_EXP);
        reward.put("goldGained", won ? PVP_WIN_GOLD : PVP_LOSS_GOLD);
        reward.put("syncPending", true);
        return reward;
    }

    private static String truncate(String s, int maxLen) {
        if (s == null) return null;
        return s.length() <= maxLen ? s : s.substring(0, maxLen);
    }
}
