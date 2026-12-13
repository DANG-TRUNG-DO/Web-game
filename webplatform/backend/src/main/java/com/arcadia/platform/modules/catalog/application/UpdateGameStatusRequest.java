package com.arcadia.platform.modules.catalog.application;

import com.arcadia.platform.modules.catalog.domain.GameStatus;
import jakarta.validation.constraints.NotNull;

public record UpdateGameStatusRequest(
        @NotNull(message = "status is required")
        GameStatus status
) {
}
