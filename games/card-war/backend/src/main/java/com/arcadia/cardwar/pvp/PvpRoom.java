package com.arcadia.cardwar.pvp;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "pvp_rooms")
public class PvpRoom {

    public static final String STATUS_WAITING = "WAITING";
    public static final String STATUS_LOBBY_READY = "LOBBY_READY";
    public static final String STATUS_IN_GAME = "IN_GAME";
    public static final String STATUS_FINISHED = "FINISHED";
    public static final String STATUS_CANCELLED = "CANCELLED";
    public static final String STATUS_EXPIRED = "EXPIRED";

    @Id
    private UUID id;

    @Column(name = "room_code", nullable = false, length = 8)
    private String roomCode;

    @Column(name = "host_player_id", nullable = false)
    private UUID hostPlayerId;

    @Column(name = "guest_player_id")
    private UUID guestPlayerId;

    @Column(name = "host_deck_id", nullable = false)
    private UUID hostDeckId;

    @Column(name = "guest_deck_id")
    private UUID guestDeckId;

    @Column(name = "host_ready", nullable = false)
    private boolean hostReady;

    @Column(name = "guest_ready", nullable = false)
    private boolean guestReady;

    @Column(nullable = false, length = 24)
    private String status;

    @Column(name = "winner_player_id")
    private UUID winnerPlayerId;

    @Version
    @Column(nullable = false)
    private Long version;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PvpRoom() {}

    public PvpRoom(String roomCode, UUID hostPlayerId, UUID hostDeckId, Instant expiresAt) {
        this.id = UUID.randomUUID();
        this.roomCode = roomCode;
        this.hostPlayerId = hostPlayerId;
        this.hostDeckId = hostDeckId;
        this.hostReady = false;
        this.guestReady = false;
        this.status = STATUS_WAITING;
        this.expiresAt = expiresAt;
        Instant now = Instant.now();
        this.createdAt = now;
        this.updatedAt = now;
    }

    public UUID getId() { return id; }
    public String getRoomCode() { return roomCode; }
    public UUID getHostPlayerId() { return hostPlayerId; }
    public UUID getGuestPlayerId() { return guestPlayerId; }
    public UUID getHostDeckId() { return hostDeckId; }
    public UUID getGuestDeckId() { return guestDeckId; }
    public boolean isHostReady() { return hostReady; }
    public boolean isGuestReady() { return guestReady; }
    public String getStatus() { return status; }
    public UUID getWinnerPlayerId() { return winnerPlayerId; }
    public Long getVersion() { return version; }
    public Instant getExpiresAt() { return expiresAt; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }

    public void setHostDeckId(UUID hostDeckId) { this.hostDeckId = hostDeckId; }
    public void setGuestDeckId(UUID guestDeckId) { this.guestDeckId = guestDeckId; }
    public void setHostReady(boolean hostReady) { this.hostReady = hostReady; }
    public void setGuestReady(boolean guestReady) { this.guestReady = guestReady; }
    public void setStatus(String status) { this.status = status; }
    public void setWinnerPlayerId(UUID winnerPlayerId) { this.winnerPlayerId = winnerPlayerId; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }

    public boolean isActive() {
        return STATUS_WAITING.equals(status)
                || STATUS_LOBBY_READY.equals(status)
                || STATUS_IN_GAME.equals(status);
    }

    public boolean isParticipant(UUID playerId) {
        return playerId != null && (playerId.equals(hostPlayerId) || playerId.equals(guestPlayerId));
    }
}
