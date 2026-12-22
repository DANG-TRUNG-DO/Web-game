package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CreatureDefinition;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public class PvpCreatureInstance {

    public static final class StatusEffect {
        public final String type;
        public int turns;
        public int value;
        public int charges;

        public StatusEffect(String type, int turns, int value) {
            this(type, turns, value, 0);
        }

        public StatusEffect(String type, int turns, int value, int charges) {
            this.type = type;
            this.turns = turns;
            this.value = value;
            this.charges = charges;
        }

        public Map<String, Object> toMap() {
            return Map.of("type", type, "turns", turns, "value", value, "charges", charges);
        }
    }

    public record GrantedBuff(String creatureId, int amount) {}

    private final String id;
    private final String team; // "HOST" or "GUEST"
    private int landIndex;
    private final CreatureDefinition def;
    private final String sourceCardCode;

    private int maxHp;
    private int hp;
    private int atk;
    private int defense;
    private int shield;
    private final List<StatusEffect> statuses = new ArrayList<>();

    private boolean summonedThisTurn = true;
    private boolean hasAttackedThisTurn = false;
    private boolean skillUsedThisTurn = false;
    private int skillCooldownLeft = 0;
    private boolean skillUsedInMatch = false;
    private int tempAtkBonusThisTurn = 0;
    private boolean pendingSummonPassive = false;
    private final List<GrantedBuff> grantedAllyAtkBuffs = new ArrayList<>();

    public PvpCreatureInstance(String id, String team, int landIndex, CreatureDefinition def, String sourceCardCode) {
        this.id = id;
        this.team = team;
        this.landIndex = landIndex;
        this.def = def;
        this.sourceCardCode = sourceCardCode;
        this.maxHp = def.getBaseHp();
        this.hp = def.getBaseHp();
        this.atk = def.getBaseAtk();
        this.defense = def.getBaseDef();
        this.shield = 0;
    }

    public boolean isAlive() { return hp > 0; }
    public double hpRatio() { return maxHp <= 0 ? 0.0 : (double) hp / maxHp; }
    public int getEffectiveAtk() { return Math.max(1, atk + tempAtkBonusThisTurn); }

    public boolean hasStatus(String statusType) {
        for (StatusEffect s : statuses) {
            if (s.type.equals(statusType)) {
                return true;
            }
        }
        return false;
    }

    public boolean isImmuneTo(String statusType) {
        return switch (def.getPassiveCode()) {
            case "TOUGH_HUSK" -> "BURN".equals(statusType);
            case "BLAZING_AURA", "VENOM_SKIN" -> "POISON".equals(statusType);
            case "PYRO_SCALE" -> "BURN".equals(statusType) || "POISON".equals(statusType);
            default -> false;
        };
    }

    public Map<String, Object> toSnapshotMap() {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", id);
        map.put("team", team);
        map.put("landIndex", landIndex);
        map.put("creatureCode", def.getCode());
        map.put("sourceCardCode", sourceCardCode);
        map.put("maxHp", maxHp);
        map.put("hp", hp);
        map.put("atk", atk);
        map.put("effectiveAtk", getEffectiveAtk());
        map.put("defense", defense);
        map.put("shield", shield);
        map.put("summonedThisTurn", summonedThisTurn);
        map.put("hasAttackedThisTurn", hasAttackedThisTurn);
        map.put("skillUsedThisTurn", skillUsedThisTurn);
        map.put("skillCooldownLeft", skillCooldownLeft);
        map.put("skillUsedInMatch", skillUsedInMatch);
        map.put("statuses", statuses.stream().map(StatusEffect::toMap).toList());
        return map;
    }

    public String getId() { return id; }
    public String getTeam() { return team; }
    public int getLandIndex() { return landIndex; }
    public void setLandIndex(int landIndex) { this.landIndex = landIndex; }
    public CreatureDefinition getDef() { return def; }
    public String getSourceCardCode() { return sourceCardCode; }
    public int getMaxHp() { return maxHp; }
    public void setMaxHp(int maxHp) { this.maxHp = Math.max(1, maxHp); }
    public int getHp() { return hp; }
    public void setHp(int hp) { this.hp = hp; }
    public int getAtk() { return atk; }
    public void setAtk(int atk) { this.atk = atk; }
    public int getDefense() { return defense; }
    public void setDefense(int defense) { this.defense = defense; }
    public int getShield() { return shield; }
    public void setShield(int shield) { this.shield = shield; }
    public List<StatusEffect> getStatuses() { return statuses; }
    public boolean isSummonedThisTurn() { return summonedThisTurn; }
    public void setSummonedThisTurn(boolean summonedThisTurn) { this.summonedThisTurn = summonedThisTurn; }
    public boolean isHasAttackedThisTurn() { return hasAttackedThisTurn; }
    public void setHasAttackedThisTurn(boolean hasAttackedThisTurn) { this.hasAttackedThisTurn = hasAttackedThisTurn; }
    public boolean isSkillUsedThisTurn() { return skillUsedThisTurn; }
    public void setSkillUsedThisTurn(boolean skillUsedThisTurn) { this.skillUsedThisTurn = skillUsedThisTurn; }
    public int getSkillCooldownLeft() { return skillCooldownLeft; }
    public void setSkillCooldownLeft(int skillCooldownLeft) { this.skillCooldownLeft = skillCooldownLeft; }
    public boolean isSkillUsedInMatch() { return skillUsedInMatch; }
    public void setSkillUsedInMatch(boolean skillUsedInMatch) { this.skillUsedInMatch = skillUsedInMatch; }
    public int getTempAtkBonusThisTurn() { return tempAtkBonusThisTurn; }
    public void setTempAtkBonusThisTurn(int tempAtkBonusThisTurn) { this.tempAtkBonusThisTurn = tempAtkBonusThisTurn; }
    public boolean isPendingSummonPassive() { return pendingSummonPassive; }
    public void setPendingSummonPassive(boolean pendingSummonPassive) { this.pendingSummonPassive = pendingSummonPassive; }
    public List<GrantedBuff> getGrantedAllyAtkBuffs() { return grantedAllyAtkBuffs; }
}
