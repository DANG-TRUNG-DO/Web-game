package com.arcadia.cardwar.pvp.ws;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CardDefinitionRepository;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinitionRepository;
import com.arcadia.cardwar.config.CardWarProperties;
import com.arcadia.cardwar.match.BattleHistory;
import com.arcadia.cardwar.match.BattleHistoryRepository;
import com.arcadia.cardwar.match.MatchService;
import com.arcadia.cardwar.player.PlayerDeck;
import com.arcadia.cardwar.player.PlayerDeckRepository;
import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import com.arcadia.cardwar.pvp.PvpRoom;
import com.arcadia.cardwar.pvp.PvpRoomRepository;
import com.arcadia.cardwar.pvp.PvpRoomService;
import com.arcadia.cardwar.pvp.combat.PvpCombatEngine;
import com.arcadia.cardwar.security.GameJwtService;
import com.arcadia.cardwar.security.GamePrincipal;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

import java.io.IOException;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Random;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;
import java.util.stream.Collectors;

@Component
public class PvpMatchCoordinator {

    private static final Logger log = LoggerFactory.getLogger(PvpMatchCoordinator.class);

    private static final long TURN_TIMEOUT_SECONDS = 45;
    private static final long DISCONNECT_GRACE_SECONDS = 45;
    private static final long CATALOG_CACHE_TTL_MS = 60_000L;
    private static final long LOBBY_IDLE_EVICT_MINUTES = 20;
    private static final int OUTBOUND_QUEUE_LIMIT = 64;
    private static final int PVP_WIN_EXP = 120;
    private static final int PVP_WIN_GOLD = 80;
    private static final int PVP_LOSS_EXP = 45;
    private static final int PVP_LOSS_GOLD = 25;

    private final GameJwtService jwtService;
    private final PvpRoomRepository roomRepo;
    private final PvpRoomService roomService;
    private final PlayerDeckRepository deckRepo;
    private final PlayerProgressionRepository progressionRepo;
    private final CardDefinitionRepository cardRepo;
    private final CreatureDefinitionRepository creatureRepo;
    private final BattleHistoryRepository historyRepo;
    private final TransactionTemplate txTemplate;
    private final ObjectMapper objectMapper;
    private final int rateLimitPerSec;

    private final ConcurrentHashMap<String, SessionBinding> sessions = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, ActiveMatch> activeMatches = new ConcurrentHashMap<>();
    private final ExecutorService virtualExecutor = Executors.newVirtualThreadPerTaskExecutor();
    private final ScheduledExecutorService scheduler = Executors.newScheduledThreadPool(4);
    private volatile CatalogSnapshot catalogCache;

    public PvpMatchCoordinator(
            GameJwtService jwtService,
            PvpRoomRepository roomRepo,
            PvpRoomService roomService,
            PlayerDeckRepository deckRepo,
            PlayerProgressionRepository progressionRepo,
            CardDefinitionRepository cardRepo,
            CreatureDefinitionRepository creatureRepo,
            BattleHistoryRepository historyRepo,
            TransactionTemplate txTemplate,
            ObjectMapper objectMapper,
            CardWarProperties properties
    ) {
        this.jwtService = jwtService;
        this.roomRepo = roomRepo;
        this.roomService = roomService;
        this.deckRepo = deckRepo;
        this.progressionRepo = progressionRepo;
        this.cardRepo = cardRepo;
        this.creatureRepo = creatureRepo;
        this.historyRepo = historyRepo;
        this.txTemplate = txTemplate;
        this.objectMapper = objectMapper;
        this.rateLimitPerSec = properties.pvp() != null ? properties.pvp().effectiveRateLimitPerSec() : 20;

        scheduler.scheduleAtFixedRate(this::cleanupAbandonedMatches, 60, 60, TimeUnit.SECONDS);
    }

    @PreDestroy
    public void shutdown() {
        scheduler.shutdownNow();
        virtualExecutor.shutdownNow();
    }

    public void onConnected(WebSocketSession session) {
        sessions.put(session.getId(), new SessionBinding(session));
    }

