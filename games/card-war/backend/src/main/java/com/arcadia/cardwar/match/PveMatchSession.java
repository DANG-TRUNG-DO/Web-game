package com.arcadia.cardwar.match;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "pve_match_sessions")
public class PveMatchSession {

    public static final String STATUS_IN_PROGRESS = "IN_PROGRESS";
    public static final String STATUS_COMPLETED = "COMPLETED";
    public static final String STATUS_EXPIRED = "EXPIRED";

    @Id
    private UUID id;

    @Column(name = "player_id", nullable = false)
    private UUID playerId;

    @Column(name = "stage_code", nullable = false, length = 64)
    private String stageCode;

    @Column(name = "deck_id", nullable = false)
    private UUID deckId;

    @Column(name = "status", nullable = false, length = 24)
    private String status = STATUS_IN_PROGRESS;

    @Column(name = "started_at", nullable = false)
    private Instant startedAt;

    @Column(name = "completed_at")
    private Instant completedAt;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    protected PveMatchSession() {}

    public PveMatchSession(UUID playerId, String stageCode, UUID deckId, Instant startedAt, Instant expiresAt) {
        this.id = UUID.randomUUID();
        this.playerId = playerId;
        this.stageCode = stageCode;
        this.deckId = deckId;
        this.status = STATUS_IN_PROGRESS;
        this.startedAt = startedAt;
        this.expiresAt = expiresAt;
    }

    public UUID getId() { return id; }
    public UUID getPlayerId() { return playerId; }
    public String getStageCode() { return stageCode; }
    public UUID getDeckId() { return deckId; }
    public String getStatus() { return status; }
    public Instant getStartedAt() { return startedAt; }
    public Instant getCompletedAt() { return completedAt; }
    public Instant getExpiresAt() { return expiresAt; }

    public void markCompleted(Instant now) {
        this.status = STATUS_COMPLETED;
        this.completedAt = now;
    }

    public void markExpired() {
        this.status = STATUS_EXPIRED;
    }
}
