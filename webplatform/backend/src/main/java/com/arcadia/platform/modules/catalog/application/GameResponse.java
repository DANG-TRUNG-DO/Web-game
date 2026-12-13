package com.arcadia.platform.modules.catalog.application;

import com.arcadia.platform.modules.catalog.domain.GameStatus;

import java.util.UUID;

public record GameResponse(
        UUID id,
        String slug,
        String title,
        String summary,
        String description,
        String genre,
        String coverUrl,
        String gameUrl,
        String allowedOrigin,
        GameStatus status
) {
}
