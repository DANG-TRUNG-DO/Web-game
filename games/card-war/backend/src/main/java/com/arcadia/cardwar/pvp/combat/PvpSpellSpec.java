package com.arcadia.cardwar.pvp.combat;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Canonical Spell Engine v2 specification & v1->v2 backward-compatible normalizer.
 * Mirrors games/card-war/client/scripts/core/spell_spec.gd.
 */
public final class PvpSpellSpec {

    public static final int SCHEMA_VERSION = 2;
    public static final int MAX_STEPS = 4;
    public static final int MAX_TARGET_SLOTS = 2;

    public static final String CATEGORY_INSTANT = "INSTANT";

    public static final String ROLE_EFFECT = "EFFECT";
    public static final String ROLE_COST = "COST";

    public static final String RUN_ALWAYS = "ALWAYS";
    public static final String RUN_ON_HIT = "ON_HIT";
    public static final String RUN_ON_KILL = "ON_KILL";

    public static final Set<String> VFX_STYLES = Set.of(
            "ARCANE", "FIRE", "POISON", "LIGHTNING", "HOLY", "SHADOW", "ICE"
    );

    public static final Set<String> CAST_CONDITION_TYPES = Set.of(
            "NONE", "FROM_TURN", "MIN_ALLIES", "HAS_FACTION", "HERO_HP_BELOW_PCT"
    );

    public static final Set<String> SLOT_FILTERS = Set.of(
            "ENEMY_CREATURE", "ALLY_CREATURE", "ANY_CREATURE",
            "ENEMY_LAND", "ALLY_LAND", "ANY_LAND"
    );

    public static final Set<String> COST_EFFECT_TYPES = Set.of(
            "PAY_HERO_HP", "SACRIFICE_ALLY"
    );

    public static final Set<String> MAIN_EFFECT_TYPES = Set.of(
            "DAMAGE", "DAMAGE_HERO", "EXECUTE", "HEAL", "HEAL_HERO",
            "STAT_BUFF", "STAT_DEBUFF", "APPLY_STATUS", "CLEANSE", "DISPEL",
            "MODIFY_COOLDOWN", "BOUNCE", "DRAW",
            "APPLY_LAND_STATUS", "CLEAR_LAND_STATUS", "SWAP_LAND",
            "REVIVE", "REVEAL_ZONE", "PEEK_AND_DISCARD", "SEARCH_DECK"
    );

    public static final Set<String> TARGET_MODES = Set.of(
            "T0", "T1", "ADJACENT_TO_T0",
            "ALL_ENEMIES", "ALL_ALLIES", "ALL_CREATURES",
            "FACTION_ALLIES", "FACTION_ENEMIES",
            "LOWEST_HP_ALLY", "LOWEST_ATK_ALLY", "LOWEST_DEF_ALLY", "HIGHEST_ATK_ALLY",
            "LOWEST_HP_ENEMY", "HIGHEST_ATK_ENEMY", "LOWEST_DEF_ENEMY",
            "ENEMY_HERO", "SELF_HERO", "SELF_PLAYER",
            "ALL_ENEMY_LANDS", "ALL_ALLY_LANDS", "ALL_LANDS"
    );

    private PvpSpellSpec() {}

    public static String normalizeFaction(String raw) {
        if (raw == null) return "";
        String s = raw.trim().toUpperCase(Locale.ROOT);
        return switch (s) {
            case "NGÔ", "CORN" -> "CORN";
            case "LỬA", "FLAME" -> "FLAME";
            case "ĐẦM LẦY", "SWAMP" -> "SWAMP";
            case "ĐỒNG BẰNG", "PLAINS" -> "PLAINS";
            case "NƯỚC", "WATER" -> "WATER";
            case "KẸO", "CANDY" -> "CANDY";
            default -> s;
        };
    }

    public static String factionLabel(String raw) {
        return switch (normalizeFaction(raw)) {
            case "CORN" -> "NGÔ";
            case "FLAME" -> "LỬA";
            case "SWAMP" -> "ĐẦM LẦY";
            case "PLAINS" -> "ĐỒNG BẰNG";
            case "WATER" -> "NƯỚC";
            case "CANDY" -> "KẸO";
            default -> raw == null ? "" : raw.trim();
        };
    }

