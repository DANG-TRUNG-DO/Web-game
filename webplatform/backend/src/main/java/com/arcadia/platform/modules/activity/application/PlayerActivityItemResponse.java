package com.arcadia.platform.modules.activity.application;

import java.time.Instant;
import java.util.UUID;

public record PlayerActivityItemResponse(
        UUID id,
        UUID matchId,
        String gameSlug,
        String result,
        int score,
        int expGained,
        Instant occurredAt
) {
}
