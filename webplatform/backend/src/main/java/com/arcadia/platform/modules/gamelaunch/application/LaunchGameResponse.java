package com.arcadia.platform.modules.gamelaunch.application;

import java.time.Instant;
import java.util.UUID;

public record LaunchGameResponse(
        UUID launchId,
        String ticket,
        String gameUrl,
        String gameOrigin,
        Instant expiresAt
) {
}
