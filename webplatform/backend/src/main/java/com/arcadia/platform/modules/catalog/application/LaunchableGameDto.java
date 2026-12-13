package com.arcadia.platform.modules.catalog.application;

import java.util.UUID;

public record LaunchableGameDto(
        UUID id,
        String slug,
        String gameUrl,
        String allowedOrigin,
        boolean published,
        String serviceApiKeyHash
) {
}
