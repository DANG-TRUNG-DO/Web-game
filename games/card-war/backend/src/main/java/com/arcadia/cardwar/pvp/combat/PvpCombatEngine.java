package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

/**
 * Server-authoritative 5-Land Card War combat engine for PvP matches.
 * Mirrors games/card-war/client/scripts/core/combat_engine.gd.
 */
public class PvpCombatEngine {

    public static final String TEAM_HOST = "HOST";
    public static final String TEAM_GUEST = "GUEST";
    public static final int LAND_COUNT = 5;
    public static final int DEFAULT_HERO_HP = 100;
    public static final int INITIAL_DRAW = 5;
    public static final int TURN_DRAW = 1;

    public enum Step {
        SUMMON, SPELL, SKILL, ATTACK, AWAITING_CHOICE, GAME_OVER
    }

    public record ActionOutcome(boolean ok, String reason, List<Map<String, Object>> events) {}

    public record LandCoord(String team, int landIndex) {}

    public record PendingChoice(
            String choiceId,
            String team,
            String kind,
            List<Map<String, Object>> options,
            Step returnStep
    ) {
        public Map<String, Object> toSnapshotMap() {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("choiceId", choiceId);
            m.put("team", team);
            m.put("kind", kind);
            m.put("options", options);
            return m;
        }
    }

    private final Map<String, CreatureDefinition> creatureCatalog;
    private final Map<String, CardDefinition> cardCatalog;
    private final PvpDeckManager hostDeck;
    private final PvpDeckManager guestDeck;
    private final PvpCreatureInstance[] hostLands = new PvpCreatureInstance[LAND_COUNT];
    private final PvpCreatureInstance[] guestLands = new PvpCreatureInstance[LAND_COUNT];
    private final PvpLandState[] hostLandStates = new PvpLandState[LAND_COUNT];
    private final PvpLandState[] guestLandStates = new PvpLandState[LAND_COUNT];
    private int hostEnemyHandRevealedUntilTurn = 0;
    private int guestEnemyHandRevealedUntilTurn = 0;
    private PendingChoice pendingChoice = null;

    private int hostHeroHp = DEFAULT_HERO_HP;
    private int guestHeroHp = DEFAULT_HERO_HP;
    private int turnNumber = 0;
    private int plyCount = 0;
    private String firstTeam = TEAM_HOST;
    private String activeTeam = TEAM_HOST;
    private Step currentStep = Step.SUMMON;
    private String winnerTeam = ""; // "", "HOST", "GUEST"
    private int cardsPlayedCount = 0;
    private int nextUid = 1;

    public PvpCombatEngine(
            Map<String, CreatureDefinition> creatureCatalog,
            Map<String, CardDefinition> cardCatalog,
            List<CardDefinition> hostDeckCards,
            List<CardDefinition> guestDeckCards,
            Random rng
    ) {
        this.creatureCatalog = creatureCatalog;
        this.cardCatalog = cardCatalog;
        this.hostDeck = new PvpDeckManager(hostDeckCards, rng);
        this.guestDeck = new PvpDeckManager(guestDeckCards, rng);
        for (int i = 0; i < LAND_COUNT; i++) {
            this.hostLandStates[i] = new PvpLandState(TEAM_HOST, i);
            this.guestLandStates[i] = new PvpLandState(TEAM_GUEST, i);
        }
    }

    public List<Map<String, Object>> startMatch(String startingTeam) {
        List<Map<String, Object>> events = new ArrayList<>();
        hostDeck.drawOpeningHand(INITIAL_DRAW);
        guestDeck.drawOpeningHand(INITIAL_DRAW);
        this.firstTeam = TEAM_HOST.equals(startingTeam) ? TEAM_HOST : TEAM_GUEST;
        beginTurn(this.firstTeam, events);
        return events;
    }

    public int getPlyCount() {
        return plyCount;
    }

    public static int rarityToStars(String rarity) {
        if (rarity == null) return 1;
        return switch (rarity.trim().toUpperCase(java.util.Locale.ROOT)) {
            case "THƯỜNG", "NORMAL", "COMMON", "1", "1*" -> 1;
            case "HIẾM", "RARE", "2", "2*" -> 2;
            case "SỬ THI", "EPIC", "3", "3*" -> 3;
            case "HUYỀN THOẠI", "LEGENDARY", "4", "4*" -> 4;
            case "THẦN THOẠI", "MYTHIC", "5", "5*" -> 5;
            default -> 1;
        };
    }

    public static int requiredTributeStarsForRarity(String rarity) {
        return Math.max(0, rarityToStars(rarity) - 1);
    }

    private int getCreatureStarLevel(PvpCreatureInstance c) {
        if (c == null) return 1;
        CardDefinition src = c.getSourceCardCode() != null ? cardCatalog.get(c.getSourceCardCode()) : null;
        if (src != null && src.getRarity() != null && !src.getRarity().isBlank()) {
            return rarityToStars(src.getRarity());
        }
        if (c.getDef() != null) {
            return rarityToStars(c.getDef().getRarity());
        }
        return 1;
    }

    public ActionOutcome summonCreature(String team, int handIndex, int landIndex) {
        return summonCreature(team, handIndex, null, landIndex, List.of());
    }

    public ActionOutcome summonCreature(String team, int handIndex, String cardInstanceId, int landIndex) {
        return summonCreature(team, handIndex, cardInstanceId, landIndex, List.of());
    }

