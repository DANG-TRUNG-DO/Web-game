package com.arcadia.platform.modules.player.application;

import java.util.List;
import java.util.UUID;

public record PlayerProfileResponse(
        UUID playerId,
        String displayName,
        String avatarUrl,
        String bio,
        List<String> roles
) {
}
