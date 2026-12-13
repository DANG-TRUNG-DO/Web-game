package com.arcadia.cardwar.match;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "battle_history")
public class BattleHistory {

    @Id
    private UUID id;

    @Column(name = "idempotency_key", nullable = false, unique = true)
    private UUID idempotencyKey;

    @Column(name = "player_id", nullable = false)
    private UUID playerId;

    @Column(name = "stage_code", nullable = false)
    private String stageCode;

    @Column(name = "deck_id", nullable = false)
    private UUID deckId;

    @Column(nullable = false)
    private String result;

    @Column(nullable = false)
    private int score;

    @Column(name = "exp_gained", nullable = false)
    private int expGained;

    @Column(name = "gold_gained", nullable = false)
    private int goldGained;

    @Column(name = "duration_seconds", nullable = false)
    private int durationSeconds;

    @Column(name = "played_at", nullable = false)
    private Instant playedAt;

    protected BattleHistory() {}

    public BattleHistory(
            UUID idempotencyKey,
            UUID playerId,
            String stageCode,
            UUID deckId,
            String result,
            int score,
            int expGained,
            int goldGained,
            int durationSeconds
    ) {
        this.id = UUID.randomUUID();
        this.idempotencyKey = idempotencyKey;
        this.playerId = playerId;
        this.stageCode = stageCode;
        this.deckId = deckId;
        this.result = result;
        this.score = score;
        this.expGained = expGained;
        this.goldGained = goldGained;
        this.durationSeconds = durationSeconds;
        this.playedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getIdempotencyKey() { return idempotencyKey; }
    public UUID getPlayerId() { return playerId; }
    public String getStageCode() { return stageCode; }
    public UUID getDeckId() { return deckId; }
    public String getResult() { return result; }
    public int getScore() { return score; }
    public int getExpGained() { return expGained; }
    public int getGoldGained() { return goldGained; }
    public int getDurationSeconds() { return durationSeconds; }
    public Instant getPlayedAt() { return playedAt; }
}