    public ActionOutcome summonCreature(
            String team,
            int handIndex,
            String cardInstanceId,
            int landIndex,
            List<Integer> tributeLandIndices
    ) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SUMMON.ordinal()) return fail("Đã qua bước Đặt Quái Vật trong lượt này");
        if (landIndex < 0 || landIndex >= LAND_COUNT) return fail("Ô Land không hợp lệ");
        PvpLandState landState = getLandState(team, landIndex);
        if (landState != null && landState.isSealed()) {
            return fail("Ô Đất này đang bị Phong Ấn, không thể triệu hồi!");
        }

        PvpDeckManager deck = getDeck(team);
        int resolvedIndex = resolveHandIndex(deck, handIndex, cardInstanceId);
        if (resolvedIndex < 0 || resolvedIndex >= deck.getHand().size()) return fail("Lá bài không hợp lệ");
        CardDefinition card = deck.getHand().get(resolvedIndex);
        if (!"CREATURE".equalsIgnoreCase(card.getCardType())) return fail("Đây không phải lá bài quái vật");

        String creatureCode = str(card.getEffectJson() != null ? card.getEffectJson().get("creatureCode") : null);
        CreatureDefinition cDef = creatureCatalog.get(creatureCode);
        if (cDef == null) return fail("Không tìm thấy dữ liệu quái vật: " + creatureCode);

        // Kiểm tra điều kiện hi sinh theo độ hiếm sao (1★: 0, 2★: ≥1, 3★: ≥2, 4★: ≥3, 5★: ≥4)
        String effRarity = (card.getRarity() != null && !card.getRarity().isBlank()) ? card.getRarity() : cDef.getRarity();
        int requiredStars = requiredTributeStarsForRarity(effRarity);
        List<Integer> normTributes = new ArrayList<>();
        if (tributeLandIndices != null) {
            for (Integer rawIdx : tributeLandIndices) {
                if (rawIdx == null || rawIdx < 0 || rawIdx >= LAND_COUNT) {
                    return fail("Ô Đất hi sinh không hợp lệ!");
                }
                if (normTributes.contains(rawIdx)) {
                    return fail("Không thể chọn trùng 1 quái vật để hi sinh!");
                }
                normTributes.add(rawIdx);
            }
        }
        if (requiredStars <= 0) {
            if (!normTributes.isEmpty()) {
                return fail("Quái vật 1★ không cần hi sinh!");
            }
        } else {
            if (normTributes.isEmpty()) {
                return fail("Cần chọn quái vật trên sân để hi sinh ít nhất " + requiredStars + "★!");
            }
            int totalStars = 0;
            int minStar = Integer.MAX_VALUE;
            for (int tIdx : normTributes) {
                PvpCreatureInstance sac = getCreatureAt(team, tIdx);
                if (sac == null || !sac.isAlive()) {
                    return fail("Ô Đất " + (tIdx + 1) + " không có quái vật phe ta để hi sinh!");
                }
                int st = getCreatureStarLevel(sac);
                totalStars += st;
                if (st < minStar) minStar = st;
            }
            if (totalStars < requiredStars) {
                return fail("Tổng sao hi sinh chưa đủ (" + totalStars + "/" + requiredStars + "★)!");
            }
            if (totalStars - minStar >= requiredStars) {
                return fail("Đang chọn thừa quái vật hi sinh (đã đủ " + requiredStars + "★ mà không cần hi sinh thêm)!");
            }
        }

        PvpCreatureInstance existing = getCreatureAt(team, landIndex);
        if (existing != null && existing.isAlive() && !normTributes.contains(landIndex)) {
            if (!existing.isSummonedThisTurn()) {
                return fail("Ô Land này đã có quái vật từ lượt trước");
            }
            if (existing.isSummonedByTribute()) {
                return fail("Không thể thay thế quái vật đã hi sinh để triệu hồi!");
            }
            if (existing.isBlocked(PvpStatusRegistry.BLOCK_RECALL)) {
                return fail(existing.hasStatus(PvpStatusRegistry.STUN)
                        ? "Quái vật đang bị Choáng, không thể thay thế!"
                        : "Quái vật đang bị Trói chân, không thể thay thế!");
            }
        }

        List<Map<String, Object>> events = new ArrayList<>();
        deck.removeFromHand(resolvedIndex);

        // Thực hiện hi sinh các quái vật đã chọn (đưa vào Mộ bài, không kích hoạt ON_DEATH)
        for (int tIdx : normTributes) {
            PvpCreatureInstance sac = getCreatureAt(team, tIdx);
            if (sac != null && sac.isAlive()) {
                int sacStars = getCreatureStarLevel(sac);
                sac.removeStatModifiersBySourcePrefix(PvpLandState.AURA_SOURCE_PREFIX);
                sac.setHp(0);
                sac.setShield(0);
                sac.getStatuses().clear();
                sac.getStatModifiers().clear();
                events.add(Map.of(
                        "event", "CREATURE_SACRIFICED",
                        "team", team,
                        "landIndex", tIdx,
                        "creatureId", sac.getId(),
                        "stars", sacStars
                ));
                handleCreatureDeath(sac, true, events);
            }
        }

        existing = getCreatureAt(team, landIndex);
        if (existing != null && existing.isAlive() && existing.isSummonedThisTurn() && !existing.isSummonedByTribute()) {
            recallInternal(team, landIndex, events);
        }

        String uid = (TEAM_HOST.equals(team) ? "H_" : "G_") + (nextUid++);
        PvpCreatureInstance inst = new PvpCreatureInstance(uid, team, landIndex, cDef, card.getCode());
        inst.setSummonedByTribute(requiredStars > 0);
        setCreatureAt(team, landIndex, inst);
        syncLandAurasForLand(team, landIndex);
        events.add(Map.of(
                "event", "CREATURE_SUMMONED",
                "team", team,
                "landIndex", landIndex,
                "creature", inst.toSnapshotMap()
        ));
        propagateLandElementalsToCreature(team, landIndex, events);
        applyPassiveOnSummon(inst, events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome recallCreature(String team, int landIndex) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SUMMON.ordinal()) return fail("Đã qua bước Đặt Quái Vật");
        PvpCreatureInstance inst = getCreatureAt(team, landIndex);
        if (inst == null || !inst.isAlive() || !inst.isSummonedThisTurn()) {
            return fail("Không thể thu hồi quái vật này");
        }
        if (inst.isSummonedByTribute()) {
            return fail("Không thể thu hồi quái vật đã hi sinh để triệu hồi!");
        }
        if (inst.isBlocked(PvpStatusRegistry.BLOCK_RECALL)) {
            return fail(inst.hasStatus(PvpStatusRegistry.STUN)
                    ? "Quái vật đang bị Choáng, không thể thu hồi!"
                    : "Quái vật đang bị Trói chân, không thể thu hồi!");
        }
        if (getDeck(team).getHand().size() >= PvpDeckManager.HAND_LIMIT) {
            return fail("Tay đã đầy");
        }
        List<Map<String, Object>> events = new ArrayList<>();
        recallInternal(team, landIndex, events);
        return new ActionOutcome(true, "", events);
    }

    private void recallInternal(String team, int landIndex, List<Map<String, Object>> events) {
        PvpCreatureInstance inst = getCreatureAt(team, landIndex);
        if (inst == null) return;
        inst.removeStatModifiersBySourcePrefix(PvpLandState.AURA_SOURCE_PREFIX);
        for (PvpCreatureInstance.GrantedBuff gb : inst.getGrantedAllyAtkBuffs()) {
            PvpCreatureInstance ally = getCreatureById(gb.creatureId());
            if (ally != null && ally.isAlive()) {
                ally.setAtk(Math.max(1, ally.getAtk() - gb.amount()));
            }
        }
        setCreatureAt(team, landIndex, null);
        CardDefinition src = cardCatalog.get(inst.getSourceCardCode());
        if (src != null) {
            getDeck(team).addToHand(src);
        }
        events.add(Map.of(
                "event", "CREATURE_RECALLED",
                "team", team,
                "landIndex", landIndex,
                "cardCode", inst.getSourceCardCode()
        ));
    }

    public ActionOutcome castSpell(String team, int handIndex, String targetId) {
        return castSpell(team, handIndex, null, targetId);
    }

    public ActionOutcome castSpell(String team, int handIndex, String cardInstanceId, String targetId) {
        List<String> targetIds = (targetId != null && !targetId.isBlank()) ? List.of(targetId) : List.of();
        return castSpell(team, handIndex, cardInstanceId, targetIds);
    }

    public ActionOutcome castSpell(String team, int handIndex, String cardInstanceId, List<String> targetIds) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SPELL.ordinal()) return fail("Đã qua bước Dùng Phép trong lượt này");

        PvpDeckManager deck = getDeck(team);
        int resolvedIndex = resolveHandIndex(deck, handIndex, cardInstanceId);
        if (resolvedIndex < 0 || resolvedIndex >= deck.getHand().size()) return fail("Lá bài không hợp lệ");
        CardDefinition card = deck.getHand().get(resolvedIndex);
        if (!"SPELL".equalsIgnoreCase(card.getCardType())) return fail("Đây không phải lá bài phép");

        Map<String, Object> spec = PvpSpellSpec.normalize(card.getEffectJson(), card.getPower());
        ActionOutcome condCheck = checkSpellCastCondition(team, spec);
        if (!condCheck.ok()) return condCheck;

        List<String> cleanTargetIds = new ArrayList<>();
        if (targetIds != null) {
            for (String tid : targetIds) {
                if (tid != null) {
                    String trimmed = tid.trim();
                    if (!trimmed.isEmpty()) cleanTargetIds.add(trimmed);
                }
            }
        }

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> targetSlots = (List<Map<String, Object>>) spec.get("targetSlots");
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> steps = (List<Map<String, Object>>) spec.get("steps");

        Map<String, String> boundSlots = new LinkedHashMap<>();
        Map<String, String> slotTeams = new LinkedHashMap<>();
        Map<String, Integer> slotLandIndices = new LinkedHashMap<>();
        for (int i = 0; i < targetSlots.size(); i++) {
            Map<String, Object> slot = targetSlots.get(i);
            String slotId = str(slot.get("id"));
            String filter = str(slot.get("filter"));
            boolean distinct = Boolean.TRUE.equals(slot.get("distinct"));
            if (i >= cleanTargetIds.size()) {
                return fail(slotMismatchMessage(filter));
            }
            if (PvpSpellSpec.isLandSlotFilter(filter)) {
                LandCoord parsed = parseLandTarget(team, cleanTargetIds.get(i));
                if (parsed == null || !matchesLandSlotFilter(team, parsed.team(), filter)) {
                    return fail(slotMismatchMessage(filter));
                }
                String canonicalKey = "LAND:" + parsed.team() + ":" + parsed.landIndex();
                if (distinct && boundSlots.containsValue(canonicalKey)) {
                    return fail("Mục tiêu thứ 2 phải khác mục tiêu thứ 1");
                }
                boundSlots.put(slotId, canonicalKey);
                slotTeams.put(slotId, parsed.team());
                slotLandIndices.put(slotId, parsed.landIndex());
            } else {
                PvpCreatureInstance t = getCreatureById(cleanTargetIds.get(i));
                if (t == null || !t.isAlive() || !matchesSlotFilter(team, t, filter)) {
                    return fail(slotMismatchMessage(filter));
                }
                if (distinct && boundSlots.containsValue(t.getId())) {
                    return fail("Mục tiêu thứ 2 phải khác mục tiêu thứ 1");
                }
                boundSlots.put(slotId, t.getId());
                slotTeams.put(slotId, t.getTeam());
                slotLandIndices.put(slotId, t.getLandIndex());
            }
        }

        // Pre-validate SWAP_LAND steps
        for (Map<String, Object> step : steps) {
            if ("SWAP_LAND".equals(str(step.get("effectType")))) {
                String t0Team = slotTeams.getOrDefault("T0", "");
                String t1Team = slotTeams.getOrDefault("T1", "");
                Integer t0Land = slotLandIndices.get("T0");
                Integer t1Land = slotLandIndices.get("T1");
                if (t0Team.isEmpty() || t1Team.isEmpty() || t0Land == null || t1Land == null) {
                    return fail("Hoán đổi Đất cần chọn 2 Ô Đất!");
                }
                if (!t0Team.equals(t1Team)) {
                    return fail("Chỉ có thể hoán đổi 2 Ô Đất cùng một phe!");
                }
                if (t0Land.intValue() == t1Land.intValue()) {
                    return fail("Cần chọn 2 Ô Đất khác nhau để hoán đổi!");
                }
                PvpCreatureInstance cA = getCreatureAt(t0Team, t0Land);
                PvpCreatureInstance cB = getCreatureAt(t0Team, t1Land);
                if ((cA == null || !cA.isAlive()) && (cB == null || !cB.isAlive())) {
                    return fail("Cần có ít nhất 1 quái vật trên 2 Ô Đất để hoán đổi!");
                }
            }
        }

        // Pre-validate REVIVE steps
        GravePick gravePick = parseGraveSelection(cleanTargetIds);
        for (Map<String, Object> step : steps) {
            if ("REVIVE".equals(str(step.get("effectType")))) {
                String pool = str(step.get("revivePool")).toUpperCase(java.util.Locale.ROOT);
                if (pool.isEmpty()) pool = "SELF";
                if (getSummonableEmptyLandIndices(team).isEmpty()) {
                    return fail("Không còn Ô Đất trống (chưa bị Phong Ấn) để hồi sinh!");
                }
                if (!hasEligibleGrave(team, pool)) {
                    return fail("Không có quái vật phù hợp trong Mộ để hồi sinh!");
                }
                if (gravePick == null) {
                    return fail("Hãy chọn 1 quái vật trong Mộ và 1 Ô Đất trống để hồi sinh!");
                }
                int rLand = gravePick.landIndex();
                if (rLand < 0 || rLand >= LAND_COUNT) {
                    return fail("Ô Đất hồi sinh không hợp lệ!");
                }
                PvpLandState rLs = getLandState(team, rLand);
                if (rLs != null && rLs.isSealed()) {
                    return fail("Ô Đất đang bị Phong Ấn, không thể hồi sinh lên ô này!");
                }
                if (getCreatureAt(team, rLand) != null && getCreatureAt(team, rLand).isAlive()) {
                    return fail("Ô Đất đã có quái vật, hãy chọn Ô Đất trống!");
                }
                if (findGraveEntryInPool(team, pool, gravePick.graveId()) == null) {
                    return fail("Quái vật đã chọn không tồn tại trong Mộ hợp lệ!");
                }
            } else if ("PEEK_AND_DISCARD".equals(str(step.get("effectType")))) {
                if (getDeck(getEnemyTeam(team)).getHand().isEmpty()) {
                    return fail("Đối thủ không còn lá bài trên tay để xem!");
                }
            } else if ("SEARCH_DECK".equals(str(step.get("effectType")))) {
                if (getDeck(team).getDrawPile().isEmpty()) {
                    return fail("Kho bài đã hết, không thể tìm thêm lá bài!");
                }
            }
        }

        // Pre-validate all COST steps cumulatively
        int totalPayHpCost = 0;
        java.util.Set<String> claimedSacIds = new java.util.HashSet<>();
        for (Map<String, Object> step : steps) {
            if (!PvpSpellSpec.ROLE_COST.equals(str(step.get("role")))) continue;
            String effType = str(step.get("effectType"));
            if ("PAY_HERO_HP".equals(effType)) {
                totalPayHpCost += Math.max(1, asInt(step.get("amount")));
            } else if ("SACRIFICE_ALLY".equals(effType)) {
                String sacTm = str(step.get("targetMode")).toUpperCase(java.util.Locale.ROOT);
                boolean foundUnclaimedAlly = false;
                if ("T0".equals(sacTm) || "T1".equals(sacTm)) {
                    List<PvpCreatureInstance> sacTargets = resolveSpellStepTargets(team, step, boundSlots, slotTeams, slotLandIndices);
                    for (PvpCreatureInstance st : sacTargets) {
                        if (st.isAlive() && st.getTeam().equals(team) && !claimedSacIds.contains(st.getId())) {
                            foundUnclaimedAlly = true;
                            claimedSacIds.add(st.getId());
                            break;
                        }
                    }
                } else if ("ALL_ALLIES".equals(sacTm)) {
                    for (PvpCreatureInstance st : getAliveCreatures(team)) {
                        if (!claimedSacIds.contains(st.getId())) {
                            foundUnclaimedAlly = true;
                            claimedSacIds.add(st.getId());
                        }
                    }
                } else {
                    String normFac = PvpSpellSpec.normalizeFaction(str(step.get("faction")));
                    for (PvpCreatureInstance st : getAliveCreatures(team)) {
                        if (claimedSacIds.contains(st.getId())) continue;
                        if ("FACTION_ALLIES".equals(sacTm) && !PvpSpellSpec.normalizeFaction(st.getDef().getFaction()).equals(normFac)) {
                            continue;
                        }
                        foundUnclaimedAlly = true;
                        claimedSacIds.add(st.getId());
                        break;
                    }
                }
                if (!foundUnclaimedAlly) {
                    return fail("Cần có đồng minh để hiến tế!");
                }
            }
        }
        if (totalPayHpCost > 0 && getHeroHp(team) <= totalPayHpCost) {
            return fail("HP Chủ Tướng không đủ để trả giá (" + totalPayHpCost + " HP)");
        }

        // Dead-cast guard when no manual target slots
        if (targetSlots.isEmpty()) {
            boolean hasGlobalEffect = false;
            boolean anyCreatureTarget = false;
            boolean sawAllEnemies = false;
            boolean sawAllAllies = false;
            for (Map<String, Object> step : steps) {
                if (!PvpSpellSpec.ROLE_EFFECT.equals(str(step.get("role")))) continue;
                if (!PvpSpellSpec.RUN_ALWAYS.equals(str(step.get("runIf")))) continue;
                String tm = str(step.get("targetMode"));
                String effT = str(step.get("effectType"));
                if ("SELF_PLAYER".equals(tm) || "SELF_HERO".equals(tm) || "ENEMY_HERO".equals(tm)
                        || "ALL_ENEMY_LANDS".equals(tm) || "ALL_ALLY_LANDS".equals(tm) || "ALL_LANDS".equals(tm)
                        || "REVIVE".equals(effT) || "REVEAL_ZONE".equals(effT)
                        || "PEEK_AND_DISCARD".equals(effT) || "SEARCH_DECK".equals(effT)) {
                    hasGlobalEffect = true;
                    break;
                }
                if ("ALL_ENEMIES".equals(tm)) sawAllEnemies = true;
                if ("ALL_ALLIES".equals(tm)) sawAllAllies = true;
                if ("APPLY_LAND_STATUS".equals(effT) || "CLEAR_LAND_STATUS".equals(effT)) {
                    if (!resolveSpellStepLands(team, step, slotTeams, slotLandIndices).isEmpty()) {
                        anyCreatureTarget = true;
                    }
                } else if (!resolveSpellStepTargets(team, step, boundSlots, slotTeams, slotLandIndices).isEmpty()) {
                    anyCreatureTarget = true;
                }
            }
            if (!hasGlobalEffect && !anyCreatureTarget) {
                if (sawAllEnemies && getAliveCreatures(getEnemyTeam(team)).isEmpty()) {
                    return fail("Không có quái vật địch trên sân");
                }
                if (sawAllAllies && getAliveCreatures(team).isEmpty()) {
                    return fail("Không có quái vật đồng minh trên sân");
                }
                return fail("Không có mục tiêu hợp lệ trên sân");
            }
        }

        List<Map<String, Object>> events = new ArrayList<>();
        lockSummonedCreatures(team, events);
        currentStep = Step.SPELL;
        deck.discardFromHand(resolvedIndex);
        cardsPlayedCount++;

        List<String> spellEventTargets = new ArrayList<>();
        if (!boundSlots.isEmpty()) {
            for (int i = 0; i < targetSlots.size(); i++) {
                String sid = str(targetSlots.get(i).get("id"));
                String bVal = boundSlots.getOrDefault(sid, "");
                if (bVal.startsWith("LAND:")) {
                    String sTeam = slotTeams.getOrDefault(sid, "");
                    Integer sLand = slotLandIndices.get(sid);
                    PvpCreatureInstance occ = (sLand != null) ? getCreatureAt(sTeam, sLand) : null;
                    if (occ != null && occ.isAlive() && !spellEventTargets.contains(occ.getId())) {
                        spellEventTargets.add(occ.getId());
                    }
                } else if (!bVal.isEmpty() && !spellEventTargets.contains(bVal)) {
                    spellEventTargets.add(bVal);
                }
            }
        } else {
            for (Map<String, Object> step : steps) {
                if (!PvpSpellSpec.ROLE_EFFECT.equals(str(step.get("role")))) continue;
                String tm = str(step.get("targetMode"));
                if ("SELF_PLAYER".equals(tm) || "SELF_HERO".equals(tm) || "ENEMY_HERO".equals(tm)) continue;
                for (PvpCreatureInstance t : resolveSpellStepTargets(team, step, boundSlots, slotTeams, slotLandIndices)) {
                    if (!spellEventTargets.contains(t.getId())) spellEventTargets.add(t.getId());
                }
                if (!spellEventTargets.isEmpty()) break;
            }
        }
        events.add(Map.of(
                "event", "SPELL_CAST",
                "team", team,
                "cardCode", card.getCode(),
                "targetIds", spellEventTargets
        ));

        SpellContext ctx = new SpellContext(boundSlots, slotTeams, slotLandIndices);
        ctx.gravePick = gravePick;
        executeSpellV2(team, card, spec, ctx, events);
        checkWinCondition(events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome activateSkill(String team, String creatureId) {
        return activateSkill(team, creatureId, "");
    }

    public ActionOutcome activateSkill(String team, String creatureId, String targetId) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SKILL.ordinal()) return fail("Không thể dùng kĩ năng sau khi đã Tấn Công");

        PvpCreatureInstance c = getCreatureById(creatureId);
        if (c == null || !c.isAlive() || !c.getTeam().equals(team)) return fail("Quái vật không hợp lệ");
        String skillCode = c.getDef().getSkillCode();
        Map<String, Object> skillSpec = c.getDef().getSkillSpec();
        boolean hasCustomSpec = skillSpec != null && !str(skillSpec.get("effectType")).isEmpty();
        if ((skillCode == null || skillCode.isBlank() || "NONE".equals(skillCode)) && !hasCustomSpec) {
            return fail("Quái vật không có kĩ năng đặc biệt");
        }
        if (c.isBlocked(PvpStatusRegistry.BLOCK_SKILL)) {
            return fail(c.hasStatus(PvpStatusRegistry.STUN)
                    ? "Quái vật đang bị Choáng!"
                    : "Kĩ năng đang bị khóa!");
        }
        if (c.isSkillUsedThisTurn()) return fail("Đã dùng kĩ năng trong lượt này");
        if (c.isHasAttackedThisTurn()) return fail("Chỉ được dùng kĩ năng trước khi tấn công");
        String usageMode = hasCustomSpec ? str(skillSpec.get("usageMode")) : "COOLDOWN";
        if ("ONCE_PER_MATCH".equals(usageMode)) {
            if (c.isSkillUsedInMatch()) return fail("Kĩ năng chỉ dùng 1 lần mỗi trận");
        } else if (c.getSkillCooldownLeft() > 0) {
            return fail("Đang hồi chiêu");
        }

        String enemyTeam = getEnemyTeam(team);
        String condCode = hasCustomSpec ? str(skillSpec.get("condition")) : c.getDef().getSkillCondition();
        int condVal = hasCustomSpec ? asInt(skillSpec.get("conditionValue")) : 0;
        switch (condCode) {
            case "HP_BELOW_PCT" -> {
                int pct = condVal > 0 ? Math.max(1, Math.min(100, condVal)) : 70;
                if (c.hpRatio() * 100.0 >= pct) return fail("Chỉ kích hoạt khi HP dưới " + pct + "%");
            }
            case "LOW_HP_70" -> { if (c.hpRatio() >= 0.70) return fail("Chỉ kích hoạt khi HP dưới 70%"); }
            case "MIN_ALLIES" -> {
                int need = Math.max(1, condVal);
                if (getAliveCreatures(team).size() - 1 < need) return fail("Cần có ít nhất " + need + " đồng minh khác trên sân");
            }
            case "NEED_ALLY" -> { if (getAliveCreatures(team).size() < 2) return fail("Cần có ít nhất 1 đồng minh khác trên sân"); }
            case "NEED_OPPOSITE_ENEMY" -> {
                PvpCreatureInstance opp = getCreatureAt(enemyTeam, c.getLandIndex());
                if (opp == null || !opp.isAlive()) return fail("Cần có quái địch ở Land đối diện");
            }
            case "FROM_TURN" -> {
                int reqTurn = Math.max(1, condVal);
                if (turnNumber < reqTurn) return fail("Chỉ kích hoạt từ lượt " + reqTurn + " trở đi");
            }
            case "ONCE_PER_MATCH" -> { if (c.isSkillUsedInMatch()) return fail("Kĩ năng chỉ dùng 1 lần mỗi trận"); }
            default -> {}
        }

        if (hasCustomSpec) {
            String tm = str(skillSpec.get("targetMode"));
            if ("MANUAL_ENEMY".equals(tm)) {
                PvpCreatureInstance t = getCreatureById(targetId);
                if (t == null || !t.isAlive() || t.getTeam().equals(team)) {
                    return fail("Cần chọn 1 quái vật địch đang sống");
                }
            } else if ("MANUAL_ALLY".equals(tm)) {
                PvpCreatureInstance t = getCreatureById(targetId);
                if (t == null || !t.isAlive() || !t.getTeam().equals(team)) {
                    return fail("Cần chọn 1 quái vật phe ta đang sống");
                }
            } else if ("MANUAL_ANY".equals(tm)) {
                PvpCreatureInstance t = getCreatureById(targetId);
                if (t == null || !t.isAlive()) {
                    return fail("Cần chọn 1 mục tiêu đang sống");
                }
            }
        }

        List<Map<String, Object>> events = new ArrayList<>();
        lockSummonedCreatures(team, events);
        currentStep = Step.SKILL;
        c.setSkillUsedThisTurn(true);
        c.setSkillUsedInMatch(true);

        String skillName = c.getDef().getSkillName();
        if (skillName == null || skillName.isBlank()) skillName = "Kĩ năng";
        events.add(Map.of(
                "event", "SKILL_ACTIVATED",
                "team", team,
                "creatureId", c.getId(),
                "skillName", skillName
        ));

        if (hasCustomSpec) {
            if (!"ONCE_PER_MATCH".equals(usageMode)) {
                int cd = asInt(skillSpec.get("cooldown"));
                if (cd > 0) c.setSkillCooldownLeft(cd);
            }
            executeSkillSpec(c, skillSpec, targetId, true, events);
        } else {
            switch (skillCode) {
                case "SHIELD_BASH" -> {
                    c.setTempAtkBonusThisTurn(c.getTempAtkBonusThisTurn() + 4);
                    events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", c.getId(), "stat", "ATK", "amount", 4));
                }
                case "EMBER_SPARK" -> {
                    c.setSkillCooldownLeft(2);
                    PvpCreatureInstance opp = getCreatureAt(enemyTeam, c.getLandIndex());
                    if (opp != null && opp.isAlive()) {
                        if (PvpEffectResolver.consumeSpellImmune(opp)) {
                            events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", opp.getId(), "statusType", "SPELL_IMMUNE"));
                        } else {
                            applyStatusWithEvent(opp, "BURN", 2, 4, events);
                        }
                    }
                }
                case "TOXIC_SPIT" -> {
                    c.setSkillCooldownLeft(1);
                    PvpCreatureInstance opp = getCreatureAt(enemyTeam, c.getLandIndex());
                    if (opp != null && opp.isAlive()) {
                        if (PvpEffectResolver.consumeSpellImmune(opp)) {
                            events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", opp.getId(), "statusType", "SPELL_IMMUNE"));
                        } else {
                            applyDamageWithEvent(opp, 6, true, "SKILL", events);
                            if (opp.isAlive()) {
                                applyStatusWithEvent(opp, "POISON", 2, 3, events);
                            }
                        }
                    }
                }
                case "HOWL_HEAL" -> {
                    c.setSkillCooldownLeft(2);
                    for (PvpCreatureInstance ally : getAliveCreatures(team)) {
                        int healed = PvpEffectResolver.applyHeal(ally, 6);
                        if (healed > 0) {
                            events.add(Map.of("event", "CREATURE_HEALED", "creatureId", ally.getId(), "amount", healed));
                        }
                    }
                }
                case "DRAGON_ROAR" -> {
                    PvpEffectResolver.applyAtkBuff(c, 5);
                    events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", c.getId(), "stat", "ATK", "amount", 5));
                    for (PvpCreatureInstance enemy : getAliveCreatures(enemyTeam)) {
                        if (PvpEffectResolver.consumeSpellImmune(enemy)) {
                            events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", enemy.getId(), "statusType", "SPELL_IMMUNE"));
                        } else {
                            applyDamageWithEvent(enemy, 6, false, "SKILL", events);
                        }
                    }
                }
                default -> {}
            }
        }

        checkWinCondition(events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome attackWithCreature(String team, String creatureId) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (plyCount <= 1) return fail("Người chơi đi trước không được tấn công ở Lượt 1");
        if (currentStep.ordinal() > Step.ATTACK.ordinal()) return fail("Không thể tấn công ở bước hiện tại");

        PvpCreatureInstance attacker = getCreatureById(creatureId);
        if (attacker == null || !attacker.isAlive() || !attacker.getTeam().equals(team)) {
            return fail("Quái vật không hợp lệ");
        }
        if (attacker.isHasAttackedThisTurn()) {
            return fail("Quái vật này đã tấn công trong lượt rồi");
        }
        if (attacker.isBlocked(PvpStatusRegistry.BLOCK_ATTACK)) {
            return fail(attacker.hasStatus(PvpStatusRegistry.STUN)
                    ? "Quái vật đang bị Choáng, không thể tấn công!"
                    : "Quái vật đang bị cấm tấn công!");
        }

        List<Map<String, Object>> events = new ArrayList<>();
        lockSummonedCreatures(team, events);
        currentStep = Step.ATTACK;
        attacker.setHasAttackedThisTurn(true);

        String enemyTeam = getEnemyTeam(team);
        PvpCreatureInstance target = getCreatureAt(enemyTeam, attacker.getLandIndex());
        int dmg = attacker.getEffectiveAtk();

        if (target != null && target.isAlive()) {
            events.add(Map.of(
                    "event", "ATTACK_EXECUTED",
                    "attackerId", attacker.getId(),
                    "targetId", target.getId(),
                    "targetLand", attacker.getLandIndex(),
                    "hitHero", false
            ));
            triggerPassiveEvent(attacker, "ON_ATTACK", target.getId(), events);
            boolean targetSilenced = target.isBlocked(PvpStatusRegistry.BLOCK_PASSIVE);
            applyDamageWithEvent(target, dmg, false, "ATTACK", events);
            if (target.isAlive()) {
                triggerPassiveEvent(target, "ON_HIT", attacker.getId(), events);
            }
            if ("VENOM_SKIN".equals(target.getDef().getPassiveCode()) && !targetSilenced && attacker.isAlive()) {
                applyStatusWithEvent(attacker, "POISON", 2, 3, events);
            }
        } else {
            events.add(Map.of(
                    "event", "ATTACK_EXECUTED",
                    "attackerId", attacker.getId(),
                    "targetId", "",
                    "targetLand", attacker.getLandIndex(),
                    "hitHero", true
            ));
            triggerPassiveEvent(attacker, "ON_ATTACK", "", events);
            int dealt = damageHero(enemyTeam, dmg);
            events.add(Map.of(
                    "event", "HERO_DAMAGED",
                    "team", enemyTeam,
                    "damage", dealt,
                    "remainingHp", getHeroHp(enemyTeam)
            ));
        }

        checkWinCondition(events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome attackAll(String team) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (plyCount <= 1) return fail("Người chơi đi trước không được tấn công ở Lượt 1");
        if (currentStep.ordinal() > Step.ATTACK.ordinal()) return fail("Không thể tấn công ở bước hiện tại");

        List<Map<String, Object>> allEvents = new ArrayList<>();
        boolean anyAttacked = false;
        for (int i = 0; i < LAND_COUNT; i++) {
            if (isGameOver()) break;
            PvpCreatureInstance attacker = getCreatureAt(team, i);
            if (attacker != null && attacker.isAlive()
                    && !attacker.isHasAttackedThisTurn()
                    && !attacker.isBlocked(PvpStatusRegistry.BLOCK_ATTACK)) {
                ActionOutcome stepOutcome = attackWithCreature(team, attacker.getId());
                if (stepOutcome.ok()) {
                    anyAttacked = true;
                    allEvents.addAll(stepOutcome.events());
                }
            }
        }
        if (!anyAttacked) {
            return fail("Không có quái vật nào sẵn sàng tấn công");
        }
        return new ActionOutcome(true, "", allEvents);
    }

    public ActionOutcome endTurn(String team) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");

        List<Map<String, Object>> events = new ArrayList<>();
        if (pendingChoice != null) {
            autoResolvePendingChoice(events);
        }
        lockSummonedCreatures(team, events);
        for (PvpCreatureInstance c : getAliveCreatures(team)) {
            c.setSummonedThisTurn(false);
            c.setTempAtkBonusThisTurn(0);
            PvpEffectResolver.tickEndOfTurnStatuses(c);
        }
        for (int landIdx = 0; landIdx < LAND_COUNT; landIdx++) {
            PvpLandState land = getLandState(team, landIdx);
            if (land != null && land.tickTurnEnd()) {
                syncLandAurasForLand(team, landIdx);
                events.add(Map.of(
                        "event", "LAND_STATUS_CHANGED",
                        "team", team,
                        "landIndex", landIdx,
                        "statuses", land.toStatusListMap()
                ));
            }
        }
        beginTurn(getEnemyTeam(team), events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome resolveChoice(String team, String optionId) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (pendingChoice == null || currentStep != Step.AWAITING_CHOICE) {
            return fail("Không có lựa chọn nào đang chờ");
        }
        if (!pendingChoice.team().equals(team)) {
            return fail("Chưa tới lượt lựa chọn của bạn");
        }
        PendingChoice ch = pendingChoice;
        String picked = optionId == null ? "" : optionId.trim();
        boolean valid = false;
        for (Map<String, Object> opt : ch.options()) {
            if (picked.equals(str(opt.get("optionId")))) {
                valid = true;
                break;
            }
        }
        if (!valid) {
            return fail("Lựa chọn không hợp lệ");
        }
        List<Map<String, Object>> events = new ArrayList<>();
        applyPendingChoiceSelection(ch, picked, events);
        return new ActionOutcome(true, "", events);
    }

    private void autoResolvePendingChoice(List<Map<String, Object>> events) {
        if (pendingChoice == null) return;
        PendingChoice ch = pendingChoice;
        if (ch.options().isEmpty()) {
            pendingChoice = null;
            currentStep = ch.returnStep();
            return;
        }
        String fallbackId = str(ch.options().get(0).get("optionId"));
        applyPendingChoiceSelection(ch, fallbackId, events);
    }

    private void applyPendingChoiceSelection(PendingChoice ch, String pickedId, List<Map<String, Object>> events) {
        String discardedCode = "";
        String drawnCode = "";
        if ("PEEK_AND_DISCARD".equals(ch.kind())) {
            PvpDeckManager oppDeck = getDeck(getEnemyTeam(ch.team()));
            int idx = oppDeck.findHandIndexByInstanceId(pickedId);
            if (idx >= 0) {
                CardDefinition removed = oppDeck.discardFromHand(idx);
                if (removed != null) discardedCode = removed.getCode();
            }
        } else if ("SEARCH_DECK".equals(ch.kind())) {
            PvpDeckManager myDeck = getDeck(ch.team());
            try {
                int idx = Integer.parseInt(pickedId);
                if (idx >= 0 && idx < myDeck.getDrawPile().size()) {
                    CardDefinition card = myDeck.getDrawPile().remove(idx);
                    if (card != null) {
                        drawnCode = card.getCode();
                        myDeck.addToHandOrDiscard(card);
                    }
                }
            } catch (NumberFormatException ignored) {}
        }
        pendingChoice = null;
        currentStep = ch.returnStep();
        Map<String, Object> ev = new LinkedHashMap<>();
        ev.put("event", "CHOICE_RESOLVED");
        ev.put("team", ch.team());
        ev.put("choiceId", ch.choiceId());
        ev.put("kind", ch.kind());
        ev.put("optionId", pickedId);
        if (!discardedCode.isEmpty()) ev.put("discardedCardCode", discardedCode);
        if (!drawnCode.isEmpty()) ev.put("drawnCardCode", drawnCode);
        events.add(ev);
    }

    public ActionOutcome forceEndActiveTurn() {
        return endTurn(activeTeam);
    }

    public void forfeit(String losingTeam, List<Map<String, Object>> events) {
        if (isGameOver()) return;
        winnerTeam = getEnemyTeam(losingTeam);
        currentStep = Step.GAME_OVER;
        events.add(Map.of("event", "MATCH_ENDED", "winnerTeam", winnerTeam, "reason", "FORFEIT"));
    }

    private void beginTurn(String team, List<Map<String, Object>> events) {
        if (isGameOver()) return;
        activeTeam = team;
        plyCount++;
        if (team.equals(firstTeam)) {
            turnNumber++;
        }
        currentStep = Step.SUMMON;

        if (plyCount > 2) { // First turn for each player uses their 5-card opening hand
            getDeck(team).draw(TURN_DRAW);
        }

        for (int landIdx = 0; landIdx < LAND_COUNT; landIdx++) {
            propagateLandElementalsToCreature(team, landIdx, events);
        }

        for (PvpCreatureInstance c : getAliveCreatures(team)) {
            c.setSummonedThisTurn(false);
            c.setHasAttackedThisTurn(false);
            c.setSkillUsedThisTurn(false);
            c.setTempAtkBonusThisTurn(0);
            if (c.getSkillCooldownLeft() > 0) {
                c.setSkillCooldownLeft(c.getSkillCooldownLeft() - 1);
            }
            for (PvpEffectResolver.StatusTickEvent tick : PvpEffectResolver.tickStatuses(c)) {
                if ("HEAL".equals(tick.kind())) {
                    events.add(Map.of(
                            "event", "CREATURE_HEALED",
                            "creatureId", c.getId(),
                            "amount", tick.healAmount()
                    ));
                } else {
                    events.add(Map.of(
                            "event", "CREATURE_DAMAGED",
                            "creatureId", c.getId(),
                            "hpDamage", tick.hpDamage(),
                            "shieldAbsorbed", tick.shieldAbsorbed(),
                            "hpAfter", c.getHp(),
                            "shieldAfter", c.getShield(),
                            "sourceType", tick.statusType()
                    ));
                    if (tick.died()) {
                        handleCreatureDeath(c, tick.wasSilenced(), events);
                    }
                }
            }
            if (c.isAlive()) {
                triggerPassiveEvent(c, "ON_TURN_START", "", events);
            }
        }

        for (int landIdx = 0; landIdx < LAND_COUNT; landIdx++) {
            PvpLandState land = getLandState(team, landIdx);
            if (land == null) continue;
            PvpLandState.TurnStartResult landTick = land.tickTurnStart();
            if (landTick.hazardDamage() > 0) {
                PvpCreatureInstance occ = getCreatureAt(team, landIdx);
                if (occ != null && occ.isAlive()) {
                    applyDamageWithEventResult(occ, landTick.hazardDamage(), true, PvpEffectResolver.CHANNEL_LAND_HAZARD, events);
                }
            }
            if (landTick.expired()) {
                events.add(Map.of(
                        "event", "LAND_STATUS_CHANGED",
                        "team", team,
                        "landIndex", landIdx,
                        "statuses", land.toStatusListMap()
                ));
            }
        }

        if (!checkWinCondition(events)) {
            events.add(Map.of("event", "TURN_CHANGED", "activeTeam", activeTeam, "turnNumber", turnNumber));
        }
    }

    private void applyPassiveOnSummon(PvpCreatureInstance c, List<Map<String, Object>> events) {
        Map<String, Object> pSpec = c.getDef().getPassiveSpec();
        if (pSpec != null && !str(pSpec.get("effectType")).isEmpty()) {
            String trig = str(pSpec.get("trigger"));
            if (trig.isEmpty() || "ON_SUMMON".equals(trig)) {
                c.setPendingSummonPassive(true);
            }
            return;
        }
        switch (c.getDef().getPassiveCode()) {
            case "TOUGH_HUSK" -> {
                int gained = PvpEffectResolver.applyMaxHpBuff(c, 8);
                if (gained > 0) {
                    events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", c.getId(), "stat", "MAX_HP", "amount", gained));
                }
            }
            case "BLAZING_AURA" -> {
                PvpEffectResolver.applyAtkBuff(c, 2);
                events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", c.getId(), "stat", "ATK", "amount", 2));
            }
            case "PACK_SPIRIT" -> {
                int healed = PvpEffectResolver.applyHeal(c, 4);
                if (healed > 0) {
                    events.add(Map.of("event", "CREATURE_HEALED", "creatureId", c.getId(), "amount", healed));
                }
                for (int adj : new int[]{c.getLandIndex() - 1, c.getLandIndex() + 1}) {
                    PvpCreatureInstance ally = getCreatureAt(c.getTeam(), adj);
                    if (ally != null && ally.isAlive()) {
                        PvpEffectResolver.applyAtkBuff(ally, 2);
                        c.getGrantedAllyAtkBuffs().add(new PvpCreatureInstance.GrantedBuff(ally.getId(), 2));
                        events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", ally.getId(), "stat", "ATK", "amount", 2));
                    }
                }
            }
            case "PYRO_SCALE" -> {
                PvpEffectResolver.applyAtkBuff(c, 3);
                c.setDefense(c.getDefense() + 2);
                events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", c.getId(), "stat", "ATK", "amount", 3));
            }
            default -> {}
        }
    }

    private void triggerPassiveEvent(PvpCreatureInstance c, String triggerName, String contextTargetId, List<Map<String, Object>> events) {
        if (c == null) return;
        if (c.isBlocked(PvpStatusRegistry.BLOCK_PASSIVE)) return;
        Map<String, Object> pSpec = c.getDef().getPassiveSpec();
        if (pSpec == null || str(pSpec.get("effectType")).isEmpty()) return;
        String trig = str(pSpec.get("trigger"));
        if (trig.isEmpty()) trig = "ON_SUMMON";
        if (!triggerName.equals(trig)) return;
        executeSkillSpec(c, pSpec, contextTargetId, false, events);
    }

    private List<PvpCreatureInstance> resolveSpecTargets(PvpCreatureInstance caster, String targetMode, String manualTargetId) {
        List<PvpCreatureInstance> out = new ArrayList<>();
        String team = caster.getTeam();
        String enemyTeam = getEnemyTeam(team);
        switch (targetMode) {
            case "SELF" -> { if (caster.isAlive()) out.add(caster); }
            case "TARGET_OF_EVENT" -> {
                PvpCreatureInstance evT = getCreatureById(manualTargetId);
                if (evT != null && evT.isAlive()) out.add(evT);
            }
            case "OPPOSITE_ENEMY" -> {
                PvpCreatureInstance opp = getCreatureAt(enemyTeam, caster.getLandIndex());
                if (opp != null && opp.isAlive()) out.add(opp);
            }
            case "LEFT_ALLY" -> {
                PvpCreatureInstance l = getCreatureAt(team, caster.getLandIndex() - 1);
                if (l != null && l.isAlive()) out.add(l);
            }
            case "RIGHT_ALLY" -> {
                PvpCreatureInstance r = getCreatureAt(team, caster.getLandIndex() + 1);
                if (r != null && r.isAlive()) out.add(r);
            }
            case "ADJACENT_ALLIES" -> {
                for (int idx : new int[]{caster.getLandIndex() - 1, caster.getLandIndex() + 1}) {
                    PvpCreatureInstance adj = getCreatureAt(team, idx);
                    if (adj != null && adj.isAlive()) out.add(adj);
                }
            }
            case "ALL_ENEMIES" -> out.addAll(getAliveCreatures(enemyTeam));
            case "ALL_ALLIES" -> out.addAll(getAliveCreatures(team));
            case "LOWEST_HP_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "HP", true); if (p != null) out.add(p); }
            case "LOWEST_ATK_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "ATK", true); if (p != null) out.add(p); }
            case "LOWEST_DEF_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "DEF", true); if (p != null) out.add(p); }
            case "LOWEST_HP_ENEMY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(enemyTeam), "HP", true); if (p != null) out.add(p); }
            case "HIGHEST_ATK_ENEMY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(enemyTeam), "ATK", false); if (p != null) out.add(p); }
            case "LOWEST_DEF_ENEMY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(enemyTeam), "DEF", true); if (p != null) out.add(p); }
            case "MANUAL_ENEMY" -> {
                PvpCreatureInstance t = getCreatureById(manualTargetId);
                if (t != null && t.isAlive() && !t.getTeam().equals(team)) out.add(t);
            }
            case "MANUAL_ALLY" -> {
                PvpCreatureInstance t = getCreatureById(manualTargetId);
                if (t != null && t.isAlive() && t.getTeam().equals(team)) out.add(t);
            }
            case "MANUAL_ANY" -> {
                PvpCreatureInstance t = getCreatureById(manualTargetId);
                if (t != null && t.isAlive()) out.add(t);
            }
            default -> {}
        }
        return out;
    }

    private PvpCreatureInstance pickByStat(List<PvpCreatureInstance> list, String stat, boolean findMin) {
        if (list.isEmpty()) return null;
        PvpCreatureInstance best = list.get(0);
        int bestVal = statValue(best, stat);
        for (int i = 1; i < list.size(); i++) {
            PvpCreatureInstance cur = list.get(i);
            int val = statValue(cur, stat);
            if ((findMin && val < bestVal) || (!findMin && val > bestVal)) {
                best = cur;
                bestVal = val;
            }
        }
        return best;
    }

    private int statValue(PvpCreatureInstance c, String stat) {
        return switch (stat) {
            case "ATK" -> c.getEffectiveAtk();
            case "DEF" -> c.getEffectiveDefense();
            default -> c.getHp();
        };
    }

    private void executeSkillSpec(
            PvpCreatureInstance caster,
            Map<String, Object> spec,
            String manualTargetId,
            boolean isActiveSkill,
            List<Map<String, Object>> events
    ) {
        String effType = str(spec.get("effectType"));
        String targetMode = str(spec.get("targetMode"));
        if (targetMode.isEmpty()) targetMode = "SELF";
        int hpVal = asInt(spec.get("hpValue"));
        int maxHpVal = asInt(spec.get("maxHpValue")) + asInt(spec.get("shieldValue"));
        int atkVal = asInt(spec.get("atkValue"));
        int defVal = asInt(spec.get("defValue"));
        boolean armorPierce = Boolean.TRUE.equals(spec.get("armorPierce"));
        int charges = Math.max(0, asInt(spec.get("charges")));
        int turns = Math.max(0, asInt(spec.get("turns")));
        String durMode = str(spec.get("durationMode"));
        if (durMode.isEmpty()) durMode = "TURNS";
        String statusType = str(spec.get("status"));
        int statusTurns = Math.max(1, asInt(spec.get("statusTurns")));
        int statusVal = Math.max(0, asInt(spec.get("statusValue")));

        if ("ENEMY_HERO".equals(targetMode)) {
            if ("DAMAGE_DEBUFF".equals(effType) && hpVal > 0) {
                String enemyTeam = getEnemyTeam(caster.getTeam());
                int dealt = damageHero(enemyTeam, hpVal);
                events.add(Map.of(
                        "event", "HERO_DAMAGED",
                        "team", enemyTeam,
                        "damage", dealt,
                        "remainingHp", getHeroHp(enemyTeam)
                ));
            }
            return;
        }

        List<PvpCreatureInstance> targets = resolveSpecTargets(caster, targetMode, manualTargetId);
        for (PvpCreatureInstance t : targets) {
            if (!t.isAlive()) continue;
            boolean isEnemyTarget = !t.getTeam().equals(caster.getTeam());
            switch (effType) {
                case "DAMAGE_DEBUFF" -> {
                    if (isEnemyTarget && isActiveSkill && PvpEffectResolver.consumeSpellImmune(t)) {
                        events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", t.getId(), "statusType", "SPELL_IMMUNE"));
                        continue;
                    }
                    if (hpVal > 0) {
                        applyDamageWithEvent(t, hpVal, armorPierce, "SKILL", events);
                    }
                    if (!t.isAlive()) continue;
                    if (atkVal > 0) {
                        int dAtk = PvpEffectResolver.applyAtkBuff(t, -atkVal);
                        if (dAtk != 0) events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", "ATK", "amount", dAtk));
                    }
                    if (defVal > 0) {
                        int dDef = PvpEffectResolver.applyDefBuff(t, -defVal);
                        if (dDef != 0) events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", "DEF", "amount", dDef));
                    }
                    if (!statusType.isEmpty()) {
                        applyStatusWithEvent(t, statusType, statusTurns, statusVal, events);
                    }
                }
                case "BUFF" -> {
                    if (maxHpVal > 0) {
                        int gMax = PvpEffectResolver.applyMaxHpBuff(t, maxHpVal);
                        if (gMax > 0) events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", "MAX_HP", "amount", gMax));
                    }
                    if (hpVal > 0) {
                        int healed = PvpEffectResolver.applyHeal(t, hpVal);
                        if (healed > 0) events.add(Map.of("event", "CREATURE_HEALED", "creatureId", t.getId(), "amount", healed));
                    }
                    if (atkVal > 0) {
                        int gAtk = PvpEffectResolver.applyAtkBuff(t, atkVal);
                        if (gAtk != 0) events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", "ATK", "amount", gAtk));
                    }
                    if (defVal > 0) {
                        int gDef = PvpEffectResolver.applyDefBuff(t, defVal);
                        if (gDef != 0) events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", "DEF", "amount", gDef));
                    }
                }
                case "DAMAGE_IMMUNE" -> applyStatusWithEvent(t, "DAMAGE_IMMUNE", 0, 0, Math.max(1, charges), events);
                case "SPELL_IMMUNE" -> {
                    if ("HITS".equals(durMode)) {
                        applyStatusWithEvent(t, "SPELL_IMMUNE", 0, 0, Math.max(1, charges), events);
                    } else {
                        applyStatusWithEvent(t, "SPELL_IMMUNE", Math.max(1, turns), 0, 0, events);
                    }
                }
                case "SKILL_LOCK" -> {
                    if (isEnemyTarget && isActiveSkill && PvpEffectResolver.consumeSpellImmune(t)) {
                        events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", t.getId(), "statusType", "SPELL_IMMUNE"));
                        continue;
                    }
                    applyStatusWithEvent(t, "SKILL_LOCK", Math.max(1, turns), 0, 0, events);
                }
                default -> {}
            }
        }
    }

    private static final class SpellContext {
        final Map<String, String> slots;
        final Map<String, String> slotTeams;
        final Map<String, Integer> slotLandIndices;
        final java.util.Set<String> blockedByImmune = new java.util.HashSet<>();
        int lastDamageDealt = 0;
        int totalDamageDealt = 0;
        int lastKilledCount = 0;
        boolean anyKilled = false;
        int lastRemovedStatusCount = 0;
        GravePick gravePick = null;

        SpellContext(Map<String, String> slots, Map<String, String> slotTeams, Map<String, Integer> slotLandIndices) {
            this.slots = slots;
            this.slotTeams = slotTeams;
            this.slotLandIndices = slotLandIndices;
        }
    }

    private ActionOutcome checkSpellCastCondition(String team, Map<String, Object> spec) {
        if (!(spec.get("castCondition") instanceof Map<?, ?> cond)) {
            return new ActionOutcome(true, "", List.of());
        }
        String ct = str(cond.get("type")).toUpperCase(java.util.Locale.ROOT);
        int cv = asInt(cond.get("value"));
        String cf = PvpSpellSpec.normalizeFaction(str(cond.get("faction")));
        switch (ct) {
            case "FROM_TURN" -> {
                int reqTurn = Math.max(1, cv);
                if (turnNumber < reqTurn) {
                    return fail("Chỉ dùng được từ Lượt " + reqTurn + " trở đi");
                }
            }
            case "MIN_ALLIES" -> {
                int need = Math.max(1, cv);
                if (getAliveCreatures(team).size() < need) {
                    return fail("Cần có ít nhất " + need + " đồng minh trên sân");
                }
            }
            case "HAS_FACTION" -> {
                boolean matched = false;
                for (PvpCreatureInstance ally : getAliveCreatures(team)) {
                    if (PvpSpellSpec.normalizeFaction(ally.getDef().getFaction()).equals(cf)) {
                        matched = true;
                        break;
                    }
                }
                if (!matched) {
                    return fail("Cần có đồng minh hệ " + PvpSpellSpec.factionLabel(cf) + " trên sân");
                }
            }
            case "HERO_HP_BELOW_PCT" -> {
                int pct = cv > 0 ? Math.max(1, Math.min(100, cv)) : 50;
                if (getHeroHp(team) * 100 >= DEFAULT_HERO_HP * pct) {
                    return fail("Chỉ dùng được khi HP Chủ Tướng dưới " + pct + "%");
                }
            }
            default -> {}
        }
        return new ActionOutcome(true, "", List.of());
    }

    private LandCoord parseLandTarget(String casterTeam, String rawId) {
        if (rawId == null) return null;
        String norm = rawId.trim().toUpperCase(java.util.Locale.ROOT);
        if (!norm.startsWith("LAND:")) return null;
        String[] parts = norm.split(":");
        if (parts.length != 3) return null;
        int idx;
        try {
            idx = Integer.parseInt(parts[2].trim());
        } catch (NumberFormatException ex) {
            return null;
        }
        if (idx < 0 || idx >= LAND_COUNT) return null;
        String enemyTeam = getEnemyTeam(casterTeam);
        String resolvedTeam = switch (parts[1].trim()) {
            case "ALLY", "SELF", "PLAYER" -> casterTeam;
            case "ENEMY", "OPPONENT" -> enemyTeam;
            case TEAM_HOST -> TEAM_HOST;
            case TEAM_GUEST -> TEAM_GUEST;
            default -> "";
        };
        if (resolvedTeam.isEmpty()) return null;
        return new LandCoord(resolvedTeam, idx);
    }

    private static boolean matchesLandSlotFilter(String casterTeam, String targetTeam, String filter) {
        if (targetTeam == null || targetTeam.isEmpty()) return false;
        return switch (filter == null ? "" : filter.toUpperCase(java.util.Locale.ROOT)) {
            case "ENEMY_LAND" -> !targetTeam.equals(casterTeam);
            case "ALLY_LAND" -> targetTeam.equals(casterTeam);
            case "ANY_LAND" -> true;
            default -> false;
        };
    }

    private static boolean matchesSlotFilter(String team, PvpCreatureInstance t, String filter) {
        if (t == null || !t.isAlive()) return false;
        return switch (filter == null ? "" : filter.toUpperCase(java.util.Locale.ROOT)) {
            case "ENEMY_CREATURE" -> !t.getTeam().equals(team);
            case "ALLY_CREATURE" -> t.getTeam().equals(team);
            case "ANY_CREATURE" -> true;
            default -> false;
        };
    }

    private static String slotMismatchMessage(String filter) {
        return switch (filter == null ? "" : filter.toUpperCase(java.util.Locale.ROOT)) {
            case "ENEMY_CREATURE" -> "Cần chọn 1 quái vật phe địch đang sống";
            case "ALLY_CREATURE" -> "Cần chọn 1 quái vật phe ta đang sống";
            case "ANY_CREATURE" -> "Cần chọn 1 quái vật đang sống";
            case "ENEMY_LAND" -> "Cần chọn 1 Ô Đất bên phe địch";
            case "ALLY_LAND" -> "Cần chọn 1 Ô Đất bên phe ta";
            case "ANY_LAND" -> "Cần chọn 1 Ô Đất trên sân";
            default -> "Mục tiêu không hợp lệ";
        };
    }

    private List<PvpCreatureInstance> resolveSpellStepTargets(
            String team,
            Map<String, Object> step,
            Map<String, String> boundSlots,
            Map<String, String> slotTeams,
            Map<String, Integer> slotLandIndices
    ) {
        List<PvpCreatureInstance> out = new ArrayList<>();
        String enemyTeam = getEnemyTeam(team);
        String mode = str(step.get("targetMode")).toUpperCase(java.util.Locale.ROOT);
        String normFaction = PvpSpellSpec.normalizeFaction(str(step.get("faction")));
        switch (mode) {
            case "T0", "T1" -> {
                String bVal = boundSlots.getOrDefault(mode, "");
                PvpCreatureInstance target;
                if (bVal.startsWith("LAND:")) {
                    String sTeam = slotTeams.getOrDefault(mode, "");
                    Integer sLand = slotLandIndices.get(mode);
                    target = (sLand != null) ? getCreatureAt(sTeam, sLand) : null;
                } else {
                    target = getCreatureById(bVal);
                }
                if (target != null && target.isAlive()) out.add(target);
            }
            case "ADJACENT_TO_T0" -> {
                String t0Team = slotTeams.getOrDefault("T0", "");
                Integer t0Land = slotLandIndices.get("T0");
                if (!t0Team.isEmpty() && t0Land != null && t0Land >= 0) {
                    for (int adjIdx : new int[]{t0Land - 1, t0Land + 1}) {
                        PvpCreatureInstance adj = getCreatureAt(t0Team, adjIdx);
                        if (adj != null && adj.isAlive()) out.add(adj);
                    }
                }
            }
            case "ALL_ENEMIES", "ALL_ENEMY_LANDS" -> out.addAll(getAliveCreatures(enemyTeam));
            case "ALL_ALLIES", "ALL_ALLY_LANDS" -> out.addAll(getAliveCreatures(team));
            case "ALL_CREATURES", "ALL_LANDS" -> {
                out.addAll(getAliveCreatures(team));
                out.addAll(getAliveCreatures(enemyTeam));
            }
            case "FACTION_ALLIES" -> {
                for (PvpCreatureInstance c : getAliveCreatures(team)) {
                    if (PvpSpellSpec.normalizeFaction(c.getDef().getFaction()).equals(normFaction)) {
                        out.add(c);
                    }
                }
            }
            case "FACTION_ENEMIES" -> {
                for (PvpCreatureInstance c : getAliveCreatures(enemyTeam)) {
                    if (PvpSpellSpec.normalizeFaction(c.getDef().getFaction()).equals(normFaction)) {
                        out.add(c);
                    }
                }
            }
            case "LOWEST_HP_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "HP", true); if (p != null) out.add(p); }
            case "LOWEST_ATK_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "ATK", true); if (p != null) out.add(p); }
            case "LOWEST_DEF_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "DEF", true); if (p != null) out.add(p); }
            case "HIGHEST_ATK_ALLY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(team), "ATK", false); if (p != null) out.add(p); }
            case "LOWEST_HP_ENEMY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(enemyTeam), "HP", true); if (p != null) out.add(p); }
            case "HIGHEST_ATK_ENEMY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(enemyTeam), "ATK", false); if (p != null) out.add(p); }
            case "LOWEST_DEF_ENEMY" -> { PvpCreatureInstance p = pickByStat(getAliveCreatures(enemyTeam), "DEF", true); if (p != null) out.add(p); }
            default -> {}
        }
        return out;
    }

    private List<LandCoord> resolveSpellStepLands(
            String team,
            Map<String, Object> step,
            Map<String, String> slotTeams,
            Map<String, Integer> slotLandIndices
    ) {
        List<LandCoord> out = new ArrayList<>();
        String enemyTeam = getEnemyTeam(team);
        String mode = str(step.get("targetMode")).toUpperCase(java.util.Locale.ROOT);
        switch (mode) {
            case "T0", "T1" -> {
                String sTeam = slotTeams.getOrDefault(mode, "");
                Integer sLand = slotLandIndices.get(mode);
                if (!sTeam.isEmpty() && sLand != null && sLand >= 0 && sLand < LAND_COUNT) {
                    out.add(new LandCoord(sTeam, sLand));
                }
            }
            case "ADJACENT_TO_T0" -> {
                String t0Team = slotTeams.getOrDefault("T0", "");
                Integer t0Land = slotLandIndices.get("T0");
                if (!t0Team.isEmpty() && t0Land != null && t0Land >= 0) {
                    for (int adjIdx : new int[]{t0Land - 1, t0Land + 1}) {
                        if (adjIdx >= 0 && adjIdx < LAND_COUNT) {
                            out.add(new LandCoord(t0Team, adjIdx));
                        }
                    }
                }
            }
            case "ALL_ENEMY_LANDS" -> {
                for (int i = 0; i < LAND_COUNT; i++) out.add(new LandCoord(enemyTeam, i));
            }
            case "ALL_ALLY_LANDS" -> {
                for (int i = 0; i < LAND_COUNT; i++) out.add(new LandCoord(team, i));
            }
            case "ALL_LANDS" -> {
                for (int i = 0; i < LAND_COUNT; i++) out.add(new LandCoord(team, i));
                for (int i = 0; i < LAND_COUNT; i++) out.add(new LandCoord(enemyTeam, i));
            }
            case "ALL_ENEMIES" -> {
                for (PvpCreatureInstance c : getAliveCreatures(enemyTeam)) out.add(new LandCoord(enemyTeam, c.getLandIndex()));
            }
            case "ALL_ALLIES" -> {
                for (PvpCreatureInstance c : getAliveCreatures(team)) out.add(new LandCoord(team, c.getLandIndex()));
            }
            case "ALL_CREATURES" -> {
                for (PvpCreatureInstance c : getAliveCreatures(team)) out.add(new LandCoord(team, c.getLandIndex()));
                for (PvpCreatureInstance c : getAliveCreatures(enemyTeam)) out.add(new LandCoord(enemyTeam, c.getLandIndex()));
            }
            default -> {
                for (PvpCreatureInstance c : resolveSpellStepTargets(team, step, Map.of(), slotTeams, slotLandIndices)) {
                    out.add(new LandCoord(c.getTeam(), c.getLandIndex()));
                }
            }
        }
        return out;
    }

    private void executeSpellV2(
            String team,
            CardDefinition card,
            Map<String, Object> spec,
            SpellContext ctx,
            List<Map<String, Object>> events
    ) {
        String enemyTeam = getEnemyTeam(team);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> steps = (List<Map<String, Object>>) spec.get("steps");

        for (Map<String, Object> step : steps) {
            String runIf = str(step.get("runIf")).toUpperCase(java.util.Locale.ROOT);
            if (PvpSpellSpec.RUN_ON_KILL.equals(runIf) && !ctx.anyKilled) continue;
            if (PvpSpellSpec.RUN_ON_HIT.equals(runIf) && ctx.totalDamageDealt <= 0) continue;

            ctx.lastDamageDealt = 0;
            ctx.lastKilledCount = 0;
            ctx.lastRemovedStatusCount = 0;

            String effType = str(step.get("effectType")).toUpperCase(java.util.Locale.ROOT);
            String targetMode = str(step.get("targetMode")).toUpperCase(java.util.Locale.ROOT);
            int amount = asInt(step.get("amount"));

            switch (effType) {
                case "PAY_HERO_HP" -> {
                    int costHp = Math.max(1, amount);
                    int dealt = damageHero(team, costHp);
                    if (dealt > 0) {
                        events.add(Map.of(
                                "event", "HERO_DAMAGED",
                                "team", team,
                                "damage", dealt,
                                "remainingHp", getHeroHp(team)
                        ));
                    }
                }
                case "SACRIFICE_ALLY" -> {
                    List<PvpCreatureInstance> sacTargets = resolveSpellStepTargets(team, step, ctx.slots, ctx.slotTeams, ctx.slotLandIndices);
                    for (PvpCreatureInstance t : sacTargets) {
                        if (!t.isAlive() || !t.getTeam().equals(team)) continue;
                        boolean wasSilenced = t.isBlocked(PvpStatusRegistry.BLOCK_PASSIVE);
                        int prevHp = t.getHp();
                        t.setHp(0);
                        t.setShield(0);
                        t.getStatuses().clear();
                        t.getStatModifiers().clear();
                        events.add(Map.of(
                                "event", "CREATURE_DAMAGED",
                                "creatureId", t.getId(),
                                "hpDamage", prevHp,
                                "shieldAbsorbed", 0,
                                "hpAfter", 0,
                                "shieldAfter", 0,
                                "sourceType", "COST"
                        ));
                        handleCreatureDeath(t, wasSilenced, events);
                    }
                }
                case "DRAW" -> {
                    if (amount > 0) getDeck(team).draw(amount);
                }
                case "DAMAGE_HERO" -> {
                    String dmgTeam = "SELF_HERO".equals(targetMode) ? team : enemyTeam;
                    int dealt = damageHero(dmgTeam, Math.max(0, amount));
                    if (dealt > 0) {
                        events.add(Map.of(
                                "event", "HERO_DAMAGED",
                                "team", dmgTeam,
                                "damage", dealt,
                                "remainingHp", getHeroHp(dmgTeam)
                        ));
                        if (!team.equals(dmgTeam)) {
                            ctx.lastDamageDealt += dealt;
                            ctx.totalDamageDealt += dealt;
                        }
                    }
                }
                case "HEAL_HERO" -> {
                    String healTeam = "ENEMY_HERO".equals(targetMode) ? enemyTeam : team;
                    int healed = healHero(healTeam, Math.max(0, amount));
                    if (healed > 0) {
                        events.add(Map.of(
                                "event", "HERO_HEALED",
                                "team", healTeam,
                                "amount", healed,
                                "remainingHp", getHeroHp(healTeam)
                        ));
                    }
                }
                case "APPLY_LAND_STATUS" -> {
                    String lStatus = str(step.get("landStatus")).toUpperCase(java.util.Locale.ROOT);
                    if (lStatus.isEmpty()) lStatus = PvpLandState.LAND_HAZARD;
                    int lTurns = Math.max(1, asInt(step.get("turns")) > 0 ? asInt(step.get("turns")) : 2);
                    int lVal = asInt(step.get("value"));
                    String lStat = str(step.get("stat"));
                    for (LandCoord lc : resolveSpellStepLands(team, step, ctx.slotTeams, ctx.slotLandIndices)) {
                        PvpLandState ls = getLandState(lc.team(), lc.landIndex());
                        if (ls != null && ls.applyStatus(lStatus, lTurns, lVal, lStat)) {
                            syncLandAurasForLand(lc.team(), lc.landIndex());
                            events.add(Map.of(
                                    "event", "LAND_STATUS_CHANGED",
                                    "team", lc.team(),
                                    "landIndex", lc.landIndex(),
                                    "statuses", ls.toStatusListMap()
                            ));
                            if (PvpStatusRegistry.isElemental(lStatus)) {
                                propagateLandElementalsToCreature(lc.team(), lc.landIndex(), events);
                            }
                        }
                    }
                }
                case "CLEAR_LAND_STATUS" -> {
                    String lFilter = str(step.get("landStatus"));
                    for (LandCoord lc : resolveSpellStepLands(team, step, ctx.slotTeams, ctx.slotLandIndices)) {
                        PvpLandState ls = getLandState(lc.team(), lc.landIndex());
                        if (ls != null) {
                            List<String> removed = ls.clearStatuses(lFilter);
                            if (!removed.isEmpty()) {
                                syncLandAurasForLand(lc.team(), lc.landIndex());
                                ctx.lastRemovedStatusCount += removed.size();
                                events.add(Map.of(
                                        "event", "LAND_STATUS_CHANGED",
                                        "team", lc.team(),
                                        "landIndex", lc.landIndex(),
                                        "statuses", ls.toStatusListMap()
                                ));
                            }
                        }
                    }
                }
                case "SWAP_LAND" -> {
                    String sTeam = ctx.slotTeams.getOrDefault("T0", "");
                    String t1Team = ctx.slotTeams.getOrDefault("T1", "");
                    Integer landA = ctx.slotLandIndices.get("T0");
                    Integer landB = ctx.slotLandIndices.get("T1");
                    if (!sTeam.isEmpty() && sTeam.equals(t1Team) && landA != null && landB != null && landA.intValue() != landB.intValue()) {
                        PvpCreatureInstance cA = getCreatureAt(sTeam, landA);
                        PvpCreatureInstance cB = getCreatureAt(sTeam, landB);
                        if ((cA != null && cA.isAlive()) || (cB != null && cB.isAlive())) {
                            setCreatureAt(sTeam, landA, cB);
                            setCreatureAt(sTeam, landB, cA);
                            syncLandAurasForLand(sTeam, landA);
                            syncLandAurasForLand(sTeam, landB);
                            events.add(Map.of(
                                    "event", "LANDS_SWAPPED",
                                    "team", sTeam,
                                    "landA", landA,
                                    "landB", landB
                            ));
                            propagateLandElementalsToCreature(sTeam, landA, events);
                            propagateLandElementalsToCreature(sTeam, landB, events);
                        }
                    }
                }
                case "REVIVE" -> {
                    if (ctx.gravePick == null) break;
                    String pool = str(step.get("revivePool")).toUpperCase(java.util.Locale.ROOT);
                    if (pool.isEmpty()) pool = "SELF";
                    int rLand = ctx.gravePick.landIndex();
                    if (rLand < 0 || rLand >= LAND_COUNT) break;
                    PvpLandState rLs = getLandState(team, rLand);
                    if (rLs != null && rLs.isSealed()) break;
                    if (getCreatureAt(team, rLand) != null && getCreatureAt(team, rLand).isAlive()) break;
                    PvpDeckManager.GraveEntry gEntry = removeGraveEntryInPool(team, pool, ctx.gravePick.graveId());
                    if (gEntry == null) break;
                    CreatureDefinition cDef = creatureCatalog.get(gEntry.creatureCode());
                    if (cDef == null) break;
                    int rawPct = asInt(step.get("hpPct"));
                    int hpPct = Math.max(1, Math.min(100, rawPct > 0 ? rawPct : 100));
                    int atkBonus = asInt(step.get("atkBonus"));
                    int defBonus = asInt(step.get("defBonus"));
                    PvpCreatureInstance revived = new PvpCreatureInstance(
                            "C_" + (nextUid++), team, rLand, cDef, gEntry.cardCode()
                    );
                    int revHp = Math.max(1, (revived.getMaxHp() * hpPct + 99) / 100);
                    revived.setHp(revHp);
                    if (atkBonus != 0) revived.setAtk(Math.max(1, revived.getAtk() + atkBonus));
                    if (defBonus != 0) revived.setDefense(Math.max(0, revived.getDefense() + defBonus));
                    revived.setSummonedThisTurn(true);
                    setCreatureAt(team, rLand, revived);
                    syncLandAurasForLand(team, rLand);
                    events.add(Map.of(
                            "event", "CREATURE_REVIVED",
                            "team", team,
                            "landIndex", rLand,
                            "graveId", gEntry.graveId(),
                            "creature", revived.toSnapshotMap()
                    ));
                    propagateLandElementalsToCreature(team, rLand, events);
                }
                case "REVEAL_ZONE" -> {
                    int rvTurns = Math.max(1, asInt(step.get("turns")) > 0 ? asInt(step.get("turns")) : 1);
                    int untilTurn = turnNumber + rvTurns - 1;
                    if (TEAM_HOST.equals(team)) {
                        hostEnemyHandRevealedUntilTurn = Math.max(hostEnemyHandRevealedUntilTurn, untilTurn);
                    } else {
                        guestEnemyHandRevealedUntilTurn = Math.max(guestEnemyHandRevealedUntilTurn, untilTurn);
                    }
                    List<String> oppCards = new ArrayList<>(getDeck(enemyTeam).getHandCardCodes());
                    events.add(Map.of(
                            "event", "PRIVATE_REVEAL",
                            "viewerTeam", team,
                            "cards", oppCards,
                            "untilTurn", untilTurn
                    ));
                }
                case "PEEK_AND_DISCARD" -> {
                    PvpDeckManager oppDeck = getDeck(enemyTeam);
                    if (!oppDeck.getHand().isEmpty()) {
                        List<Map<String, Object>> opts = new ArrayList<>();
                        List<Map<String, Object>> entries = oppDeck.getHandEntries();
                        for (Map<String, Object> e : entries) {
                            String iid = str(e.get("instanceId"));
                            String code = str(e.get("cardCode"));
                            opts.add(Map.of("optionId", iid, "cardCode", code));
                        }
                        String cid = "CH_" + (nextUid++);
                        pendingChoice = new PendingChoice(cid, team, "PEEK_AND_DISCARD", opts, Step.SPELL);
                        currentStep = Step.AWAITING_CHOICE;
                        events.add(Map.of(
                                "event", "CHOICE_REQUIRED",
                                "viewerTeam", team,
                                "choiceId", cid,
                                "kind", "PEEK_AND_DISCARD",
                                "options", opts
                        ));
                        return;
                    }
                }
                case "SEARCH_DECK" -> {
                    PvpDeckManager myDeck = getDeck(team);
                    if (!myDeck.getDrawPile().isEmpty()) {
                        List<Map<String, Object>> opts = new ArrayList<>();
                        List<CardDefinition> pile = myDeck.getDrawPile();
                        for (int idx = 0; idx < pile.size(); idx++) {
                            opts.add(Map.of("optionId", String.valueOf(idx), "cardCode", pile.get(idx).getCode()));
                        }
                        String cid = "CH_" + (nextUid++);
                        pendingChoice = new PendingChoice(cid, team, "SEARCH_DECK", opts, Step.SPELL);
                        currentStep = Step.AWAITING_CHOICE;
                        events.add(Map.of(
                                "event", "CHOICE_REQUIRED",
                                "viewerTeam", team,
                                "choiceId", cid,
                                "kind", "SEARCH_DECK",
                                "options", opts
                        ));
                        return;
                    }
                }
                default -> {
                    List<PvpCreatureInstance> targets = resolveSpellStepTargets(team, step, ctx.slots, ctx.slotTeams, ctx.slotLandIndices);
                    boolean hostile = PvpSpellSpec.isStepHostile(step);
                    for (PvpCreatureInstance t : targets) {
                        if (!t.isAlive()) continue;
                        if (hostile && !t.getTeam().equals(team)) {
                            if (ctx.blockedByImmune.contains(t.getId())) continue;
                            if (PvpEffectResolver.consumeSpellImmune(t)) {
                                ctx.blockedByImmune.add(t.getId());
                                events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", t.getId(), "statusType", PvpStatusRegistry.SPELL_IMMUNE));
                                continue;
                            }
                        }
                        applySpellStepToCreature(card.getCode(), step, t, ctx, events);
                    }
                }
            }
        }
    }

    private void applySpellStepToCreature(
            String cardCode,
            Map<String, Object> step,
            PvpCreatureInstance t,
            SpellContext ctx,
            List<Map<String, Object>> events
    ) {
        String effType = str(step.get("effectType")).toUpperCase(java.util.Locale.ROOT);
        int amount = asInt(step.get("amount"));
        int turns = asInt(step.get("turns"));
        boolean armorPierce = Boolean.TRUE.equals(step.get("armorPierce"));

        switch (effType) {
            case "DAMAGE" -> {
                PvpEffectResolver.DamageResult res = applyDamageWithEventResult(t, amount, armorPierce, "SPELL", events);
                if (!res.immune()) {
                    int totalHit = res.hpDamage() + res.shieldAbsorbed();
                    ctx.lastDamageDealt += totalHit;
                    ctx.totalDamageDealt += totalHit;
                    if (res.died()) {
                        ctx.lastKilledCount++;
                        ctx.anyKilled = true;
                    }
                }
            }
            case "EXECUTE" -> {
                int rawPct = asInt(step.get("thresholdPct"));
                int pct = Math.max(1, Math.min(100, rawPct > 0 ? rawPct : 30));
                if (t.getHp() * 100 <= t.getMaxHp() * pct) {
                    boolean wasSilenced = t.isBlocked(PvpStatusRegistry.BLOCK_PASSIVE);
                    int prevHp = t.getHp();
                    t.setHp(0);
                    t.setShield(0);
                    t.getStatuses().clear();
                    t.getStatModifiers().clear();
                    events.add(Map.of(
                            "event", "CREATURE_DAMAGED",
                            "creatureId", t.getId(),
                            "hpDamage", prevHp,
                            "shieldAbsorbed", 0,
                            "hpAfter", 0,
                            "shieldAfter", 0,
                            "sourceType", "SPELL"
                    ));
                    handleCreatureDeath(t, wasSilenced, events);
                    ctx.lastDamageDealt += prevHp;
                    ctx.totalDamageDealt += prevHp;
                    ctx.lastKilledCount++;
                    ctx.anyKilled = true;
                } else {
                    int fb = asInt(step.get("fallbackDamage"));
                    if (fb > 0) {
                        PvpEffectResolver.DamageResult resFb = applyDamageWithEventResult(t, fb, armorPierce, "SPELL", events);
                        if (!resFb.immune()) {
                            int totalFb = resFb.hpDamage() + resFb.shieldAbsorbed();
                            ctx.lastDamageDealt += totalFb;
                            ctx.totalDamageDealt += totalFb;
                            if (resFb.died()) {
                                ctx.lastKilledCount++;
                                ctx.anyKilled = true;
                            }
                        }
                    }
                }
            }
            case "HEAL" -> {
                if (amount > 0) {
                    int healed = PvpEffectResolver.applyHeal(t, amount);
                    if (healed > 0) {
                        events.add(Map.of("event", "CREATURE_HEALED", "creatureId", t.getId(), "amount", healed));
                    }
                }
            }
            case "STAT_BUFF" -> {
                String statB = str(step.get("stat")).toUpperCase(java.util.Locale.ROOT);
                if (statB.isEmpty()) statB = "ATK";
                if (amount > 0) {
                    int deltaB;
                    if ("MAX_HP".equals(statB)) {
                        deltaB = PvpEffectResolver.applyMaxHpBuff(t, amount);
                    } else if (turns > 0) {
                        statB = "DEF".equals(statB) ? "DEF" : "ATK";
                        deltaB = PvpEffectResolver.applyTimedStatModifier(t, statB, "ADD", amount, turns, "", "SPELL_" + cardCode);
                    } else if ("DEF".equals(statB)) {
                        deltaB = PvpEffectResolver.applyDefBuff(t, amount);
                    } else {
                        statB = "ATK";
                        deltaB = PvpEffectResolver.applyAtkBuff(t, amount);
                    }
                    if (deltaB != 0) {
                        events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", statB, "amount", deltaB));
                    }
                }
            }
            case "STAT_DEBUFF" -> {
                String statD = "DEF".equalsIgnoreCase(str(step.get("stat"))) ? "DEF" : "ATK";
                String opD = "SET".equalsIgnoreCase(str(step.get("op"))) ? "SET" : "ADD";
                int deltaD = 0;
                if ("SET".equals(opD)) {
                    int setVal = Math.max("DEF".equals(statD) ? 0 : 1, amount);
                    if (turns > 0) {
                        deltaD = PvpEffectResolver.applyTimedStatModifier(t, statD, "SET", setVal, turns, "", "SPELL_" + cardCode);
                    } else {
                        int beforeS = "DEF".equals(statD) ? t.getDefense() : t.getAtk();
                        if ("DEF".equals(statD)) {
                            t.setDefense(setVal);
                            deltaD = t.getDefense() - beforeS;
                        } else {
                            t.setAtk(setVal);
                            deltaD = t.getAtk() - beforeS;
                        }
                    }
                } else if (amount > 0) {
                    if (turns > 0) {
                        deltaD = PvpEffectResolver.applyTimedStatModifier(t, statD, "ADD", -amount, turns, "", "SPELL_" + cardCode);
                    } else if ("DEF".equals(statD)) {
                        deltaD = PvpEffectResolver.applyDefBuff(t, -amount);
                    } else {
                        deltaD = PvpEffectResolver.applyAtkBuff(t, -amount);
                    }
                }
                if (deltaD != 0) {
                    events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", statD, "amount", deltaD));
                }
            }
            case "APPLY_STATUS" -> {
                String stCode = str(step.get("status")).toUpperCase(java.util.Locale.ROOT);
                if (!stCode.isEmpty()) {
                    int stCharges = asInt(step.get("charges"));
                    int stVal = Math.max(0, asInt(step.get("value")));
                    if (PvpStatusRegistry.DAMAGE_IMMUNE.equals(stCode)
                            || (PvpStatusRegistry.SPELL_IMMUNE.equals(stCode) && stCharges > 0)) {
                        applyStatusWithEvent(t, stCode, 0, 0, Math.max(1, stCharges), events);
                    } else {
                        applyStatusWithEvent(t, stCode, Math.max(1, turns), stVal, 0, events);
                    }
                }
            }
            case "CLEANSE" -> {
                List<String> removed = PvpEffectResolver.cleanseDebuffs(t, str(step.get("tag")), asInt(step.get("maxRemove")));
                if (!removed.isEmpty()) {
                    ctx.lastRemovedStatusCount += removed.size();
                    events.add(Map.of("event", "CREATURE_STATUS_REMOVED", "creatureId", t.getId(), "statuses", removed, "kind", "CLEANSE"));
                }
            }
            case "DISPEL" -> {
                List<String> removed = PvpEffectResolver.dispelBuffs(t, str(step.get("tag")), asInt(step.get("maxRemove")));
                if (!removed.isEmpty()) {
                    if (removed.contains(PvpStatusRegistry.SPELL_IMMUNE)) {
                        ctx.blockedByImmune.remove(t.getId());
                    }
                    ctx.lastRemovedStatusCount += removed.size();
                    events.add(Map.of("event", "CREATURE_STATUS_REMOVED", "creatureId", t.getId(), "statuses", removed, "kind", "DISPEL"));
                }
            }
            case "MODIFY_COOLDOWN" -> {
                String mMode = str(step.get("mode")).toUpperCase(java.util.Locale.ROOT);
                int beforeCd = t.getSkillCooldownLeft();
                if ("RESET".equals(mMode)) {
                    t.setSkillCooldownLeft(0);
                    t.setSkillUsedThisTurn(false);
                    if (Boolean.TRUE.equals(step.get("restoreOncePerMatch"))) {
                        t.setSkillUsedInMatch(false);
                    }
                    events.add(Map.of("event", "CREATURE_COOLDOWN_CHANGED", "creatureId", t.getId(), "cooldownLeft", 0, "delta", -beforeCd));
                } else {
                    int dCd = asInt(step.get("delta"));
                    t.setSkillCooldownLeft(Math.max(0, beforeCd + dCd));
                    int actualDelta = t.getSkillCooldownLeft() - beforeCd;
                    if (actualDelta != 0) {
                        events.add(Map.of("event", "CREATURE_COOLDOWN_CHANGED", "creatureId", t.getId(), "cooldownLeft", t.getSkillCooldownLeft(), "delta", actualDelta));
                    }
                }
            }
            case "BOUNCE" -> {
                String bTeam = t.getTeam();
                int bLand = t.getLandIndex();
                String bCode = t.getSourceCardCode() != null ? t.getSourceCardCode() : "";
                // Do NOT trigger ON_DEATH on bounce
                t.removeStatModifiersBySourcePrefix(PvpLandState.AURA_SOURCE_PREFIX);
                setCreatureAt(bTeam, bLand, null);
                CardDefinition srcCard = cardCatalog.get(bCode);
                boolean toDiscard = false;
                if (srcCard != null) {
                    toDiscard = getDeck(bTeam).addToHandOrDiscard(srcCard);
                }
                events.add(Map.of(
                        "event", "CREATURE_BOUNCED",
                        "team", bTeam,
                        "landIndex", bLand,
                        "creatureId", t.getId(),
                        "cardCode", bCode,
                        "toDiscard", toDiscard
                ));
            }
            default -> {}
        }
    }

    private void applyDamageWithEvent(PvpCreatureInstance target, int rawDmg, boolean armorPierce, String sourceType, List<Map<String, Object>> events) {
        applyDamageWithEventResult(target, rawDmg, armorPierce, sourceType, events);
    }

    private PvpEffectResolver.DamageResult applyDamageWithEventResult(PvpCreatureInstance target, int rawDmg, boolean armorPierce, String sourceType, List<Map<String, Object>> events) {
        PvpEffectResolver.DamageResult res = PvpEffectResolver.applyDamage(
                target, rawDmg, armorPierce, PvpEffectResolver.normalizeChannel(sourceType));
        if (res.immune()) {
            events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", target.getId(), "statusType", res.immuneType()));
            return res;
        }
        events.add(Map.of(
                "event", "CREATURE_DAMAGED",
                "creatureId", target.getId(),
                "hpDamage", res.hpDamage(),
                "shieldAbsorbed", res.shieldAbsorbed(),
                "hpAfter", target.getHp(),
                "shieldAfter", target.getShield(),
                "sourceType", sourceType
        ));
        if (res.died()) {
            handleCreatureDeath(target, res.wasSilenced(), events);
        }
        return res;
    }

    private void applyStatusWithEvent(PvpCreatureInstance target, String statusType, int turns, int value, List<Map<String, Object>> events) {
        applyStatusWithEvent(target, statusType, turns, value, 0, events);
    }

    private void applyStatusWithEvent(PvpCreatureInstance target, String statusType, int turns, int value, int charges, List<Map<String, Object>> events) {
        String normType = statusType == null ? "" : statusType.toUpperCase(java.util.Locale.ROOT);
        PvpEffectResolver.StatusApplyResult res = PvpEffectResolver.applyStatus(target, normType, turns, value, charges);
        if (res.immune()) {
            events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", target.getId(), "statusType", normType));
        } else if (res.applied()) {
            int effVal = value;
            if (effVal <= 0) {
                int defVal = PvpStatusRegistry.getDefaultValue(normType);
                if (defVal > 0) {
                    effVal = defVal;
                }
            }
            events.add(Map.of("event", "CREATURE_STATUS_APPLIED", "creatureId", target.getId(), "statusType", normType, "turns", turns, "value", charges > 0 ? charges : effVal));
            // Trigger data-driven status reactions through bounded FIFO queue
            java.util.Deque<PvpReactionSystem.QueuedReaction> rQueue = PvpReactionSystem.createInitialQueue(target, normType);
            int processed = 0;
            String targetTeam = target.getTeam();
            int targetLand = target.getLandIndex();
            while (!rQueue.isEmpty() && target.isAlive() && processed < PvpReactionSystem.MAX_REACTION_DEPTH) {
                PvpReactionSystem.QueuedReaction qr = rQueue.pollFirst();
                PvpReactionSystem.ReactionRule rule = qr.rule();
                if (qr.depth() > PvpReactionSystem.MAX_REACTION_DEPTH) break;
                if (!target.hasStatus(rule.existingStatus()) || !target.hasStatus(rule.incomingStatus())) continue;
                processed++;
                if (rule.consumeExisting()) {
                    target.removeStatus(rule.existingStatus());
                }
                if (rule.consumeIncoming()) {
                    target.removeStatus(rule.incomingStatus());
                }
                events.add(Map.of(
                        "event", "REACTION_TRIGGERED",
                        "creatureId", target.getId(),
                        "reactionId", rule.id(),
                        "labelVi", rule.labelVi(),
                        "bonusDamage", rule.bonusDamage()
                ));
                if (rule.bonusDamage() > 0) {
                    applyDamageWithEventResult(target, rule.bonusDamage(), true, "REACTION", events);
                }
                if (rule.splashDamage() > 0) {
                    for (int adjIdx : new int[]{targetLand - 1, targetLand + 1}) {
                        if (adjIdx >= 0 && adjIdx < LAND_COUNT) {
                            PvpCreatureInstance adj = getCreatureAt(targetTeam, adjIdx);
                            if (adj != null && adj.isAlive()) {
                                applyDamageWithEventResult(adj, rule.splashDamage(), true, "REACTION", events);
                            }
                        }
                    }
                }
                if (target.isAlive() && rule.applyStatus() != null && !rule.applyStatus().isBlank() && qr.depth() < PvpReactionSystem.MAX_REACTION_DEPTH) {
                    PvpEffectResolver.StatusApplyResult chained = PvpEffectResolver.applyStatus(target, rule.applyStatus(), rule.applyTurns(), rule.applyValue(), 0);
                    if (chained.applied()) {
                        events.add(Map.of("event", "CREATURE_STATUS_APPLIED", "creatureId", target.getId(), "statusType", rule.applyStatus(), "turns", rule.applyTurns(), "value", rule.applyValue()));
                        for (PvpReactionSystem.ReactionRule nextRule : PvpReactionSystem.findTriggeredRules(target, rule.applyStatus())) {
                            rQueue.addLast(new PvpReactionSystem.QueuedReaction(nextRule, qr.depth() + 1));
                        }
                    }
                }
            }
        }
    }

    private void handleCreatureDeath(PvpCreatureInstance c, boolean wasSilenced, List<Map<String, Object>> events) {
        setCreatureAt(c.getTeam(), c.getLandIndex(), null);
        String srcCode = c.getSourceCardCode() != null ? c.getSourceCardCode() : "";
        String crCode = c.getDef() != null ? c.getDef().getCode() : "";
        PvpDeckManager.GraveEntry gEntry = getDeck(c.getTeam()).addToGraveyard(srcCode, crCode, c.getTeam(), turnNumber);
        if (!wasSilenced) {
            triggerPassiveEvent(c, "ON_DEATH", "", events);
        }
        events.add(Map.of(
                "event", "CREATURE_DIED",
                "team", c.getTeam(),
                "landIndex", c.getLandIndex(),
                "creatureId", c.getId(),
                "graveId", gEntry.graveId(),
                "cardCode", srcCode,
                "creatureCode", crCode
        ));
    }

    private boolean checkWinCondition(List<Map<String, Object>> events) {
        if (isGameOver()) return true;
        if (guestHeroHp <= 0) {
            winnerTeam = TEAM_HOST;
            currentStep = Step.GAME_OVER;
            events.add(Map.of("event", "MATCH_ENDED", "winnerTeam", TEAM_HOST, "reason", "HERO_DEFEATED"));
            return true;
        }
        if (hostHeroHp <= 0) {
            winnerTeam = TEAM_GUEST;
            currentStep = Step.GAME_OVER;
            events.add(Map.of("event", "MATCH_ENDED", "winnerTeam", TEAM_GUEST, "reason", "HERO_DEFEATED"));
            return true;
        }
        return false;
    }

    /**
     * Builds a perspective-safe state snapshot for the given viewer ("HOST" or "GUEST").
     * Opponent's hand cards are NEVER exposed; only counts are sent.
     */
    public Map<String, Object> buildSnapshotFor(String viewerTeam) {
        String enemyTeam = getEnemyTeam(viewerTeam);
        PvpDeckManager myDeck = getDeck(viewerTeam);
        PvpDeckManager oppDeck = getDeck(enemyTeam);

        List<Map<String, Object>> myLandsSnap = new ArrayList<>(LAND_COUNT);
        List<Map<String, Object>> oppLandsSnap = new ArrayList<>(LAND_COUNT);
        List<Map<String, Object>> myLandStatesSnap = new ArrayList<>(LAND_COUNT);
        List<Map<String, Object>> oppLandStatesSnap = new ArrayList<>(LAND_COUNT);
        for (int i = 0; i < LAND_COUNT; i++) {
            PvpCreatureInstance mine = getCreatureAt(viewerTeam, i);
            PvpCreatureInstance opp = getCreatureAt(enemyTeam, i);
            myLandsSnap.add(mine != null ? mine.toSnapshotMap() : null);
            oppLandsSnap.add(opp != null ? opp.toSnapshotMap() : null);
            PvpLandState myLs = getLandState(viewerTeam, i);
            PvpLandState oppLs = getLandState(enemyTeam, i);
            myLandStatesSnap.add(myLs != null ? myLs.toSnapshotMap() : Map.of("team", viewerTeam, "landIndex", i, "statuses", List.of()));
            oppLandStatesSnap.add(oppLs != null ? oppLs.toSnapshotMap() : Map.of("team", enemyTeam, "landIndex", i, "statuses", List.of()));
        }

        Map<String, Object> snap = new LinkedHashMap<>();
        snap.put("viewerTeam", viewerTeam);
        snap.put("activeTeam", activeTeam);
        snap.put("isMyTurn", viewerTeam.equals(activeTeam));
        snap.put("turnNumber", turnNumber);
        snap.put("step", currentStep.name());
        snap.put("winnerTeam", winnerTeam);
        snap.put("myHeroHp", getHeroHp(viewerTeam));
        snap.put("myHeroMaxHp", DEFAULT_HERO_HP);
        snap.put("enemyHeroHp", getHeroHp(enemyTeam));
        snap.put("enemyHeroMaxHp", DEFAULT_HERO_HP);
        snap.put("myHand", myDeck.getHandCardCodes());
        snap.put("myHandEntries", myDeck.getHandEntries());
        snap.put("myDrawCount", myDeck.getDrawPile().size());
        snap.put("myDiscardCount", myDeck.getDiscardPile().size());
        snap.put("enemyHandCount", oppDeck.getHand().size());
        snap.put("enemyDrawCount", oppDeck.getDrawPile().size());
        snap.put("enemyDiscardCount", oppDeck.getDiscardPile().size());
        snap.put("myLands", myLandsSnap);
        snap.put("enemyLands", oppLandsSnap);
        snap.put("myLandStates", myLandStatesSnap);
        snap.put("enemyLandStates", oppLandStatesSnap);
        snap.put("myGraveyard", myDeck.toGraveyardSnapshot());
        snap.put("enemyGraveyard", oppDeck.toGraveyardSnapshot());
        int revealedUntil = TEAM_HOST.equals(viewerTeam) ? hostEnemyHandRevealedUntilTurn : guestEnemyHandRevealedUntilTurn;
        if (revealedUntil >= turnNumber) {
            snap.put("enemyHandRevealed", new ArrayList<>(oppDeck.getHandCardCodes()));
            snap.put("enemyHandRevealedUntilTurn", revealedUntil);
        }
        if (pendingChoice != null && pendingChoice.team().equals(viewerTeam)) {
            snap.put("pendingChoice", pendingChoice.toSnapshotMap());
        }
        snap.put("cardsPlayedCount", cardsPlayedCount);
        snap.put("stateHash", computeStateHashFor(viewerTeam));
        return snap;
    }

    public String computeStateHash() {
        return computeStateHashFor(TEAM_HOST);
    }

    public String computeStateHashFor(String viewerTeam) {
        String enemyTeam = getEnemyTeam(viewerTeam);
        PvpDeckManager myDeck = getDeck(viewerTeam);
        PvpDeckManager oppDeck = getDeck(enemyTeam);

        StringBuilder sb = new StringBuilder(384);
        sb.append(viewerTeam).append('|').append(turnNumber).append('|').append(activeTeam)
                .append('|').append(currentStep.name())
                .append('|').append(getHeroHp(viewerTeam)).append('|').append(getHeroHp(enemyTeam))
                .append('|').append(cardsPlayedCount);
        for (int i = 0; i < LAND_COUNT; i++) {
            appendCreatureHash(sb, getCreatureAt(viewerTeam, i));
        }
        for (int i = 0; i < LAND_COUNT; i++) {
            appendCreatureHash(sb, getCreatureAt(enemyTeam, i));
        }
        for (int i = 0; i < LAND_COUNT; i++) {
            PvpLandState ls = getLandState(viewerTeam, i);
            sb.append('|').append(ls != null ? ls.toHashToken() : "_");
        }
        for (int i = 0; i < LAND_COUNT; i++) {
            PvpLandState ls = getLandState(enemyTeam, i);
            sb.append('|').append(ls != null ? ls.toHashToken() : "_");
        }
        sb.append('|').append(String.join(",", myDeck.getGraveyardIds()));
        sb.append('|').append(String.join(",", oppDeck.getGraveyardIds()));
        sb.append('|').append(String.join(",", myDeck.getHandInstanceIds()));
        sb.append('|').append(oppDeck.getHand().size());
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] digest = md.digest(sb.toString().getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest, 0, 8);
        } catch (Exception ex) {
            return Integer.toHexString(sb.toString().hashCode());
        }
    }

    private static void appendCreatureHash(StringBuilder sb, PvpCreatureInstance c) {
        if (c == null) {
            sb.append("|_");
        } else {
            sb.append('|').append(c.getId()).append(':').append(c.getHp()).append(':').append(c.getShield())
                    .append(':').append(c.getEffectiveAtk()).append(':').append(c.getEffectiveDefense());
        }
    }

    private static int resolveHandIndex(PvpDeckManager deck, int fallbackIndex, String cardInstanceId) {
        if (cardInstanceId != null && !cardInstanceId.isBlank()) {
            int byId = deck.findHandIndexByInstanceId(cardInstanceId);
            if (byId >= 0) return byId;
            return -1;
        }
        return fallbackIndex;
    }

    public boolean isGameOver() { return currentStep == Step.GAME_OVER; }
    public String getWinnerTeam() { return winnerTeam; }
    public String getActiveTeam() { return activeTeam; }
    public int getTurnNumber() { return turnNumber; }
    public int getCardsPlayedCount() { return cardsPlayedCount; }

    public PvpDeckManager getDeck(String team) { return TEAM_HOST.equals(team) ? hostDeck : guestDeck; }
    private PvpCreatureInstance[] getLands(String team) { return TEAM_HOST.equals(team) ? hostLands : guestLands; }
    private PvpLandState[] getLandStates(String team) { return TEAM_HOST.equals(team) ? hostLandStates : guestLandStates; }
    private String getEnemyTeam(String team) { return TEAM_HOST.equals(team) ? TEAM_GUEST : TEAM_HOST; }
    private int getHeroHp(String team) { return TEAM_HOST.equals(team) ? hostHeroHp : guestHeroHp; }

    public PvpLandState getLandState(String team, int landIndex) {
        if (landIndex < 0 || landIndex >= LAND_COUNT) return null;
        return getLandStates(team)[landIndex];
    }

    private void syncLandAurasForLand(String team, int landIndex) {
        PvpCreatureInstance occ = getCreatureAt(team, landIndex);
        if (occ == null || !occ.isAlive()) return;
        occ.removeStatModifiersBySourcePrefix(PvpLandState.AURA_SOURCE_PREFIX);
        PvpLandState ls = getLandState(team, landIndex);
        if (ls == null) return;
        String src = PvpLandState.AURA_SOURCE_PREFIX + landIndex;
        for (PvpLandState.LandStatus s : ls.getStatuses()) {
            if (PvpLandState.LAND_BLESSING.equals(s.type) && s.value > 0) {
                occ.addStatModifier(s.stat, "ADD", s.value, -1, PvpStatusRegistry.TICK_TURN_END, src);
            }
        }
    }

    private void propagateLandElementalsToCreature(String team, int landIndex, List<Map<String, Object>> events) {
        PvpCreatureInstance occ = getCreatureAt(team, landIndex);
        if (occ == null || !occ.isAlive()) return;
        PvpLandState ls = getLandState(team, landIndex);
        if (ls == null) return;
        for (PvpLandState.LandStatus s : ls.getElementalStatuses()) {
            if (!occ.isAlive()) break;
            String stType = s.type == null ? "" : s.type.toUpperCase(java.util.Locale.ROOT);
            int stTurns = Math.max(1, s.turns);
            applyStatusWithEvent(occ, stType, stTurns, s.value, events);
        }
    }

    private int damageHero(String team, int amount) {
        if (amount <= 0) return 0;
        if (TEAM_HOST.equals(team)) {
            int before = hostHeroHp;
            hostHeroHp = Math.max(0, hostHeroHp - amount);
            return before - hostHeroHp;
        } else {
            int before = guestHeroHp;
            guestHeroHp = Math.max(0, guestHeroHp - amount);
            return before - guestHeroHp;
        }
    }

    private int healHero(String team, int amount) {
        if (amount <= 0) return 0;
        if (TEAM_HOST.equals(team)) {
            int before = hostHeroHp;
            hostHeroHp = Math.min(DEFAULT_HERO_HP, hostHeroHp + amount);
            return hostHeroHp - before;
        } else {
            int before = guestHeroHp;
            guestHeroHp = Math.min(DEFAULT_HERO_HP, guestHeroHp + amount);
            return guestHeroHp - before;
        }
    }

    public PvpCreatureInstance getCreatureAt(String team, int landIndex) {
        if (landIndex < 0 || landIndex >= LAND_COUNT) return null;
        return getLands(team)[landIndex];
    }

    private void setCreatureAt(String team, int landIndex, PvpCreatureInstance inst) {
        if (landIndex < 0 || landIndex >= LAND_COUNT) return;
        getLands(team)[landIndex] = inst;
        if (inst != null) inst.setLandIndex(landIndex);
    }

    private List<PvpCreatureInstance> getAliveCreatures(String team) {
        List<PvpCreatureInstance> list = new ArrayList<>();
        for (PvpCreatureInstance c : getLands(team)) {
            if (c != null && c.isAlive()) list.add(c);
        }
        return list;
    }

    private PvpCreatureInstance getCreatureById(String id) {
        if (id == null || id.isBlank()) return null;
        for (PvpCreatureInstance c : hostLands) if (c != null && c.getId().equals(id)) return c;
        for (PvpCreatureInstance c : guestLands) if (c != null && c.getId().equals(id)) return c;
        return null;
    }

    private void lockSummonedCreatures(String team) {
        lockSummonedCreatures(team, new ArrayList<>());
    }

    private void lockSummonedCreatures(String team, List<Map<String, Object>> events) {
        for (PvpCreatureInstance c : getAliveCreatures(team)) {
            c.setSummonedThisTurn(false);
            if (c.isPendingSummonPassive()) {
                c.setPendingSummonPassive(false);
                if (c.isBlocked(PvpStatusRegistry.BLOCK_PASSIVE)) {
                    continue;
                }
                Map<String, Object> pSpec = c.getDef().getPassiveSpec();
                if (pSpec != null && !str(pSpec.get("effectType")).isEmpty()) {
                    String trig = str(pSpec.get("trigger"));
                    if (trig.isEmpty() || "ON_SUMMON".equals(trig)) {
                        executeSkillSpec(c, pSpec, "", false, events);
                    }
                }
            }
        }
    }

    public record GravePick(String graveId, int landIndex) {}

    private static GravePick parseGraveSelection(List<String> targetIds) {
        if (targetIds == null) return null;
        for (String raw : targetIds) {
            if (raw == null) continue;
            String trimmed = raw.trim();
            if (trimmed.toUpperCase(java.util.Locale.ROOT).startsWith("GRAVE:")) {
                String[] parts = trimmed.split(":");
                if (parts.length == 3 && !parts[1].isBlank()) {
                    try {
                        int idx = Integer.parseInt(parts[2]);
                        return new GravePick(parts[1], idx);
                    } catch (NumberFormatException ignored) {
                        return null;
                    }
                }
            }
        }
        return null;
    }

    public List<Integer> getSummonableEmptyLandIndices(String team) {
        List<Integer> out = new ArrayList<>();
        for (int i = 0; i < LAND_COUNT; i++) {
            PvpCreatureInstance c = getCreatureAt(team, i);
            PvpLandState ls = getLandState(team, i);
            if ((c == null || !c.isAlive()) && (ls == null || !ls.isSealed())) {
                out.add(i);
            }
        }
        return out;
    }

    private boolean hasEligibleGrave(String casterTeam, String pool) {
        if ("SELF".equals(pool) || "ANY".equals(pool)) {
            if (!getDeck(casterTeam).getGraveyard().isEmpty()) return true;
        }
        if ("ENEMY".equals(pool) || "ANY".equals(pool)) {
            if (!getDeck(getEnemyTeam(casterTeam)).getGraveyard().isEmpty()) return true;
        }
        return false;
    }

    private PvpDeckManager.GraveEntry findGraveEntryInPool(String casterTeam, String pool, String graveId) {
        if ("SELF".equals(pool) || "ANY".equals(pool)) {
            PvpDeckManager.GraveEntry e = getDeck(casterTeam).findGraveEntry(graveId);
            if (e != null) return e;
        }
        if ("ENEMY".equals(pool) || "ANY".equals(pool)) {
            return getDeck(getEnemyTeam(casterTeam)).findGraveEntry(graveId);
        }
        return null;
    }

    private PvpDeckManager.GraveEntry removeGraveEntryInPool(String casterTeam, String pool, String graveId) {
        if ("SELF".equals(pool) || "ANY".equals(pool)) {
            PvpDeckManager.GraveEntry e = getDeck(casterTeam).removeGraveEntry(graveId);
            if (e != null) return e;
        }
        if ("ENEMY".equals(pool) || "ANY".equals(pool)) {
            return getDeck(getEnemyTeam(casterTeam)).removeGraveEntry(graveId);
        }
        return null;
    }

    private static ActionOutcome fail(String reason) { return new ActionOutcome(false, reason, List.of()); }
    private static String str(Object o) { return o == null ? "" : String.valueOf(o); }
    private static int asInt(Object o) { return o instanceof Number n ? n.intValue() : 0; }
}
