package com.arcadia.cardwar.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.util.Map;

@Entity
@Table(name = "card_definitions")
public class CardDefinition {

    @Id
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

    @Column(nullable = false)
    private String description;

    public Long getId() { return id; }
    public String getCode() { return code; }
    public String getName() { return name; }
    public String getCardType() { return cardType; }
    public int getEnergyCost() { return energyCost; }
    public int getPower() { return power; }
    public Map<String, Object> getEffectJson() { return effectJson; }
    public String getRarity() { return rarity; }
    public String getArtworkKey() { return artworkKey; }
    public String getDescription() { return description; }
}
