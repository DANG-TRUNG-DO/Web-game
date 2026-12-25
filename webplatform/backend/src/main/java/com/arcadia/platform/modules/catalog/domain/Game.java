package com.arcadia.platform.modules.catalog.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "games")
public class Game {

    @Id
    private UUID id;

    @Column(name = "slug", nullable = false, unique = true, length = 64)
    private String slug;

    @Column(name = "title", nullable = false, length = 120)
    private String title;

    @Column(name = "summary", nullable = false, length = 280)
    private String summary;

    @Column(name = "description", nullable = false, columnDefinition = "TEXT")
    private String description;

    @Column(name = "genre", nullable = false, length = 64)
    private String genre;

    @Column(name = "cover_url", length = 500)
    private String coverUrl;

    @Column(name = "game_url", nullable = false, length = 500)
    private String gameUrl;

    @Column(name = "allowed_origin", nullable = false, length = 255)
    private String allowedOrigin;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 32)
    private GameStatus status;

    @Column(name = "service_api_key_hash", length = 64)
    private String serviceApiKeyHash;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected Game() {
    }

    public Game(
            UUID id,
            String slug,
            String title,
            String summary,
            String description,
            String genre,
            String coverUrl,
            String gameUrl,
            String allowedOrigin,
            GameStatus status,
            String serviceApiKeyHash,
            Instant now
    ) {
        this.id = id;
        this.slug = slug;
        this.title = title;
        this.summary = summary;
        this.description = description;
        this.genre = genre;
        this.coverUrl = coverUrl;
        this.gameUrl = gameUrl;
        this.allowedOrigin = allowedOrigin;
        this.status = status;
        this.serviceApiKeyHash = serviceApiKeyHash;
        this.createdAt = now;
        this.updatedAt = now;
    }

    public void updateMetadata(
            String title,
            String summary,
            String description,
            String genre,
            String coverUrl,
            String gameUrl,
            String allowedOrigin,
            Instant now
    ) {
        this.title = title;
        this.summary = summary;
        this.description = description;
        this.genre = genre;
        this.coverUrl = coverUrl;
        this.gameUrl = gameUrl;
        this.allowedOrigin = allowedOrigin;
        this.updatedAt = now;
    }

    public void updateStatus(GameStatus newStatus, Instant now) {
        this.status = newStatus;
        this.updatedAt = now;
    }

    public void rotateServiceApiKey(String newServiceApiKeyHash, Instant now) {
        this.serviceApiKeyHash = newServiceApiKeyHash;
        this.updatedAt = now;
    }

    public UUID getId() {
        return id;
    }

    public String getSlug() {
        return slug;
    }

    public String getTitle() {
        return title;
    }

    public String getSummary() {
        return summary;
    }

    public String getDescription() {
        return description;
    }

    public String getGenre() {
        return genre;
    }

    public String getCoverUrl() {
        return coverUrl;
    }

    public String getGameUrl() {
        return gameUrl;
    }

    public String getAllowedOrigin() {
        return allowedOrigin;
    }

    public GameStatus getStatus() {
        return status;
    }

    public String getServiceApiKeyHash() {
        return serviceApiKeyHash;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
