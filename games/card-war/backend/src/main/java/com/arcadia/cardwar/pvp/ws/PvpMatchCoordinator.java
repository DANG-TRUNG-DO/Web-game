package com.arcadia.cardwar.pvp.ws;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CardDefinitionRepository;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinitionRepository;
import com.arcadia.cardwar.config.CardWarProperties;
import com.arcadia.cardwar.player.PlayerDeck;
import com.arcadia.cardwar.player.PlayerDeckRepository;
import com.arcadia.cardwar.pvp.PvpMatchOutbox;
import com.arcadia.cardwar.pvp.PvpMatchPersistenceService;
import com.arcadia.cardwar.pvp.PvpRedisMatchStore;
import com.arcadia.cardwar.pvp.PvpRoom;
import com.arcadia.cardwar.pvp.PvpRoomRepository;
import com.arcadia.cardwar.pvp.PvpRoomService;
import com.arcadia.cardwar.pvp.combat.PvpCombatEngine;
import com.arcadia.cardwar.security.GameJwtService;
import com.arcadia.cardwar.security.GamePrincipal;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.DistributionSummary;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator;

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
import java.util.function.Supplier;
import java.util.stream.Collectors;

@Component
public class PvpMatchCoordinator {

    private static final Logger log = LoggerFactory.getLogger(PvpMatchCoordinator.class);

    private static final long TURN_TIMEOUT_SECONDS = 45;
    private static final long DISCONNECT_GRACE_SECONDS = 45;
    private static final long AUTH_TIMEOUT_SECONDS = 10;
    private static final long CATALOG_CACHE_TTL_MS = 60_000L;
    private static final long LOBBY_IDLE_EVICT_MINUTES = 20;
    private static final long FINISHED_MATCH_TTL_MINUTES = 5;
    private static final int OUTBOUND_QUEUE_LIMIT = 64;
    private static final int WS_SEND_TIME_LIMIT_MS = 5000;
    private static final int WS_SEND_BUFFER_LIMIT_BYTES = 65536;
    private static final int OPTIMISTIC_LOCK_RETRIES = 3;

    private final GameJwtService jwtService;
    private final PvpRoomRepository roomRepo;
    private final PvpRoomService roomService;
    private final PlayerDeckRepository deckRepo;
    private final CardDefinitionRepository cardRepo;
    private final CreatureDefinitionRepository creatureRepo;
    private final PvpMatchPersistenceService persistenceService;
    private final PvpRedisMatchStore redisStore;
    private final TransactionTemplate txTemplate;
    private final ObjectMapper objectMapper;
    private final int rateLimitPerSec;

    private final ConcurrentHashMap<String, SessionBinding> sessions = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, ActiveMatch> activeMatches = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, FinishedMatchRecord> finishedMatches = new ConcurrentHashMap<>();
    private final ExecutorService virtualExecutor = Executors.newVirtualThreadPerTaskExecutor();
    private final ScheduledExecutorService scheduler = Executors.newScheduledThreadPool(4);
    private final Timer commandLatencyTimer;
    private final DistributionSummary mailboxDepthSummary;
    private final Counter reconnectCounter;
    private final Counter rateLimitedCounter;
    private volatile CatalogSnapshot catalogCache;
    private volatile boolean draining = false;

