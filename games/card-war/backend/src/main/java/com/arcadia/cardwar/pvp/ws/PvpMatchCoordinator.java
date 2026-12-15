package com.arcadia.cardwar.pvp.ws;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CardDefinitionRepository;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinitionRepository;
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
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

import java.io.IOException;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Random;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.TimeUnit;
import java.util.function.Function;
import java.util.stream.Collectors;

@Component
public class PvpMatchCoordinator {

    private static final long TURN_TIMEOUT_SECONDS = 45;
    private static final long DISCONNECT_GRACE_SECONDS = 45;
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

    private final ConcurrentHashMap<String, SessionBinding> sessions = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, ActiveMatch> activeMatches = new ConcurrentHashMap<>();
    private final ScheduledExecutorService scheduler = Executors.newScheduledThreadPool(2);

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
            ObjectMapper objectMapper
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
    }

    @PreDestroy
    public void shutdown() {
        scheduler.shutdownNow();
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
        synchronized (match) {
            String team = match.teamOf(binding.playerId);
            if (team == null) return;
            WebSocketSession current = PvpCombatEngine.TEAM_HOST.equals(team) ? match.hostSession : match.guestSession;
            if (current != null && !current.getId().equals(session.getId())) {
                return; // Already replaced by a newer socket
            }
            if (PvpCombatEngine.TEAM_HOST.equals(team)) {
                match.hostSession = null;
            } else {
                match.guestSession = null;
            }
            WebSocketSession opponentSession = match.opponentSession(team);
            sendJson(opponentSession, Map.of(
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
        }
    }

    public void onMessage(WebSocketSession session, Map<String, Object> msg) {
        String type = str(msg.get("type")).toUpperCase();
        if ("PING".equals(type)) {
            sendJson(session, Map.of("type", "PONG", "ts", Instant.now().toEpochMilli()));
            return;
        }
        if ("AUTH".equals(type)) {
            handleAuth(session, msg);
            return;
        }

        SessionBinding binding = sessions.get(session.getId());
        if (binding == null || binding.playerId == null || binding.roomCode == null) {
            sendError(session, "UNAUTHORIZED", "Chưa xác thực WebSocket");
            return;
        }

        switch (type) {
            case "SELECT_DECK" -> handleSelectDeck(binding, msg);
            case "SET_READY" -> handleSetReady(binding, msg);
            case "SUMMON_CREATURE", "RECALL_CREATURE", "CAST_SPELL", "ACTIVATE_SKILL", "ATTACK", "ATTACK_ALL", "END_TURN", "SURRENDER" ->
                    handleCombatCommand(binding, type, msg);
            default -> sendError(session, "UNKNOWN_TYPE", "Lệnh không được hỗ trợ: " + type);
        }
    }

    private void handleAuth(WebSocketSession session, Map<String, Object> msg) {
        String token = str(msg.get("token"));
        String rawRoomCode = str(msg.get("roomCode"));
        Optional<GamePrincipal> principalOpt = jwtService.verify(token);
        if (principalOpt.isEmpty()) {
            sendError(session, "AUTH_FAILED", "Game-Scoped JWT không hợp lệ hoặc đã hết hạn");
            return;
        }
        String roomCode;
        try {
            roomCode = PvpRoomService.normalizeCode(rawRoomCode);
        } catch (Exception ex) {
            sendError(session, "INVALID_ROOM_CODE", "Mã phòng không hợp lệ");
            return;
        }

        UUID playerId = principalOpt.get().playerId();
        Optional<PvpRoom> roomOpt = roomRepo.findActiveByRoomCode(roomCode);
        if (roomOpt.isEmpty()) {
            sendError(session, "ROOM_NOT_FOUND", "Phòng không tồn tại hoặc đã đóng");
            return;
        }
        PvpRoom room = roomOpt.get();
        if (!room.isParticipant(playerId)) {
            sendError(session, "NOT_PARTICIPANT", "Bạn không thuộc phòng này");
            return;
        }

        SessionBinding binding = sessions.computeIfAbsent(session.getId(), k -> new SessionBinding(session));
        binding.playerId = playerId;
        binding.roomCode = roomCode;

        ActiveMatch match = activeMatches.computeIfAbsent(roomCode,
                k -> new ActiveMatch(room.getId(), roomCode, room.getHostPlayerId(), room.getGuestPlayerId()));

        synchronized (match) {
            match.guestPlayerId = room.getGuestPlayerId();
            String team = match.teamOf(playerId);
            if (PvpCombatEngine.TEAM_HOST.equals(team)) {
                match.hostSession = session;
                if (match.hostDisconnectTask != null) {
                    match.hostDisconnectTask.cancel(false);
                    match.hostDisconnectTask = null;
                }
            } else {
                match.guestSession = session;
                if (match.guestDisconnectTask != null) {
                    match.guestDisconnectTask.cancel(false);
                    match.guestDisconnectTask = null;
                }
            }

            sendJson(session, Map.of(
                    "type", "AUTH_OK",
                    "roomCode", roomCode,
                    "myTeam", team,
                    "playerId", playerId.toString()
            ));

            PvpRoomService.RoomView roomView = roomService.toRoomView(room);
            broadcastRoomState(match, roomView);

            if (match.engine != null) {
                sendJson(session, Map.of(
                        "type", "STATE_SNAPSHOT",
                        "snapshot", match.engine.buildSnapshotFor(team),
                        "turnDeadlineEpochMs", match.turnDeadlineEpochMs
                ));
                sendJson(match.opponentSession(team), Map.of(
                        "type", "PLAYER_RECONNECTED",
                        "team", team
                ));
            }
        }
    }

    private void handleSelectDeck(SessionBinding binding, Map<String, Object> msg) {
        String deckIdStr = str(msg.get("deckId"));
        UUID deckId;
        try {
            deckId = UUID.fromString(deckIdStr);
        } catch (Exception ex) {
            sendError(binding.session, "INVALID_DECK", "deckId không hợp lệ");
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
            sendError(binding.session, "CANNOT_SELECT_DECK", "Không thể đổi bộ bài lúc này");
            return;
        }
        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match != null) {
            synchronized (match) {
                broadcastRoomState(match, updated);
            }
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
            sendError(binding.session, "INVALID_ROOM_STATE", "Không thể cập nhật trạng thái sẵn sàng");
            return;
        }

        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) return;

        synchronized (match) {
            match.guestPlayerId = room.getGuestPlayerId();
            PvpRoomService.RoomView roomView = roomService.toRoomView(room);
            broadcastRoomState(match, roomView);

            if (PvpRoom.STATUS_IN_GAME.equals(room.getStatus()) && match.engine == null) {
                startMatchInRoom(match, room, roomView);
            }
        }
    }

    private void startMatchInRoom(ActiveMatch match, PvpRoom room, PvpRoomService.RoomView roomView) {
        Map<String, CreatureDefinition> creatureMap = creatureRepo.findAll().stream()
                .collect(Collectors.toMap(CreatureDefinition::getCode, Function.identity(), (a, b) -> a));
        Map<String, CardDefinition> cardMap = cardRepo.findAll().stream()
                .collect(Collectors.toMap(CardDefinition::getCode, Function.identity(), (a, b) -> a));

        List<CardDefinition> hostCards = loadDeckCards(room.getHostDeckId(), cardMap);
        List<CardDefinition> guestCards = loadDeckCards(room.getGuestDeckId(), cardMap);

        match.hostDeckId = room.getHostDeckId();
        match.guestDeckId = room.getGuestDeckId();
        match.startedAt = Instant.now();
        match.engine = new PvpCombatEngine(creatureMap, cardMap, hostCards, guestCards, new Random());
        List<Map<String, Object>> startEvents = match.engine.startMatch(PvpCombatEngine.TEAM_HOST);
        scheduleTurnTimer(match);

        sendJson(match.hostSession, Map.of(
                "type", "MATCH_STARTED",
                "room", roomView,
                "events", startEvents,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs
        ));
        sendJson(match.guestSession, Map.of(
                "type", "MATCH_STARTED",
                "room", roomView,
                "events", startEvents,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs
        ));
    }

    private void handleCombatCommand(SessionBinding binding, String type, Map<String, Object> msg) {
        ActiveMatch match = activeMatches.get(binding.roomCode);
        if (match == null) {
            sendError(binding.session, "MATCH_NOT_FOUND", "Trận đấu chưa bắt đầu");
            return;
        }

        synchronized (match) {
            if (match.engine == null) {
                sendError(binding.session, "MATCH_NOT_STARTED", "Trận đấu chưa bắt đầu");
                return;
            }
            String team = match.teamOf(binding.playerId);
            if (team == null) {
                sendError(binding.session, "FORBIDDEN", "Bạn không thuộc trận đấu này");
                return;
            }

            if ("SURRENDER".equals(type)) {
                List<Map<String, Object>> events = new ArrayList<>();
                match.engine.forfeit(team, events);
                cancelTurnTimer(match);
                broadcastActionResult(match, type, events);
                finalizeMatch(match, "FORFEIT");
                return;
            }

            PvpCombatEngine.ActionOutcome outcome = switch (type) {
                case "SUMMON_CREATURE" -> match.engine.summonCreature(team, asInt(msg.get("handIndex")), asInt(msg.get("landIndex")));
                case "RECALL_CREATURE" -> match.engine.recallCreature(team, asInt(msg.get("landIndex")));
                case "CAST_SPELL" -> match.engine.castSpell(team, asInt(msg.get("handIndex")), str(msg.get("targetId")));
                case "ACTIVATE_SKILL" -> match.engine.activateSkill(team, str(msg.get("creatureId")));
                case "ATTACK" -> match.engine.attackWithCreature(team, str(msg.get("creatureId")));
                case "ATTACK_ALL" -> match.engine.attackAll(team);
                case "END_TURN" -> match.engine.endTurn(team);
                default -> new PvpCombatEngine.ActionOutcome(false, "Lệnh không hợp lệ", List.of());
            };

            if (!outcome.ok()) {
                sendError(binding.session, "ACTION_REJECTED", outcome.reason());
                return;
            }

            if ("END_TURN".equals(type) && !match.engine.isGameOver()) {
                scheduleTurnTimer(match);
            }
            broadcastActionResult(match, type, outcome.events());

            if (match.engine.isGameOver()) {
                cancelTurnTimer(match);
                finalizeMatch(match, "COMBAT");
            }
        }
    }

    private void handleTurnTimeout(String roomCode, int expectedTurn) {
        ActiveMatch match = activeMatches.get(roomCode);
        if (match == null) return;
        synchronized (match) {
            if (match.engine == null || match.engine.isGameOver() || match.engine.getTurnNumber() != expectedTurn) {
                return;
            }
            PvpCombatEngine.ActionOutcome outcome = match.engine.forceEndActiveTurn();
            if (outcome.ok()) {
                if (!match.engine.isGameOver()) {
                    scheduleTurnTimer(match);
                }
                broadcastActionResult(match, "TURN_TIMEOUT", outcome.events());
                if (match.engine.isGameOver()) {
                    cancelTurnTimer(match);
                    finalizeMatch(match, "COMBAT");
                }
            }
        }
    }

    private void handleGraceExpired(String roomCode, String disconnectedTeam) {
        ActiveMatch match = activeMatches.get(roomCode);
        if (match == null) return;
        synchronized (match) {
            if (match.engine == null || match.engine.isGameOver()) return;
            WebSocketSession current = PvpCombatEngine.TEAM_HOST.equals(disconnectedTeam) ? match.hostSession : match.guestSession;
            if (current != null && current.isOpen()) return;
            List<Map<String, Object>> events = new ArrayList<>();
            match.engine.forfeit(disconnectedTeam, events);
            cancelTurnTimer(match);
            broadcastActionResult(match, "DISCONNECT_FORFEIT", events);
            finalizeMatch(match, "DISCONNECT_FORFEIT");
        }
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
    }

    private void finalizeMatch(ActiveMatch match, String reason) {
        if (match.finalized) return;
        match.finalized = true;

        String winnerTeam = match.engine.getWinnerTeam();
        UUID winnerId = PvpCombatEngine.TEAM_HOST.equals(winnerTeam) ? match.hostPlayerId : match.guestPlayerId;
        int durationSec = Math.max(1, (int) Math.max(1, Instant.now().getEpochSecond() - match.startedAt.getEpochSecond()));
        boolean hostWon = PvpCombatEngine.TEAM_HOST.equals(winnerTeam);

        Map<String, Object> rewardsByPlayer = txTemplate.execute(status -> {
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

        sendJson(match.hostSession, Map.of(
                "type", "MATCH_ENDED",
                "winnerTeam", winnerTeam,
                "reason", reason,
                "reward", rewardsByPlayer.get("HOST")
        ));
        sendJson(match.guestSession, Map.of(
                "type", "MATCH_ENDED",
                "winnerTeam", winnerTeam,
                "reason", reason,
                "reward", rewardsByPlayer.get("GUEST")
        ));
        activeMatches.remove(match.roomCode);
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

    private void broadcastRoomState(ActiveMatch match, PvpRoomService.RoomView roomView) {
        Map<String, Object> msg = Map.of("type", "ROOM_STATE", "room", roomView);
        sendJson(match.hostSession, msg);
        sendJson(match.guestSession, msg);
    }

    private void broadcastActionResult(ActiveMatch match, String action, List<Map<String, Object>> events) {
        sendJson(match.hostSession, Map.of(
                "type", "ACTION_RESULT",
                "action", action,
                "events", events,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs
        ));
        sendJson(match.guestSession, Map.of(
                "type", "ACTION_RESULT",
                "action", action,
                "events", events,
                "snapshot", match.engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST),
                "turnDeadlineEpochMs", match.turnDeadlineEpochMs
        ));
    }

    public void sendError(WebSocketSession session, String code, String message) {
        sendJson(session, Map.of("type", "ERROR", "code", code, "message", message));
    }

    private void sendJson(WebSocketSession session, Object payload) {
        if (session == null || !session.isOpen()) return;
        try {
            String json = objectMapper.writeValueAsString(payload);
            synchronized (session) {
                if (session.isOpen()) {
                    session.sendMessage(new TextMessage(json));
                }
            }
        } catch (IOException ignored) {
        }
    }

    private static String str(Object o) { return o == null ? "" : String.valueOf(o).trim(); }
    private static int asInt(Object o) { return o instanceof Number n ? n.intValue() : -1; }

    private static final class SessionBinding {
        final WebSocketSession session;
        UUID playerId;
        String roomCode;

        SessionBinding(WebSocketSession session) {
            this.session = session;
        }
    }

    private static final class ActiveMatch {
        final UUID roomId;
        final String roomCode;
        final UUID hostPlayerId;
        UUID guestPlayerId;
        UUID hostDeckId;
        UUID guestDeckId;
        WebSocketSession hostSession;
        WebSocketSession guestSession;
        PvpCombatEngine engine;
        Instant startedAt;
        long turnDeadlineEpochMs;
        ScheduledFuture<?> turnTimeoutTask;
        ScheduledFuture<?> hostDisconnectTask;
        ScheduledFuture<?> guestDisconnectTask;
        boolean finalized = false;

        ActiveMatch(UUID roomId, String roomCode, UUID hostPlayerId, UUID guestPlayerId) {
            this.roomId = roomId;
            this.roomCode = roomCode;
            this.hostPlayerId = hostPlayerId;
            this.guestPlayerId = guestPlayerId;
        }

        String teamOf(UUID playerId) {
            if (hostPlayerId.equals(playerId)) return PvpCombatEngine.TEAM_HOST;
            if (guestPlayerId != null && guestPlayerId.equals(playerId)) return PvpCombatEngine.TEAM_GUEST;
            return null;
        }

        WebSocketSession opponentSession(String myTeam) {
            return PvpCombatEngine.TEAM_HOST.equals(myTeam) ? guestSession : hostSession;
        }
    }
}
