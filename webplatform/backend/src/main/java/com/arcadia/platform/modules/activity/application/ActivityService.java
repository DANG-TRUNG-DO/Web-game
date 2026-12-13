package com.arcadia.platform.modules.activity.application;

import com.arcadia.platform.modules.activity.domain.PlatformActivity;
import com.arcadia.platform.modules.activity.infrastructure.PlatformActivityRepository;
import com.arcadia.platform.modules.activity.infrastructure.ProcessedEventRepository;
import com.arcadia.platform.modules.identity.application.IdentityService;
import com.arcadia.platform.modules.leaderboard.application.LeaderboardUpdater;
import com.arcadia.platform.modules.player.application.PlayerLookupService;
import com.arcadia.platform.modules.player.application.PlayerSummaryDto;
import com.arcadia.platform.shared.kernel.ApiException;
import com.arcadia.platform.shared.security.CurrentUser;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Service
public class ActivityService {

    private static final Logger log = LoggerFactory.getLogger(ActivityService.class);
    private static final String MATCH_COMPLETED_TYPE = "game.match.completed";
    private static final int DEFAULT_LIMIT = 20;
    private static final int MAX_LIMIT = 50;

    private final PlatformActivityRepository activityRepository;
    private final ProcessedEventRepository processedEventRepository;
    private final IdentityService identityService;
    private final PlayerLookupService playerLookupService;
    private final LeaderboardUpdater leaderboardUpdater;
    private final MeterRegistry meterRegistry;

    public ActivityService(
            PlatformActivityRepository activityRepository,
            ProcessedEventRepository processedEventRepository,
            IdentityService identityService,
            PlayerLookupService playerLookupService,
            LeaderboardUpdater leaderboardUpdater,
            MeterRegistry meterRegistry
    ) {
        this.activityRepository = activityRepository;
        this.processedEventRepository = processedEventRepository;
        this.identityService = identityService;
        this.playerLookupService = playerLookupService;
        this.leaderboardUpdater = leaderboardUpdater;
        this.meterRegistry = meterRegistry;
    }

    @Transactional
    public boolean processMatchCompletedEvent(GameMatchCompletedEvent event) {
        validateEvent(event);

        String eventType = event.eventType().trim();
        if (!MATCH_COMPLETED_TYPE.equals(eventType)) {
            log.info("Ignoring unsupported game event type '{}' (eventId={})", eventType, event.eventId());
            return false;
        }

        UUID playerId = event.payload().playerId();
        if (identityService.findById(playerId).isEmpty()) {
            meterRegistry.counter("arcadia.kafka.events.processed", "eventType", eventType, "result", "rejected").increment();
            throw new IllegalArgumentException("Unknown platform playerId in event: " + playerId);
        }

        String gameSlug = event.gameSlug().trim();
        Instant now = Instant.now();
        int inserted = processedEventRepository.tryMarkProcessed(event.eventId(), eventType, gameSlug, now);
        if (inserted == 0) {
            log.info("Duplicate eventId={} detected in processed_events; skipping idempotently", event.eventId());
            meterRegistry.counter("arcadia.kafka.events.processed", "eventType", eventType, "result", "duplicate").increment();
            return false;
        }

        Instant occurredAt = event.occurredAt() != null ? event.occurredAt() : now;
        String result = event.payload().result().trim().toUpperCase();
        int score = Math.max(0, event.payload().score());
        int expGained = Math.max(0, event.payload().expGained());

        PlatformActivity activity = new PlatformActivity(
                UUID.randomUUID(),
                event.eventId(),
                playerId,
                gameSlug,
                event.payload().matchId(),
                result,
                score,
                expGained,
                occurredAt
        );
        activityRepository.save(activity);

        leaderboardUpdater.recordMatchScore(
                gameSlug,
                playerId,
                score,
                "WIN".equals(result),
                occurredAt
        );

        meterRegistry.counter("arcadia.kafka.events.processed", "eventType", eventType, "result", "processed").increment();
        return true;
    }

    @Transactional
    public PlayerActivityListResponse getMyActivity(CurrentUser currentUser, Integer limit) {
        int pageSize = normalizeLimit(limit);
        PlayerSummaryDto player = playerLookupService.ensurePlayerProvisioned(currentUser);
        List<PlayerActivityItemResponse> items = activityRepository
                .findByPlayerIdOrderByOccurredAtDesc(player.playerId(), PageRequest.of(0, pageSize))
                .stream()
                .map(a -> new PlayerActivityItemResponse(
                        a.getId(),
                        a.getMatchId(),
                        a.getGameSlug(),
                        a.getResult(),
                        a.getScore(),
                        a.getExpGained(),
                        a.getOccurredAt()
                ))
                .toList();
        return new PlayerActivityListResponse(items);
    }

    private void validateEvent(GameMatchCompletedEvent event) {
        if (event == null || event.eventId() == null) {
            throw new IllegalArgumentException("Event or eventId is missing");
        }
        if (event.eventType() == null || event.eventType().isBlank()) {
            throw new IllegalArgumentException("eventType is missing for eventId=" + event.eventId());
        }
        if (event.gameSlug() == null || event.gameSlug().isBlank()) {
            throw new IllegalArgumentException("gameSlug is missing for eventId=" + event.eventId());
        }
        if (event.payload() == null
                || event.payload().matchId() == null
                || event.payload().playerId() == null
                || event.payload().result() == null
                || event.payload().result().isBlank()) {
            throw new IllegalArgumentException("Event payload is incomplete for eventId=" + event.eventId());
        }
    }

    private int normalizeLimit(Integer limit) {
        if (limit == null) {
            return DEFAULT_LIMIT;
        }
        if (limit < 1 || limit > MAX_LIMIT) {
            throw ApiException.badRequest("limit must be between 1 and " + MAX_LIMIT);
        }
        return limit;
    }
}