    public PvpMatchCoordinator(
            GameJwtService jwtService,
            PvpRoomRepository roomRepo,
            PvpRoomService roomService,
            PlayerDeckRepository deckRepo,
            CardDefinitionRepository cardRepo,
            CreatureDefinitionRepository creatureRepo,
            PvpMatchPersistenceService persistenceService,
            PvpRedisMatchStore redisStore,
            TransactionTemplate txTemplate,
            ObjectMapper objectMapper,
            CardWarProperties properties,
            ObjectProvider<MeterRegistry> meterRegistryProvider
    ) {
        this.jwtService = jwtService;
        this.roomRepo = roomRepo;
        this.roomService = roomService;
        this.deckRepo = deckRepo;
        this.cardRepo = cardRepo;
        this.creatureRepo = creatureRepo;
        this.persistenceService = persistenceService;
        this.redisStore = redisStore;
        this.txTemplate = txTemplate;
        this.objectMapper = objectMapper;
        this.rateLimitPerSec = properties.pvp() != null ? properties.pvp().effectiveRateLimitPerSec() : 20;

        MeterRegistry registry = meterRegistryProvider.getIfAvailable();
        if (registry != null) {
            Gauge.builder("pvp.matches.active", activeMatches, ConcurrentHashMap::size).register(registry);
            this.commandLatencyTimer = Timer.builder("pvp.command.latency")
                    .publishPercentiles(0.5, 0.95, 0.99)
                    .register(registry);
            this.mailboxDepthSummary = DistributionSummary.builder("pvp.match.mailbox.depth").register(registry);
            this.reconnectCounter = Counter.builder("pvp.ws.reconnects").register(registry);
            this.rateLimitedCounter = Counter.builder("pvp.ws.rate_limited").register(registry);
        } else {
            this.commandLatencyTimer = null;
            this.mailboxDepthSummary = null;
            this.reconnectCounter = null;
            this.rateLimitedCounter = null;
        }

        scheduler.scheduleAtFixedRate(this::cleanupAbandonedMatches, 60, 60, TimeUnit.SECONDS);
        scheduler.scheduleAtFixedRate(this::runOutboxWorkerSafely, 15, 15, TimeUnit.SECONDS);
        scheduler.scheduleAtFixedRate(this::renewActiveMatchLeases, 10, 10, TimeUnit.SECONDS);
    }

    private void renewActiveMatchLeases() {
        for (ActiveMatch match : activeMatches.values()) {
            if (match.engine != null && !match.engine.isGameOver()) {
                redisStore.renewOwnership(match.roomId);
            }
        }
    }

    public boolean isDraining() {
        return draining;
    }

    @PreDestroy
    public void shutdown() {
        draining = true;
        long deadlineMs = System.currentTimeMillis() + 45_000L;
        while (System.currentTimeMillis() < deadlineMs) {
            boolean anyLiveMatch = activeMatches.values().stream()
                    .anyMatch(m -> m.engine != null && !m.engine.isGameOver());
            if (!anyLiveMatch) {
                break;
            }
            try {
                Thread.sleep(500);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                break;
            }
        }
        scheduler.shutdownNow();
        virtualExecutor.shutdownNow();
    }

    public void onConnected(WebSocketSession rawSession) {
        WebSocketSession safeSession = decorateSession(rawSession);
        SessionBinding binding = new SessionBinding(safeSession);
        binding.authTimeoutTask = scheduler.schedule(() -> {
            if (binding.playerId == null && binding.session.isOpen()) {
                sendError(binding, "AUTH_TIMEOUT", "Hết thời gian xác thực WebSocket");
                try {
                    binding.session.close(CloseStatus.POLICY_VIOLATION);
                } catch (IOException ignored) {
                }
            }
        }, AUTH_TIMEOUT_SECONDS, TimeUnit.SECONDS);
        sessions.put(rawSession.getId(), binding);
    }

