package com.arcadia.cardwar.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.util.LinkedHashMap;
import java.util.Map;

@Entity
@Table(name = "creature_definitions")
public class CreatureDefinition {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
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
    private String passiveCode = "";

    @Column(name = "passive_name", nullable = false)
    private String passiveName = "";

    @Column(name = "passive_description", nullable = false)
    private String passiveDescription = "";

    @Column(name = "skill_code", nullable = false)
    private String skillCode = "";

    @Column(name = "skill_name", nullable = false)
    private String skillName = "";

    @Column(name = "skill_description", nullable = false)
    private String skillDescription = "";

    @Column(name = "skill_condition", nullable = false)
    private String skillCondition = "ALWAYS";

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "skill_spec", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> skillSpec = new LinkedHashMap<>();

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "passive_spec", nullable = false, columnDefinition = "jsonb")
    private Map<String, Object> passiveSpec = new LinkedHashMap<>();

    @Column(name = "artwork_path", nullable = false)
    private String artworkPath = "";

    @Column(name = "model_scale_level", nullable = false)
    private int modelScaleLevel = 10;

    @Column(name = "anim_idle", nullable = false)
    private int animIdle = 1;

    @Column(name = "anim_attack", nullable = false)
    private int animAttack = 1;

    @Column(name = "anim_hit", nullable = false)
    private int animHit = 1;

    @Column(name = "anim_death", nullable = false)
    private int animDeath = 1;

    @Column(name = "anim_skill_ready", nullable = false)
    private int animSkillReady = 1;

    @Column(name = "anim_skill_cast", nullable = false)
    private int animSkillCast = 1;

    @Column(name = "anim_summon", nullable = false)
    private int animSummon = 1;

    @Column(name = "anim_buff", nullable = false)
    private int animBuff = 1;

    @Column(name = "is_custom", nullable = false)
    private boolean custom;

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
    public String getPassiveName() { return passiveName; }
    public String getPassiveDescription() { return passiveDescription; }
    public String getSkillCode() { return skillCode; }
    public String getSkillName() { return skillName; }
    public String getSkillDescription() { return skillDescription; }
    public String getSkillCondition() { return skillCondition; }
    public Map<String, Object> getSkillSpec() { return skillSpec != null ? skillSpec : Map.of(); }
    public Map<String, Object> getPassiveSpec() { return passiveSpec != null ? passiveSpec : Map.of(); }
    public String getArtworkPath() { return artworkPath; }
    public int getModelScaleLevel() { return modelScaleLevel; }
    public int getAnimIdle() { return animIdle; }
    public int getAnimAttack() { return animAttack; }
    public int getAnimHit() { return animHit; }
    public int getAnimDeath() { return animDeath; }
    public int getAnimSkillReady() { return animSkillReady; }
    public int getAnimSkillCast() { return animSkillCast; }
    public int getAnimSummon() { return animSummon; }
    public int getAnimBuff() { return animBuff; }
    public boolean isCustom() { return custom; }

    public void setCode(String code) { this.code = code; }
    public void setName(String name) { this.name = name; }
    public void setFaction(String faction) { this.faction = faction; }
    public void setBaseHp(int baseHp) { this.baseHp = baseHp; }
    public void setBaseAtk(int baseAtk) { this.baseAtk = baseAtk; }
    public void setBaseDef(int baseDef) { this.baseDef = baseDef; }
    public void setRarity(String rarity) { this.rarity = rarity; }
    public void setSpriteKey(String spriteKey) { this.spriteKey = spriteKey; }
    public void setPassiveCode(String passiveCode) { this.passiveCode = passiveCode; }
    public void setPassiveName(String passiveName) { this.passiveName = passiveName; }
    public void setPassiveDescription(String passiveDescription) { this.passiveDescription = passiveDescription; }
    public void setSkillCode(String skillCode) { this.skillCode = skillCode; }
    public void setSkillName(String skillName) { this.skillName = skillName; }
    public void setSkillDescription(String skillDescription) { this.skillDescription = skillDescription; }
    public void setSkillCondition(String skillCondition) { this.skillCondition = skillCondition; }
    public void setSkillSpec(Map<String, Object> skillSpec) { this.skillSpec = skillSpec != null ? new LinkedHashMap<>(skillSpec) : new LinkedHashMap<>(); }
    public void setPassiveSpec(Map<String, Object> passiveSpec) { this.passiveSpec = passiveSpec != null ? new LinkedHashMap<>(passiveSpec) : new LinkedHashMap<>(); }
    public void setArtworkPath(String artworkPath) { this.artworkPath = artworkPath; }
    public void setModelScaleLevel(int modelScaleLevel) { this.modelScaleLevel = Math.max(1, Math.min(10, modelScaleLevel)); }
    public void setAnimIdle(int animIdle) { this.animIdle = Math.max(1, Math.min(9, animIdle)); }
    public void setAnimAttack(int animAttack) { this.animAttack = Math.max(1, Math.min(9, animAttack)); }
    public void setAnimHit(int animHit) { this.animHit = Math.max(1, Math.min(9, animHit)); }
    public void setAnimDeath(int animDeath) { this.animDeath = Math.max(1, Math.min(9, animDeath)); }
    public void setAnimSkillReady(int animSkillReady) { this.animSkillReady = Math.max(1, Math.min(3, animSkillReady)); }
    public void setAnimSkillCast(int animSkillCast) { this.animSkillCast = Math.max(1, Math.min(3, animSkillCast)); }
    public void setAnimSummon(int animSummon) { this.animSummon = Math.max(1, Math.min(6, animSummon)); }
    public void setAnimBuff(int animBuff) { this.animBuff = Math.max(1, Math.min(6, animBuff)); }
    public void setCustom(boolean custom) { this.custom = custom; }
}
