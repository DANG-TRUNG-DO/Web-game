package com.arcadia.cardwar.pvp.combat;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;

public final class PvpEffectResolver {

    public static final String CHANNEL_COMBAT_ATTACK = "COMBAT_ATTACK";
    public static final String CHANNEL_ACTIVE_SKILL = "ACTIVE_SKILL";
    public static final String CHANNEL_SPELL = "SPELL";
    public static final String CHANNEL_STATUS_DOT = "STATUS_DOT";
    public static final String CHANNEL_LAND_HAZARD = "LAND_HAZARD";
    public static final String CHANNEL_REACTION = "REACTION";

    private PvpEffectResolver() {}

    public record DamageResult(
            int finalDamage,
            int shieldAbsorbed,
            int hpDamage,
            boolean died,
            boolean immune,
            String immuneType,
            boolean wasSilenced
    ) {
        public DamageResult(int finalDamage, int shieldAbsorbed, int hpDamage, boolean died) {
            this(finalDamage, shieldAbsorbed, hpDamage, died, false, "", false);
        }

        public DamageResult(int finalDamage, int shieldAbsorbed, int hpDamage, boolean died, boolean immune, String immuneType) {
            this(finalDamage, shieldAbsorbed, hpDamage, died, immune, immuneType, false);
        }
    }

    public record StatusApplyResult(boolean applied, boolean immune) {}

    public record StatusTickEvent(
            String kind,
            String statusType,
            int hpDamage,
            int shieldAbsorbed,
            int healAmount,
            boolean died,
            boolean wasSilenced
    ) {
        public StatusTickEvent(String statusType, int hpDamage, int shieldAbsorbed, boolean died) {
            this("DAMAGE", statusType, hpDamage, shieldAbsorbed, 0, died, false);
        }
    }

    public static String normalizeChannel(String channel) {
        if (channel == null) {
            return CHANNEL_COMBAT_ATTACK;
        }
        String ch = channel.trim().toUpperCase(Locale.ROOT);
        return switch (ch) {
            case "", "ATTACK" -> CHANNEL_COMBAT_ATTACK;
            case "SKILL" -> CHANNEL_ACTIVE_SKILL;
            case "BURN", "POISON", "SHOCK" -> CHANNEL_STATUS_DOT;
            default -> ch;
        };
    }

    public static boolean channelTriggersDamageImmune(String channel) {
        String ch = normalizeChannel(channel);
        return CHANNEL_COMBAT_ATTACK.equals(ch)
                || CHANNEL_ACTIVE_SKILL.equals(ch)
                || CHANNEL_SPELL.equals(ch);
    }

    public static int calculateDamage(int rawDamage, PvpCreatureInstance target, boolean armorPierce) {
        return calculateDamage(rawDamage, target, armorPierce, CHANNEL_COMBAT_ATTACK);
    }

    public static int calculateDamage(int rawDamage, PvpCreatureInstance target, boolean armorPierce, String channel) {
        if (rawDamage <= 0) return 0;
        int base = armorPierce ? rawDamage : Math.max(1, rawDamage - target.getEffectiveDefense());
        if (CHANNEL_STATUS_DOT.equals(normalizeChannel(channel))) {
            return base;
        }
        int vulnPct = target.getStatusValue(PvpStatusRegistry.VULNERABLE, 0);
        if (vulnPct == 0 && target.hasStatus(PvpStatusRegistry.VULNERABLE)) {
            vulnPct = PvpStatusRegistry.getDefaultValue(PvpStatusRegistry.VULNERABLE);
        }
        int fortifyPct = target.getStatusValue(PvpStatusRegistry.FORTIFY, 0);
        if (fortifyPct == 0 && target.hasStatus(PvpStatusRegistry.FORTIFY)) {
            fortifyPct = PvpStatusRegistry.getDefaultValue(PvpStatusRegistry.FORTIFY);
        }
        int pct = Math.max(25, Math.min(300, 100 + vulnPct - fortifyPct));
        if (pct == 100) {
            return base;
        }
        return Math.max(1, (base * pct + 50) / 100);
    }

    public static DamageResult applyDamage(PvpCreatureInstance target, int rawDamage, boolean armorPierce) {
        return applyDamage(target, rawDamage, armorPierce, CHANNEL_COMBAT_ATTACK);
    }

