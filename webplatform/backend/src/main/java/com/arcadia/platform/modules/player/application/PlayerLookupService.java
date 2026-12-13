package com.arcadia.platform.modules.player.application;

import com.arcadia.platform.shared.security.CurrentUser;

import java.util.Optional;
import java.util.UUID;

public interface PlayerLookupService {
    Optional<PlayerSummaryDto> findPlayerSummary(UUID playerId);

    PlayerSummaryDto ensurePlayerProvisioned(CurrentUser currentUser);
}
