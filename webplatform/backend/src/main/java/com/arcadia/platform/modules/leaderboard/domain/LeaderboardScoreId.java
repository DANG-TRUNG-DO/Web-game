package com.arcadia.platform.modules.leaderboard.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;

import java.io.Serializable;
import java.util.Objects;
import java.util.UUID;

@Embeddable
public class LeaderboardScoreId implements Serializable {

    @Column(name = "game_slug", nullable = false, length = 64)
    private String gameSlug;

    @Column(name = "player_id", nullable = false)
    private UUID playerId;

    protected LeaderboardScoreId() {
    }

    public LeaderboardScoreId(String gameSlug, UUID playerId) {
        this.gameSlug = gameSlug;
        this.playerId = playerId;
    }

    public String getGameSlug() {
        return gameSlug;
    }

    public UUID getPlayerId() {
        return playerId;
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) {
            return true;
        }
        if (!(o instanceof LeaderboardScoreId that)) {
            return false;
        }
        return Objects.equals(gameSlug, that.gameSlug) && Objects.equals(playerId, that.playerId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(gameSlug, playerId);
    }
}