    public static DamageResult applyDamage(PvpCreatureInstance target, int rawDamage, boolean armorPierce, String channel) {
        if (target == null || !target.isAlive() || rawDamage <= 0) {
            return new DamageResult(0, 0, 0, false);
        }
        String ch = normalizeChannel(channel);
        boolean wasSilenced = target.isBlocked(PvpStatusRegistry.BLOCK_PASSIVE);
        if (channelTriggersDamageImmune(ch) && consumeDamageImmune(target)) {
            return new DamageResult(0, 0, 0, false, true, PvpStatusRegistry.DAMAGE_IMMUNE, wasSilenced);
        }
        int effective = calculateDamage(rawDamage, target, armorPierce, ch);
        int shieldAbsorbed = Math.min(target.getShield(), effective);
        target.setShield(target.getShield() - shieldAbsorbed);
        int remaining = effective - shieldAbsorbed;
        int hpDamage = Math.min(target.getHp(), remaining);
        target.setHp(Math.max(0, target.getHp() - remaining));
        boolean died = target.getHp() == 0;
        if (died) {
            target.setShield(0);
            target.getStatuses().clear();
            target.getStatModifiers().clear();
        }
        return new DamageResult(effective, shieldAbsorbed, hpDamage, died, false, "", wasSilenced);
    }

    public static boolean consumeDamageImmune(PvpCreatureInstance target) {
        return consumeChargedStatus(target, PvpStatusRegistry.DAMAGE_IMMUNE);
    }

    public static boolean consumeSpellImmune(PvpCreatureInstance target) {
        return consumeChargedStatus(target, PvpStatusRegistry.SPELL_IMMUNE);
    }

    private static boolean consumeChargedStatus(PvpCreatureInstance target, String statusType) {
        if (target == null || !target.isAlive()) return false;
        Iterator<PvpCreatureInstance.StatusEffect> it = target.getStatuses().iterator();
        while (it.hasNext()) {
            PvpCreatureInstance.StatusEffect s = it.next();
            if (!statusType.equals(s.type)) continue;
            if (s.charges > 0) {
                s.charges -= 1;
                if (s.charges <= 0 && s.turns <= 0) {
                    it.remove();
                }
                return true;
            }
            if (s.turns > 0) {
                return true;
            }
        }
        return false;
    }

