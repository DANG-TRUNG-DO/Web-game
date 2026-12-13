package com.arcadia.platform.modules.activity.application;

import java.time.Instant;
import java.util.UUID;

public record GameMatchCompletedEvent(
        UUID eventId,
        String eventType,
        String schemaVersion,
        Instant occurredAt,
        String gameSlug,
        Payload payload
) {
    public record Payload(
            UUID matchId,
            UUID playerId,
            String mode,
            String result,
            int score,
            int expGained,
            Integer durationSeconds
    ) {
    }
}
