package com.arcadia.platform.modules.leaderboard.infrastructure;

import com.arcadia.platform.modules.leaderboard.domain.LeaderboardScore;
import com.arcadia.platform.modules.leaderboard.domain.LeaderboardScoreId;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface LeaderboardScoreRepository extends JpaRepository<LeaderboardScore, LeaderboardScoreId> {

    @Modifying
    @Query(
            value = """
                    INSERT INTO leaderboard_scores (game_slug, player_id, total_score, matches_played, wins, updated_at)
                    VALUES (:gameSlug, :playerId, :scoreDelta, 1, :winDelta, :now)
                    ON CONFLICT (game_slug, player_id)
                    DO UPDATE SET
                        total_score = leaderboard_scores.total_score + EXCLUDED.total_score,
                        matches_played = leaderboard_scores.matches_played + 1,
                        wins = leaderboard_scores.wins + EXCLUDED.wins,
                        updated_at = EXCLUDED.updated_at
                    """,
            nativeQuery = true
    )
    void upsertScoreAtomic(
            @Param("gameSlug") String gameSlug,
            @Param("playerId") UUID playerId,
            @Param("scoreDelta") long scoreDelta,
            @Param("winDelta") int winDelta,
            @Param("now") Instant now
    );

    List<LeaderboardScore> findByIdGameSlugOrderByTotalScoreDescUpdatedAtAsc(String gameSlug, Pageable pageable);

    List<LeaderboardScore> findByIdGameSlugOrderByTotalScoreDescUpdatedAtAsc(String gameSlug);

    List<LeaderboardScore> findByIdGameSlugAndIdPlayerIdIn(String gameSlug, Collection<UUID> playerIds);
}