    public static boolean isLandSlotFilter(String filter) {
        if (filter == null) return false;
        String norm = filter.trim().toUpperCase(Locale.ROOT);
        return "ENEMY_LAND".equals(norm) || "ALLY_LAND".equals(norm) || "ANY_LAND".equals(norm);
    }

    public static String slotFilterLabel(String filter) {
        if (filter == null) return "1 Mục Tiêu";
        return switch (filter.trim().toUpperCase(Locale.ROOT)) {
            case "ENEMY_CREATURE" -> "1 Quái Địch";
            case "ALLY_CREATURE" -> "1 Đồng Minh";
            case "ANY_CREATURE" -> "1 Quái Bất Kỳ";
            case "ENEMY_LAND" -> "1 Ô Đất Địch";
            case "ALLY_LAND" -> "1 Ô Đất Ta";
            case "ANY_LAND" -> "1 Ô Đất Bất Kỳ";
            default -> "1 Mục Tiêu";
        };
    }

    public static boolean isStepHostile(Map<String, Object> step) {
        String role = upper(step.get("role"), ROLE_EFFECT);
        if (ROLE_COST.equals(role)) {
            return false;
        }
        String effType = upper(step.get("effectType"), "");
        return switch (effType) {
            case "DAMAGE", "EXECUTE", "STAT_DEBUFF", "BOUNCE" -> true;
            case "APPLY_STATUS" -> {
                String st = upper(step.get("status"), "");
                yield !st.isEmpty() && PvpStatusRegistry.isDebuff(st);
            }
            case "MODIFY_COOLDOWN" -> {
                String mode = upper(step.get("mode"), "DELTA");
                yield "DELTA".equals(mode) && asInt(step.get("delta")) > 0;
            }
            // DISPEL and land spells intentionally bypass creature SPELL_IMMUNE.
            default -> false;
        };
    }

    private static boolean isStepOffensiveForInference(Map<String, Object> step) {
        if (isStepHostile(step)) {
            return true;
        }
        String effType = upper(step.get("effectType"), "");
        if ("DAMAGE_HERO".equals(effType)) {
            return true;
        }
        if ("APPLY_LAND_STATUS".equals(effType)) {
            String lst = upper(step.get("landStatus"), PvpLandState.LAND_HAZARD);
            return PvpLandState.LAND_SEAL.equals(lst) || PvpLandState.LAND_HAZARD.equals(lst)
                    || (PvpStatusRegistry.isElemental(lst) && PvpStatusRegistry.isDebuff(lst));
        }
        if ("CLEAR_LAND_STATUS".equals(effType)) {
            String cls = upper(step.get("landStatus"), "");
            return "BUFF".equals(cls) || PvpLandState.LAND_BLESSING.equals(cls);
        }
        return false;
    }

    public static boolean isOffensive(Map<String, Object> spec) {
        if (spec == null || !(spec.get("steps") instanceof List<?> steps)) {
            return false;
        }
        for (Object item : steps) {
            if (item instanceof Map<?, ?> rawStep) {
                @SuppressWarnings("unchecked")
                Map<String, Object> st = (Map<String, Object>) rawStep;
                if (isStepOffensiveForInference(st)) {
                    return true;
                }
            }
        }
        return false;
    }

    public static Map<String, Object> normalize(Map<String, Object> rawEffect, int cardPower) {
        Map<String, Object> eff = rawEffect != null ? rawEffect : Map.of();
        int schemaVer = eff.containsKey("schemaVersion") ? asInt(eff.get("schemaVersion")) : 1;
        Object rawStepsObj = eff.get("steps");
        if (schemaVer >= 2 && rawStepsObj instanceof List<?> rawSteps && !rawSteps.isEmpty()) {
            return normalizeV2(eff, rawSteps);
        }
        return normalizeV1(eff, cardPower);
    }

