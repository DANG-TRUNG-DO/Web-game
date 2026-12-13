package com.arcadia.platform.modules.activity.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "platform_activity")
public class PlatformActivity {

    @Id
    @Column(name = "id", nullable = false, updatable = false)
    private UUID id;

    @Column(name = "event_id", nullable = false, unique = true, updatable = false)
    private UUID eventId;

    @Column(name = "player_id", nullable = false, updatable = false)
    private UUID playerId;

    @Column(name = "game_slug", nullable = false, length = 64, updatable = false)
    private String gameSlug;

    @Column(name = "match_id", nullable = false, updatable = false)
    private UUID matchId;

    @Column(name = "result", nullable = false, length = 32, updatable = false)
    private String result;

    @Column(name = "score", nullable = false, updatable = false)
    private int score;

    @Column(name = "exp_gained", nullable = false, updatable = false)
    private int expGained;

    @Column(name = "occurred_at", nullable = false, updatable = false)
    private Instant occurredAt;

    protected PlatformActivity() {
    }

    public PlatformActivity(
            UUID id,
            UUID eventId,
            UUID playerId,
            String gameSlug,
            UUID matchId,
            String result,
            int score,
            int expGained,
            Instant occurredAt
    ) {
        this.id = id;
        this.eventId = eventId;
        this.playerId = playerId;
        this.gameSlug = gameSlug;
        this.matchId = matchId;
        this.result = result;
        this.score = score;
        this.expGained = expGained;
        this.occurredAt = occurredAt;
    }

    public UUID getId() {
        return id;
    }

    public UUID getEventId() {
        return eventId;
    }

    public UUID getPlayerId() {
        return playerId;
    }

    public String getGameSlug() {
        return gameSlug;
    }

    public UUID getMatchId() {
        return matchId;
    }

    public String getResult() {
        return result;
    }

    public int getScore() {
        return score;
    }

    public int getExpGained() {
        return expGained;
    }

    public Instant getOccurredAt() {
        return occurredAt;
    }
}
