package com.arcadia.platform.modules.leaderboard.application;

import java.util.UUID;

public record LeaderboardEntryResponse(
        int rank,
        UUID playerId,
        String displayName,
        String avatarUrl,
        long totalScore,
        int matchesPlayed,
        int wins
) {
}