    private static Map<String, Object> normalizeV2(Map<String, Object> eff, List<?> rawSteps) {
        String category = upper(eff.get("category"), CATEGORY_INSTANT);
        if (category.isEmpty()) category = CATEGORY_INSTANT;

        String vfxStyle = upper(eff.get("vfxStyle"), "ARCANE");
        if (!VFX_STYLES.contains(vfxStyle)) vfxStyle = "ARCANE";

        Map<String, Object> condMap = new LinkedHashMap<>();
        if (eff.get("castCondition") instanceof Map<?, ?> rawCond) {
            String ct = upper(rawCond.get("type"), "NONE");
            if (!CAST_CONDITION_TYPES.contains(ct)) ct = "NONE";
            condMap.put("type", ct);
            condMap.put("value", asInt(rawCond.get("value")));
            condMap.put("faction", normalizeFaction(str(rawCond.get("faction"))));
        } else {
            condMap.put("type", "NONE");
            condMap.put("value", 0);
            condMap.put("faction", "");
        }

        List<Map<String, Object>> costSteps = new ArrayList<>();
        List<Map<String, Object>> effectSteps = new ArrayList<>();
        int totalParsed = 0;
        for (Object item : rawSteps) {
            if (!(item instanceof Map<?, ?> rawStep)) continue;
            if (totalParsed >= MAX_STEPS) break;
            Map<String, Object> normStep = normalizeStep(rawStep);
            if (ROLE_COST.equals(normStep.get("role"))) {
                costSteps.add(normStep);
            } else {
                effectSteps.add(normStep);
            }
            totalParsed++;
        }
        List<Map<String, Object>> steps = new ArrayList<>(totalParsed);
        steps.addAll(costSteps);
        steps.addAll(effectSteps);

        List<Map<String, Object>> targetSlots = new ArrayList<>();
        java.util.Set<String> seenSlotIds = new java.util.HashSet<>();
        if (eff.get("targetSlots") instanceof List<?> rawSlots) {
            for (Object sItem : rawSlots) {
                if (!(sItem instanceof Map<?, ?> sd)) continue;
                if (targetSlots.size() >= MAX_TARGET_SLOTS) break;
                String sid = upper(sd.get("id"), "T" + targetSlots.size());
                if (!"T0".equals(sid) && !"T1".equals(sid)) {
                    sid = "T" + targetSlots.size();
                }
                if (seenSlotIds.contains(sid)) {
                    String alt = "T0".equals(sid) ? "T1" : "T0";
                    if (seenSlotIds.contains(alt)) continue;
                    sid = alt;
                }
                seenSlotIds.add(sid);
                String flt = upper(sd.get("filter"), "ENEMY_CREATURE");
                if (!SLOT_FILTERS.contains(flt)) flt = "ENEMY_CREATURE";
                String lbl = str(sd.get("label")).trim();
                if (lbl.isEmpty()) lbl = slotFilterLabel(flt);

                Map<String, Object> slot = new LinkedHashMap<>();
                slot.put("id", sid);
                slot.put("filter", flt);
                slot.put("label", lbl);
                slot.put("distinct", asBool(sd.get("distinct")));
                targetSlots.add(slot);
            }
        }

        if (targetSlots.isEmpty()) {
            boolean hasSwap = false;
            boolean usesT0 = false;
            boolean usesT1 = false;
            boolean t0Hostile = false;
            boolean t1Hostile = false;
            boolean t0LandOnly = true;
            boolean t1LandOnly = true;
            boolean t0LandHostile = false;
            boolean t1LandHostile = false;
            for (Map<String, Object> st : steps) {
                String effT = str(st.get("effectType"));
                if ("SWAP_LAND".equals(effT)) hasSwap = true;
                boolean isLandStep = "APPLY_LAND_STATUS".equals(effT) || "CLEAR_LAND_STATUS".equals(effT);
                boolean landHost = isStepOffensiveForInference(st);
                String tm = str(st.get("targetMode"));
                boolean host = isStepHostile(st) || "DISPEL".equals(effT);
                if ("T0".equals(tm) || "ADJACENT_TO_T0".equals(tm)) {
                    usesT0 = true;
                    if (host) t0Hostile = true;
                    if (isLandStep) {
                        if (landHost) t0LandHostile = true;
                    } else {
                        t0LandOnly = false;
                    }
                } else if ("T1".equals(tm)) {
                    usesT1 = true;
                    if (host) t1Hostile = true;
                    if (isLandStep) {
                        if (landHost) t1LandHostile = true;
                    } else {
                        t1LandOnly = false;
                    }
                }
            }
            if (hasSwap) {
                targetSlots.add(slotEntry("T0", "ALLY_LAND", slotFilterLabel("ALLY_LAND"), false));
                targetSlots.add(slotEntry("T1", "ALLY_LAND", slotFilterLabel("ALLY_LAND"), true));
            } else {
                if (usesT0) {
                    String f0 = t0LandOnly
                            ? (t0LandHostile ? "ENEMY_LAND" : "ALLY_LAND")
                            : (t0Hostile ? "ENEMY_CREATURE" : "ALLY_CREATURE");
                    targetSlots.add(slotEntry("T0", f0, slotFilterLabel(f0), false));
                }
                if (usesT1) {
                    String f1 = t1LandOnly
                            ? (t1LandHostile ? "ENEMY_LAND" : "ALLY_LAND")
                            : (t1Hostile ? "ENEMY_CREATURE" : "ALLY_CREATURE");
                    targetSlots.add(slotEntry("T1", f1, slotFilterLabel(f1), false));
                }
            }
        }

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("schemaVersion", SCHEMA_VERSION);
        out.put("category", category);
        out.put("vfxStyle", vfxStyle);
        out.put("castCondition", condMap);
        out.put("targetSlots", targetSlots);
        out.put("steps", steps);
        return out;
    }

