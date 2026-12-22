package com.arcadia.cardwar.pvp;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "pvp_match_outbox")
public class PvpMatchOutbox {

    public static final String STATUS_PENDING = "PENDING";
    public static final String STATUS_DONE = "DONE";
    public static final String STATUS_FAILED = "FAILED";

    @Id
    private UUID id;

    @Column(name = "room_id", nullable = false, unique = true)
    private UUID roomId;

    @Column(name = "room_code", nullable = false, length = 8)
    private String roomCode;

    @Column(name = "winner_team", nullable = false, length = 16)
    private String winnerTeam;

    @Column(name = "winner_player_id")
    private UUID winnerPlayerId;

    @Column(name = "host_player_id", nullable = false)
    private UUID hostPlayerId;

    @Column(name = "guest_player_id")
    private UUID guestPlayerId;

    @Column(name = "host_deck_id")
    private UUID hostDeckId;

    @Column(name = "guest_deck_id")
    private UUID guestDeckId;

    @Column(nullable = false, length = 32)
    private String reason;

    @Column(name = "duration_seconds", nullable = false)
    private int durationSeconds;

    @Column(nullable = false, length = 16)
    private String status;

    @Column(name = "retry_count", nullable = false)
    private int retryCount;

    @Column(name = "next_retry_at", nullable = false)
    private Instant nextRetryAt;

    @Column(name = "last_error")
    private String lastError;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PvpMatchOutbox() {}

    public PvpMatchOutbox(
            UUID roomId,
            String roomCode,
            String winnerTeam,
            UUID winnerPlayerId,
            UUID hostPlayerId,
            UUID guestPlayerId,
            UUID hostDeckId,
            UUID guestDeckId,
            String reason,
            int durationSeconds
    ) {
        this.id = UUID.randomUUID();
        this.roomId = roomId;
        this.roomCode = roomCode;
        this.winnerTeam = winnerTeam;
        this.winnerPlayerId = winnerPlayerId;
        this.hostPlayerId = hostPlayerId;
        this.guestPlayerId = guestPlayerId;
        this.hostDeckId = hostDeckId;
        this.guestDeckId = guestDeckId;
        this.reason = reason;
        this.durationSeconds = durationSeconds;
        this.status = STATUS_PENDING;
        this.retryCount = 0;
        Instant now = Instant.now();
        this.nextRetryAt = now;
        this.createdAt = now;
        this.updatedAt = now;
    }

    public UUID getId() { return id; }
    public UUID getRoomId() { return roomId; }
    public String getRoomCode() { return roomCode; }
    public String getWinnerTeam() { return winnerTeam; }
    public UUID getWinnerPlayerId() { return winnerPlayerId; }
    public UUID getHostPlayerId() { return hostPlayerId; }
    public UUID getGuestPlayerId() { return guestPlayerId; }
    public UUID getHostDeckId() { return hostDeckId; }
    public UUID getGuestDeckId() { return guestDeckId; }
    public String getReason() { return reason; }
    public int getDurationSeconds() { return durationSeconds; }
    public String getStatus() { return status; }
    public int getRetryCount() { return retryCount; }
    public Instant getNextRetryAt() { return nextRetryAt; }
    public String getLastError() { return lastError; }

    public void setStatus(String status) { this.status = status; }
    public void setRetryCount(int retryCount) { this.retryCount = retryCount; }
    public void setNextRetryAt(Instant nextRetryAt) { this.nextRetryAt = nextRetryAt; }
    public void setLastError(String lastError) { this.lastError = lastError; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