    public static int applyHeal(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount <= 0) return 0;
        if (target.isBlocked(PvpStatusRegistry.BLOCK_HEAL)) return 0;
        int before = target.getHp();
        target.setHp(Math.min(target.getMaxHp(), before + amount));
        return target.getHp() - before;
    }

    public static int applyMaxHpBuff(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount <= 0) return 0;
        target.setMaxHp(target.getMaxHp() + amount);
        target.setHp(Math.min(target.getMaxHp(), target.getHp() + amount));
        return amount;
    }

    public static int applyShield(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount <= 0) return 0;
        target.setShield(target.getShield() + amount);
        return amount;
    }

    public static int applyAtkBuff(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount == 0) return 0;
        int before = target.getAtk();
        target.setAtk(Math.max(1, before + amount));
        return target.getAtk() - before;
    }

    public static int applyDefBuff(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount == 0) return 0;
        int before = target.getDefense();
        target.setDefense(Math.max(0, before + amount));
        return target.getDefense() - before;
    }

    public static int applyTimedStatModifier(
            PvpCreatureInstance target,
            String stat,
            String op,
            int value,
            int turns,
            String tickTiming,
            String source
    ) {
        if (target == null || !target.isAlive()) return 0;
        String st = stat != null ? stat.toUpperCase(Locale.ROOT) : "ATK";
        int before = "DEF".equals(st) ? target.getEffectiveDefense() : target.getEffectiveAtk();
        target.addStatModifier(st, op, value, turns, tickTiming, source);
        int after = "DEF".equals(st) ? target.getEffectiveDefense() : target.getEffectiveAtk();
        return after - before;
    }

    public static List<String> cleanseStatuses(PvpCreatureInstance target, String polarity, String tagFilter, int maxRemove) {
        List<String> removed = new ArrayList<>();
        if (target == null || !target.isAlive() || target.getStatuses().isEmpty()) {
            return removed;
        }
        String normPol = polarity == null ? "" : polarity.toUpperCase(Locale.ROOT);
        String normTag = tagFilter == null ? "" : tagFilter.toUpperCase(Locale.ROOT);
        Iterator<PvpCreatureInstance.StatusEffect> it = target.getStatuses().iterator();
        while (it.hasNext()) {
            PvpCreatureInstance.StatusEffect s = it.next();
            boolean matchPol = normPol.isEmpty() || PvpStatusRegistry.getPolarity(s.type).equals(normPol);
            boolean matchTag = normTag.isEmpty() || PvpStatusRegistry.hasTag(s.type, normTag);
            boolean canRemove = maxRemove <= 0 || removed.size() < maxRemove;
            if (matchPol && matchTag && canRemove) {
                removed.add(s.type);
                it.remove();
            }
        }
        return removed;
    }

    public static List<String> cleanseDebuffs(PvpCreatureInstance target, String tagFilter, int maxRemove) {
        return cleanseStatuses(target, PvpStatusRegistry.POLARITY_DEBUFF, tagFilter, maxRemove);
    }

    public static List<String> dispelBuffs(PvpCreatureInstance target, String tagFilter, int maxRemove) {
        return cleanseStatuses(target, PvpStatusRegistry.POLARITY_BUFF, tagFilter, maxRemove);
    }

    public static StatusApplyResult applyStatus(PvpCreatureInstance target, String statusType, int turns, int value) {
        return applyStatus(target, statusType, turns, value, 0);
    }

    public static StatusApplyResult applyStatus(PvpCreatureInstance target, String statusType, int turns, int value, int charges) {
        if (target == null || !target.isAlive() || statusType == null || statusType.isBlank() || (turns <= 0 && charges <= 0)) {
            return new StatusApplyResult(false, false);
        }
        String stType = statusType.toUpperCase(Locale.ROOT);
        if (target.isImmuneTo(stType)) {
            return new StatusApplyResult(false, true);
        }
        int effVal = value;
        if (effVal <= 0) {
            int defVal = PvpStatusRegistry.getDefaultValue(stType);
            if (defVal > 0) {
                effVal = defVal;
            }
        }
        for (PvpCreatureInstance.StatusEffect s : target.getStatuses()) {
            if (s.type.equals(stType)) {
                s.turns = Math.max(s.turns, turns);
                s.value = Math.max(s.value, effVal);
                s.charges = Math.max(s.charges, charges);
                return new StatusApplyResult(true, false);
            }
        }
        target.getStatuses().add(new PvpCreatureInstance.StatusEffect(stType, turns, effVal, charges));
        return new StatusApplyResult(true, false);
    }

    public static List<StatusTickEvent> tickStatuses(PvpCreatureInstance target) {
        List<StatusTickEvent> events = new ArrayList<>();
        if (target == null || !target.isAlive()) {
            return events;
        }
        target.tickStatModifiers(PvpStatusRegistry.TICK_TURN_START);
        if (target.getStatuses().isEmpty()) {
            return events;
        }
        Iterator<PvpCreatureInstance.StatusEffect> it = target.getStatuses().iterator();
        while (it.hasNext() && target.isAlive()) {
            PvpCreatureInstance.StatusEffect s = it.next();
            if (PvpStatusRegistry.hasTag(s.type, "DOT") && s.value > 0) {
                DamageResult res = applyDamage(target, s.value, true, CHANNEL_STATUS_DOT);
                if (!res.immune()) {
                    events.add(new StatusTickEvent("DAMAGE", s.type, res.hpDamage(), res.shieldAbsorbed(), 0, res.died(), res.wasSilenced()));
                }
                if (PvpStatusRegistry.SHOCK.equals(s.type) && target.isAlive()) {
                    target.setSkillCooldownLeft(target.getSkillCooldownLeft() + 1);
                }
            } else if (PvpStatusRegistry.hasTag(s.type, "HOT") && s.value > 0) {
                int healed = applyHeal(target, s.value);
                if (healed > 0) {
                    events.add(new StatusTickEvent("HEAL", s.type, 0, 0, healed, false, false));
                }
            }
            if (!PvpStatusRegistry.TICK_TURN_START.equals(PvpStatusRegistry.getTickTiming(s.type))) {
                continue;
            }
            if (s.turns > 0) {
                s.turns -= 1;
            }
            boolean keep = (s.turns > 0) || (s.turns <= 0 && s.charges > 0);
            if (!keep || !target.isAlive()) {
                it.remove();
            }
        }
        if (!target.isAlive()) {
            target.getStatuses().clear();
            target.getStatModifiers().clear();
        }
        return events;
    }

    public static void tickEndOfTurnStatuses(PvpCreatureInstance target) {
        if (target == null || !target.isAlive()) {
            return;
        }
        target.tickStatModifiers(PvpStatusRegistry.TICK_TURN_END);
        if (target.getStatuses().isEmpty()) {
            return;
        }
        Iterator<PvpCreatureInstance.StatusEffect> it = target.getStatuses().iterator();
        while (it.hasNext()) {
            PvpCreatureInstance.StatusEffect s = it.next();
            if (PvpStatusRegistry.TICK_TURN_END.equals(PvpStatusRegistry.getTickTiming(s.type))) {
                if (s.turns > 0) {
                    s.turns -= 1;
                }
                if (s.turns <= 0 && s.charges <= 0) {
                    it.remove();
                }
            }
        }
    }
}