    private static Map<String, Object> normalizeStep(Map<?, ?> raw) {
        String role = upper(raw.get("role"), ROLE_EFFECT);
        if (!ROLE_COST.equals(role)) role = ROLE_EFFECT;
        String runIf = upper(raw.get("runIf"), RUN_ALWAYS);
        if (ROLE_COST.equals(role) || (!RUN_ON_HIT.equals(runIf) && !RUN_ON_KILL.equals(runIf))) {
            runIf = RUN_ALWAYS;
        }
        String effType = upper(raw.get("effectType"), "");
        String targetMode = upper(raw.get("targetMode"), "");
        if (targetMode.isEmpty()) targetMode = defaultTargetForEffect(effType);

        Map<String, Object> step = new LinkedHashMap<>();
        step.put("role", role);
        step.put("runIf", runIf);
        step.put("effectType", effType);
        step.put("targetMode", targetMode);

        if (raw.containsKey("amount")) step.put("amount", asInt(raw.get("amount")));
        if (raw.containsKey("armorPierce")) step.put("armorPierce", asBool(raw.get("armorPierce")));
        if (raw.containsKey("thresholdPct")) step.put("thresholdPct", asInt(raw.get("thresholdPct")));
        if (raw.containsKey("fallbackDamage")) step.put("fallbackDamage", asInt(raw.get("fallbackDamage")));
        if (raw.containsKey("stat")) step.put("stat", upper(raw.get("stat"), "ATK"));
        if (raw.containsKey("op")) step.put("op", upper(raw.get("op"), "ADD"));
        if (raw.containsKey("turns")) step.put("turns", asInt(raw.get("turns")));
        if (raw.containsKey("status")) step.put("status", upper(raw.get("status"), ""));
        if ("APPLY_LAND_STATUS".equals(effType)) {
            String lst = upper(raw.get("landStatus"), PvpLandState.LAND_HAZARD);
            if (!PvpLandState.isValidStatus(lst)) lst = PvpLandState.LAND_HAZARD;
            step.put("landStatus", lst);
        } else if ("CLEAR_LAND_STATUS".equals(effType)) {
            String cls = upper(raw.get("landStatus"), "");
            if (!cls.isEmpty() && !"DEBUFF".equals(cls) && !"BUFF".equals(cls) && !"ELEMENTAL".equals(cls) && !PvpLandState.isValidStatus(cls)) {
                cls = "";
            }
            step.put("landStatus", cls);
        } else if (raw.containsKey("landStatus")) {
            step.put("landStatus", upper(raw.get("landStatus"), ""));
        }
        if (raw.containsKey("value")) step.put("value", asInt(raw.get("value")));
        if (raw.containsKey("charges")) step.put("charges", asInt(raw.get("charges")));
        if (raw.containsKey("tag")) step.put("tag", upper(raw.get("tag"), ""));
        if (raw.containsKey("maxRemove")) step.put("maxRemove", asInt(raw.get("maxRemove")));
        if (raw.containsKey("mode")) step.put("mode", upper(raw.get("mode"), "DELTA"));
        if (raw.containsKey("delta")) step.put("delta", asInt(raw.get("delta")));
        if (raw.containsKey("restoreOncePerMatch")) step.put("restoreOncePerMatch", asBool(raw.get("restoreOncePerMatch")));
        if (raw.containsKey("faction")) step.put("faction", normalizeFaction(str(raw.get("faction"))));
        if ("REVIVE".equals(effType)) {
            String pool = upper(raw.get("revivePool"), "SELF");
            if (!"ENEMY".equals(pool) && !"ANY".equals(pool)) pool = "SELF";
            step.put("revivePool", pool);
            int rawPct = asInt(raw.get("hpPct"));
            step.put("hpPct", Math.max(1, Math.min(100, rawPct > 0 ? rawPct : 100)));
            step.put("atkBonus", asInt(raw.get("atkBonus")));
            step.put("defBonus", asInt(raw.get("defBonus")));
        }
        return step;
    }

