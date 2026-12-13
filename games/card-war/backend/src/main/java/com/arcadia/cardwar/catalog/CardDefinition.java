package com.arcadia.cardwar.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.Map;

@Entity
@Table(name = "card_definitions")
public class CardDefinition {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true)
    private String code;

    @Column(nullable = false)
    private String name;

    @Column(name = "card_type", nullable = false)
    private String cardType;

    @Column(name = "energy_cost", nullable = false)
    private int energyCost;

    @Column(nullable = false)
    private int power;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "effect_json", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> effectJson;

    @Column(nullable = false)
    private String rarity;

    @Column(name = "artwork_key", nullable = false)
    private String artworkKey;

    @Column(name = "artwork_path", nullable = false)
    private String artworkPath = "";

    @Column(nullable = false)
    private String description;

    @Column(name = "is_custom", nullable = false)
    private boolean custom;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    public Long getId() { return id; }
    public String getCode() { return code; }
    public String getName() { return name; }
    public String getCardType() { return cardType; }
    public int getEnergyCost() { return energyCost; }
    public int getPower() { return power; }
    public Map<String, Object> getEffectJson() { return effectJson; }
    public String getRarity() { return rarity; }
    public String getArtworkKey() { return artworkKey; }
    public String getArtworkPath() { return artworkPath; }
    public String getDescription() { return description; }
    public boolean isCustom() { return custom; }
    public Instant getUpdatedAt() { return updatedAt; }

    public void setCode(String code) { this.code = code; }
    public void setName(String name) { this.name = name; }
    public void setCardType(String cardType) { this.cardType = cardType; }
    public void setEnergyCost(int energyCost) { this.energyCost = energyCost; }
    public void setPower(int power) { this.power = power; }
    public void setEffectJson(Map<String, Object> effectJson) { this.effectJson = effectJson; }
    public void setRarity(String rarity) { this.rarity = rarity; }
    public void setArtworkKey(String artworkKey) { this.artworkKey = artworkKey; }
    public void setArtworkPath(String artworkPath) { this.artworkPath = artworkPath; }
    public void setDescription(String description) { this.description = description; }
    public void setCustom(boolean custom) { this.custom = custom; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
