package com.arcadia.cardwar.pvp.ws;

import com.arcadia.cardwar.pvp.combat.PvpCombatEngine;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Single-threaded sequential actor state for one active PvP room/match.
 */
final class PvpActiveMatch {

    private static final Logger log = LoggerFactory.getLogger(PvpActiveMatch.class);

    final UUID roomId;
    final String roomCode;
    final UUID hostPlayerId;
    volatile UUID guestPlayerId;
    UUID hostDeckId;
    UUID guestDeckId;
    PvpSessionBinding hostBinding;
    PvpSessionBinding guestBinding;
    PvpCombatEngine engine;
    Instant startedAt;
    volatile Instant lastActivityAt = Instant.now();
    long turnDeadlineEpochMs;
    ScheduledFuture<?> turnTimeoutTask;
    ScheduledFuture<?> hostDisconnectTask;
    ScheduledFuture<?> guestDisconnectTask;
    boolean finalized = false;
    boolean redisUnrecoverable = false;
    long hostSeq = 0;
    long guestSeq = 0;

    final Map<String, Map<String, Object>> seenCmdIds = new LinkedHashMap<>(32, 0.75f, false) {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, Map<String, Object>> eldest) {
            return size() > 32;
        }
    };

    private final ConcurrentLinkedQueue<Runnable> mailbox = new ConcurrentLinkedQueue<>();
    private final AtomicBoolean draining = new AtomicBoolean(false);

    PvpActiveMatch(UUID roomId, String roomCode, UUID hostPlayerId, UUID guestPlayerId) {
        this.roomId = roomId;
        this.roomCode = roomCode;
        this.hostPlayerId = hostPlayerId;
        this.guestPlayerId = guestPlayerId;
    }

    long nextSeqFor(String team) {
        return PvpCombatEngine.TEAM_HOST.equals(team) ? ++hostSeq : ++guestSeq;
    }

    void rememberCmd(String key, Map<String, Object> ack) {
        seenCmdIds.put(key, ack);
    }

    void touch() {
        lastActivityAt = Instant.now();
    }

    int mailboxSize() {
        return mailbox.size();
    }

    void enqueue(ExecutorService executor, Runnable task) {
        mailbox.offer(task);
        if (draining.compareAndSet(false, true)) {
            executor.execute(() -> drainMailbox(executor));
        }
    }

    private void drainMailbox(ExecutorService executor) {
        try {
            while (true) {
                Runnable next = mailbox.poll();
                if (next == null) {
                    draining.set(false);
                    if (mailbox.isEmpty() || !draining.compareAndSet(false, true)) {
                        return;
                    }
                    continue;
                }
                try {
                    next.run();
                } catch (Exception ex) {
                    log.error("Error in PvP match actor {}: {}", roomCode, ex.getMessage(), ex);
                }
            }
        } catch (Throwable t) {
            draining.set(false);
            if (!mailbox.isEmpty()) {
                enqueue(executor, () -> {});
            }
        }
    }

    String teamOf(UUID playerId) {
        if (hostPlayerId.equals(playerId)) return PvpCombatEngine.TEAM_HOST;
        if (guestPlayerId != null && guestPlayerId.equals(playerId)) return PvpCombatEngine.TEAM_GUEST;
        return null;
    }

    PvpSessionBinding opponentBinding(String myTeam) {
        return PvpCombatEngine.TEAM_HOST.equals(myTeam) ? guestBinding : hostBinding;
    }
}