    private static String defaultTargetForEffect(String effType) {
        return switch (effType) {
            case "DRAW", "REVIVE", "REVEAL_ZONE", "PEEK_AND_DISCARD", "SEARCH_DECK" -> "SELF_PLAYER";
            case "PAY_HERO_HP", "HEAL_HERO" -> "SELF_HERO";
            case "DAMAGE_HERO" -> "ENEMY_HERO";
            default -> "T0";
        };
    }

    private static Map<String, Object> normalizeV1(Map<String, Object> eff, int cardPower) {
        String rawTarget = upper(eff.get("target"), "SINGLE_ENEMY");
        List<Map<String, Object>> targetSlots = new ArrayList<>();
        String stepTarget;
        switch (rawTarget) {
            case "SINGLE_ENEMY" -> {
                targetSlots.add(slotEntry("T0", "ENEMY_CREATURE", "1 Quái Địch", false));
                stepTarget = "T0";
            }
            case "SINGLE_ALLY" -> {
                targetSlots.add(slotEntry("T0", "ALLY_CREATURE", "1 Đồng Minh", false));
                stepTarget = "T0";
            }
            case "ALL_ENEMIES" -> stepTarget = "ALL_ENEMIES";
            case "ALL_ALLIES" -> stepTarget = "ALL_ALLIES";
            case "NONE", "" -> stepTarget = "SELF_PLAYER";
            default -> stepTarget = rawTarget;
        }

        String statusType = upper(eff.get("status"), "");
        int statusTurns = asInt(eff.get("status_turns"));
        int statusValue = asInt(eff.get("status_value"));
        boolean armorPierce = asBool(eff.get("armor_pierce"));
        int healAmt = asInt(eff.get("heal"));
        int maxHpBuff = asInt(eff.get("max_hp_buff")) + asInt(eff.get("shield"));
        int atkBuff = asInt(eff.get("atk_buff"));
        int drawAmt = asInt(eff.get("draw"));

        List<Map<String, Object>> steps = new ArrayList<>();
        if (cardPower > 0) {
            Map<String, Object> dmg = new LinkedHashMap<>();
            dmg.put("role", ROLE_EFFECT);
            dmg.put("runIf", RUN_ALWAYS);
            dmg.put("effectType", "DAMAGE");
            dmg.put("targetMode", stepTarget);
            dmg.put("amount", cardPower);
            dmg.put("armorPierce", armorPierce);
            steps.add(dmg);
            if (!statusType.isEmpty()) {
                steps.add(statusStep(stepTarget, statusType, statusTurns, statusValue));
            }
        } else {
            if (maxHpBuff > 0) {
                Map<String, Object> mhb = new LinkedHashMap<>();
                mhb.put("role", ROLE_EFFECT);
                mhb.put("runIf", RUN_ALWAYS);
                mhb.put("effectType", "STAT_BUFF");
                mhb.put("targetMode", stepTarget);
                mhb.put("stat", "MAX_HP");
                mhb.put("amount", maxHpBuff);
                mhb.put("turns", 0);
                steps.add(mhb);
            }
            if (healAmt > 0) {
                Map<String, Object> h = new LinkedHashMap<>();
                h.put("role", ROLE_EFFECT);
                h.put("runIf", RUN_ALWAYS);
                h.put("effectType", "HEAL");
                h.put("targetMode", stepTarget);
                h.put("amount", healAmt);
                steps.add(h);
            }
            if (atkBuff > 0) {
                Map<String, Object> ab = new LinkedHashMap<>();
                ab.put("role", ROLE_EFFECT);
                ab.put("runIf", RUN_ALWAYS);
                ab.put("effectType", "STAT_BUFF");
                ab.put("targetMode", stepTarget);
                ab.put("stat", "ATK");
                ab.put("amount", atkBuff);
                ab.put("turns", 0);
                steps.add(ab);
            } else if (atkBuff < 0) {
                Map<String, Object> ad = new LinkedHashMap<>();
                ad.put("role", ROLE_EFFECT);
                ad.put("runIf", RUN_ALWAYS);
                ad.put("effectType", "STAT_DEBUFF");
                ad.put("targetMode", stepTarget);
                ad.put("stat", "ATK");
                ad.put("op", "ADD");
                ad.put("amount", Math.abs(atkBuff));
                ad.put("turns", 0);
                steps.add(ad);
            }
            if (!statusType.isEmpty()) {
                steps.add(statusStep(stepTarget, statusType, statusTurns, statusValue));
            }
        }

        if (drawAmt > 0) {
            Map<String, Object> dr = new LinkedHashMap<>();
            dr.put("role", ROLE_EFFECT);
            dr.put("runIf", RUN_ALWAYS);
            dr.put("effectType", "DRAW");
            dr.put("targetMode", "SELF_PLAYER");
            dr.put("amount", drawAmt);
            steps.add(dr);
        }

        String vfx = "ARCANE";
        if (PvpStatusRegistry.BURN.equals(statusType)) {
            vfx = "FIRE";
        } else if (PvpStatusRegistry.POISON.equals(statusType)) {
            vfx = "POISON";
        } else if (cardPower <= 0 && (healAmt > 0 || maxHpBuff > 0 || atkBuff > 0)) {
            vfx = "HOLY";
        }

        Map<String, Object> cond = new LinkedHashMap<>();
        cond.put("type", "NONE");
        cond.put("value", 0);
        cond.put("faction", "");

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("schemaVersion", SCHEMA_VERSION);
        out.put("category", CATEGORY_INSTANT);
        out.put("vfxStyle", vfx);
        out.put("castCondition", cond);
        out.put("targetSlots", targetSlots);
        out.put("steps", steps);
        return out;
    }

    private static Map<String, Object> statusStep(String targetMode, String statusType, int turns, int value) {
        Map<String, Object> st = new LinkedHashMap<>();
        st.put("role", ROLE_EFFECT);
        st.put("runIf", RUN_ALWAYS);
        st.put("effectType", "APPLY_STATUS");
        st.put("targetMode", targetMode);
        st.put("status", statusType);
        st.put("turns", turns);
        st.put("value", value);
        st.put("charges", 0);
        return st;
    }

    private static Map<String, Object> slotEntry(String id, String filter, String label, boolean distinct) {
        Map<String, Object> slot = new LinkedHashMap<>();
        slot.put("id", id);
        slot.put("filter", filter);
        slot.put("label", label);
        slot.put("distinct", distinct);
        return slot;
    }

    private static String str(Object o) {
        return o == null ? "" : String.valueOf(o);
    }

    private static String upper(Object o, String fallback) {
        String s = str(o).trim();
        return s.isEmpty() ? fallback : s.toUpperCase(Locale.ROOT);
    }

    private static int asInt(Object o) {
        return o instanceof Number n ? n.intValue() : 0;
    }

    private static boolean asBool(Object o) {
        return Boolean.TRUE.equals(o);
    }
}
