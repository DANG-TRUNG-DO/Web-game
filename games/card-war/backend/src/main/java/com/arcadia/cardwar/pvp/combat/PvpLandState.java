package com.arcadia.cardwar.pvp.combat;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * First-class terrain state for one of the 5 Land slots per team.
 * Mirrors games/card-war/client/scripts/core/land_state.gd.
 */
public class PvpLandState {

    public static final String LAND_SEAL = "LAND_SEAL";
    public static final String LAND_HAZARD = "LAND_HAZARD";
    public static final String LAND_BLESSING = "LAND_BLESSING";

    public static final List<String> ALL_STATUS_TYPES = List.of(
            LAND_SEAL,
            LAND_HAZARD,
            LAND_BLESSING
    );

    public static final String AURA_SOURCE_PREFIX = "LAND_AURA:";

    public static final int DEFAULT_HAZARD_DAMAGE = 4;
    public static final int DEFAULT_BLESSING_VALUE = 3;

    public static final class LandStatus {
        public final String type;
        public int turns;
        public int value;
        public final String stat;

        public LandStatus(String type, int turns, int value, String stat) {
            this.type = type;
            this.turns = turns;
            this.value = value;
            this.stat = stat == null ? "" : stat;
        }

        public Map<String, Object> toMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("type", type);
            map.put("turns", turns);
            map.put("value", value);
            map.put("stat", stat);
            return map;
        }
    }

    public record TurnStartResult(int hazardDamage, boolean expired) {}

    private final String team;
    private final int landIndex;
    private final List<LandStatus> statuses = new ArrayList<>();

    public PvpLandState(String team, int landIndex) {
        this.team = team == null ? "" : team;
        this.landIndex = landIndex;
    }

    public static boolean isValidStatus(String code) {
        String norm = upper(code);
        return ALL_STATUS_TYPES.contains(norm) || PvpStatusRegistry.isElemental(norm);
    }

    public static String getPolarity(String code) {
        String norm = upper(code);
        if (PvpStatusRegistry.isElemental(norm)) {
            return PvpStatusRegistry.getPolarity(norm);
        }
        return LAND_BLESSING.equals(norm) ? "BUFF" : "DEBUFF";
    }

    public static String getLabel(String code) {
        String norm = upper(code);
        if (PvpStatusRegistry.isElemental(norm)) {
            return switch (norm) {
                case PvpStatusRegistry.BURN -> "THIÊU ĐỐT";
                case PvpStatusRegistry.POISON -> "ĐỘC";
                case PvpStatusRegistry.WET -> "ƯỚT";
                case PvpStatusRegistry.CHILL -> "GIÁ LẠNH";
                case PvpStatusRegistry.SHOCK -> "NHIỄM ĐIỆN";
                default -> norm;
            };
        }
        return switch (norm) {
            case LAND_SEAL -> "PHONG ẤN";
            case LAND_HAZARD -> "ĐẤT ĐỘC";
            case LAND_BLESSING -> "THÁNH ĐỊA";
            default -> norm;
        };
    }

    public static int getDefaultValue(String code) {
        String norm = upper(code);
        if (PvpStatusRegistry.isElemental(norm)) {
            return PvpStatusRegistry.getDefaultValue(norm);
        }
        return switch (norm) {
            case LAND_HAZARD -> DEFAULT_HAZARD_DAMAGE;
            case LAND_BLESSING -> DEFAULT_BLESSING_VALUE;
            default -> 0;
        };
    }

    public String getTeam() { return team; }
    public int getLandIndex() { return landIndex; }
    public List<LandStatus> getStatuses() { return statuses; }

    public boolean hasStatus(String statusType) {
        String norm = upper(statusType);
        for (LandStatus s : statuses) {
            if (norm.equals(upper(s.type))) {
                return true;
            }
        }
        return false;
    }

    public boolean isSealed() {
        return hasStatus(LAND_SEAL);
    }

    public int getHazardDamage() {
        int total = 0;
        for (LandStatus s : statuses) {
            if (LAND_HAZARD.equals(upper(s.type))) {
                total += Math.max(0, s.value);
            }
        }
        return total;
    }

    public List<LandStatus> getElementalStatuses() {
        List<LandStatus> out = new ArrayList<>();
        for (LandStatus s : statuses) {
            if (PvpStatusRegistry.isElemental(upper(s.type))) {
                out.add(s);
            }
        }
        return out;
    }

    public boolean applyStatus(String statusType, int turns, int value, String stat) {
        String norm = upper(statusType);
        if (!isValidStatus(norm)) {
            return false;
        }
        int tVal = Math.max(1, turns);
        String normStat;
        int effVal;
        if (LAND_BLESSING.equals(norm)) {
            normStat = "DEF".equals(upper(stat)) ? "DEF" : "ATK";
            effVal = Math.max(1, value > 0 ? value : DEFAULT_BLESSING_VALUE);
        } else if (LAND_HAZARD.equals(norm)) {
            normStat = "";
            effVal = Math.max(1, value > 0 ? value : DEFAULT_HAZARD_DAMAGE);
        } else if (PvpStatusRegistry.isElemental(norm)) {
            normStat = "";
            int defVal = PvpStatusRegistry.getDefaultValue(norm);
            effVal = defVal > 0 ? Math.max(1, value > 0 ? value : defVal) : 0;
        } else {
            normStat = "";
            effVal = 0;
        }

        for (LandStatus cur : statuses) {
            if (norm.equals(upper(cur.type)) && normStat.equals(upper(cur.stat))) {
                cur.turns = Math.max(cur.turns, tVal);
                cur.value = Math.max(cur.value, effVal);
                return true;
            }
        }
        statuses.add(new LandStatus(norm, tVal, effVal, normStat));
        return true;
    }

    public List<String> clearStatuses(String filterStr) {
        String norm = upper(filterStr);
        List<String> removed = new ArrayList<>();
        if (statuses.isEmpty()) {
            return removed;
        }
        var it = statuses.iterator();
        while (it.hasNext()) {
            LandStatus s = it.next();
            String stType = upper(s.type);
            boolean matchRm;
            if (norm.isEmpty()) {
                matchRm = true;
            } else if ("DEBUFF".equals(norm)) {
                matchRm = LAND_SEAL.equals(stType) || LAND_HAZARD.equals(stType)
                        || (PvpStatusRegistry.isElemental(stType) && PvpStatusRegistry.isDebuff(stType));
            } else if ("BUFF".equals(norm)) {
                matchRm = LAND_BLESSING.equals(stType)
                        || (PvpStatusRegistry.isElemental(stType) && PvpStatusRegistry.isBuff(stType));
            } else if ("ELEMENTAL".equals(norm)) {
                matchRm = PvpStatusRegistry.isElemental(stType);
            } else {
                matchRm = norm.equals(stType);
            }
            if (matchRm) {
                removed.add(stType);
                it.remove();
            }
        }
        return removed;
    }

    public TurnStartResult tickTurnStart() {
        int hazardDamage = 0;
        boolean changed = false;
        var it = statuses.iterator();
        while (it.hasNext()) {
            LandStatus s = it.next();
            String stType = upper(s.type);
            if (LAND_HAZARD.equals(stType)) {
                hazardDamage += Math.max(0, s.value);
                s.turns -= 1;
                changed = true;
                if (s.turns <= 0) {
                    it.remove();
                }
            } else if (PvpStatusRegistry.isElemental(stType)
                    && PvpStatusRegistry.TICK_TURN_START.equals(PvpStatusRegistry.getTickTiming(stType))) {
                s.turns -= 1;
                changed = true;
                if (s.turns <= 0) {
                    it.remove();
                }
            }
        }
        return new TurnStartResult(hazardDamage, changed);
    }

    public boolean tickTurnEnd() {
        if (statuses.isEmpty()) {
            return false;
        }
        boolean changed = false;
        var it = statuses.iterator();
        while (it.hasNext()) {
            LandStatus s = it.next();
            String stType = upper(s.type);
            if (LAND_SEAL.equals(stType) || LAND_BLESSING.equals(stType)
                    || (PvpStatusRegistry.isElemental(stType)
                        && PvpStatusRegistry.TICK_TURN_END.equals(PvpStatusRegistry.getTickTiming(stType)))) {
                s.turns -= 1;
                changed = true;
                if (s.turns <= 0) {
                    it.remove();
                }
            }
        }
        return changed;
    }

    public void clearAll() {
        statuses.clear();
    }

    public List<Map<String, Object>> toStatusListMap() {
        List<Map<String, Object>> out = new ArrayList<>(statuses.size());
        for (LandStatus s : statuses) {
            out.add(s.toMap());
        }
        return out;
    }

    public Map<String, Object> toSnapshotMap() {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("team", team);
        map.put("landIndex", landIndex);
        map.put("statuses", toStatusListMap());
        return map;
    }

    public String toHashToken() {
        if (statuses.isEmpty()) {
            return "_";
        }
        List<LandStatus> sorted = new ArrayList<>(statuses);
        sorted.sort(Comparator.comparing(s -> upper(s.type) + ":" + upper(s.stat)));
        List<String> tokens = new ArrayList<>(sorted.size());
        for (LandStatus s : sorted) {
            tokens.add(upper(s.type) + ":" + s.turns + ":" + s.value + ":" + upper(s.stat));
        }
        return String.join(",", tokens);
    }

    private static String upper(String s) {
        return s == null ? "" : s.trim().toUpperCase(Locale.ROOT);
    }
}
