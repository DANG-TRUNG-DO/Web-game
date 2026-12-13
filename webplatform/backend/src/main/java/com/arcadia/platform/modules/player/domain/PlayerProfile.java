package com.arcadia.platform.modules.player.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "player_profiles")
public class PlayerProfile {

    @Id
    @Column(name = "player_id")
    private UUID playerId;

    @Column(name = "display_name", nullable = false, length = 64)
    private String displayName;

    @Column(name = "avatar_url", length = 500)
    private String avatarUrl;

    @Column(name = "bio", length = 300)
    private String bio;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PlayerProfile() {
    }

    public PlayerProfile(UUID playerId, String displayName, Instant now) {
        this.playerId = playerId;
        this.displayName = displayName;
        this.updatedAt = now;
    }

    public void update(String displayName, String avatarUrl, String bio, Instant now) {
        this.displayName = displayName;
        this.avatarUrl = avatarUrl;
        this.bio = bio;
        this.updatedAt = now;
    }

    public UUID getPlayerId() {
        return playerId;
    }

    public String getDisplayName() {
        return displayName;
    }

    public String getAvatarUrl() {
        return avatarUrl;
    }

    public String getBio() {
        return bio;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
