package com.arcadia.platform.modules.activity.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "processed_events")
public class ProcessedEvent {

    @Id
    @Column(name = "event_id", nullable = false, updatable = false)
    private UUID eventId;

    @Column(name = "event_type", nullable = false, length = 64, updatable = false)
    private String eventType;

    @Column(name = "game_slug", nullable = false, length = 64, updatable = false)
    private String gameSlug;

    @Column(name = "processed_at", nullable = false, updatable = false)
    private Instant processedAt;

    protected ProcessedEvent() {
    }

    public ProcessedEvent(UUID eventId, String eventType, String gameSlug, Instant processedAt) {
        this.eventId = eventId;
        this.eventType = eventType;
        this.gameSlug = gameSlug;
        this.processedAt = processedAt;
    }

    public UUID getEventId() {
        return eventId;
    }

    public String getEventType() {
        return eventType;
    }

    public String getGameSlug() {
        return gameSlug;
    }

    public Instant getProcessedAt() {
        return processedAt;
    }
}
