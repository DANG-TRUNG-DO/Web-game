package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.player.PlayerDeck;
import com.arcadia.cardwar.player.PlayerDeckRepository;
import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import com.arcadia.cardwar.shared.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;

@Service
public class PvpRoomService {

    private static final Logger log = LoggerFactory.getLogger(PvpRoomService.class);
    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int CODE_LENGTH = 6;
    private static final Duration ROOM_TTL = Duration.ofMinutes(15);

    private final SecureRandom random = new SecureRandom();
    private final PvpRoomRepository roomRepo;
    private final PlayerDeckRepository deckRepo;
    private final PlayerProgressionRepository progressionRepo;
    private final TransactionTemplate requiresNewTx;

    public PvpRoomService(
            PvpRoomRepository roomRepo,
            PlayerDeckRepository deckRepo,
            PlayerProgressionRepository progressionRepo,
            PlatformTransactionManager txManager
    ) {
        this.roomRepo = roomRepo;
        this.deckRepo = deckRepo;
        this.progressionRepo = progressionRepo;
        this.requiresNewTx = new TransactionTemplate(txManager);
        this.requiresNewTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    public RoomView createRoom(UUID hostPlayerId, UUID requestedDeckId) {
        UUID deckId = resolvePlayerDeckId(hostPlayerId, requestedDeckId);
        requiresNewTx.executeWithoutResult(status -> roomRepo.cancelWaitingRoomsByHost(hostPlayerId));

        Instant expiresAt = Instant.now().plus(ROOM_TTL);
        for (int attempt = 0; attempt < 5; attempt++) {
            String code = generateRoomCode();
            try {
                PvpRoom created = requiresNewTx.execute(status -> {
                    PvpRoom room = new PvpRoom(code, hostPlayerId, deckId, expiresAt);
                    return roomRepo.saveAndFlush(room);
                });
                if (created != null) {
                    return toRoomView(created);
                }
            } catch (DataIntegrityViolationException ignored) {
                // Retry in a fresh transaction on rare room code collision
            }
        }
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "Room Code Exhausted", "Could not allocate a unique room code, please retry");
    }

    @Transactional
    public RoomView joinRoom(UUID guestPlayerId, String rawRoomCode, UUID requestedDeckId) {
        String roomCode = normalizeCode(rawRoomCode);
        UUID deckId = resolvePlayerDeckId(guestPlayerId, requestedDeckId);

        Optional<PvpRoom> existingOpt = roomRepo.findActiveByRoomCode(roomCode);
        if (existingOpt.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "Room Not Found", "Phòng không tồn tại hoặc đã kết thúc");
        }

        PvpRoom existing = existingOpt.get();
        if (existing.getExpiresAt().isBefore(Instant.now()) && PvpRoom.STATUS_WAITING.equals(existing.getStatus())) {
            UUID expiredId = existing.getId();
            requiresNewTx.executeWithoutResult(status -> roomRepo.findById(expiredId).ifPresent(r -> {
                if (PvpRoom.STATUS_WAITING.equals(r.getStatus())) {
                    r.setStatus(PvpRoom.STATUS_EXPIRED);
                    r.setUpdatedAt(Instant.now());
                    roomRepo.save(r);
                }
            }));
            throw new ApiException(HttpStatus.GONE, "Room Expired", "Phòng đã hết hạn");
        }

        if (existing.getHostPlayerId().equals(guestPlayerId)) {
            throw new ApiException(HttpStatus.CONFLICT, "Self Join Not Allowed", "Bạn là chủ phòng này — hãy dùng tài khoản khác để tham gia làm khách");
        }

        // Allow re-joining if the player is already the guest participant (e.g. page refresh / link re-click)
        if (existing.isParticipant(guestPlayerId)) {
            return toRoomView(existing);
        }

