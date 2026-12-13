package com.arcadia.cardwar.player;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "player_decks")
public class PlayerDeck {

    @Id
    private UUID id;

    @Column(name = "player_id", nullable = false)
    private UUID playerId;

    @Column(nullable = false)
    private String name;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "creature_codes", nullable = false, columnDefinition = "jsonb")
    private List<String> creatureCodes = new ArrayList<>();

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "card_codes", nullable = false, columnDefinition = "jsonb")
    private List<String> cardCodes = new ArrayList<>();

    @Column(name = "is_active", nullable = false)
    private boolean active;

    @Version
    @Column(nullable = false)
    private Long version;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PlayerDeck() {}

    public PlayerDeck(UUID playerId, String name, List<String> creatureCodes, List<String> cardCodes, boolean active) {
        this.id = UUID.randomUUID();
        this.playerId = playerId;
        this.name = name;
        this.creatureCodes = new ArrayList<>(creatureCodes);
        this.cardCodes = new ArrayList<>(cardCodes);
        this.active = active;
        this.updatedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getPlayerId() { return playerId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public List<String> getCreatureCodes() { return creatureCodes; }
    public void setCreatureCodes(List<String> creatureCodes) { this.creatureCodes = new ArrayList<>(creatureCodes); }
    public List<String> getCardCodes() { return cardCodes; }
    public void setCardCodes(List<String> cardCodes) { this.cardCodes = new ArrayList<>(cardCodes); }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
    public Long getVersion() { return version; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
