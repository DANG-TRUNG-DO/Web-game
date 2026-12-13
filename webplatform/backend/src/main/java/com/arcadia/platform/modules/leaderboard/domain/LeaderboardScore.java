package com.arcadia.platform.modules.leaderboard.domain;

import jakarta.persistence.Column;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "leaderboard_scores")
public class LeaderboardScore {

    @EmbeddedId
    private LeaderboardScoreId id;

    @Column(name = "total_score", nullable = false)
    private long totalScore;

    @Column(name = "matches_played", nullable = false)
    private int matchesPlayed;

    @Column(name = "wins", nullable = false)
    private int wins;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected LeaderboardScore() {
    }

    public LeaderboardScore(String gameSlug, UUID playerId, long totalScore, int matchesPlayed, int wins, Instant updatedAt) {
        this.id = new LeaderboardScoreId(gameSlug, playerId);
        this.totalScore = totalScore;
        this.matchesPlayed = matchesPlayed;
        this.wins = wins;
        this.updatedAt = updatedAt;
    }

    public LeaderboardScoreId getId() {
        return id;
    }

    public String getGameSlug() {
        return id.getGameSlug();
    }

    public UUID getPlayerId() {
        return id.getPlayerId();
    }

    public long getTotalScore() {
        return totalScore;
    }

    public int getMatchesPlayed() {
        return matchesPlayed;
    }

    public int getWins() {
        return wins;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
