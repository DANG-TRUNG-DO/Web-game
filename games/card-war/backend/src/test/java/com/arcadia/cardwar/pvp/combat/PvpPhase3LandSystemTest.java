package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

import static org.assertj.core.api.Assertions.assertThat;

class PvpPhase3LandSystemTest {

    private CreatureDefinition makeCreature(String code, String faction, int hp, int atk, int def) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(code);
        c.setFaction(faction);
        c.setBaseHp(hp);
        c.setBaseAtk(atk);
        c.setBaseDef(def);
        c.setRarity("HIẾM");
        c.setSpriteKey(code);
        c.setPassiveCode("");
        c.setPassiveName("");
        c.setPassiveSpec(Map.of());
        c.setSkillCode("");
        c.setSkillName("");
        c.setSkillCondition("ALWAYS");
        c.setSkillSpec(Map.of());
        return c;
    }

    private CardDefinition makeMonsterCard(String code, String creatureCode) {
        CardDefinition c = new CardDefinition();
        c.setCode(code);
        c.setName(code);
        c.setCardType("CREATURE");
        c.setPower(5);
        c.setRarity("THƯỜNG");
        c.setArtworkKey(code);
        c.setDescription("");
        c.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", creatureCode));
        return c;
    }

    private CardDefinition makeSpellCard(String code, int power, Map<String, Object> effectJson) {
        CardDefinition c = new CardDefinition();
        c.setCode(code);
        c.setName(code);
        c.setCardType("SPELL");
        c.setPower(power);
        c.setRarity("HIẾM");
        c.setArtworkKey(code);
        c.setDescription("");
        c.setEffectJson(effectJson);
        return c;
    }

    private Map<String, Object> step(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            m.put(String.valueOf(kv[i]), kv[i + 1]);
        }
        return m;
    }

    private PvpCombatEngine newEngine(Map<String, CreatureDefinition> creatures, Map<String, CardDefinition> cards, List<CardDefinition> deck) {
        PvpCombatEngine engine = new PvpCombatEngine(creatures, cards, deck, deck, new Random(13579));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        return engine;
    }

    private int putCardInHand(PvpCombatEngine engine, String team, CardDefinition card) {
        engine.getDeck(team).addToHand(card);
        return engine.getDeck(team).getHand().size() - 1;
    }

    @Test
    void landSealBlocksSummonAndTicksDownAtTurnEnd() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 30, 8, 2);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition sealSpell = makeSpellCard("spl_seal", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "SHADOW",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_LAND", "label", "1 Ô Đất Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_SEAL", "turns", 1))
        ));
        Map<String, CardDefinition> cards = Map.of("c_unit", cUnit, "spl_seal", sealSpell);
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck);
        int sealIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, sealSpell);
        PvpCombatEngine.ActionOutcome castRes = engine.castSpell(PvpCombatEngine.TEAM_HOST, sealIdx, "", List.of("LAND:ENEMY:1"));
        assertThat(castRes.ok()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_GUEST, 1).isSealed()).isTrue();
        assertThat(castRes.events()).anyMatch(e -> "LAND_STATUS_CHANGED".equals(e.get("event"))
                && PvpCombatEngine.TEAM_GUEST.equals(e.get("team"))
                && Integer.valueOf(1).equals(e.get("landIndex")));

        // End host turn -> guest turn: guest cannot summon on sealed land 1, CAN summon on land 0
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        int gCard = putCardInHand(engine, PvpCombatEngine.TEAM_GUEST, cUnit);
        PvpCombatEngine.ActionOutcome blocked = engine.summonCreature(PvpCombatEngine.TEAM_GUEST, gCard, 1);
        assertThat(blocked.ok()).isFalse();
        assertThat(blocked.reason()).contains("Phong Ấn");

        PvpCombatEngine.ActionOutcome allowed = engine.summonCreature(PvpCombatEngine.TEAM_GUEST, gCard, 0);
        assertThat(allowed.ok()).isTrue();

        // End guest turn -> LAND_SEAL(1 turn) expires
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_GUEST, 1).isSealed()).isFalse();
    }

    @Test
    void landHazardTicksAtTurnStartPiercingDefAndBypassingDamageImmune() {
        CreatureDefinition tank = makeCreature("tank", "ĐỒNG BẰNG", 40, 6, 10);
        CardDefinition cTank = makeMonsterCard("c_tank", "tank");
        CardDefinition hazardSpell = makeSpellCard("spl_hazard", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "POISON",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_LAND", "label", "1 Ô Đất Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_HAZARD", "turns", 2, "value", 6))
        ));
        CardDefinition immSpell = makeSpellCard("spl_imm", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "HOLY",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE", "label", "1 Đồng Minh", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "DAMAGE_IMMUNE", "charges", 1))
        ));

        Map<String, CardDefinition> cards = Map.of("c_tank", cTank, "spl_hazard", hazardSpell, "spl_imm", immSpell);
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cTank);

        PvpCombatEngine engine = newEngine(Map.of("tank", tank), cards, deck);
        // Host ends turn 1 -> Guest summons tank on land 2 + gives DAMAGE_IMMUNE
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        int gUnit = putCardInHand(engine, PvpCombatEngine.TEAM_GUEST, cTank);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, gUnit, 2).ok()).isTrue();
        PvpCreatureInstance gTank = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 2);
        int immIdx = putCardInHand(engine, PvpCombatEngine.TEAM_GUEST, immSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_GUEST, immIdx, "", List.of(gTank.getId())).ok()).isTrue();
        assertThat(gTank.hasStatus(PvpStatusRegistry.DAMAGE_IMMUNE)).isTrue();
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();

        // Host places LAND_HAZARD(6, 2 turns) on guest land 2
        int hIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, hazardSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, hIdx, "", List.of("LAND:ENEMY:2")).ok()).isTrue();

        // Host ends turn -> Guest turn starts -> LAND_HAZARD deals 6 piercing DEF and does NOT consume DAMAGE_IMMUNE
        PvpCombatEngine.ActionOutcome endRes = engine.endTurn(PvpCombatEngine.TEAM_HOST);
        assertThat(endRes.ok()).isTrue();
        assertThat(gTank.getHp()).isEqualTo(34);
        assertThat(gTank.hasStatus(PvpStatusRegistry.DAMAGE_IMMUNE)).isTrue();
        assertThat(endRes.events()).anyMatch(e -> "CREATURE_DAMAGED".equals(e.get("event"))
                && "LAND_HAZARD".equals(e.get("sourceType"))
                && Integer.valueOf(6).equals(e.get("hpDamage")));
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_GUEST, 2).getStatuses().get(0).turns).isEqualTo(1);
    }

    @Test
    void landBlessingAuraSyncsOnApplySummonSwapBounceRecallClearAndExpiry() {
        CreatureDefinition unit = makeCreature("unit", "LỬA", 30, 10, 2);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition blessSpell = makeSpellCard("spl_bless", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "HOLY",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_BLESSING", "turns", 2, "value", 5, "stat", "ATK"))
        ));
        CardDefinition clearSpell = makeSpellCard("spl_clear", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "HOLY",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "CLEAR_LAND_STATUS", "targetMode", "T0", "landStatus", "BUFF"))
        ));
        CardDefinition swapSpell = makeSpellCard("spl_swap", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "ARCANE",
                "targetSlots", List.of(
                        Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false),
                        Map.of("id", "T1", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", true)
                ),
                "steps", List.of(step("role", "EFFECT", "effectType", "SWAP_LAND", "targetMode", "T0"))
        ));
        CardDefinition bounceSpell = makeSpellCard("spl_bounce", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "ICE",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ANY_CREATURE", "label", "1 Quái Bất Kỳ", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "BOUNCE", "targetMode", "T0"))
        ));

        Map<String, CardDefinition> cards = Map.of(
                "c_unit", cUnit,
                "spl_bless", blessSpell,
                "spl_clear", clearSpell,
                "spl_swap", swapSpell,
                "spl_bounce", bounceSpell
        );
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck);
        int u0Idx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        int u1Idx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, u0Idx, 0).ok()).isTrue();
        u1Idx = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().indexOf(cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, u1Idx, 1).ok()).isTrue();
        PvpCreatureInstance c0 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpCreatureInstance c1 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1);

        // Apply LAND_BLESSING(+5 ATK, 2 turns) to ally land 0
        int bIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, blessSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, bIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();
        assertThat(c0.getEffectiveAtk()).isEqualTo(15);
        assertThat(c1.getEffectiveAtk()).isEqualTo(10);

        // SWAP_LAND between ally 0 and ally 1 -> aura moves dynamically to c1!
        int swIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, swapSpell);
        PvpCombatEngine.ActionOutcome swRes = engine.castSpell(PvpCombatEngine.TEAM_HOST, swIdx, "", List.of("LAND:ALLY:0", "LAND:ALLY:1"));
        assertThat(swRes.ok()).isTrue();
        assertThat(swRes.events()).anyMatch(e -> "LANDS_SWAPPED".equals(e.get("event")));
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0)).isSameAs(c1);
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1)).isSameAs(c0);
        assertThat(c1.getEffectiveAtk()).isEqualTo(15);
        assertThat(c0.getEffectiveAtk()).isEqualTo(10);

        // BOUNCE c1 off land 0 -> aura stripped cleanly
        int boIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, bounceSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, boIdx, "", List.of(c1.getId())).ok()).isTrue();
        assertThat(c1.getEffectiveAtk()).isEqualTo(10);

        // End host/guest turns -> summon on blessed land 0 gets aura immediately, then recall strips it
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().clear();
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHandInstanceIds().clear();
        int uNewIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, uNewIdx, 0).ok()).isTrue();
        PvpCreatureInstance cNew = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        assertThat(cNew.getEffectiveAtk()).isEqualTo(15);

        assertThat(engine.recallCreature(PvpCombatEngine.TEAM_HOST, 0).ok()).isTrue();
        assertThat(cNew.getEffectiveAtk()).isEqualTo(10);

        // Summon again -> CLEAR_LAND_STATUS strips aura immediately
        int uNewIdx2 = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, uNewIdx2, 0).ok()).isTrue();
        PvpCreatureInstance cNew2 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        assertThat(cNew2.getEffectiveAtk()).isEqualTo(15);

        int clIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, clearSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, clIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();
        assertThat(cNew2.getEffectiveAtk()).isEqualTo(10);
    }

    @Test
    void swapLandValidationRejectsCrossTeamSameSlotAndBothEmpty() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 30, 8, 2);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition swapSpell = makeSpellCard("spl_swap", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(
                        Map.of("id", "T0", "filter", "ANY_LAND", "label", "1 Ô Đất Bất Kỳ", "distinct", false),
                        Map.of("id", "T1", "filter", "ANY_LAND", "label", "1 Ô Đất Bất Kỳ", "distinct", true)
                ),
                "steps", List.of(step("role", "EFFECT", "effectType", "SWAP_LAND", "targetMode", "T0"))
        ));
        Map<String, CardDefinition> cards = Map.of("c_unit", cUnit, "spl_swap", swapSpell);
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck);
        int u0 = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, u0, 0).ok()).isTrue();
        int swIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, swapSpell);

        // Cross-team rejected
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, swIdx, "", List.of("LAND:ALLY:0", "LAND:ENEMY:0")).ok()).isFalse();
        // Same-slot rejected
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, swIdx, "", List.of("LAND:ALLY:0", "LAND:ALLY:0")).ok()).isFalse();
        // Both-empty rejected
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, swIdx, "", List.of("LAND:ALLY:2", "LAND:ALLY:3")).ok()).isFalse();
        // One occupied + one empty accepted
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, swIdx, "", List.of("LAND:ALLY:0", "LAND:ALLY:3")).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0)).isNull();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 3)).isNotNull();
    }

    @Test
    void comboSpellKillsCreatureOnT0AndStillCursesT0AndAdjacentLands() {
        CreatureDefinition fragile = makeCreature("fragile", "NGÔ", 10, 5, 0);
        CardDefinition cFragile = makeMonsterCard("c_fragile", "fragile");
        CardDefinition comboSpell = makeSpellCard("spl_combo", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "POISON",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(
                        step("role", "EFFECT", "effectType", "DAMAGE", "targetMode", "T0", "amount", 20, "armorPierce", true),
                        step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_HAZARD", "turns", 2, "value", 5),
                        step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "ADJACENT_TO_T0", "landStatus", "LAND_SEAL", "turns", 2)
                )
        ));
        Map<String, CardDefinition> cards = Map.of("c_fragile", cFragile, "spl_combo", comboSpell);
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cFragile);

        PvpCombatEngine engine = newEngine(Map.of("fragile", fragile), cards, deck);
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        int g0 = putCardInHand(engine, PvpCombatEngine.TEAM_GUEST, cFragile);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, g0, 2).ok()).isTrue();
        PvpCreatureInstance victim = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 2);
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();

        int sIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, comboSpell);
        PvpCombatEngine.ActionOutcome res = engine.castSpell(PvpCombatEngine.TEAM_HOST, sIdx, "", List.of(victim.getId()));
        assertThat(res.ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 2)).isNull();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_GUEST, 2).hasStatus(PvpLandState.LAND_HAZARD)).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_GUEST, 1).isSealed()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_GUEST, 3).isSealed()).isTrue();
    }

    @Test
    @SuppressWarnings("unchecked")
    void snapshotExposesLandStatesAndStateHashChangesOnLandStatus() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 30, 8, 2);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition sealSpell = makeSpellCard("spl_seal", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_LAND", "label", "1 Ô Đất Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_SEAL", "turns", 2))
        ));
        Map<String, CardDefinition> cards = Map.of("c_unit", cUnit, "spl_seal", sealSpell);
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck);
        int sIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, sealSpell);
        Map<String, Object> snapBefore = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        String hashBefore = String.valueOf(snapBefore.get("stateHash"));

        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, sIdx, "", List.of("LAND:ENEMY:4")).ok()).isTrue();

        Map<String, Object> hostSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        Map<String, Object> guestSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST);
        String hashAfter = String.valueOf(hostSnap.get("stateHash"));

        assertThat(hashAfter).isNotEqualTo(hashBefore);
        List<Map<String, Object>> hostEnemyLandStates = (List<Map<String, Object>>) hostSnap.get("enemyLandStates");
        List<Map<String, Object>> guestMyLandStates = (List<Map<String, Object>>) guestSnap.get("myLandStates");
        assertThat(hostEnemyLandStates).hasSize(5);
        assertThat(guestMyLandStates).hasSize(5);
        assertThat((List<Map<String, Object>>) hostEnemyLandStates.get(4).get("statuses")).hasSize(1);
        assertThat((List<Map<String, Object>>) guestMyLandStates.get(4).get("statuses")).hasSize(1);
        // Legacy myLands/enemyLands remain untouched (5 nullable creature maps)
        assertThat((List<Object>) hostSnap.get("enemyLands")).hasSize(5);
    }

    @Test
    void elementalTagAndLandStatusPropagateOnSummonRespectImmunityAndClear() {
        assertThat(PvpStatusRegistry.isElemental(PvpStatusRegistry.BURN)).isTrue();
        assertThat(PvpStatusRegistry.isElemental(PvpStatusRegistry.POISON)).isTrue();
        assertThat(PvpStatusRegistry.isElemental(PvpStatusRegistry.STUN)).isFalse();
        assertThat(PvpStatusRegistry.isElemental(PvpLandState.LAND_SEAL)).isFalse();

        CreatureDefinition normalUnit = makeCreature("normal", "NGÔ", 30, 8, 2);
        CreatureDefinition immuneUnit = makeCreature("immune", "ĐẦM LẦY", 30, 8, 2);
        immuneUnit.setPassiveCode("VENOM_SKIN");
        CardDefinition cNormal = makeMonsterCard("c_normal", "normal");
        CardDefinition cImmune = makeMonsterCard("c_immune", "immune");

        CardDefinition poisonLandSpell = makeSpellCard("spl_poison_land", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "POISON",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "POISON", "turns", 3, "value", 5))
        ));
        CardDefinition sealSpell = makeSpellCard("spl_seal", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "SHADOW",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_SEAL", "turns", 2))
        ));
        CardDefinition clearElemSpell = makeSpellCard("spl_clear_elem", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "HOLY",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "CLEAR_LAND_STATUS", "targetMode", "T0", "landStatus", "ELEMENTAL"))
        ));

        Map<String, CardDefinition> cards = Map.of(
                "c_normal", cNormal,
                "c_immune", cImmune,
                "spl_poison_land", poisonLandSpell,
                "spl_seal", sealSpell,
                "spl_clear_elem", clearElemSpell
        );
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cNormal);

        PvpCombatEngine engine = newEngine(Map.of("normal", normalUnit, "immune", immuneUnit), cards, deck);
        int plIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, poisonLandSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, plIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();
        int plIdx2 = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, poisonLandSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, plIdx2, "", List.of("LAND:ALLY:1")).ok()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 0).hasStatus(PvpStatusRegistry.POISON)).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 1).hasStatus(PvpStatusRegistry.POISON)).isTrue();

        // Advance back to host SUMMON step (lands still have 2 turns of POISON left)
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();

        // Summon normal unit on infected land 0 -> inherits POISON immediately
        int uNormIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cNormal);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, uNormIdx, 0).ok()).isTrue();
        PvpCreatureInstance normInst = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        assertThat(normInst.hasStatus(PvpStatusRegistry.POISON)).isTrue();
        assertThat(normInst.getStatusValue(PvpStatusRegistry.POISON, 0)).isEqualTo(5);

        // Summon VENOM_SKIN unit on infected land 1 -> immune to propagated POISON
        int uImmIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cImmune);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, uImmIdx, 1).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1).hasStatus(PvpStatusRegistry.POISON)).isFalse();

        // CLEAR_LAND_STATUS with ELEMENTAL clears POISON but preserves LAND_SEAL
        int sIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, sealSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, sIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();
        int cIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, clearElemSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, cIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 0).hasStatus(PvpStatusRegistry.POISON)).isFalse();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 0).isSealed()).isTrue();
    }

    @Test
    void elementalLandSpreadOnSwapTriggersReactionAndTicksOncePerTurn() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 40, 8, 2);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition burnLandSpell = makeSpellCard("spl_burn_land", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "FIRE",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "BURN", "turns", 2, "value", 4))
        ));
        CardDefinition poisonSpell = makeSpellCard("spl_poison", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "POISON",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE", "label", "1 Đồng Minh", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "POISON", "turns", 2, "value", 3))
        ));
        CardDefinition swapSpell = makeSpellCard("spl_swap", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "ARCANE",
                "targetSlots", List.of(
                        Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false),
                        Map.of("id", "T1", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", true)
                ),
                "steps", List.of(step("role", "EFFECT", "effectType", "SWAP_LAND", "targetMode", "T0"))
        ));

        Map<String, CardDefinition> cards = Map.of(
                "c_unit", cUnit,
                "spl_burn_land", burnLandSpell,
                "spl_poison", poisonSpell,
                "spl_swap", swapSpell
        );
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck);
        int uIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, uIdx, 1).ok()).isTrue();
        PvpCreatureInstance c1 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1);

        int blIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, burnLandSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, blIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();

        int pIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, poisonSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, pIdx, "", List.of(c1.getId())).ok()).isTrue();
        assertThat(c1.hasStatus(PvpStatusRegistry.POISON)).isTrue();

        // Swap poisoned creature onto BURN land -> triggers VENOM_EXPLOSION (+8 bonus dmg, consumes POISON)
        int swIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, swapSpell);
        PvpCombatEngine.ActionOutcome swRes = engine.castSpell(PvpCombatEngine.TEAM_HOST, swIdx, "", List.of("LAND:ALLY:0", "LAND:ALLY:1"));
        assertThat(swRes.ok()).isTrue();
        assertThat(c1.hasStatus(PvpStatusRegistry.BURN)).isTrue();
        assertThat(c1.hasStatus(PvpStatusRegistry.POISON)).isFalse();
        assertThat(c1.getHp()).isEqualTo(32);

        // Next host turn: BURN deals 4 damage ONCE (not double)
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        PvpCombatEngine.ActionOutcome backToHost = engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        assertThat(backToHost.ok()).isTrue();
        assertThat(c1.getHp()).isEqualTo(28);
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 0).getStatuses().get(0).turns).isEqualTo(1);
    }

    @Test
    void wetChillShockMechanicsAndLandPropagation() {
        assertThat(PvpStatusRegistry.isElemental(PvpStatusRegistry.WET)).isTrue();
        assertThat(PvpStatusRegistry.isElemental(PvpStatusRegistry.CHILL)).isTrue();
        assertThat(PvpStatusRegistry.isElemental(PvpStatusRegistry.SHOCK)).isTrue();

        CreatureDefinition unit = makeCreature("unit", "ĐỒNG BẰNG", 40, 10, 5);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition wetLandSpell = makeSpellCard("spl_wet_land", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "ICE",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "WET", "turns", 2))
        ));
        CardDefinition chillLandSpell = makeSpellCard("spl_chill_land", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "ICE",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "CHILL", "turns", 2, "value", 3))
        ));
        CardDefinition shockLandSpell = makeSpellCard("spl_shock_land", 0, Map.of(
                "schemaVersion", 2,
                "vfxStyle", "LIGHTNING",
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "SHOCK", "turns", 2, "value", 2))
        ));

        Map<String, CardDefinition> cards = Map.of(
                "c_unit", cUnit,
                "spl_wet_land", wetLandSpell,
                "spl_chill_land", chillLandSpell,
                "spl_shock_land", shockLandSpell
        );
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck);
        int u0 = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, u0, 0).ok()).isTrue();
        int u1 = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, u1, 1).ok()).isTrue();
        int u2 = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, u2, 2).ok()).isTrue();

        PvpCreatureInstance c0 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpCreatureInstance c1 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1);
        PvpCreatureInstance c2 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 2);

        // Apply WET to land 0 (value=0, ticks at TURN_END)
        int wIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, wetLandSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, wIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 0).getStatuses().get(0).value).isEqualTo(0);
        assertThat(c0.hasStatus(PvpStatusRegistry.WET)).isTrue();

        // Apply CHILL(-3 ATK) to land 1 -> c1 ATK drops from 10 to 7 immediately
        int chIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, chillLandSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, chIdx, "", List.of("LAND:ALLY:1")).ok()).isTrue();
        assertThat(c1.hasStatus(PvpStatusRegistry.CHILL)).isTrue();
        assertThat(c1.getEffectiveAtk()).isEqualTo(7);

        // Apply SHOCK(2 DoT, +1 CD) to land 2 -> c2 gets SHOCK; give c2 cooldown 1 to verify disruption
        c2.setSkillCooldownLeft(1);
        int shIdx = putCardInHand(engine, PvpCombatEngine.TEAM_HOST, shockLandSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, shIdx, "", List.of("LAND:ALLY:2")).ok()).isTrue();
        assertThat(c2.hasStatus(PvpStatusRegistry.SHOCK)).isTrue();

        // End host turn: WET & CHILL tick down on TURN_END (2 -> 1), SHOCK stays 2
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 0).getStatuses().get(0).turns).isEqualTo(1);
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 1).getStatuses().get(0).turns).isEqualTo(1);
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 2).getStatuses().get(0).turns).isEqualTo(2);

        // Guest ends turn -> Host turn starts: SHOCK deals 2 piercing DoT and adds +1 CD (1 - 1 + 1 = 1)
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();
        assertThat(c2.getHp()).isEqualTo(38);
        assertThat(c2.getSkillCooldownLeft()).isEqualTo(1);
        assertThat(engine.getLandState(PvpCombatEngine.TEAM_HOST, 2).getStatuses().get(0).turns).isEqualTo(1);

        // Cleanse CHILL from c1 -> ATK restores to 10 immediately
        PvpEffectResolver.cleanseDebuffs(c1, "ELEMENTAL", 0);
        assertThat(c1.hasStatus(PvpStatusRegistry.CHILL)).isFalse();
        assertThat(c1.getEffectiveAtk()).isEqualTo(10);
    }
}
