package com.arcadia.platform.modules.catalog.application;

import java.time.Instant;

public record RotateApiKeyResponse(
        String slug,
        String serviceApiKey,
        Instant rotatedAt
) {
}
