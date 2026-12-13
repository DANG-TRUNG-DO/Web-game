package com.arcadia.platform.modules.gamelaunch.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "game_launch_tickets")
public class GameLaunchTicket {

    @Id
    @Column(name = "id", nullable = false, updatable = false)
    private UUID id;

    @Column(name = "ticket_hash", nullable = false, unique = true, length = 64, updatable = false)
    private String ticketHash;

    @Column(name = "game_slug", nullable = false, length = 64, updatable = false)
    private String gameSlug;

    @Column(name = "player_id", nullable = false, updatable = false)
    private UUID playerId;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 32)
    private LaunchTicketStatus status;

    @Column(name = "issued_at", nullable = false, updatable = false)
    private Instant issuedAt;

    @Column(name = "expires_at", nullable = false, updatable = false)
    private Instant expiresAt;

    @Column(name = "consumed_at")
    private Instant consumedAt;

    protected GameLaunchTicket() {
    }

    public GameLaunchTicket(
            UUID id,
            String ticketHash,
            String gameSlug,
            UUID playerId,
            Instant issuedAt,
            Instant expiresAt
    ) {
        this.id = id;
        this.ticketHash = ticketHash;
        this.gameSlug = gameSlug;
        this.playerId = playerId;
        this.status = LaunchTicketStatus.ISSUED;
        this.issuedAt = issuedAt;
        this.expiresAt = expiresAt;
    }

    public UUID getId() {
        return id;
    }

    public String getTicketHash() {
        return ticketHash;
    }

    public String getGameSlug() {
        return gameSlug;
    }

    public UUID getPlayerId() {
        return playerId;
    }

    public LaunchTicketStatus getStatus() {
        return status;
    }

    public Instant getIssuedAt() {
        return issuedAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public Instant getConsumedAt() {
        return consumedAt;
    }
}
