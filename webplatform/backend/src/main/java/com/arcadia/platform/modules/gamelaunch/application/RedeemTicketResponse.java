package com.arcadia.platform.modules.gamelaunch.application;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record RedeemTicketResponse(
        UUID launchId,
        UUID playerId,
        String displayName,
        String avatarUrl,
        List<String> roles,
        Instant issuedAt
) {
}
