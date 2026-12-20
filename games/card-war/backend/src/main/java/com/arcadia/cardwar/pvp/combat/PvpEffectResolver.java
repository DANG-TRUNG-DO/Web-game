package com.arcadia.cardwar.pvp.combat;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

public final class PvpEffectResolver {

    private PvpEffectResolver() {}

    public record DamageResult(int finalDamage, int shieldAbsorbed, int hpDamage, boolean died, boolean immune, String immuneType) {
        public DamageResult(int finalDamage, int shieldAbsorbed, int hpDamage, boolean died) {
            this(finalDamage, shieldAbsorbed, hpDamage, died, false, "");
        }
    }

    public record StatusApplyResult(boolean applied, boolean immune) {}

    public record StatusTickEvent(String statusType, int hpDamage, int shieldAbsorbed, boolean died) {}

    public static int calculateDamage(int rawDamage, PvpCreatureInstance target, boolean armorPierce) {
        if (rawDamage <= 0) return 0;
        if (armorPierce) return rawDamage;
        return Math.max(1, rawDamage - target.getDefense());
    }

    public static DamageResult applyDamage(PvpCreatureInstance target, int rawDamage, boolean armorPierce) {
        if (target == null || !target.isAlive() || rawDamage <= 0) {
            return new DamageResult(0, 0, 0, false);
        }
        if (consumeDamageImmune(target)) {
            return new DamageResult(0, 0, 0, false, true, "DAMAGE_IMMUNE");
        }
        int effective = calculateDamage(rawDamage, target, armorPierce);
        int shieldAbsorbed = Math.min(target.getShield(), effective);
        target.setShield(target.getShield() - shieldAbsorbed);
        int remaining = effective - shieldAbsorbed;
        int hpDamage = Math.min(target.getHp(), remaining);
        target.setHp(Math.max(0, target.getHp() - remaining));
        boolean died = target.getHp() == 0;
        if (died) {
            target.setShield(0);
            target.getStatuses().clear();
        }
        return new DamageResult(effective, shieldAbsorbed, hpDamage, died);
    }

    public static boolean consumeDamageImmune(PvpCreatureInstance target) {
        return consumeChargedStatus(target, "DAMAGE_IMMUNE");
    }

    public static boolean consumeSpellImmune(PvpCreatureInstance target) {
        return consumeChargedStatus(target, "SPELL_IMMUNE");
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

    public static StatusApplyResult applyStatus(PvpCreatureInstance target, String statusType, int turns, int value) {
        return applyStatus(target, statusType, turns, value, 0);
    }

    public static StatusApplyResult applyStatus(PvpCreatureInstance target, String statusType, int turns, int value, int charges) {
        if (target == null || !target.isAlive() || statusType == null || statusType.isBlank() || (turns <= 0 && charges <= 0)) {
            return new StatusApplyResult(false, false);
        }
        if (target.isImmuneTo(statusType)) {
            return new StatusApplyResult(false, true);
        }
        for (PvpCreatureInstance.StatusEffect s : target.getStatuses()) {
            if (s.type.equals(statusType)) {
                s.turns = Math.max(s.turns, turns);
                s.value = Math.max(s.value, value);
                s.charges = Math.max(s.charges, charges);
                return new StatusApplyResult(true, false);
            }
        }
        target.getStatuses().add(new PvpCreatureInstance.StatusEffect(statusType, turns, value, charges));
        return new StatusApplyResult(true, false);
    }

    public static List<StatusTickEvent> tickStatuses(PvpCreatureInstance target) {
        List<StatusTickEvent> events = new ArrayList<>();
        if (target == null || !target.isAlive() || target.getStatuses().isEmpty()) {
            return events;
        }
        Iterator<PvpCreatureInstance.StatusEffect> it = target.getStatuses().iterator();
        while (it.hasNext() && target.isAlive()) {
            PvpCreatureInstance.StatusEffect s = it.next();
            if (("BURN".equals(s.type) || "POISON".equals(s.type)) && s.value > 0) {
                DamageResult res = applyDamage(target, s.value, true);
                if (!res.immune()) {
                    events.add(new StatusTickEvent(s.type, res.hpDamage(), res.shieldAbsorbed(), res.died()));
                }
            }
            // SKILL_LOCK ticks at END of the locked unit's turn so it actually blocks their skill step
            if ("SKILL_LOCK".equals(s.type)) {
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
        return events;
    }

    public static void tickEndOfTurnStatuses(PvpCreatureInstance target) {
        if (target == null || !target.isAlive() || target.getStatuses().isEmpty()) {
            return;
        }
        Iterator<PvpCreatureInstance.StatusEffect> it = target.getStatuses().iterator();
        while (it.hasNext()) {
            PvpCreatureInstance.StatusEffect s = it.next();
            if ("SKILL_LOCK".equals(s.type)) {
                s.turns -= 1;
                if (s.turns <= 0) {
                    it.remove();
                }
            }
        }
    }
}