    public void onDisconnected(WebSocketSession session) {
        SessionBinding binding = sessions.remove(session.getId());
        if (binding == null) {
            return;
        }
        binding.cancelAuthTimeout();
        if (binding.playerId == null || binding.roomCode == null) {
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
        SessionBinding binding = sessions.computeIfAbsent(session.getId(), k -> new SessionBinding(decorateSession(session)));
        if (!binding.allowMessage(rateLimitPerSec)) {
            if (rateLimitedCounter != null) rateLimitedCounter.increment();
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
            case "SELECT_DECK" -> handleSelectDeck(binding, msg);
            case "SET_READY" -> handleSetReady(binding, msg);
            case "REQUEST_SNAPSHOT" -> handleRequestSnapshot(binding);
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

        // Check recently finished match cache first so a reconnecting player still receives MATCH_ENDED
        FinishedMatchRecord finished = finishedMatches.get(roomCode);
        if (finished != null && finished.isParticipant(playerId)) {
            binding.playerId = playerId;
            binding.roomCode = roomCode;
            binding.cancelAuthTimeout();
            String team = finished.teamOf(playerId);
            sendJson(binding, Map.of(
                    "type", "AUTH_OK",
                    "roomCode", roomCode,
                    "myTeam", team,
                    "playerId", playerId.toString()
            ));
            sendJson(binding, finished.payloadFor(team));
            return;
        }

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

        if (!redisStore.tryAcquireOwnership(room.getId())) {
            sendError(binding, "ROOM_ON_OTHER_NODE", "Phòng đang được xử lý trên node khác");
            return;
        }

        binding.playerId = playerId;
        binding.roomCode = roomCode;
        binding.cancelAuthTimeout();
        PvpRoomService.RoomView roomView = roomService.toRoomView(room);

        ActiveMatch match = activeMatches.computeIfAbsent(roomCode,
                k -> new ActiveMatch(room.getId(), roomCode, room.getHostPlayerId(), room.getGuestPlayerId()));
        redisStore.registerRoomNode(roomCode);

        final boolean needsRecovery = PvpRoom.STATUS_IN_GAME.equals(room.getStatus()) && match.engine == null && redisStore.isEnabled();
        final Optional<Map<String, Object>> recoveryMeta = needsRecovery ? redisStore.loadMatchMeta(room.getId()) : Optional.empty();
        final List<Map<String, Object>> recoveryCmds = recoveryMeta.isPresent() ? redisStore.loadCommands(room.getId()) : List.of();
        final CatalogSnapshot recoveryCatalog = recoveryMeta.isPresent() ? getCatalogSnapshot() : null;

        match.enqueue(virtualExecutor, () -> {
            match.guestPlayerId = room.getGuestPlayerId();
            match.touch();
            if (match.engine == null && recoveryMeta.isPresent() && recoveryCatalog != null) {
                restoreMatchFromRedis(match, room, recoveryMeta.get(), recoveryCmds, recoveryCatalog);
            }
            String team = match.teamOf(playerId);
            if (team == null) {
                sendError(binding, "NOT_PARTICIPANT", "Bạn không thuộc phòng này");
                return;
            }
            if (PvpCombatEngine.TEAM_HOST.equals(team)) {
                closeReplacedSession(match.hostBinding, binding);
                match.hostBinding = binding;
                if (match.hostDisconnectTask != null) {
                    match.hostDisconnectTask.cancel(false);
                    match.hostDisconnectTask = null;
                }
            } else {
                closeReplacedSession(match.guestBinding, binding);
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
                if (reconnectCounter != null) reconnectCounter.increment();
                sendJson(binding, buildSnapshotPayload(match, team));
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

        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) {
            sendError(binding, "ROOM_NOT_FOUND", "Phòng không tồn tại");
            return;
        }

        match.enqueue(virtualExecutor, () -> {
            match.touch();
            PvpRoomService.RoomView updated;
            try {
                updated = executeWithOptimisticRetry(() -> txTemplate.execute(status -> {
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
                }));
            } catch (Exception ex) {
                sendError(binding, "CANNOT_SELECT_DECK", "Xung đột cập nhật bộ bài, vui lòng thử lại");
                return;
            }

            if (updated == null) {
                sendError(binding, "CANNOT_SELECT_DECK", "Không thể đổi bộ bài lúc này");
                return;
            }
            broadcastRoomState(match, updated);
        });
    }

    private void handleSetReady(SessionBinding binding, Map<String, Object> msg) {
        boolean ready = Boolean.TRUE.equals(msg.get("ready"));
        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) {
            sendError(binding, "ROOM_NOT_FOUND", "Phòng không tồn tại");
            return;
        }

        match.enqueue(virtualExecutor, () -> {
            match.touch();
            PvpRoom room;
            try {
                room = executeWithOptimisticRetry(() -> txTemplate.execute(status -> {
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
                }));
            } catch (Exception ex) {
                sendError(binding, "INVALID_ROOM_STATE", "Xung đột trạng thái sẵn sàng, vui lòng thử lại");
                return;
            }

            if (room == null) {
                sendError(binding, "INVALID_ROOM_STATE", "Không thể cập nhật trạng thái sẵn sàng");
                return;
            }

            match.guestPlayerId = room.getGuestPlayerId();
            PvpRoomService.RoomView roomView = roomService.toRoomView(room);
            broadcastRoomState(match, roomView);

            if (PvpRoom.STATUS_IN_GAME.equals(room.getStatus()) && match.engine == null) {
                if (draining) {
                    revertRoomToWaiting(room.getId());
                    sendError(binding, "SERVER_DRAINING", "Máy chủ đang bảo trì, không nhận trận mới");
                    return;
                }
                try {
                    CatalogSnapshot catalog = getCatalogSnapshot();
                    List<CardDefinition> hostCards = loadDeckCards(room.getHostDeckId(), catalog.cards());
                    List<CardDefinition> guestCards = loadDeckCards(room.getGuestDeckId(), catalog.cards());
                    if (hostCards.isEmpty() || guestCards.isEmpty()) {
                        revertRoomToWaiting(room.getId());
                        sendError(binding, "INVALID_DECK", "Bộ bài không hợp lệ để bắt đầu trận đấu");
                        return;
                    }
                    startMatchInRoom(match, room, roomView, catalog, hostCards, guestCards);
                } catch (Exception startEx) {
                    log.error("Failed to start match for room {}, reverting to WAITING: {}", room.getRoomCode(), startEx.getMessage(), startEx);
                    revertRoomToWaiting(room.getId());
                    sendError(binding, "MATCH_START_FAILED", "Không thể khởi tạo trận đấu, vui lòng thử lại");
                }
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
        long rngSeed = new Random().nextLong();
        match.engine = new PvpCombatEngine(catalog.creatures(), catalog.cards(), hostCards, guestCards, new Random(rngSeed));
        List<Map<String, Object>> startEvents = match.engine.startMatch(PvpCombatEngine.TEAM_HOST);
        List<String> hostCodes = hostCards.stream().map(CardDefinition::getCode).toList();
        List<String> guestCodes = guestCards.stream().map(CardDefinition::getCode).toList();
        if (!redisStore.saveMatchMeta(match.roomId, rngSeed, hostCodes, guestCodes, PvpCombatEngine.TEAM_HOST)) {
            match.redisUnrecoverable = true;
        }
        scheduleTurnTimer(match);

        long hostSeq = match.nextSeqFor(PvpCombatEngine.TEAM_HOST);
        long guestSeq = match.nextSeqFor(PvpCombatEngine.TEAM_GUEST);
        long remMs = Math.max(0L, match.turnDeadlineEpochMs - System.currentTimeMillis());
        sendJson(match.hostBinding, Map.of(
                "type", "MATCH_STARTED",
                "seq", hostSeq,
                "stateHash", match.engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST),
                "room", roomView,
                "events", startEvents,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs,
                "turnRemainingMs", remMs
        ));
        sendJson(match.guestBinding, Map.of(
                "type", "MATCH_STARTED",
                "seq", guestSeq,
                "stateHash", match.engine.computeStateHashFor(PvpCombatEngine.TEAM_GUEST),
                "room", roomView,
                "events", startEvents,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs,
                "turnRemainingMs", remMs
        ));
    }

    private void handleRequestSnapshot(SessionBinding binding) {
        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) {
            sendError(binding, "MATCH_NOT_FOUND", "Trận đấu chưa bắt đầu");
            return;
        }
        match.enqueue(virtualExecutor, () -> {
            if (match.engine == null) {
                sendError(binding, "MATCH_NOT_STARTED", "Trận đấu chưa bắt đầu");
                return;
            }
            String team = match.teamOf(binding.playerId);
            if (team == null) {
                sendError(binding, "FORBIDDEN", "Bạn không thuộc trận đấu này");
                return;
            }
            sendJson(binding, buildSnapshotPayload(match, team));
        });
    }

    private void handleCombatCommand(SessionBinding binding, String type, Map<String, Object> msg) {
        ActiveMatch match = activeMatches.get(binding.roomCode);
        String cmdId = str(msg.get("cmdId"));
        if (match == null) {
            sendError(binding, "MATCH_NOT_FOUND", "Trận đấu chưa bắt đầu", cmdId);
            return;
        }

        if (mailboxDepthSummary != null) {
            mailboxDepthSummary.record(match.mailboxSize());
        }
        final long receivedNs = System.nanoTime();
        match.enqueue(virtualExecutor, () -> {
            match.touch();
            try {
                executeCombatCommandInActor(match, binding, type, cmdId, msg);
            } finally {
                if (commandLatencyTimer != null) {
                    commandLatencyTimer.record(System.nanoTime() - receivedNs, TimeUnit.NANOSECONDS);
                }
            }
        });
    }

    private void executeCombatCommandInActor(ActiveMatch match, SessionBinding binding, String type, String cmdId, Map<String, Object> msg) {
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
                recordRedisCommand(match, team, type, msg);
                finalizeMatchInActor(match, "FORFEIT");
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
            BroadcastPair pair = broadcastActionResult(match, type, cmdId, outcome.events());
            recordRedisCommand(match, team, type, msg);
            if (!cmdId.isEmpty()) {
                match.rememberCmd(team + ":" + cmdId, PvpCombatEngine.TEAM_HOST.equals(team) ? pair.hostPayload() : pair.guestPayload());
            }

            if (match.engine.isGameOver()) {
                cancelTurnTimer(match);
                finalizeMatchInActor(match, "COMBAT");
            }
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
                recordRedisCommand(match, match.engine.getActiveTeam(), "TURN_TIMEOUT", Map.of());
                if (match.engine.isGameOver()) {
                    cancelTurnTimer(match);
                    finalizeMatchInActor(match, "COMBAT");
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
            recordRedisCommand(match, disconnectedTeam, "DISCONNECT_FORFEIT", Map.of());
            finalizeMatchInActor(match, "DISCONNECT_FORFEIT");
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

    private void finalizeMatchInActor(ActiveMatch match, String reason) {
        if (match.finalized) return;
        match.finalized = true;

        String winnerTeam = match.engine.getWinnerTeam();
        UUID winnerId = PvpCombatEngine.TEAM_HOST.equals(winnerTeam) ? match.hostPlayerId : match.guestPlayerId;
        Instant started = match.startedAt != null ? match.startedAt : Instant.now();
        int durationSec = Math.max(1, (int) (Instant.now().getEpochSecond() - started.getEpochSecond()));

        PvpMatchOutbox outbox = new PvpMatchOutbox(
                match.roomId,
                match.roomCode,
                winnerTeam,
                winnerId,
                match.hostPlayerId,
                match.guestPlayerId,
                match.hostDeckId,
                match.guestDeckId,
                reason,
                durationSec
        );
        Map<String, Map<String, Object>> rewardsByPlayer = persistenceService.persistMatchOrEnqueueOutbox(outbox);

        Map<String, Object> hostEndPayload = Map.of(
                "type", "MATCH_ENDED",
                "seq", match.nextSeqFor(PvpCombatEngine.TEAM_HOST),
                "winnerTeam", winnerTeam,
                "reason", reason,
                "reward", rewardsByPlayer.get("HOST")
        );
        Map<String, Object> guestEndPayload = Map.of(
                "type", "MATCH_ENDED",
                "seq", match.nextSeqFor(PvpCombatEngine.TEAM_GUEST),
                "winnerTeam", winnerTeam,
                "reason", reason,
                "reward", rewardsByPlayer.get("GUEST")
        );

        finishedMatches.put(match.roomCode, new FinishedMatchRecord(
                match.hostPlayerId,
                match.guestPlayerId,
                hostEndPayload,
                guestEndPayload,
                Instant.now().plus(Duration.ofMinutes(FINISHED_MATCH_TTL_MINUTES))
        ));

        sendJson(match.hostBinding, hostEndPayload);
        sendJson(match.guestBinding, guestEndPayload);
        redisStore.cleanupMatch(match.roomId, match.roomCode);
        activeMatches.remove(match.roomCode, match);
    }

    private void recordRedisCommand(ActiveMatch match, String team, String type, Map<String, Object> cmd) {
        if (match.redisUnrecoverable) return;
        if (!redisStore.appendCommand(match.roomId, team, type, cmd, match.hostSeq, match.guestSeq)) {
            match.redisUnrecoverable = true;
            log.warn("Marked match {} ({}) as redisUnrecoverable due to Redis write failure", match.roomCode, match.roomId);
        }
    }

    private void revertRoomToWaiting(UUID roomId) {
        try {
            txTemplate.executeWithoutResult(status -> roomRepo.findById(roomId).ifPresent(r -> {
                if (PvpRoom.STATUS_IN_GAME.equals(r.getStatus())) {
                    r.setStatus(PvpRoom.STATUS_WAITING);
                    r.setHostReady(false);
                    r.setGuestReady(false);
                    r.setUpdatedAt(Instant.now());
                    roomRepo.save(r);
                }
            }));
        } catch (Exception ex) {
            log.warn("Failed to revert room {} to WAITING: {}", roomId, ex.getMessage());
        }
    }

    private void closeReplacedSession(SessionBinding oldBinding, SessionBinding newBinding) {
        if (oldBinding == null || oldBinding.session.getId().equals(newBinding.session.getId())) {
            return;
        }
        oldBinding.cancelAuthTimeout();
        if (oldBinding.session.isOpen()) {
            try {
                oldBinding.session.close(CloseStatus.POLICY_VIOLATION);
            } catch (IOException ignored) {
            }
        }
    }

    @SuppressWarnings("unchecked")
    private void restoreMatchFromRedis(
            ActiveMatch match,
            PvpRoom room,
            Map<String, Object> meta,
            List<Map<String, Object>> cmds,
            CatalogSnapshot catalog
    ) {
        long rngSeed = meta.get("rngSeed") instanceof Number n ? n.longValue() : 1L;
        String startingTeam = str(meta.getOrDefault("startingTeam", PvpCombatEngine.TEAM_HOST));
        List<CardDefinition> hostCards = meta.get("hostCardCodes") instanceof List<?> list && !list.isEmpty()
                ? resolveCardsByCodes(list, catalog.cards())
                : loadDeckCards(room.getHostDeckId(), catalog.cards());
        List<CardDefinition> guestCards = meta.get("guestCardCodes") instanceof List<?> list && !list.isEmpty()
                ? resolveCardsByCodes(list, catalog.cards())
                : loadDeckCards(room.getGuestDeckId(), catalog.cards());
        match.hostDeckId = room.getHostDeckId();
        match.guestDeckId = room.getGuestDeckId();
        match.startedAt = room.getUpdatedAt() != null ? room.getUpdatedAt() : Instant.now();
        match.engine = new PvpCombatEngine(catalog.creatures(), catalog.cards(), hostCards, guestCards, new Random(rngSeed));
        match.engine.startMatch(startingTeam);
        for (Map<String, Object> entry : cmds) {
            String team = str(entry.get("team"));
            String type = str(entry.get("type"));
            Map<String, Object> msg = entry.get("cmd") instanceof Map<?, ?> m ? (Map<String, Object>) m : Map.of();
            switch (type) {
                case "SUMMON_CREATURE" -> match.engine.summonCreature(team, asInt(msg.get("handIndex")), str(msg.get("cardInstanceId")), asInt(msg.get("landIndex")));
                case "RECALL_CREATURE" -> match.engine.recallCreature(team, asInt(msg.get("landIndex")));
                case "CAST_SPELL" -> match.engine.castSpell(team, asInt(msg.get("handIndex")), str(msg.get("cardInstanceId")), str(msg.get("targetId")));
                case "ACTIVATE_SKILL" -> match.engine.activateSkill(team, str(msg.get("creatureId")));
                case "ATTACK" -> match.engine.attackWithCreature(team, str(msg.get("creatureId")));
                case "ATTACK_ALL" -> match.engine.attackAll(team);
                case "END_TURN" -> match.engine.endTurn(team);
                case "TURN_TIMEOUT" -> match.engine.forceEndActiveTurn();
                case "SURRENDER", "DISCONNECT_FORFEIT" -> match.engine.forfeit(team, new ArrayList<>());
                default -> {}
            }
            if (entry.get("hostSeq") instanceof Number hSeq) {
                match.hostSeq = Math.max(match.hostSeq, hSeq.longValue());
            }
            if (entry.get("guestSeq") instanceof Number gSeq) {
                match.guestSeq = Math.max(match.guestSeq, gSeq.longValue());
            }
        }
        if (!match.engine.isGameOver()) {
            scheduleTurnTimer(match);
        }
        log.info("Recovered PvP match {} ({}) from Redis ({} commands replayed, seq H={} G={})",
                match.roomCode, match.roomId, cmds.size(), match.hostSeq, match.guestSeq);
    }

    private List<CardDefinition> resolveCardsByCodes(List<?> codes, Map<String, CardDefinition> cardMap) {
        List<CardDefinition> cards = new ArrayList<>(codes.size());
        for (Object codeObj : codes) {
            CardDefinition def = cardMap.get(String.valueOf(codeObj));
            if (def != null) cards.add(def);
        }
        return cards;
    }

    private void runOutboxWorkerSafely() {
        try {
            persistenceService.processPendingOutbox();
        } catch (Exception ex) {
            log.warn("Outbox worker iteration failed: {}", ex.getMessage());
        }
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
        Instant now = Instant.now();
        Instant cutoff = now.minus(Duration.ofMinutes(LOBBY_IDLE_EVICT_MINUTES));
        for (Map.Entry<String, ActiveMatch> entry : activeMatches.entrySet()) {
            ActiveMatch match = entry.getValue();
            boolean hostOpen = match.hostBinding != null && match.hostBinding.session.isOpen();
            boolean guestOpen = match.guestBinding != null && match.guestBinding.session.isOpen();
            if (!hostOpen && !guestOpen && match.lastActivityAt.isBefore(cutoff)) {
                cancelTurnTimer(match);
                activeMatches.remove(entry.getKey(), match);
            }
        }
        finishedMatches.entrySet().removeIf(e -> e.getValue().expiresAt().isBefore(now));
    }

    private static <T> T executeWithOptimisticRetry(Supplier<T> action) {
        for (int attempt = 1; attempt <= OPTIMISTIC_LOCK_RETRIES; attempt++) {
            try {
                return action.get();
            } catch (OptimisticLockingFailureException ex) {
                if (attempt == OPTIMISTIC_LOCK_RETRIES) {
                    throw ex;
                }
            }
        }
        return null;
    }

    private static WebSocketSession decorateSession(WebSocketSession raw) {
        if (raw instanceof ConcurrentWebSocketSessionDecorator) {
            return raw;
        }
        return new ConcurrentWebSocketSessionDecorator(raw, WS_SEND_TIME_LIMIT_MS, WS_SEND_BUFFER_LIMIT_BYTES);
    }

    private void broadcastRoomState(ActiveMatch match, PvpRoomService.RoomView roomView) {
        Map<String, Object> msg = Map.of("type", "ROOM_STATE", "room", roomView);
        sendJson(match.hostBinding, msg);
        sendJson(match.guestBinding, msg);
    }

    private record BroadcastPair(Map<String, Object> hostPayload, Map<String, Object> guestPayload) {}

    private Map<String, Object> buildSnapshotPayload(ActiveMatch match, String viewerTeam) {
        long remMs = Math.max(0L, match.turnDeadlineEpochMs - System.currentTimeMillis());
        return Map.of(
                "type", "STATE_SNAPSHOT",
                "seq", match.nextSeqFor(viewerTeam),
                "stateHash", match.engine.computeStateHashFor(viewerTeam),
                "snapshot", match.engine.buildSnapshotFor(viewerTeam),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs,
                "turnRemainingMs", remMs
        );
    }

    private void broadcastActionResult(ActiveMatch match, String action, List<Map<String, Object>> events) {
        broadcastActionResult(match, action, "", events);
    }

    private BroadcastPair broadcastActionResult(ActiveMatch match, String action, String cmdId, List<Map<String, Object>> events) {
        Map<String, Object> hostPayload = buildActionPayload(match, action, cmdId, events, PvpCombatEngine.TEAM_HOST, match.nextSeqFor(PvpCombatEngine.TEAM_HOST));
        Map<String, Object> guestPayload = buildActionPayload(match, action, cmdId, events, PvpCombatEngine.TEAM_GUEST, match.nextSeqFor(PvpCombatEngine.TEAM_GUEST));
        sendJson(match.hostBinding, hostPayload);
        sendJson(match.guestBinding, guestPayload);
        return new BroadcastPair(hostPayload, guestPayload);
    }

    private Map<String, Object> buildActionPayload(
            ActiveMatch match,
            String action,
            String cmdId,
            List<Map<String, Object>> events,
            String viewerTeam,
            long seq
    ) {
        long remMs = Math.max(0L, match.turnDeadlineEpochMs - System.currentTimeMillis());
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("type", "ACTION_RESULT");
        payload.put("seq", seq);
        if (cmdId != null && !cmdId.isEmpty()) {
            payload.put("cmdId", cmdId);
        }
        payload.put("action", action);
        payload.put("stateHash", match.engine.computeStateHashFor(viewerTeam));
        payload.put("events", events);
        payload.put("snapshot", match.engine.buildSnapshotFor(viewerTeam));
        payload.put("turnDeadlineEpochMs", match.turnDeadlineEpochMs);
        payload.put("turnRemainingMs", remMs);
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

    private record FinishedMatchRecord(
            UUID hostPlayerId,
            UUID guestPlayerId,
            Map<String, Object> hostEndPayload,
            Map<String, Object> guestEndPayload,
            Instant expiresAt
    ) {
        boolean isParticipant(UUID playerId) {
            return playerId != null && (playerId.equals(hostPlayerId) || playerId.equals(guestPlayerId));
        }

        String teamOf(UUID playerId) {
            return hostPlayerId.equals(playerId) ? PvpCombatEngine.TEAM_HOST : PvpCombatEngine.TEAM_GUEST;
        }

        Map<String, Object> payloadFor(String team) {
            return PvpCombatEngine.TEAM_HOST.equals(team) ? hostEndPayload : guestEndPayload;
        }
    }

    private static final class SessionBinding {
        final WebSocketSession session;
        volatile UUID playerId;
        volatile String roomCode;
        volatile ScheduledFuture<?> authTimeoutTask;

        private final ConcurrentLinkedQueue<String> outboundQueue = new ConcurrentLinkedQueue<>();
        private final AtomicInteger outboundCount = new AtomicInteger(0);
        private final AtomicBoolean flushing = new AtomicBoolean(false);

        private long rateWindowStartSec = 0;
        private int rateWindowCount = 0;

        SessionBinding(WebSocketSession session) {
            this.session = session;
        }

        void cancelAuthTimeout() {
            ScheduledFuture<?> task = authTimeoutTask;
            if (task != null) {
                task.cancel(false);
                authTimeoutTask = null;
            }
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

        ActiveMatch(UUID roomId, String roomCode, UUID hostPlayerId, UUID guestPlayerId) {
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

        void enqueue(ExecutorService executor, Runnable task) {
            mailbox.offer(task);
            if (draining.compareAndSet(false, true)) {
                executor.execute(() -> drainMailbox(executor));
            }
        }

        int mailboxSize() {
            return mailbox.size();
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
