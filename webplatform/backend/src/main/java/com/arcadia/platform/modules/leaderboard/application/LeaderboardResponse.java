package com.arcadia.platform.modules.leaderboard.application;

import java.util.List;

public record LeaderboardResponse(
        String gameSlug,
        List<LeaderboardEntryResponse> entries
) {
}
