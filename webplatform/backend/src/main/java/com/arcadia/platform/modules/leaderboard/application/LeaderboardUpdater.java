package com.arcadia.platform.modules.leaderboard.application;

import java.time.Instant;
import java.util.UUID;

public interface LeaderboardUpdater {

    void recordMatchScore(String gameSlug, UUID playerId, int scoreDelta, boolean won, Instant occurredAt);
}
