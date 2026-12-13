package com.arcadia.platform.modules.gamelaunch.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record RedeemTicketRequest(
        @NotBlank(message = "ticket is required")
        @Size(min = 16, message = "ticket must be at least 16 characters")
        String ticket,

        @NotBlank(message = "gameSlug is required")
        String gameSlug
) {
}
