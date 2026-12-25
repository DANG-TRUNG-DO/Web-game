package com.arcadia.platform.modules.catalog.application;

import com.arcadia.platform.modules.catalog.domain.GameStatus;
import com.fasterxml.jackson.annotation.JsonInclude;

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
        GameStatus status,
        @JsonInclude(JsonInclude.Include.NON_NULL)
        String serviceApiKey
) {
    public GameResponse(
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
        this(id, slug, title, summary, description, genre, coverUrl, gameUrl, allowedOrigin, status, null);
    }
}
