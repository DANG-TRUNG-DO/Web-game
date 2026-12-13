package com.arcadia.cardwar.player;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "player_creatures")
public class PlayerCreature {

    @Id
    private UUID id;

    @Column(name = "player_id", nullable = false)
    private UUID playerId;

    @Column(name = "creature_code", nullable = false)
    private String creatureCode;

    @Column(nullable = false)
    private int level;

    @Column(name = "unlocked_at", nullable = false)
    private Instant unlockedAt;

    protected PlayerCreature() {}

    public PlayerCreature(UUID playerId, String creatureCode) {
        this.id = UUID.randomUUID();
        this.playerId = playerId;
        this.creatureCode = creatureCode;
        this.level = 1;
        this.unlockedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getPlayerId() { return playerId; }
    public String getCreatureCode() { return creatureCode; }
    public int getLevel() { return level; }
    public Instant getUnlockedAt() { return unlockedAt; }
}
