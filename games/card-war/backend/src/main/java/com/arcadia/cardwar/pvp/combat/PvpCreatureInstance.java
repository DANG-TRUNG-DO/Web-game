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

    public static final class StatModifier {
        public final String id;
        public final String stat; // "ATK" or "DEF"
        public final String op;   // "ADD" or "SET"
        public final int value;
        public int turns;
        public final String tickTiming; // "TURN_END" or "TURN_START"
        public final String source;

        public StatModifier(String id, String stat, String op, int value, int turns, String tickTiming, String source) {
            this.id = id;
            this.stat = stat;
            this.op = op;
            this.value = value;
            this.turns = turns;
            this.tickTiming = tickTiming;
            this.source = source == null ? "" : source;
        }

        public Map<String, Object> toMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("id", id);
            map.put("stat", stat);
            map.put("op", op);
            map.put("value", value);
            map.put("turns", turns);
            map.put("tickTiming", tickTiming);
            map.put("source", source);
            return map;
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
    private final List<StatModifier> statModifiers = new ArrayList<>();
    private int nextModUid = 1;

    private boolean summonedThisTurn = true;
    private boolean summonedByTribute = false;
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

    public int getEffectiveAtk() {
        boolean hasSet = false;
        int lastSetVal = atk;
        int addSum = 0;
        for (StatModifier m : statModifiers) {
            if (!"ATK".equalsIgnoreCase(m.stat)) continue;
            if ("SET".equalsIgnoreCase(m.op)) {
                hasSet = true;
                lastSetVal = m.value;
            } else {
                addSum += m.value;
            }
        }
        int chillPen = 0;
        if (hasStatus(PvpStatusRegistry.CHILL)) {
            chillPen = getStatusValue(PvpStatusRegistry.CHILL, PvpStatusRegistry.getDefaultValue(PvpStatusRegistry.CHILL));
        }
        if (hasSet) {
            return Math.max(1, lastSetVal - chillPen);
        }
        return Math.max(1, atk + tempAtkBonusThisTurn + addSum - chillPen);
    }

    public int getEffectiveDefense() {
        boolean hasSet = false;
        int lastSetVal = defense;
        int addSum = 0;
        for (StatModifier m : statModifiers) {
            if (!"DEF".equalsIgnoreCase(m.stat)) continue;
            if ("SET".equalsIgnoreCase(m.op)) {
                hasSet = true;
                lastSetVal = m.value;
            } else {
                addSum += m.value;
            }
        }
        if (hasSet) {
            return Math.max(0, lastSetVal);
        }
        return Math.max(0, defense + addSum);
    }

    public StatModifier addStatModifier(String stat, String op, int value, int turns, String tickTiming, String source) {
        String st = stat != null ? stat.toUpperCase() : "ATK";
        if (!"ATK".equals(st) && !"DEF".equals(st)) {
            st = "ATK";
        }
        String normOp = "SET".equalsIgnoreCase(op) ? "SET" : "ADD";
        String timing = (tickTiming == null || tickTiming.isBlank()) ? "" : tickTiming.toUpperCase();
        if (timing.isEmpty()) {
            if ("DEF".equals(st) && "ADD".equals(normOp) && value > 0) {
                timing = PvpStatusRegistry.TICK_TURN_START;
            } else {
                timing = PvpStatusRegistry.TICK_TURN_END;
            }
        }
        StatModifier mod = new StatModifier("M_" + (nextModUid++), st, normOp, value, turns, timing, source);
        statModifiers.add(mod);
        return mod;
    }

    public int removeStatModifiersBySource(String source) {
        if (source == null || source.isEmpty() || statModifiers.isEmpty()) {
            return 0;
        }
        int before = statModifiers.size();
        statModifiers.removeIf(m -> source.equals(m.source));
        return before - statModifiers.size();
    }

    public int removeStatModifiersBySourcePrefix(String prefix) {
        if (prefix == null || prefix.isEmpty() || statModifiers.isEmpty()) {
            return 0;
        }
        int before = statModifiers.size();
        statModifiers.removeIf(m -> m.source != null && m.source.startsWith(prefix));
        return before - statModifiers.size();
    }

    public void tickStatModifiers(String timing) {
        if (statModifiers.isEmpty()) {
            return;
        }
        String normTiming = timing != null ? timing.toUpperCase() : PvpStatusRegistry.TICK_TURN_END;
        var it = statModifiers.iterator();
        while (it.hasNext()) {
            StatModifier m = it.next();
            if (m.turns < 0) {
                continue;
            }
            if (normTiming.equalsIgnoreCase(m.tickTiming)) {
                m.turns -= 1;
                if (m.turns <= 0) {
                    it.remove();
                }
            }
        }
    }

    public boolean hasStatus(String statusType) {
        if (statusType == null) return false;
        for (StatusEffect s : statuses) {
            if (s.type.equalsIgnoreCase(statusType)) {
                return true;
            }
        }
        return false;
    }

    public boolean removeStatus(String statusType) {
        if (statusType == null || statusType.isEmpty() || statuses.isEmpty()) {
            return false;
        }
        return statuses.removeIf(s -> s.type.equalsIgnoreCase(statusType));
    }

    public StatusEffect getStatusEntry(String statusType) {
        if (statusType == null) return null;
        for (StatusEffect s : statuses) {
            if (s.type.equalsIgnoreCase(statusType)) {
                return s;
            }
        }
        return null;
    }

    public int getStatusValue(String statusType, int fallback) {
        StatusEffect entry = getStatusEntry(statusType);
        if (entry == null) {
            return fallback;
        }
        return entry.value > 0 ? entry.value : fallback;
    }

    public boolean hasStatusTag(String tag) {
        for (StatusEffect s : statuses) {
            if (PvpStatusRegistry.hasTag(s.type, tag)) {
                return true;
            }
        }
        return false;
    }

    public boolean isBlocked(String action) {
        for (StatusEffect s : statuses) {
            if (PvpStatusRegistry.blocksAction(s.type, action)) {
                return true;
            }
        }
        return false;
    }

    public boolean isImmuneTo(String statusType) {
        if (isBlocked(PvpStatusRegistry.BLOCK_PASSIVE)) {
            return false;
        }
        if (statusType == null) {
            return false;
        }
        String norm = statusType.toUpperCase(java.util.Locale.ROOT);
        return switch (def.getPassiveCode()) {
            case "TOUGH_HUSK" -> "BURN".equals(norm);
            case "BLAZING_AURA", "VENOM_SKIN" -> "POISON".equals(norm);
            case "PYRO_SCALE" -> "BURN".equals(norm) || "POISON".equals(norm);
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
        map.put("effectiveDefense", getEffectiveDefense());
        map.put("tempAtkBonusThisTurn", tempAtkBonusThisTurn);
        map.put("shield", shield);
        map.put("summonedThisTurn", summonedThisTurn);
        map.put("summonedByTribute", summonedByTribute);
        map.put("hasAttackedThisTurn", hasAttackedThisTurn);
        map.put("skillUsedThisTurn", skillUsedThisTurn);
        map.put("skillCooldownLeft", skillCooldownLeft);
        map.put("skillUsedInMatch", skillUsedInMatch);
        map.put("statuses", statuses.stream().map(StatusEffect::toMap).toList());
        map.put("statModifiers", statModifiers.stream().map(StatModifier::toMap).toList());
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
    public List<StatModifier> getStatModifiers() { return statModifiers; }
    public boolean isSummonedThisTurn() { return summonedThisTurn; }
    public void setSummonedThisTurn(boolean summonedThisTurn) { this.summonedThisTurn = summonedThisTurn; }
    public boolean isSummonedByTribute() { return summonedByTribute; }
    public void setSummonedByTribute(boolean summonedByTribute) { this.summonedByTribute = summonedByTribute; }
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
