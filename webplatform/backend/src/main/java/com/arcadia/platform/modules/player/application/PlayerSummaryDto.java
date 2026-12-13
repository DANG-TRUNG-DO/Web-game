package com.arcadia.platform.modules.player.application;

import java.util.UUID;

public record PlayerSummaryDto(
        UUID playerId,
        String displayName,
        String avatarUrl
) {
}
