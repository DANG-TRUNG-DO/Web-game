package com.arcadia.cardwar.match;

import com.arcadia.cardwar.catalog.StageDefinition;
import com.arcadia.cardwar.catalog.StageDefinitionRepository;
import com.arcadia.cardwar.config.CardWarProperties;
import com.arcadia.cardwar.events.PlatformEventOutboxService;
import com.arcadia.cardwar.player.PlayerDeckRepository;
import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import com.arcadia.cardwar.shared.ApiException;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class MatchService {

    private static final Duration PVE_SESSION_TTL = Duration.ofMinutes(30);

    private final BattleHistoryRepository historyRepo;
    private final PveMatchSessionRepository sessionRepo;
    private final StageDefinitionRepository stageRepo;
    private final PlayerDeckRepository deckRepo;
    private final PlayerProgressionRepository progressionRepo;
    private final PlatformEventOutboxService platformEventOutboxService;
    private final CardWarProperties properties;
    private final TransactionTemplate txTemplate;

    public MatchService(
            BattleHistoryRepository historyRepo,
            PveMatchSessionRepository sessionRepo,
            StageDefinitionRepository stageRepo,
            PlayerDeckRepository deckRepo,
            PlayerProgressionRepository progressionRepo,
            PlatformEventOutboxService platformEventOutboxService,
            CardWarProperties properties,
            TransactionTemplate txTemplate
    ) {
        this.historyRepo = historyRepo;
        this.sessionRepo = sessionRepo;
        this.stageRepo = stageRepo;
        this.deckRepo = deckRepo;
        this.progressionRepo = progressionRepo;
        this.platformEventOutboxService = platformEventOutboxService;
        this.properties = properties;
        this.txTemplate = txTemplate;
    }

    @Transactional
    public StartMatchResponse startMatch(UUID playerId, StartMatchRequest request) {
        StageDefinition stage = stageRepo.findByCode(request.stageCode())
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Invalid Stage", "Unknown stage: " + request.stageCode()));

        deckRepo.findByIdAndPlayerId(request.deckId(), playerId)
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Deck does not belong to player"));

        int windowSeconds = properties.pve() != null ? properties.pve().effectiveRateLimitWindowSeconds() : 300;
        int maxStarts = properties.pve() != null ? properties.pve().effectiveMaxStartsPerWindow() : 20;
        Instant now = Instant.now();
        long recentStarts = sessionRepo.countByPlayerIdAndStartedAtAfter(playerId, now.minusSeconds(windowSeconds));
        if (recentStarts >= maxStarts) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "Rate Limited", "Too many PvE matches started recently. Please wait before starting another match.");
        }

        PveMatchSession session = new PveMatchSession(
                playerId,
                stage.getCode(),
                request.deckId(),
                now,
                now.plus(PVE_SESSION_TTL)
        );
        sessionRepo.saveAndFlush(session);
        return new StartMatchResponse(
                session.getId(),
                session.getStageCode(),
                session.getDeckId(),
                session.getStartedAt(),
                session.getExpiresAt()
        );
    }

    public CompleteMatchResponse completeMatch(UUID playerId, UUID idempotencyKey, CompleteMatchRequest request) {
        try {
            return txTemplate.execute(status -> executeCompleteMatchTx(playerId, idempotencyKey, request));
        } catch (DataIntegrityViolationException raceEx) {
            // Concurrent duplicate Idempotency-Key submission -> return the already-recorded result safely
            return historyRepo.findByIdempotencyKey(idempotencyKey)
                    .filter(existing -> existing.getPlayerId().equals(playerId))
                    .map(existing -> buildResponse(existing, progressionRepo.findById(playerId).orElseThrow()))
                    .orElseThrow(() -> raceEx);
        }
    }

    private CompleteMatchResponse executeCompleteMatchTx(UUID playerId, UUID idempotencyKey, CompleteMatchRequest request) {
        Optional<BattleHistory> existingOpt = historyRepo.findByIdempotencyKey(idempotencyKey);
        if (existingOpt.isPresent()) {
            BattleHistory existing = existingOpt.get();
            if (!existing.getPlayerId().equals(playerId)) {
                throw new ApiException(HttpStatus.CONFLICT, "Idempotency Conflict", "Idempotency-Key already used by another player");
            }
            PlayerProgression prog = progressionRepo.findById(playerId)
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Player Not Found", "Player profile missing"));
            return buildResponse(existing, prog);
        }

        if (request.matchSessionId() == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Missing Match Session", "matchSessionId from /api/v1/matches/start is required");
        }

        PveMatchSession session = sessionRepo.findByIdAndPlayerIdForUpdate(request.matchSessionId(), playerId)
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Invalid Match Session", "Unknown or unauthorized matchSessionId"));

        if (!PveMatchSession.STATUS_IN_PROGRESS.equals(session.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "Match Session Already Closed", "This match session has already been completed or expired");
        }
        Instant now = Instant.now();
        if (session.getExpiresAt().isBefore(now)) {
            session.markExpired();
            sessionRepo.save(session);
            throw new ApiException(HttpStatus.GONE, "Match Session Expired", "This match session has expired");
        }
        if (!session.getStageCode().equals(request.stageCode()) || !session.getDeckId().equals(request.deckId())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Match Session Mismatch", "stageCode or deckId does not match the started match session");
        }

        StageDefinition stage = stageRepo.findByCode(request.stageCode())
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Invalid Stage", "Unknown stage: " + request.stageCode()));

        deckRepo.findByIdAndPlayerId(request.deckId(), playerId)
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Deck does not belong to player"));

        PlayerProgression prog = progressionRepo.findById(playerId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Player Not Found", "Player profile missing"));

        boolean isWin = "WIN".equals(request.result());
        long serverElapsedSeconds = Math.max(0L, Duration.between(session.getStartedAt(), now).getSeconds());
        int minWinSeconds = properties.pve() != null ? properties.pve().effectiveMinWinSeconds() : 5;
        if (isWin && serverElapsedSeconds < minWinSeconds) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "Suspicious Match Duration",
                    "Match completed too quickly (" + serverElapsedSeconds + "s < " + minWinSeconds + "s minimum)"
            );
        }
        int effectiveDurationSeconds = (int) Math.max(1L, Math.min(3600L, Math.max(serverElapsedSeconds, request.durationSeconds())));

        int expGained = isWin ? stage.getRewardExp() : (int) Math.floor(stage.getRewardExp() * 0.35);
        int goldGained = isWin ? stage.getRewardGold() : (int) Math.floor(stage.getRewardGold() * 0.25);
        int score = calculateScore(stage.getDifficulty(), isWin, effectiveDurationSeconds);

        session.markCompleted(now);
        sessionRepo.save(session);

        applyRewardsAndLevelUp(prog, expGained, goldGained);
        progressionRepo.save(prog);

        BattleHistory history = new BattleHistory(
                idempotencyKey,
                playerId,
                stage.getCode(),
                request.deckId(),
                request.result(),
                score,
                expGained,
                goldGained,
                effectiveDurationSeconds
        );
        historyRepo.saveAndFlush(history);

        platformEventOutboxService.enqueueMatchCompleted(
                history.getId(),
                playerId,
                "PVE",
                request.result(),
                score,
                expGained,
                effectiveDurationSeconds,
                now
        );

        return buildResponse(history, prog);
    }

    private void applyRewardsAndLevelUp(PlayerProgression prog, int expGained, int goldGained) {
        prog.setExp(prog.getExp() + expGained);
        prog.setGold(prog.getGold() + goldGained);

        while (prog.getExp() >= expNeededForNextLevel(prog.getLevel())) {
            prog.setExp(prog.getExp() - expNeededForNextLevel(prog.getLevel()));
            prog.setLevel(prog.getLevel() + 1);
        }
        prog.setUpdatedAt(Instant.now());
    }

    public static int expNeededForNextLevel(int currentLevel) {
        return 100 * currentLevel;
    }

    public static int calculateScore(String difficulty, boolean isWin, int durationSeconds) {
        int base = switch (difficulty) {
            case "BOSS" -> 300;
            case "CHALLENGER" -> 200;
            default -> 120;
        };
        if (!isWin) {
            return base / 4;
        }
        int speedBonus = Math.max(0, 120 - Math.min(120, durationSeconds));
        return base + speedBonus;
    }

    public MatchHistoryPage listMatches(UUID playerId, String cursor, int limit) {
        int safeLimit = Math.max(1, Math.min(50, limit));
        PageRequest pageReq = PageRequest.of(0, safeLimit + 1);

        List<BattleHistory> rows;
        if (cursor == null || cursor.isBlank()) {
            rows = historyRepo.findFirstPage(playerId, pageReq);
        } else {
            CursorParts parsed = decodeCursor(cursor);
            rows = historyRepo.findAfterCursor(playerId, parsed.playedAt(), parsed.id(), pageReq);
        }

        boolean hasMore = rows.size() > safeLimit;
        List<BattleHistory> pageItems = hasMore ? rows.subList(0, safeLimit) : rows;
        String nextCursor = null;
        if (hasMore && !pageItems.isEmpty()) {
            BattleHistory last = pageItems.get(pageItems.size() - 1);
            nextCursor = encodeCursor(last.getPlayedAt(), last.getId());
        }

        List<MatchHistoryItem> dtos = pageItems.stream()
                .map(b -> new MatchHistoryItem(
                        b.getId(), b.getStageCode(), b.getDeckId(), b.getResult(),
                        b.getScore(), b.getExpGained(), b.getGoldGained(),
                        b.getDurationSeconds(), b.getPlayedAt()
                ))
                .toList();

        return new MatchHistoryPage(dtos, nextCursor);
    }

    private CompleteMatchResponse buildResponse(BattleHistory h, PlayerProgression prog) {
        return new CompleteMatchResponse(
                h.getId(),
                h.getResult(),
                h.getScore(),
                h.getExpGained(),
                h.getGoldGained(),
                prog.getLevel(),
                prog.getExp(),
                prog.getGold()
        );
    }

    private static String encodeCursor(Instant playedAt, UUID id) {
        String raw = playedAt.toEpochMilli() + ":" + id;
        return Base64.getUrlEncoder().withoutPadding().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    private static CursorParts decodeCursor(String cursor) {
        try {
            String decoded = new String(Base64.getUrlDecoder().decode(cursor), StandardCharsets.UTF_8);
            String[] parts = decoded.split(":");
            return new CursorParts(Instant.ofEpochMilli(Long.parseLong(parts[0])), UUID.fromString(parts[1]));
        } catch (Exception ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Cursor", "Malformed pagination cursor");
        }
    }

    private record CursorParts(Instant playedAt, UUID id) {}

    public record StartMatchRequest(
            @NotBlank String stageCode,
            @NotNull UUID deckId
    ) {}

    public record StartMatchResponse(
            UUID matchSessionId,
            String stageCode,
            UUID deckId,
            Instant startedAt,
            Instant expiresAt
    ) {}

    public record CompleteMatchRequest(
            UUID matchSessionId,
            @NotBlank String stageCode,
            @NotNull UUID deckId,
            @NotBlank @Pattern(regexp = "WIN|LOSS") String result,
            @Min(1) int durationSeconds
    ) {}

    public record CompleteMatchResponse(
            UUID matchId,
            String result,
            int score,
            int expGained,
            int goldGained,
            int newLevel,
            int totalExp,
            int totalGold
    ) {}

    public record MatchHistoryItem(
            UUID matchId,
            String stageCode,
            UUID deckId,
            String result,
            int score,
            int expGained,
            int goldGained,
            int durationSeconds,
            Instant playedAt
    ) {}

    public record MatchHistoryPage(List<MatchHistoryItem> items, String nextCursor) {}
}
