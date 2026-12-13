package com.arcadia.platform.modules.player.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record UpdateProfileRequest(
        @NotBlank(message = "displayName is required")
        @Size(min = 2, max = 32, message = "displayName must be between 2 and 32 characters")
        @Pattern(regexp = "^[^<>\"']+$", message = "displayName contains disallowed characters")
        String displayName,

        @Size(max = 500, message = "avatarUrl must not exceed 500 characters")
        @Pattern(regexp = "^(|https?://[^<>\"'\\s]+)$", message = "avatarUrl must be a valid http or https URL")
        String avatarUrl,

        @Size(max = 300, message = "bio must not exceed 300 characters")
        @Pattern(regexp = "^[^<>]*$", message = "bio contains disallowed HTML characters")
        String bio
) {
}
