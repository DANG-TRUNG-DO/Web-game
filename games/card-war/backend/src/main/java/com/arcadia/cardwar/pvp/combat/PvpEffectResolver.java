package com.arcadia.cardwar.pvp.combat;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

public final class PvpEffectResolver {

    private PvpEffectResolver() {}

    public record DamageResult(int finalDamage, int shieldAbsorbed, int hpDamage, boolean died) {}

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

    public static int applyHeal(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount <= 0) return 0;
        int before = target.getHp();
        target.setHp(Math.min(target.getMaxHp(), before + amount));
        return target.getHp() - before;
    }

    public static int applyShield(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount <= 0) return 0;
        target.setShield(target.getShield() + amount);
        return amount;
    }

    public static int applyAtkBuff(PvpCreatureInstance target, int amount) {
        if (target == null || !target.isAlive() || amount == 0) return 0;
        target.setAtk(Math.max(1, target.getAtk() + amount));
        return amount;
    }

    public static StatusApplyResult applyStatus(PvpCreatureInstance target, String statusType, int turns, int value) {
        if (target == null || !target.isAlive() || statusType == null || statusType.isBlank() || turns <= 0) {
            return new StatusApplyResult(false, false);
        }
        if (target.isImmuneTo(statusType)) {
            return new StatusApplyResult(false, true);
        }
        for (PvpCreatureInstance.StatusEffect s : target.getStatuses()) {
            if (s.type.equals(statusType)) {
                s.turns = Math.max(s.turns, turns);
                s.value = Math.max(s.value, value);
                return new StatusApplyResult(true, false);
            }
        }
        target.getStatuses().add(new PvpCreatureInstance.StatusEffect(statusType, turns, value));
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
                events.add(new StatusTickEvent(s.type, res.hpDamage(), res.shieldAbsorbed(), res.died()));
            }
            s.turns -= 1;
            if (s.turns <= 0 || !target.isAlive()) {
                it.remove();
            }
        }
        return events;
    }
}
