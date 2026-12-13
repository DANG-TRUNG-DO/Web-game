package com.arcadia.platform.modules.catalog.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record UpsertGameRequest(
        @NotBlank(message = "slug is required")
        @Size(min = 2, max = 64)
        @Pattern(regexp = "^[a-z0-9-]+$", message = "slug must contain only lowercase letters, digits, and hyphens")
        String slug,

        @NotBlank(message = "title is required")
        @Size(max = 120)
        String title,

        @NotBlank(message = "summary is required")
        @Size(max = 280)
        String summary,

        @NotBlank(message = "description is required")
        @Size(max = 4000)
        String description,

        @NotBlank(message = "genre is required")
        @Size(max = 64)
        String genre,

        @Size(max = 500)
        String coverUrl,

        @NotBlank(message = "gameUrl is required")
        @Size(max = 500)
        @Pattern(regexp = "^https?://[^\\s]+$", message = "gameUrl must be an http or https URL")
        String gameUrl,

        @NotBlank(message = "allowedOrigin is required")
        @Size(max = 255)
        @Pattern(regexp = "^https?://[^/\\s]+$", message = "allowedOrigin must be an origin like http://localhost:3099")
        String allowedOrigin
) {
}