        Optional<PvpRoom> joinedOpt = roomRepo.atomicJoinRoom(roomCode, guestPlayerId, deckId);
        if (joinedOpt.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "Room Unavailable", "Phòng đã đủ người hoặc không còn ở trạng thái chờ");
        }
        return toRoomView(joinedOpt.get());
    }

    @Transactional(readOnly = true)
    public RoomView getActiveRoom(String rawRoomCode) {
        String roomCode = normalizeCode(rawRoomCode);
        PvpRoom room = roomRepo.findActiveByRoomCode(roomCode)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Room Not Found", "Phòng không tồn tại hoặc đã kết thúc"));
        return toRoomView(room);
    }

    @Transactional
    public void cancelRoom(UUID playerId, String rawRoomCode) {
        String roomCode = normalizeCode(rawRoomCode);
        PvpRoom room = roomRepo.findActiveByRoomCode(roomCode)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Room Not Found", "Phòng không tồn tại"));
        if (!room.getHostPlayerId().equals(playerId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Forbidden", "Chỉ chủ phòng mới có thể hủy phòng");
        }
        if (PvpRoom.STATUS_IN_GAME.equals(room.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "Match In Progress", "Không thể hủy phòng khi trận đấu đang diễn ra");
        }
        room.setStatus(PvpRoom.STATUS_CANCELLED);
        room.setUpdatedAt(Instant.now());
        roomRepo.save(room);
    }

    @Scheduled(fixedDelay = 60_000)
    public void cleanupStaleRooms() {
        try {
            requiresNewTx.executeWithoutResult(status -> {
                int expiredWaiting = roomRepo.expireStaleWaitingRooms();
                int expiredInGame = roomRepo.expireOrphanedInGameRooms();
                if (expiredWaiting > 0 || expiredInGame > 0) {
                    log.info("Cleaned up stale PvP rooms: expiredWaiting={}, expiredOrphanedInGame={}",
                            expiredWaiting, expiredInGame);
                }
            });
        } catch (Exception ex) {
            log.warn("Failed to clean up stale PvP rooms: {}", ex.getMessage());
        }
    }

    public UUID resolvePlayerDeckId(UUID playerId, UUID requestedDeckId) {
        if (requestedDeckId != null) {
            return deckRepo.findByIdAndPlayerId(requestedDeckId, playerId)
                    .map(PlayerDeck::getId)
                    .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Bộ bài không thuộc về người chơi"));
        }
        List<PlayerDeck> decks = deckRepo.findByPlayerIdOrderByUpdatedAtDesc(playerId);
        return decks.stream()
                .filter(PlayerDeck::isActive)
                .findFirst()
                .or(() -> decks.stream().findFirst())
                .map(PlayerDeck::getId)
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "No Deck Found", "Người chơi chưa có bộ bài hợp lệ"));
    }

    public RoomView toRoomView(PvpRoom room) {
        String hostName = progressionRepo.findById(room.getHostPlayerId())
                .map(PlayerProgression::getDisplayName)
                .orElse("Host");
        String guestName = room.getGuestPlayerId() == null ? null : progressionRepo.findById(room.getGuestPlayerId())
                .map(PlayerProgression::getDisplayName)
                .orElse("Guest");

        return new RoomView(
                room.getId(),
                room.getRoomCode(),
                room.getStatus(),
                room.getHostPlayerId(),
                hostName,
                room.getHostDeckId(),
                room.isHostReady(),
                room.getGuestPlayerId(),
                guestName,
                room.getGuestDeckId(),
                room.isGuestReady(),
                room.getExpiresAt(),
                "/ws/pvp"
        );
    }

    public static String normalizeCode(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Room Code", "Mã phòng không được để trống");
        }
        String normalized = raw.trim().toUpperCase(Locale.ROOT);
        if (!normalized.matches("^[A-Z0-9]{4,8}$")) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Room Code", "Mã phòng phải gồm 4-8 ký tự chữ hoặc số");
        }
        return normalized;
    }

    private String generateRoomCode() {
        StringBuilder sb = new StringBuilder(CODE_LENGTH);
        for (int i = 0; i < CODE_LENGTH; i++) {
            sb.append(CODE_ALPHABET.charAt(random.nextInt(CODE_ALPHABET.length())));
        }
        return sb.toString();
    }

    public record RoomView(
            UUID roomId,
            String roomCode,
            String status,
            UUID hostPlayerId,
            String hostDisplayName,
            UUID hostDeckId,
            boolean hostReady,
            UUID guestPlayerId,
            String guestDisplayName,
            UUID guestDeckId,
            boolean guestReady,
            Instant expiresAt,
            String wsPath
    ) {}
}
