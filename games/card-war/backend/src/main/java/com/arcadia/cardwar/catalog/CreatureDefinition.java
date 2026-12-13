package com.arcadia.cardwar.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "creature_definitions")
public class CreatureDefinition {

    @Id
    private Long id;

    @Column(nullable = false, unique = true)
    private String code;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false)
    private String faction;

    @Column(name = "base_hp", nullable = false)
    private int baseHp;

    @Column(name = "base_atk", nullable = false)
    private int baseAtk;

    @Column(name = "base_def", nullable = false)
    private int baseDef;

    @Column(nullable = false)
    private String rarity;

    @Column(name = "sprite_key", nullable = false)
    private String spriteKey;

    @Column(name = "passive_code", nullable = false)
    private String passiveCode;

    @Column(name = "passive_description", nullable = false)
    private String passiveDescription;

    public Long getId() { return id; }
    public String getCode() { return code; }
    public String getName() { return name; }
    public String getFaction() { return faction; }
    public int getBaseHp() { return baseHp; }
    public int getBaseAtk() { return baseAtk; }
    public int getBaseDef() { return baseDef; }
    public String getRarity() { return rarity; }
    public String getSpriteKey() { return spriteKey; }
    public String getPassiveCode() { return passiveCode; }
    public String getPassiveDescription() { return passiveDescription; }
}