    public void onDisconnected(WebSocketSession session) {
        SessionBinding binding = sessions.remove(session.getId());
        if (binding == null || binding.playerId == null || binding.roomCode == null) {
            return;
        }
        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) {
            return;
        }
        match.enqueue(virtualExecutor, () -> {
            String team = match.teamOf(binding.playerId);
            if (team == null) return;
            SessionBinding current = PvpCombatEngine.TEAM_HOST.equals(team) ? match.hostBinding : match.guestBinding;
            if (current != null && !current.session.getId().equals(session.getId())) {
                return; // Already replaced by a newer socket
            }
            if (PvpCombatEngine.TEAM_HOST.equals(team)) {
                match.hostBinding = null;
            } else {
                match.guestBinding = null;
            }
            match.touch();
            sendJson(match.opponentBinding(team), Map.of(
                    "type", "PLAYER_DISCONNECTED",
                    "team", team,
                    "graceSeconds", DISCONNECT_GRACE_SECONDS
            ));
            if (match.engine != null && !match.engine.isGameOver()) {
                ScheduledFuture<?> forfeitTask = scheduler.schedule(
                        () -> handleGraceExpired(binding.roomCode, team),
                        DISCONNECT_GRACE_SECONDS,
                        TimeUnit.SECONDS
                );
                if (PvpCombatEngine.TEAM_HOST.equals(team)) {
                    if (match.hostDisconnectTask != null) match.hostDisconnectTask.cancel(false);
                    match.hostDisconnectTask = forfeitTask;
                } else {
                    if (match.guestDisconnectTask != null) match.guestDisconnectTask.cancel(false);
                    match.guestDisconnectTask = forfeitTask;
                }
            }
        });
    }

    public void onMessage(WebSocketSession session, Map<String, Object> msg) {
        SessionBinding binding = sessions.computeIfAbsent(session.getId(), k -> new SessionBinding(session));
        if (!binding.allowMessage(rateLimitPerSec)) {
            sendError(binding, "RATE_LIMITED", "Gửi lệnh quá nhanh, vui lòng chậm lại");
            return;
        }

        String type = str(msg.get("type")).toUpperCase();
        if ("PING".equals(type)) {
            sendJson(binding, Map.of("type", "PONG", "ts", Instant.now().toEpochMilli()));
            return;
        }
        if ("AUTH".equals(type)) {
            virtualExecutor.execute(() -> handleAuth(binding, msg));
            return;
        }

        if (binding.playerId == null || binding.roomCode == null) {
            sendError(binding, "UNAUTHORIZED", "Chưa xác thực WebSocket");
            return;
        }

        switch (type) {
            case "SELECT_DECK" -> virtualExecutor.execute(() -> handleSelectDeck(binding, msg));
            case "SET_READY" -> virtualExecutor.execute(() -> handleSetReady(binding, msg));
            case "SUMMON_CREATURE", "RECALL_CREATURE", "CAST_SPELL", "ACTIVATE_SKILL", "ATTACK", "ATTACK_ALL", "END_TURN", "SURRENDER" ->
                    handleCombatCommand(binding, type, msg);
            default -> sendError(binding, "UNKNOWN_TYPE", "Lệnh không được hỗ trợ: " + type);
        }
    }

    private void handleAuth(SessionBinding binding, Map<String, Object> msg) {
        String token = str(msg.get("token"));
        String rawRoomCode = str(msg.get("roomCode"));
        Optional<GamePrincipal> principalOpt = jwtService.verify(token);
        if (principalOpt.isEmpty()) {
            sendError(binding, "AUTH_FAILED", "Game-Scoped JWT không hợp lệ hoặc đã hết hạn");
            return;
        }
        String roomCode;
        try {
            roomCode = PvpRoomService.normalizeCode(rawRoomCode);
        } catch (Exception ex) {
            sendError(binding, "INVALID_ROOM_CODE", "Mã phòng không hợp lệ");
            return;
        }

        UUID playerId = principalOpt.get().playerId();
        Optional<PvpRoom> roomOpt = roomRepo.findActiveByRoomCode(roomCode);
        if (roomOpt.isEmpty()) {
            sendError(binding, "ROOM_NOT_FOUND", "Phòng không tồn tại hoặc đã đóng");
            return;
        }
        PvpRoom room = roomOpt.get();
        if (!room.isParticipant(playerId)) {
            sendError(binding, "NOT_PARTICIPANT", "Bạn không thuộc phòng này");
            return;
        }

        binding.playerId = playerId;
        binding.roomCode = roomCode;
        PvpRoomService.RoomView roomView = roomService.toRoomView(room);

        ActiveMatch match = activeMatches.computeIfAbsent(roomCode,
                k -> new ActiveMatch(room.getId(), roomCode, room.getHostPlayerId(), room.getGuestPlayerId()));

        match.enqueue(virtualExecutor, () -> {
            match.guestPlayerId = room.getGuestPlayerId();
            match.touch();
            String team = match.teamOf(playerId);
            if (team == null) {
                sendError(binding, "NOT_PARTICIPANT", "Bạn không thuộc phòng này");
                return;
            }
            if (PvpCombatEngine.TEAM_HOST.equals(team)) {
                match.hostBinding = binding;
                if (match.hostDisconnectTask != null) {
                    match.hostDisconnectTask.cancel(false);
                    match.hostDisconnectTask = null;
                }
            } else {
                match.guestBinding = binding;
                if (match.guestDisconnectTask != null) {
                    match.guestDisconnectTask.cancel(false);
                    match.guestDisconnectTask = null;
                }
            }

            sendJson(binding, Map.of(
                    "type", "AUTH_OK",
                    "roomCode", roomCode,
                    "myTeam", team,
                    "playerId", playerId.toString()
            ));

            broadcastRoomState(match, roomView);

            if (match.engine != null) {
                long snapSeq = match.nextSeq();
                sendJson(binding, Map.of(
                        "type", "STATE_SNAPSHOT",
                        "seq", snapSeq,
                        "stateHash", match.engine.computeStateHash(),
                        "snapshot", match.engine.buildSnapshotFor(team),
                        "turnDeadlineEpochMs", match.turnDeadlineEpochMs
                ));
                sendJson(match.opponentBinding(team), Map.of(
                        "type", "PLAYER_RECONNECTED",
                        "team", team
                ));
            }
        });
    }

    private void handleSelectDeck(SessionBinding binding, Map<String, Object> msg) {
        String deckIdStr = str(msg.get("deckId"));
        UUID deckId;
        try {
            deckId = UUID.fromString(deckIdStr);
        } catch (Exception ex) {
            sendError(binding, "INVALID_DECK", "deckId không hợp lệ");
            return;
        }

        PvpRoomService.RoomView updated = txTemplate.execute(status -> {
            PvpRoom room = roomRepo.findActiveByRoomCode(binding.roomCode).orElse(null);
            if (room == null || PvpRoom.STATUS_IN_GAME.equals(room.getStatus())) {
                return null;
            }
            UUID validDeckId = roomService.resolvePlayerDeckId(binding.playerId, deckId);
            if (binding.playerId.equals(room.getHostPlayerId())) {
                room.setHostDeckId(validDeckId);
                room.setHostReady(false);
            } else if (binding.playerId.equals(room.getGuestPlayerId())) {
                room.setGuestDeckId(validDeckId);
                room.setGuestReady(false);
            }
            room.setUpdatedAt(Instant.now());
            roomRepo.save(room);
            return roomService.toRoomView(room);
        });

        if (updated == null) {
            sendError(binding, "CANNOT_SELECT_DECK", "Không thể đổi bộ bài lúc này");
            return;
        }
        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match != null) {
            match.enqueue(virtualExecutor, () -> {
                match.touch();
                broadcastRoomState(match, updated);
            });
        }
    }

    private void handleSetReady(SessionBinding binding, Map<String, Object> msg) {
        boolean ready = Boolean.TRUE.equals(msg.get("ready"));
        PvpRoom room = txTemplate.execute(status -> {
            PvpRoom r = roomRepo.findActiveByRoomCode(binding.roomCode).orElse(null);
            if (r == null || PvpRoom.STATUS_IN_GAME.equals(r.getStatus())) {
                return null;
            }
            if (binding.playerId.equals(r.getHostPlayerId())) {
                r.setHostReady(ready);
            } else if (binding.playerId.equals(r.getGuestPlayerId())) {
                r.setGuestReady(ready);
            }
            r.setUpdatedAt(Instant.now());
            if (r.getGuestPlayerId() != null && r.isHostReady() && r.isGuestReady()) {
                r.setStatus(PvpRoom.STATUS_IN_GAME);
            }
            return roomRepo.save(r);
        });

        if (room == null) {
            sendError(binding, "INVALID_ROOM_STATE", "Không thể cập nhật trạng thái sẵn sàng");
            return;
        }

        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) return;

        PvpRoomService.RoomView roomView = roomService.toRoomView(room);
        final boolean shouldStart = PvpRoom.STATUS_IN_GAME.equals(room.getStatus());
        final CatalogSnapshot catalog = shouldStart ? getCatalogSnapshot() : null;
        final List<CardDefinition> hostCards = shouldStart ? loadDeckCards(room.getHostDeckId(), catalog.cards()) : null;
        final List<CardDefinition> guestCards = shouldStart ? loadDeckCards(room.getGuestDeckId(), catalog.cards()) : null;

        match.enqueue(virtualExecutor, () -> {
            match.guestPlayerId = room.getGuestPlayerId();
            match.touch();
            broadcastRoomState(match, roomView);
            if (shouldStart && match.engine == null) {
                startMatchInRoom(match, room, roomView, catalog, hostCards, guestCards);
            }
        });
    }

    private void startMatchInRoom(
            ActiveMatch match,
            PvpRoom room,
            PvpRoomService.RoomView roomView,
            CatalogSnapshot catalog,
            List<CardDefinition> hostCards,
            List<CardDefinition> guestCards
    ) {
        match.hostDeckId = room.getHostDeckId();
        match.guestDeckId = room.getGuestDeckId();
        match.startedAt = Instant.now();
        match.engine = new PvpCombatEngine(catalog.creatures(), catalog.cards(), hostCards, guestCards, new Random());
        List<Map<String, Object>> startEvents = match.engine.startMatch(PvpCombatEngine.TEAM_HOST);
        scheduleTurnTimer(match);

        long seq = match.nextSeq();
        String stateHash = match.engine.computeStateHash();
        sendJson(match.hostBinding, Map.of(
                "type", "MATCH_STARTED",
                "seq", seq,
                "stateHash", stateHash,
                "room", roomView,
                "events", startEvents,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs
        ));
        sendJson(match.guestBinding, Map.of(
                "type", "MATCH_STARTED",
                "seq", seq,
                "stateHash", stateHash,
                "room", roomView,
                "events", startEvents,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs
        ));
    }

    private void handleCombatCommand(SessionBinding binding, String type, Map<String, Object> msg) {
        ActiveMatch match = activeMatches.get(binding.roomCode);
        String cmdId = str(msg.get("cmdId"));
        if (match == null) {
            sendError(binding, "MATCH_NOT_FOUND", "Trận đấu chưa bắt đầu", cmdId);
            return;
        }

        match.enqueue(virtualExecutor, () -> {
            match.touch();
            if (match.engine == null) {
                sendError(binding, "MATCH_NOT_STARTED", "Trận đấu chưa bắt đầu", cmdId);
                return;
            }
            String team = match.teamOf(binding.playerId);
            if (team == null) {
                sendError(binding, "FORBIDDEN", "Bạn không thuộc trận đấu này", cmdId);
                return;
            }
            if (!cmdId.isEmpty() && match.seenCmdIds.containsKey(team + ":" + cmdId)) {
                Map<String, Object> cachedAck = match.seenCmdIds.get(team + ":" + cmdId);
                if (cachedAck != null) {
                    sendJson(binding, cachedAck);
                }
                return;
            }

            if ("SURRENDER".equals(type)) {
                List<Map<String, Object>> events = new ArrayList<>();
                match.engine.forfeit(team, events);
                cancelTurnTimer(match);
                broadcastActionResult(match, type, cmdId, events);
                finalizeMatchAsync(match, "FORFEIT");
                return;
            }

            String cardInstanceId = str(msg.get("cardInstanceId"));
            PvpCombatEngine.ActionOutcome outcome = switch (type) {
                case "SUMMON_CREATURE" -> match.engine.summonCreature(team, asInt(msg.get("handIndex")), cardInstanceId, asInt(msg.get("landIndex")));
                case "RECALL_CREATURE" -> match.engine.recallCreature(team, asInt(msg.get("landIndex")));
                case "CAST_SPELL" -> match.engine.castSpell(team, asInt(msg.get("handIndex")), cardInstanceId, str(msg.get("targetId")));
                case "ACTIVATE_SKILL" -> match.engine.activateSkill(team, str(msg.get("creatureId")));
                case "ATTACK" -> match.engine.attackWithCreature(team, str(msg.get("creatureId")));
                case "ATTACK_ALL" -> match.engine.attackAll(team);
                case "END_TURN" -> match.engine.endTurn(team);
                default -> new PvpCombatEngine.ActionOutcome(false, "Lệnh không hợp lệ", List.of());
            };

            if (!outcome.ok()) {
                sendError(binding, "ACTION_REJECTED", outcome.reason(), cmdId);
                return;
            }

            if ("END_TURN".equals(type) && !match.engine.isGameOver()) {
                scheduleTurnTimer(match);
            }
            Map<String, Object> hostPayload = broadcastActionResult(match, type, cmdId, outcome.events());
            if (!cmdId.isEmpty()) {
                match.rememberCmd(team + ":" + cmdId, PvpCombatEngine.TEAM_HOST.equals(team) ? hostPayload : buildActionPayload(match, type, cmdId, outcome.events(), PvpCombatEngine.TEAM_GUEST, match.seq));
            }

            if (match.engine.isGameOver()) {
                cancelTurnTimer(match);
                finalizeMatchAsync(match, "COMBAT");
            }
        });
    }

    private void handleTurnTimeout(String roomCode, int expectedTurn) {
        ActiveMatch match = activeMatches.get(roomCode);
        if (match == null) return;
        match.enqueue(virtualExecutor, () -> {
            if (match.engine == null || match.engine.isGameOver() || match.engine.getTurnNumber() != expectedTurn) {
                return;
            }
            match.touch();
            PvpCombatEngine.ActionOutcome outcome = match.engine.forceEndActiveTurn();
            if (outcome.ok()) {
                if (!match.engine.isGameOver()) {
                    scheduleTurnTimer(match);
                }
                broadcastActionResult(match, "TURN_TIMEOUT", outcome.events());
                if (match.engine.isGameOver()) {
                    cancelTurnTimer(match);
                    finalizeMatchAsync(match, "COMBAT");
                }
            }
        });
    }

    private void handleGraceExpired(String roomCode, String disconnectedTeam) {
        ActiveMatch match = activeMatches.get(roomCode);
        if (match == null) return;
        match.enqueue(virtualExecutor, () -> {
            if (match.engine == null || match.engine.isGameOver()) return;
            SessionBinding current = PvpCombatEngine.TEAM_HOST.equals(disconnectedTeam) ? match.hostBinding : match.guestBinding;
            if (current != null && current.session.isOpen()) return;
            List<Map<String, Object>> events = new ArrayList<>();
            match.engine.forfeit(disconnectedTeam, events);
            cancelTurnTimer(match);
            broadcastActionResult(match, "DISCONNECT_FORFEIT", events);
            finalizeMatchAsync(match, "DISCONNECT_FORFEIT");
        });
    }

    private void scheduleTurnTimer(ActiveMatch match) {
        cancelTurnTimer(match);
        int turn = match.engine.getTurnNumber();
        match.turnDeadlineEpochMs = Instant.now().plusSeconds(TURN_TIMEOUT_SECONDS).toEpochMilli();
        match.turnTimeoutTask = scheduler.schedule(
                () -> handleTurnTimeout(match.roomCode, turn),
                TURN_TIMEOUT_SECONDS,
                TimeUnit.SECONDS
        );
    }

    private void cancelTurnTimer(ActiveMatch match) {
        if (match.turnTimeoutTask != null) {
            match.turnTimeoutTask.cancel(false);
            match.turnTimeoutTask = null;
        }
        if (match.hostDisconnectTask != null) {
            match.hostDisconnectTask.cancel(false);
            match.hostDisconnectTask = null;
        }
        if (match.guestDisconnectTask != null) {
            match.guestDisconnectTask.cancel(false);
            match.guestDisconnectTask = null;
        }
    }

    private void finalizeMatchAsync(ActiveMatch match, String reason) {
        if (match.finalized) return;
        match.finalized = true;

        final String winnerTeam = match.engine.getWinnerTeam();
        final UUID winnerId = PvpCombatEngine.TEAM_HOST.equals(winnerTeam) ? match.hostPlayerId : match.guestPlayerId;
        final Instant started = match.startedAt != null ? match.startedAt : Instant.now();
        final int durationSec = Math.max(1, (int) (Instant.now().getEpochSecond() - started.getEpochSecond()));
        final boolean hostWon = PvpCombatEngine.TEAM_HOST.equals(winnerTeam);

        virtualExecutor.execute(() -> {
            Map<String, Object> rewardsByPlayer;
            try {
                rewardsByPlayer = txTemplate.execute(status -> {
                    PvpRoom room = roomRepo.findById(match.roomId).orElse(null);
                    if (room != null) {
                        room.setStatus(PvpRoom.STATUS_FINISHED);
                        room.setWinnerPlayerId(winnerId);
                        room.setUpdatedAt(Instant.now());
                        roomRepo.save(room);
                    }

                    Map<String, Object> hostReward = recordPvpResult(
                            match.hostPlayerId, match.guestPlayerId, match.roomId, match.hostDeckId, hostWon, durationSec
                    );
                    Map<String, Object> guestReward = recordPvpResult(
                            match.guestPlayerId, match.hostPlayerId, match.roomId, match.guestDeckId, !hostWon, durationSec
                    );
                    return Map.of("HOST", hostReward, "GUEST", guestReward);
                });
            } catch (Exception ex) {
                log.error("Failed to persist PvP match result for room {}: {}", match.roomCode, ex.getMessage(), ex);
                rewardsByPlayer = Map.of(
                        "HOST", fallbackReward(hostWon),
                        "GUEST", fallbackReward(!hostWon)
                );
            }

            if (rewardsByPlayer == null) {
                rewardsByPlayer = Map.of(
                        "HOST", fallbackReward(hostWon),
                        "GUEST", fallbackReward(!hostWon)
                );
            }

            sendJson(match.hostBinding, Map.of(
                    "type", "MATCH_ENDED",
                    "seq", match.nextSeq(),
                    "winnerTeam", winnerTeam,
                    "reason", reason,
                    "reward", rewardsByPlayer.get("HOST")
            ));
            sendJson(match.guestBinding, Map.of(
                    "type", "MATCH_ENDED",
                    "seq", match.nextSeq(),
                    "winnerTeam", winnerTeam,
                    "reason", reason,
                    "reward", rewardsByPlayer.get("GUEST")
            ));
            activeMatches.remove(match.roomCode);
        });
    }

    private Map<String, Object> fallbackReward(boolean won) {
        Map<String, Object> reward = new LinkedHashMap<>();
        reward.put("result", won ? "WIN" : "LOSS");
        reward.put("expGained", won ? PVP_WIN_EXP : PVP_LOSS_EXP);
        reward.put("goldGained", won ? PVP_WIN_GOLD : PVP_LOSS_GOLD);
        reward.put("syncPending", true);
        return reward;
    }

    private Map<String, Object> recordPvpResult(
            UUID playerId, UUID opponentId, UUID roomId, UUID deckId, boolean won, int durationSec
    ) {
        int exp = won ? PVP_WIN_EXP : PVP_LOSS_EXP;
        int gold = won ? PVP_WIN_GOLD : PVP_LOSS_GOLD;
        int score = won ? (250 + Math.max(0, 120 - Math.min(120, durationSec))) : 60;

        PlayerProgression prog = progressionRepo.findById(playerId).orElse(null);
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

        UUID idemKey = UUID.nameUUIDFromBytes((roomId + ":" + playerId).getBytes());
        if (historyRepo.findByIdempotencyKey(idemKey).isEmpty()) {
            historyRepo.save(BattleHistory.forPvp(
                    idemKey, playerId, opponentId, roomId, deckId,
                    won ? "WIN" : "LOSS", score, exp, gold, durationSec
            ));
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

    private CatalogSnapshot getCatalogSnapshot() {
        CatalogSnapshot current = catalogCache;
        long now = System.currentTimeMillis();
        if (current != null && (now - current.loadedAtMs()) < CATALOG_CACHE_TTL_MS) {
            return current;
        }
        Map<String, CreatureDefinition> creatureMap = creatureRepo.findAll().stream()
                .collect(Collectors.toMap(CreatureDefinition::getCode, Function.identity(), (a, b) -> a));
        Map<String, CardDefinition> cardMap = cardRepo.findAll().stream()
                .collect(Collectors.toMap(CardDefinition::getCode, Function.identity(), (a, b) -> a));
        CatalogSnapshot fresh = new CatalogSnapshot(creatureMap, cardMap, now);
        catalogCache = fresh;
        return fresh;
    }

    private List<CardDefinition> loadDeckCards(UUID deckId, Map<String, CardDefinition> cardMap) {
        PlayerDeck deck = deckRepo.findById(deckId).orElse(null);
        List<CardDefinition> cards = new ArrayList<>();
        if (deck != null) {
            for (String code : deck.getCardCodes()) {
                CardDefinition def = cardMap.get(code);
                if (def != null) cards.add(def);
            }
        }
        return cards;
    }

    private void cleanupAbandonedMatches() {
        Instant cutoff = Instant.now().minus(Duration.ofMinutes(LOBBY_IDLE_EVICT_MINUTES));
        for (Map.Entry<String, ActiveMatch> entry : activeMatches.entrySet()) {
            ActiveMatch match = entry.getValue();
            boolean hostOpen = match.hostBinding != null && match.hostBinding.session.isOpen();
            boolean guestOpen = match.guestBinding != null && match.guestBinding.session.isOpen();
            if (!hostOpen && !guestOpen && match.lastActivityAt.isBefore(cutoff)) {
                cancelTurnTimer(match);
                activeMatches.remove(entry.getKey(), match);
            }
        }
    }

    private void broadcastRoomState(ActiveMatch match, PvpRoomService.RoomView roomView) {
        Map<String, Object> msg = Map.of("type", "ROOM_STATE", "room", roomView);
        sendJson(match.hostBinding, msg);
        sendJson(match.guestBinding, msg);
    }

    private void broadcastActionResult(ActiveMatch match, String action, List<Map<String, Object>> events) {
        broadcastActionResult(match, action, "", events);
    }

    private Map<String, Object> broadcastActionResult(ActiveMatch match, String action, String cmdId, List<Map<String, Object>> events) {
        long seq = match.nextSeq();
        Map<String, Object> hostPayload = buildActionPayload(match, action, cmdId, events, PvpCombatEngine.TEAM_HOST, seq);
        Map<String, Object> guestPayload = buildActionPayload(match, action, cmdId, events, PvpCombatEngine.TEAM_GUEST, seq);
        sendJson(match.hostBinding, hostPayload);
        sendJson(match.guestBinding, guestPayload);
        return hostPayload;
    }

    private Map<String, Object> buildActionPayload(
            ActiveMatch match,
            String action,
            String cmdId,
            List<Map<String, Object>> events,
            String viewerTeam,
            long seq
    ) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("type", "ACTION_RESULT");
        payload.put("seq", seq);
        if (cmdId != null && !cmdId.isEmpty()) {
            payload.put("cmdId", cmdId);
        }
        payload.put("action", action);
        payload.put("stateHash", match.engine.computeStateHash());
        payload.put("events", events);
        payload.put("snapshot", match.engine.buildSnapshotFor(viewerTeam));
        payload.put("turnDeadlineEpochMs", match.turnDeadlineEpochMs);
        return payload;
    }

    public void sendError(WebSocketSession session, String code, String message) {
        SessionBinding binding = sessions.get(session.getId());
        if (binding != null) {
            sendError(binding, code, message);
            return;
        }
        try {
            if (session.isOpen()) {
                String json = objectMapper.writeValueAsString(Map.of("type", "ERROR", "code", code, "message", message));
                virtualExecutor.execute(() -> {
                    try {
                        if (session.isOpen()) {
                            session.sendMessage(new TextMessage(json));
                        }
                    } catch (IOException ignored) {
                    }
                });
            }
        } catch (IOException ignored) {
        }
    }

    private void sendError(SessionBinding binding, String code, String message) {
        sendError(binding, code, message, "");
    }

    private void sendError(SessionBinding binding, String code, String message, String cmdId) {
        Map<String, Object> err = new LinkedHashMap<>();
        err.put("type", "ERROR");
        err.put("code", code);
        err.put("message", message);
        if (cmdId != null && !cmdId.isEmpty()) {
            err.put("cmdId", cmdId);
        }
        sendJson(binding, err);
    }

    private void sendJson(SessionBinding binding, Object payload) {
        if (binding == null || !binding.session.isOpen()) return;
        try {
            String json = objectMapper.writeValueAsString(payload);
            binding.enqueueOutbound(json, virtualExecutor);
        } catch (IOException ignored) {
        }
    }

    private static String str(Object o) { return o == null ? "" : String.valueOf(o).trim(); }
    private static int asInt(Object o) { return o instanceof Number n ? n.intValue() : -1; }

    private record CatalogSnapshot(
            Map<String, CreatureDefinition> creatures,
            Map<String, CardDefinition> cards,
            long loadedAtMs
    ) {}

    private static final class SessionBinding {
        final WebSocketSession session;
        volatile UUID playerId;
        volatile String roomCode;

        private final ConcurrentLinkedQueue<String> outboundQueue = new ConcurrentLinkedQueue<>();
        private final AtomicInteger outboundCount = new AtomicInteger(0);
        private final AtomicBoolean flushing = new AtomicBoolean(false);

        private long rateWindowStartSec = 0;
        private int rateWindowCount = 0;

        SessionBinding(WebSocketSession session) {
            this.session = session;
        }

        synchronized boolean allowMessage(int maxPerSec) {
            long nowSec = Instant.now().getEpochSecond();
            if (nowSec != rateWindowStartSec) {
                rateWindowStartSec = nowSec;
                rateWindowCount = 0;
            }
            rateWindowCount++;
            return rateWindowCount <= maxPerSec;
        }

        void enqueueOutbound(String json, ExecutorService executor) {
            if (!session.isOpen()) return;
            if (outboundCount.incrementAndGet() > OUTBOUND_QUEUE_LIMIT) {
                outboundCount.decrementAndGet();
                try {
                    session.close(CloseStatus.POLICY_VIOLATION);
                } catch (IOException ignored) {
                }
                return;
            }
            outboundQueue.offer(json);
            if (flushing.compareAndSet(false, true)) {
                executor.execute(this::drainOutbound);
            }
        }

        private void drainOutbound() {
            try {
                while (true) {
                    String next = outboundQueue.poll();
                    if (next == null) {
                        flushing.set(false);
                        if (outboundQueue.isEmpty() || !flushing.compareAndSet(false, true)) {
                            return;
                        }
                        continue;
                    }
                    outboundCount.decrementAndGet();
                    if (session.isOpen()) {
                        session.sendMessage(new TextMessage(next));
                    }
                }
            } catch (IOException ex) {
                flushing.set(false);
            }
        }
    }

    private static final class ActiveMatch {
        final UUID roomId;
        final String roomCode;
        final UUID hostPlayerId;
        volatile UUID guestPlayerId;
        UUID hostDeckId;
        UUID guestDeckId;
        SessionBinding hostBinding;
        SessionBinding guestBinding;
        PvpCombatEngine engine;
        Instant startedAt;
        volatile Instant lastActivityAt = Instant.now();
        long turnDeadlineEpochMs;
        ScheduledFuture<?> turnTimeoutTask;
        ScheduledFuture<?> hostDisconnectTask;
        ScheduledFuture<?> guestDisconnectTask;
        boolean finalized = false;
        long seq = 0;
        final Map<String, Map<String, Object>> seenCmdIds = new LinkedHashMap<>(32, 0.75f, false) {
            @Override
            protected boolean removeEldestEntry(Map.Entry<String, Map<String, Object>> eldest) {
                return size() > 32;
            }
        };

        private final ConcurrentLinkedQueue<Runnable> mailbox = new ConcurrentLinkedQueue<>();
        private final AtomicBoolean draining = new AtomicBoolean(false);

        ActiveMatch(UUID roomId, String roomCode, UUID hostPlayerId, UUID guestPlayerId) {
            this.roomId = roomId;
            this.roomCode = roomCode;
            this.hostPlayerId = hostPlayerId;
            this.guestPlayerId = guestPlayerId;
        }

        long nextSeq() {
            return ++seq;
        }

        void rememberCmd(String key, Map<String, Object> ack) {
            seenCmdIds.put(key, ack);
        }

        void touch() {
            lastActivityAt = Instant.now();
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

        SessionBinding opponentBinding(String myTeam) {
            return PvpCombatEngine.TEAM_HOST.equals(myTeam) ? guestBinding : hostBinding;
        }
    }
}
