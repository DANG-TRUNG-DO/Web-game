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
        SUMMON, SPELL, SKILL, ATTACK, GAME_OVER
    }

    public record ActionOutcome(boolean ok, String reason, List<Map<String, Object>> events) {}

    private final Map<String, CreatureDefinition> creatureCatalog;
    private final Map<String, CardDefinition> cardCatalog;
    private final PvpDeckManager hostDeck;
    private final PvpDeckManager guestDeck;
    private final PvpCreatureInstance[] hostLands = new PvpCreatureInstance[LAND_COUNT];
    private final PvpCreatureInstance[] guestLands = new PvpCreatureInstance[LAND_COUNT];

    private int hostHeroHp = DEFAULT_HERO_HP;
    private int guestHeroHp = DEFAULT_HERO_HP;
    private int turnNumber = 0;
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
    }

    public List<Map<String, Object>> startMatch(String startingTeam) {
        List<Map<String, Object>> events = new ArrayList<>();
        hostDeck.drawOpeningHand(INITIAL_DRAW);
        guestDeck.drawOpeningHand(INITIAL_DRAW);
        beginTurn(TEAM_HOST.equals(startingTeam) ? TEAM_HOST : TEAM_GUEST, events);
        return events;
    }

    public ActionOutcome summonCreature(String team, int handIndex, int landIndex) {
        return summonCreature(team, handIndex, null, landIndex);
    }

    public ActionOutcome summonCreature(String team, int handIndex, String cardInstanceId, int landIndex) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SUMMON.ordinal()) return fail("Đã qua bước Đặt Quái Vật trong lượt này");
        if (landIndex < 0 || landIndex >= LAND_COUNT) return fail("Ô Land không hợp lệ");

        PvpDeckManager deck = getDeck(team);
        int resolvedIndex = resolveHandIndex(deck, handIndex, cardInstanceId);
        if (resolvedIndex < 0 || resolvedIndex >= deck.getHand().size()) return fail("Lá bài không hợp lệ");
        CardDefinition card = deck.getHand().get(resolvedIndex);
        if (!"CREATURE".equalsIgnoreCase(card.getCardType())) return fail("Đây không phải lá bài quái vật");

        String creatureCode = str(card.getEffectJson() != null ? card.getEffectJson().get("creatureCode") : null);
        CreatureDefinition cDef = creatureCatalog.get(creatureCode);
        if (cDef == null) return fail("Không tìm thấy dữ liệu quái vật: " + creatureCode);

        PvpCreatureInstance existing = getCreatureAt(team, landIndex);
        if (existing != null && existing.isAlive() && !existing.isSummonedThisTurn()) {
            return fail("Ô Land này đã có quái vật từ lượt trước");
        }

        List<Map<String, Object>> events = new ArrayList<>();
        deck.removeFromHand(resolvedIndex);
        if (existing != null && existing.isAlive() && existing.isSummonedThisTurn()) {
            recallInternal(team, landIndex, events);
        }

        String uid = (TEAM_HOST.equals(team) ? "H_" : "G_") + (nextUid++);
        PvpCreatureInstance inst = new PvpCreatureInstance(uid, team, landIndex, cDef, card.getCode());
        setCreatureAt(team, landIndex, inst);
        events.add(Map.of(
                "event", "CREATURE_SUMMONED",
                "team", team,
                "landIndex", landIndex,
                "creature", inst.toSnapshotMap()
        ));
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
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SPELL.ordinal()) return fail("Đã qua bước Dùng Phép trong lượt này");

        PvpDeckManager deck = getDeck(team);
        int resolvedIndex = resolveHandIndex(deck, handIndex, cardInstanceId);
        if (resolvedIndex < 0 || resolvedIndex >= deck.getHand().size()) return fail("Lá bài không hợp lệ");
        CardDefinition card = deck.getHand().get(resolvedIndex);
        if (!"SPELL".equalsIgnoreCase(card.getCardType())) return fail("Đây không phải lá bài phép");

        Map<String, Object> eff = card.getEffectJson() != null ? card.getEffectJson() : Map.of();
        String targetMode = str(eff.get("target"));
        String enemyTeam = getEnemyTeam(team);

        if ("SINGLE_ENEMY".equals(targetMode)) {
            PvpCreatureInstance t = getCreatureById(targetId);
            if (t == null || !t.isAlive() || t.getTeam().equals(team)) {
                return fail("Cần chọn 1 quái vật phe địch đang sống");
            }
        } else if ("SINGLE_ALLY".equals(targetMode)) {
            PvpCreatureInstance t = getCreatureById(targetId);
            if (t == null || !t.isAlive() || !t.getTeam().equals(team)) {
                return fail("Cần chọn 1 quái vật phe ta đang sống");
            }
        } else if ("ALL_ENEMIES".equals(targetMode) && getAliveCreatures(enemyTeam).isEmpty()) {
            return fail("Không có quái vật địch trên sân");
        } else if ("ALL_ALLIES".equals(targetMode) && getAliveCreatures(team).isEmpty()) {
            return fail("Không có quái vật đồng minh trên sân");
        }

        lockSummonedCreatures(team);
        currentStep = Step.SPELL;
        deck.discardFromHand(resolvedIndex);
        cardsPlayedCount++;

        List<PvpCreatureInstance> targets = resolveSpellTargets(team, targetMode, targetId);
        List<Map<String, Object>> events = new ArrayList<>();
        events.add(Map.of(
                "event", "SPELL_CAST",
                "team", team,
                "cardCode", card.getCode(),
                "targetIds", targets.stream().map(PvpCreatureInstance::getId).toList()
        ));

        executeSpellEffects(team, card, eff, targets, events);
        checkWinCondition(events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome activateSkill(String team, String creatureId) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (currentStep.ordinal() > Step.SKILL.ordinal()) return fail("Không thể dùng kĩ năng sau khi đã Tấn Công");

        PvpCreatureInstance c = getCreatureById(creatureId);
        if (c == null || !c.isAlive() || !c.getTeam().equals(team)) return fail("Quái vật không hợp lệ");
        String skillCode = c.getDef().getSkillCode();
        if (skillCode == null || skillCode.isBlank()) return fail("Quái vật không có kĩ năng đặc biệt");
        if (c.isSkillUsedThisTurn()) return fail("Đã dùng kĩ năng trong lượt này");
        if (c.isHasAttackedThisTurn()) return fail("Chỉ được dùng kĩ năng trước khi tấn công");
        if (c.getSkillCooldownLeft() > 0) return fail("Đang hồi chiêu");

        String enemyTeam = getEnemyTeam(team);
        switch (c.getDef().getSkillCondition()) {
            case "HAS_SHIELD" -> { if (c.getShield() <= 0) return fail("Cần có ít nhất 1 Giáp"); }
            case "LOW_HP_70" -> { if (c.hpRatio() >= 0.70) return fail("Chỉ kích hoạt khi HP dưới 70%"); }
            case "NEED_ALLY" -> { if (getAliveCreatures(team).size() < 2) return fail("Cần có ít nhất 1 đồng minh khác trên sân"); }
            case "NEED_OPPOSITE_ENEMY" -> {
                PvpCreatureInstance opp = getCreatureAt(enemyTeam, c.getLandIndex());
                if (opp == null || !opp.isAlive()) return fail("Cần có quái địch ở Land đối diện");
            }
            case "ONCE_PER_MATCH" -> { if (c.isSkillUsedInMatch()) return fail("Kĩ năng chỉ dùng 1 lần mỗi trận"); }
            default -> {}
        }

        lockSummonedCreatures(team);
        currentStep = Step.SKILL;
        c.setSkillUsedThisTurn(true);
        c.setSkillUsedInMatch(true);

        List<Map<String, Object>> events = new ArrayList<>();
        events.add(Map.of(
                "event", "SKILL_ACTIVATED",
                "team", team,
                "creatureId", c.getId(),
                "skillName", c.getDef().getSkillName()
        ));

        switch (skillCode) {
            case "SHIELD_BASH" -> {
                c.setShield(0);
                c.setTempAtkBonusThisTurn(c.getTempAtkBonusThisTurn() + 4);
                events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", c.getId(), "stat", "ATK", "amount", 4));
            }
            case "EMBER_SPARK" -> {
                c.setSkillCooldownLeft(2);
                PvpCreatureInstance opp = getCreatureAt(enemyTeam, c.getLandIndex());
                if (opp != null && opp.isAlive()) {
                    applyStatusWithEvent(opp, "BURN", 2, 4, events);
                }
            }
            case "TOXIC_SPIT" -> {
                c.setSkillCooldownLeft(1);
                PvpCreatureInstance opp = getCreatureAt(enemyTeam, c.getLandIndex());
                if (opp != null && opp.isAlive()) {
                    applyDamageWithEvent(opp, 6, true, "SKILL", events);
                    if (opp.isAlive()) {
                        applyStatusWithEvent(opp, "POISON", 2, 3, events);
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
                    applyDamageWithEvent(enemy, 6, false, "SKILL", events);
                }
            }
            default -> {}
        }

        checkWinCondition(events);
        return new ActionOutcome(true, "", events);
    }

    public ActionOutcome attackWithCreature(String team, String creatureId) {
        if (isGameOver()) return fail("Trận đấu đã kết thúc");
        if (!activeTeam.equals(team)) return fail("Chưa tới lượt của bạn");
        if (turnNumber <= 1) return fail("Người chơi đi trước không được tấn công ở Lượt 1");
        if (currentStep.ordinal() > Step.ATTACK.ordinal()) return fail("Không thể tấn công ở bước hiện tại");

        PvpCreatureInstance attacker = getCreatureById(creatureId);
        if (attacker == null || !attacker.isAlive() || !attacker.getTeam().equals(team)) {
            return fail("Quái vật không hợp lệ");
        }
        if (attacker.isHasAttackedThisTurn()) {
            return fail("Quái vật này đã tấn công trong lượt rồi");
        }

        lockSummonedCreatures(team);
        currentStep = Step.ATTACK;
        attacker.setHasAttackedThisTurn(true);

        String enemyTeam = getEnemyTeam(team);
        PvpCreatureInstance target = getCreatureAt(enemyTeam, attacker.getLandIndex());
        int dmg = attacker.getEffectiveAtk();

        List<Map<String, Object>> events = new ArrayList<>();
        if (target != null && target.isAlive()) {
            events.add(Map.of(
                    "event", "ATTACK_EXECUTED",
                    "attackerId", attacker.getId(),
                    "targetId", target.getId(),
                    "targetLand", attacker.getLandIndex(),
                    "hitHero", false
            ));
            applyDamageWithEvent(target, dmg, false, "ATTACK", events);
            if ("VENOM_SKIN".equals(target.getDef().getPassiveCode()) && attacker.isAlive()) {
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
        if (turnNumber <= 1) return fail("Người chơi đi trước không được tấn công ở Lượt 1");
        if (currentStep.ordinal() > Step.ATTACK.ordinal()) return fail("Không thể tấn công ở bước hiện tại");

        List<Map<String, Object>> allEvents = new ArrayList<>();
        boolean anyAttacked = false;
        for (int i = 0; i < LAND_COUNT; i++) {
            if (isGameOver()) break;
            PvpCreatureInstance attacker = getCreatureAt(team, i);
            if (attacker != null && attacker.isAlive() && !attacker.isHasAttackedThisTurn()) {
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
        for (PvpCreatureInstance c : getAliveCreatures(team)) {
            c.setSummonedThisTurn(false);
            c.setTempAtkBonusThisTurn(0);
        }
        beginTurn(getEnemyTeam(team), events);
        return new ActionOutcome(true, "", events);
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
        turnNumber++;
        currentStep = Step.SUMMON;

        if (turnNumber > 2) { // First turn for each player uses their 5-card opening hand
            getDeck(team).draw(TURN_DRAW);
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
                    handleCreatureDeath(c, events);
                }
            }
        }

        if (!checkWinCondition(events)) {
            events.add(Map.of("event", "TURN_CHANGED", "activeTeam", activeTeam, "turnNumber", turnNumber));
        }
    }

    private void applyPassiveOnSummon(PvpCreatureInstance c, List<Map<String, Object>> events) {
        switch (c.getDef().getPassiveCode()) {
            case "TOUGH_HUSK" -> {
                PvpEffectResolver.applyShield(c, 8);
                events.add(Map.of("event", "CREATURE_SHIELDED", "creatureId", c.getId(), "amount", 8));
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

    private void executeSpellEffects(
            String team,
            CardDefinition card,
            Map<String, Object> eff,
            List<PvpCreatureInstance> targets,
            List<Map<String, Object>> events
    ) {
        boolean armorPierce = Boolean.TRUE.equals(eff.get("armor_pierce"));
        String statusType = str(eff.get("status"));
        int statusTurns = asInt(eff.get("status_turns"));
        int statusValue = asInt(eff.get("status_value"));
        int healAmt = asInt(eff.get("heal"));
        int shieldAmt = asInt(eff.get("shield"));
        int atkBuff = asInt(eff.get("atk_buff"));
        int drawAmt = asInt(eff.get("draw"));

        if (card.getPower() > 0) {
            for (PvpCreatureInstance t : targets) {
                if (!t.isAlive()) continue;
                applyDamageWithEvent(t, card.getPower(), armorPierce, "SPELL", events);
                if (t.isAlive() && !statusType.isEmpty()) {
                    applyStatusWithEvent(t, statusType, statusTurns, statusValue, events);
                }
            }
        } else {
            for (PvpCreatureInstance t : targets) {
                if (!t.isAlive()) continue;
                if (healAmt > 0) {
                    int healed = PvpEffectResolver.applyHeal(t, healAmt);
                    if (healed > 0) events.add(Map.of("event", "CREATURE_HEALED", "creatureId", t.getId(), "amount", healed));
                }
                if (shieldAmt > 0) {
                    int added = PvpEffectResolver.applyShield(t, shieldAmt);
                    if (added > 0) events.add(Map.of("event", "CREATURE_SHIELDED", "creatureId", t.getId(), "amount", added));
                }
                if (atkBuff != 0) {
                    int delta = PvpEffectResolver.applyAtkBuff(t, atkBuff);
                    if (delta != 0) events.add(Map.of("event", "CREATURE_BUFFED", "creatureId", t.getId(), "stat", "ATK", "amount", delta));
                }
                if (!statusType.isEmpty()) {
                    applyStatusWithEvent(t, statusType, statusTurns, statusValue, events);
                }
            }
        }
        if (drawAmt > 0) {
            getDeck(team).draw(drawAmt);
        }
    }

    private void applyDamageWithEvent(PvpCreatureInstance target, int rawDmg, boolean armorPierce, String sourceType, List<Map<String, Object>> events) {
        PvpEffectResolver.DamageResult res = PvpEffectResolver.applyDamage(target, rawDmg, armorPierce);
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
            handleCreatureDeath(target, events);
        }
    }

    private void applyStatusWithEvent(PvpCreatureInstance target, String statusType, int turns, int value, List<Map<String, Object>> events) {
        PvpEffectResolver.StatusApplyResult res = PvpEffectResolver.applyStatus(target, statusType, turns, value);
        if (res.immune()) {
            events.add(Map.of("event", "CREATURE_IMMUNE", "creatureId", target.getId(), "statusType", statusType));
        } else if (res.applied()) {
            events.add(Map.of("event", "CREATURE_STATUS_APPLIED", "creatureId", target.getId(), "statusType", statusType, "turns", turns, "value", value));
        }
    }

    private void handleCreatureDeath(PvpCreatureInstance c, List<Map<String, Object>> events) {
        setCreatureAt(c.getTeam(), c.getLandIndex(), null);
        events.add(Map.of("event", "CREATURE_DIED", "team", c.getTeam(), "landIndex", c.getLandIndex(), "creatureId", c.getId()));
    }

    private List<PvpCreatureInstance> resolveSpellTargets(String team, String targetMode, String targetId) {
        List<PvpCreatureInstance> out = new ArrayList<>();
        switch (targetMode) {
            case "SINGLE_ENEMY", "SINGLE_ALLY" -> {
                PvpCreatureInstance t = getCreatureById(targetId);
                if (t != null && t.isAlive()) out.add(t);
            }
            case "ALL_ENEMIES" -> out.addAll(getAliveCreatures(getEnemyTeam(team)));
            case "ALL_ALLIES" -> out.addAll(getAliveCreatures(team));
            default -> {}
        }
        return out;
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
        for (int i = 0; i < LAND_COUNT; i++) {
            PvpCreatureInstance mine = getCreatureAt(viewerTeam, i);
            PvpCreatureInstance opp = getCreatureAt(enemyTeam, i);
            myLandsSnap.add(mine != null ? mine.toSnapshotMap() : null);
            oppLandsSnap.add(opp != null ? opp.toSnapshotMap() : null);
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

        StringBuilder sb = new StringBuilder(256);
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
            sb.append('|').append(c.getId()).append(':').append(c.getHp()).append(':').append(c.getShield()).append(':').append(c.getAtk());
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

    private PvpDeckManager getDeck(String team) { return TEAM_HOST.equals(team) ? hostDeck : guestDeck; }
    private PvpCreatureInstance[] getLands(String team) { return TEAM_HOST.equals(team) ? hostLands : guestLands; }
    private String getEnemyTeam(String team) { return TEAM_HOST.equals(team) ? TEAM_GUEST : TEAM_HOST; }
    private int getHeroHp(String team) { return TEAM_HOST.equals(team) ? hostHeroHp : guestHeroHp; }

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

    private PvpCreatureInstance getCreatureAt(String team, int landIndex) {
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
        for (PvpCreatureInstance c : getAliveCreatures(team)) c.setSummonedThisTurn(false);
    }

    private static ActionOutcome fail(String reason) { return new ActionOutcome(false, reason, List.of()); }
    private static String str(Object o) { return o == null ? "" : String.valueOf(o); }
    private static int asInt(Object o) { return o instanceof Number n ? n.intValue() : 0; }
}
