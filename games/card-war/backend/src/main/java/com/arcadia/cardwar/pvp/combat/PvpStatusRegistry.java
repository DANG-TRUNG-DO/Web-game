package com.arcadia.cardwar.pvp.combat;

import java.util.Collection;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Shared metadata registry for all combat status effects.
 * Mirrors games/card-war/client/scripts/core/status_registry.gd.
 */
public final class PvpStatusRegistry {

    public static final String POLARITY_BUFF = "BUFF";
    public static final String POLARITY_DEBUFF = "DEBUFF";

    public static final String TICK_TURN_START = "TURN_START";
    public static final String TICK_TURN_END = "TURN_END";
    public static final String TICK_ON_CONSUME = "ON_CONSUME";

    public static final String BLOCK_ATTACK = "ATTACK";
    public static final String BLOCK_SKILL = "SKILL";
    public static final String BLOCK_RECALL = "RECALL";
    public static final String BLOCK_PASSIVE = "PASSIVE";
    public static final String BLOCK_HEAL = "HEAL";

    public static final String BURN = "BURN";
    public static final String POISON = "POISON";
    public static final String WET = "WET";
    public static final String CHILL = "CHILL";
    public static final String SHOCK = "SHOCK";
    public static final String REGEN = "REGEN";
    public static final String STUN = "STUN";
    public static final String DISARM = "DISARM";
    public static final String SKILL_LOCK = "SKILL_LOCK";
    public static final String SILENCE = "SILENCE";
    public static final String ROOT = "ROOT";
    public static final String ANTI_HEAL = "ANTI_HEAL";
    public static final String VULNERABLE = "VULNERABLE";
    public static final String FORTIFY = "FORTIFY";
    public static final String DAMAGE_IMMUNE = "DAMAGE_IMMUNE";
    public static final String SPELL_IMMUNE = "SPELL_IMMUNE";

    public record StatusMeta(
            String code,
            String polarity,
            String tickTiming,
            Set<String> tags,
            Set<String> blocks,
            List<String> inputFields,
            int defaultValue
    ) {}

    private static final Map<String, StatusMeta> REGISTRY;

    static {
        Map<String, StatusMeta> map = new LinkedHashMap<>();
        register(map, new StatusMeta(BURN, POLARITY_DEBUFF, TICK_TURN_START,
                Set.of("DOT", "FIRE", "ELEMENTAL", "DEBUFF"), Set.of(), List.of("turns", "value"), 3));
        register(map, new StatusMeta(POISON, POLARITY_DEBUFF, TICK_TURN_START,
                Set.of("DOT", "TOXIC", "ELEMENTAL", "DEBUFF"), Set.of(), List.of("turns", "value"), 3));
        register(map, new StatusMeta(WET, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("WATER", "ELEMENTAL", "DEBUFF"), Set.of(), List.of("turns"), 0));
        register(map, new StatusMeta(CHILL, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("ICE", "STAT_DEBUFF", "ELEMENTAL", "DEBUFF"), Set.of(), List.of("turns", "value"), 2));
        register(map, new StatusMeta(SHOCK, POLARITY_DEBUFF, TICK_TURN_START,
                Set.of("DOT", "ELECTRIC", "ELEMENTAL", "DEBUFF"), Set.of(), List.of("turns", "value"), 2));
        register(map, new StatusMeta(REGEN, POLARITY_BUFF, TICK_TURN_START,
                Set.of("HOT", "HEAL", "BUFF"), Set.of(), List.of("turns", "value"), 3));
        register(map, new StatusMeta(STUN, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("CROWD_CONTROL", "DEBUFF"), Set.of(BLOCK_ATTACK, BLOCK_SKILL, BLOCK_RECALL), List.of("turns"), 0));
        register(map, new StatusMeta(DISARM, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("CROWD_CONTROL", "DEBUFF"), Set.of(BLOCK_ATTACK), List.of("turns"), 0));
        register(map, new StatusMeta(SKILL_LOCK, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("CROWD_CONTROL", "DEBUFF"), Set.of(BLOCK_SKILL), List.of("turns"), 0));
        register(map, new StatusMeta(SILENCE, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("CROWD_CONTROL", "PASSIVE_BLOCK", "DEBUFF"), Set.of(BLOCK_PASSIVE), List.of("turns"), 0));
        register(map, new StatusMeta(ROOT, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("CROWD_CONTROL", "DEBUFF"), Set.of(BLOCK_RECALL), List.of("turns"), 0));
        register(map, new StatusMeta(ANTI_HEAL, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("HEAL_BLOCK", "DEBUFF"), Set.of(BLOCK_HEAL), List.of("turns"), 0));
        register(map, new StatusMeta(VULNERABLE, POLARITY_DEBUFF, TICK_TURN_END,
                Set.of("DAMAGE_AMP", "DEBUFF"), Set.of(), List.of("turns", "value"), 30));
        register(map, new StatusMeta(FORTIFY, POLARITY_BUFF, TICK_TURN_START,
                Set.of("DAMAGE_REDUCE", "BUFF"), Set.of(), List.of("turns", "value"), 30));
        register(map, new StatusMeta(DAMAGE_IMMUNE, POLARITY_BUFF, TICK_ON_CONSUME,
                Set.of("IMMUNITY", "BUFF"), Set.of(), List.of("charges"), 0));
        register(map, new StatusMeta(SPELL_IMMUNE, POLARITY_BUFF, TICK_TURN_START,
                Set.of("IMMUNITY", "BUFF"), Set.of(), List.of("turns", "charges"), 0));
        REGISTRY = Collections.unmodifiableMap(map);
    }

    private PvpStatusRegistry() {}

    private static void register(Map<String, StatusMeta> map, StatusMeta meta) {
        map.put(meta.code(), meta);
    }

    public static StatusMeta getMeta(String statusType) {
        if (statusType == null || statusType.isBlank()) {
            return null;
        }
        return REGISTRY.get(statusType.toUpperCase(Locale.ROOT));
    }

    public static boolean isKnown(String statusType) {
        return getMeta(statusType) != null;
    }

    public static String getPolarity(String statusType) {
        StatusMeta meta = getMeta(statusType);
        return meta != null ? meta.polarity() : POLARITY_DEBUFF;
    }

    public static boolean isDebuff(String statusType) {
        return POLARITY_DEBUFF.equals(getPolarity(statusType));
    }

    public static boolean isBuff(String statusType) {
        return POLARITY_BUFF.equals(getPolarity(statusType));
    }

    public static String getTickTiming(String statusType) {
        StatusMeta meta = getMeta(statusType);
        return meta != null ? meta.tickTiming() : TICK_TURN_START;
    }

    public static boolean hasTag(String statusType, String tag) {
        StatusMeta meta = getMeta(statusType);
        if (meta == null || tag == null || tag.isBlank()) {
            return false;
        }
        return meta.tags().contains(tag.toUpperCase(Locale.ROOT));
    }

    public static boolean isElemental(String statusType) {
        return hasTag(statusType, "ELEMENTAL");
    }

    public static boolean blocksAction(String statusType, String action) {
        StatusMeta meta = getMeta(statusType);
        if (meta == null || action == null || action.isBlank()) {
            return false;
        }
        return meta.blocks().contains(action.toUpperCase(Locale.ROOT));
    }

    public static int getDefaultValue(String statusType) {
        StatusMeta meta = getMeta(statusType);
        return meta != null ? meta.defaultValue() : 0;
    }

    public static Collection<StatusMeta> allMetas() {
        return REGISTRY.values();
    }
}
