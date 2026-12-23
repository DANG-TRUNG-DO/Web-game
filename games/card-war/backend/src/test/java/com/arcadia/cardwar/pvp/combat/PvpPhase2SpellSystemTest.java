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

class PvpPhase2SpellSystemTest {

    private CreatureDefinition makeCreature(String code, String faction, int hp, int atk, int def, String passiveCode, Map<String, Object> skillSpec, Map<String, Object> passiveSpec) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(code);
        c.setFaction(faction);
        c.setBaseHp(hp);
        c.setBaseAtk(atk);
        c.setBaseDef(def);
        c.setRarity("HIẾM");
        c.setSpriteKey(code);
        c.setPassiveCode(passiveCode == null ? "" : passiveCode);
        c.setPassiveName(passiveCode == null ? "" : passiveCode);
        c.setPassiveSpec(passiveSpec == null ? Map.of() : passiveSpec);
        c.setSkillCode(skillSpec == null || skillSpec.isEmpty() ? "" : "CUSTOM_SKILL");
        c.setSkillName("Skill_" + code);
        c.setSkillCondition("ALWAYS");
        c.setSkillSpec(skillSpec == null ? Map.of() : skillSpec);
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

    private PvpCombatEngine newEngine(Map<String, CreatureDefinition> creatures, Map<String, CardDefinition> cards, List<CardDefinition> hostDeck, List<CardDefinition> guestDeck) {
        PvpCombatEngine engine = new PvpCombatEngine(creatures, cards, hostDeck, guestDeck, new Random(12345));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        return engine;
    }

    private int putSpellInHand(PvpCombatEngine engine, String team, CardDefinition spell) {
        engine.getDeck(team).addToHand(spell);
        return engine.getDeck(team).getHand().size() - 1;
    }

    @Test
    void allTenLegacyV1SpellsNormalizeAndCastAndRejectEmptyBoard() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 40, 10, 2, "", Map.of(), Map.of());
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");

        List<CardDefinition> v1Spells = List.of(
                makeSpellCard("spl_fireball", 12, Map.of("target", "SINGLE_ENEMY", "status", "BURN", "status_turns", 2, "status_value", 4)),
                makeSpellCard("spl_meteor_rain", 8, Map.of("target", "ALL_ENEMIES")),
                makeSpellCard("spl_toxic_cloud", 5, Map.of("target", "ALL_ENEMIES", "status", "POISON", "status_turns", 2, "status_value", 3)),
                makeSpellCard("spl_zap_bolt", 7, Map.of("target", "SINGLE_ENEMY", "draw", 1)),
                makeSpellCard("spl_acid_splash", 14, Map.of("target", "SINGLE_ENEMY", "armor_pierce", true)),
                makeSpellCard("buf_honey_heal", 0, Map.of("target", "SINGLE_ALLY", "heal", 10)),
                makeSpellCard("buf_bark_shield", 0, Map.of("target", "SINGLE_ALLY", "max_hp_buff", 10)),
                makeSpellCard("buf_battle_cry", 0, Map.of("target", "SINGLE_ALLY", "atk_buff", 4)),
                makeSpellCard("buf_team_bloom", 0, Map.of("target", "ALL_ALLIES", "heal", 12)),
                makeSpellCard("buf_tactical_prep", 0, Map.of("target", "NONE", "draw", 2))
        );

        Map<String, CardDefinition> cards = new LinkedHashMap<>();
        cards.put("c_unit", cUnit);
        for (CardDefinition s : v1Spells) cards.put(s.getCode(), s);

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 8; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck, deck);

        // Dead-cast rejection on empty board
        int meteorEmpty = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, v1Spells.get(1));
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, meteorEmpty, "").ok()).isFalse();
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, meteorEmpty, "").reason()).contains("địch");

        int bloomEmpty = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, v1Spells.get(8));
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, bloomEmpty, "").ok()).isFalse();
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, bloomEmpty, "").reason()).contains("đồng minh");

        // Ensure tactical prep (NONE) works on empty board
        int prepIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, v1Spells.get(9));
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().remove(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().remove(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().remove(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().remove(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().remove(0);
        int handBeforePrep = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size();
        int prepNow = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().indexOf(v1Spells.get(9));
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, prepNow, "").ok()).isTrue();
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size()).isGreaterThanOrEqualTo(handBeforePrep);

        // Verify all 10 normalize to schemaVersion 2 with non-empty steps
        for (CardDefinition sp : v1Spells) {
            Map<String, Object> norm = PvpSpellSpec.normalize(sp.getEffectJson(), sp.getPower());
            assertThat(norm.get("schemaVersion")).isEqualTo(2);
            @SuppressWarnings("unchecked")
            List<Map<String, Object>> steps = (List<Map<String, Object>>) norm.get("steps");
            assertThat(steps).isNotEmpty();
        }

        // Fresh board with 1 host and 1 guest creature to test all targeting v1 spells
        PvpCombatEngine e2 = newEngine(Map.of("unit", unit), cards, deck, deck);
        assertThat(e2.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        e2.endTurn(PvpCombatEngine.TEAM_HOST);
        assertThat(e2.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0).ok()).isTrue();
        e2.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance enemy = e2.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpCreatureInstance ally = e2.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);

        int fb = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(0)); // 12 dmg - 2 def = 10 + BURN
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, fb, enemy.getId()).ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(30);
        assertThat(enemy.hasStatus(PvpStatusRegistry.BURN)).isTrue();

        int mr = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(1)); // 8 - 2 = 6
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, mr, "").ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(24);

        int tc = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(2)); // 5 - 2 = 3 + POISON
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, tc, "").ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(21);
        assertThat(enemy.hasStatus(PvpStatusRegistry.POISON)).isTrue();

        int zb = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(3)); // 7 - 2 = 5 + draw 1
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, zb, enemy.getId()).ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(16);

        int ac = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(4)); // 14 armor pierce
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, ac, enemy.getId()).ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(2);

        ally.setHp(20);
        int hh = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(5));
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, hh, ally.getId()).ok()).isTrue();
        assertThat(ally.getHp()).isEqualTo(30);

        int bs = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(6));
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, bs, ally.getId()).ok()).isTrue();
        assertThat(ally.getMaxHp()).isEqualTo(50);
        assertThat(ally.getHp()).isEqualTo(40);

        int bc = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(7));
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, bc, ally.getId()).ok()).isTrue();
        assertThat(ally.getAtk()).isEqualTo(14);

        ally.setHp(25);
        int tb = putSpellInHand(e2, PvpCombatEngine.TEAM_HOST, v1Spells.get(8));
        assertThat(e2.castSpell(PvpCombatEngine.TEAM_HOST, tb, "").ok()).isTrue();
        assertThat(ally.getHp()).isEqualTo(37);
    }

    @Test
    void dispelPiercesSpellImmuneAndSingleChargeBlocksAllHostileStepsInSameCast() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 50, 10, 0, "", Map.of(), Map.of());
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");

        CardDefinition dispelNuke = makeSpellCard("spl_dispel_nuke", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DISPEL", "targetMode", "T0"),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 15, "armorPierce", true)
                )
        ));

        CardDefinition multiHostile = makeSpellCard("spl_multi_hostile", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 12, "armorPierce", true),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "BURN", "turns", 2, "value", 4)
                )
        ));

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 6; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), Map.of("c_unit", cUnit, "spl_dispel_nuke", dispelNuke, "spl_multi_hostile", multiHostile), deck, deck);
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance enemy = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);

        // 1) 2-charge SPELL_IMMUNE loses ONLY 1 charge against a 2-step hostile spell, blocking both steps
        PvpEffectResolver.applyStatus(enemy, PvpStatusRegistry.SPELL_IMMUNE, 0, 0, 2);
        int mhIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, multiHostile);
        PvpCombatEngine.ActionOutcome mhOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, mhIdx, enemy.getId());
        assertThat(mhOut.ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(50);
        assertThat(enemy.hasStatus(PvpStatusRegistry.BURN)).isFalse();
        assertThat(enemy.getStatusEntry(PvpStatusRegistry.SPELL_IMMUNE).charges).isEqualTo(1);
        long immuneEvents = mhOut.events().stream().filter(ev -> "CREATURE_IMMUNE".equals(ev.get("event"))).count();
        assertThat(immuneEvents).isEqualTo(1);

        // 2) DISPEL -> DAMAGE pierces BOTH SPELL_IMMUNE and DAMAGE_IMMUNE
        PvpEffectResolver.applyStatus(enemy, PvpStatusRegistry.DAMAGE_IMMUNE, 0, 0, 1);
        int dnIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, dispelNuke);
        PvpCombatEngine.ActionOutcome dnOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, dnIdx, enemy.getId());
        assertThat(dnOut.ok()).isTrue();
        assertThat(enemy.hasStatus(PvpStatusRegistry.SPELL_IMMUNE)).isFalse();
        assertThat(enemy.hasStatus(PvpStatusRegistry.DAMAGE_IMMUNE)).isFalse();
        assertThat(enemy.getHp()).isEqualTo(35);
        assertThat(dnOut.events()).anyMatch(ev -> "CREATURE_STATUS_REMOVED".equals(ev.get("event")) && "DISPEL".equals(ev.get("kind")));
    }

    @Test
    void silenceThenPoisonBypassesVenomSkinImmunity() {
        CreatureDefinition toad = makeCreature("toad", "ĐẦM LẦY", 40, 8, 1, "VENOM_SKIN", Map.of(), Map.of());
        CardDefinition cToad = makeMonsterCard("c_toad", "toad");
        CardDefinition silencePoison = makeSpellCard("spl_sil_poi", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "SILENCE", "turns", 2),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "POISON", "turns", 2, "value", 5)
                )
        ));
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 6; i++) deck.add(cToad);
        PvpCombatEngine engine = newEngine(Map.of("toad", toad), Map.of("c_toad", cToad, "spl_sil_poi", silencePoison), deck, deck);
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance enemy = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        assertThat(enemy.isImmuneTo(PvpStatusRegistry.POISON)).isTrue();
        int idx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, silencePoison);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, idx, enemy.getId()).ok()).isTrue();
        assertThat(enemy.hasStatus(PvpStatusRegistry.SILENCE)).isTrue();
        assertThat(enemy.hasStatus(PvpStatusRegistry.POISON)).isTrue();
    }

    @Test
    void onKillOnHitAndAdjacentToT0AfterKillWorkProperly() {
        CreatureDefinition unit = makeCreature("unit", "NGÔ", 20, 5, 0, "", Map.of(), Map.of());
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");

        CardDefinition splashKillDraw = makeSpellCard("spl_splash_kill", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 25, "armorPierce", true),
                        step("role", "EFFECT", "runIf", "ON_HIT", "effectType", "DAMAGE", "targetMode", "ADJACENT_TO_T0", "amount", 7, "armorPierce", true),
                        step("role", "EFFECT", "runIf", "ON_KILL", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 2)
                )
        ));

        CardDefinition onHitCheck = makeSpellCard("spl_on_hit", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 10, "armorPierce", true),
                        step("role", "EFFECT", "runIf", "ON_HIT", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 1)
                )
        ));

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 8; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), Map.of("c_unit", cUnit, "spl_splash_kill", splashKillDraw, "spl_on_hit", onHitCheck), deck, deck);
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 1); // T0
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 2);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance left = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpCreatureInstance center = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1);
        PvpCreatureInstance right = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 2);

        // Trim host hand so draw of 2 doesn't hit HAND_LIMIT
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        int handBefore = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size();
        int spIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, splashKillDraw);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, spIdx, center.getId()).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1)).isNull();
        assertThat(left.getHp()).isEqualTo(13); // 20 - 7 via ADJACENT_TO_T0 even though T0 died!
        assertThat(right.getHp()).isEqualTo(13);
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size()).isEqualTo(handBefore + 2);

        // ON_HIT must NOT trigger when blocked by DAMAGE_IMMUNE
        PvpEffectResolver.applyStatus(left, PvpStatusRegistry.DAMAGE_IMMUNE, 0, 0, 1);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        int handBeforeBlocked = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size();
        int ohIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, onHitCheck);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, ohIdx, left.getId()).ok()).isTrue();
        assertThat(left.getHp()).isEqualTo(13);
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size()).isEqualTo(handBeforeBlocked);
    }

    @Test
    void twoTargetSpellAndDistinctRuleAndCostSteps() {
        CreatureDefinition martyr = makeCreature("martyr", "LỬA", 20, 4, 0, "", Map.of(), Map.of(
                "trigger", "ON_DEATH",
                "effectType", "DAMAGE_DEBUFF",
                "targetMode", "ENEMY_HERO",
                "hpValue", 11
        ));
        CardDefinition cMartyr = makeMonsterCard("c_martyr", "martyr");

        CardDefinition twoTarget = makeSpellCard("spl_two", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(
                        Map.of("id", "T0", "filter", "ALLY_CREATURE", "distinct", false),
                        Map.of("id", "T1", "filter", "ENEMY_CREATURE", "distinct", true)
                ),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "STAT_BUFF", "targetMode", "T0", "stat", "ATK", "amount", 5, "turns", 0),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T1", "amount", 9, "armorPierce", true)
                )
        ));

        CardDefinition anyDistinct = makeSpellCard("spl_any_dist", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(
                        Map.of("id", "T0", "filter", "ANY_CREATURE", "distinct", false),
                        Map.of("id", "T1", "filter", "ANY_CREATURE", "distinct", true)
                ),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "HEAL", "targetMode", "T0", "amount", 5),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T1", "amount", 4, "armorPierce", true)
                )
        ));

        CardDefinition sacDraw = makeSpellCard("spl_sac_draw", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE")),
                "steps", List.of(
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "SACRIFICE_ALLY", "targetMode", "T0"),
                        step("role", "EFFECT", "runIf", "ON_KILL", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 2),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "HEAL_HERO", "targetMode", "SELF_HERO", "amount", 15)
                )
        ));

        CardDefinition payHpSpell = makeSpellCard("spl_pay_hp", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "PAY_HERO_HP", "targetMode", "SELF_HERO", "amount", 95),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE_HERO", "targetMode", "ENEMY_HERO", "amount", 5)
                )
        ));

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 6; i++) deck.add(cMartyr);

        PvpCombatEngine engine = newEngine(Map.of("martyr", martyr), Map.of(
                "c_martyr", cMartyr, "spl_two", twoTarget, "spl_any_dist", anyDistinct, "spl_sac_draw", sacDraw, "spl_pay_hp", payHpSpell
        ), deck, deck);

        // SACRIFICE_ALLY rejected when no ally
        int sacFail = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, sacDraw);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, sacFail, "").ok()).isFalse();

        // Summon ally & enemy
        engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0);
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance ally = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpCreatureInstance enemy = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);

        // Distinct validation rejects same target
        int adIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, anyDistinct);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, adIdx, null, List.of(ally.getId(), ally.getId())).ok()).isFalse();

        // Valid 2-target cast
        int ttIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, twoTarget);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, ttIdx, null, List.of(ally.getId(), enemy.getId())).ok()).isTrue();
        assertThat(ally.getAtk()).isEqualTo(9);
        assertThat(enemy.getHp()).isEqualTo(11);

        // PAY_HERO_HP succeeds when HP (100) > cost (95), then fails when HP (5) <= cost (95)
        int p1 = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, payHpSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, p1, "").ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(5);
        int p2 = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, payHpSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, p2, "").ok()).isFalse();

        // SACRIFICE_ALLY triggers ON_DEATH passive (11 dmg to Guest Hero), does NOT trigger ON_KILL draw, and HEAL_HERO works
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        engine.getDeck(PvpCombatEngine.TEAM_HOST).removeFromHand(0);
        int handBeforeSac = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size();
        int sacIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, sacDraw);
        PvpCombatEngine.ActionOutcome sacOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, sacIdx, ally.getId());
        assertThat(sacOut.ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0)).isNull();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(20); // 5 + 15
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST).get("myHeroHp")).isEqualTo(84); // 100 - 5 - 11
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size()).isEqualTo(handBeforeSac); // ON_KILL draw skipped!
        assertThat(sacOut.events()).anyMatch(ev -> "HERO_HEALED".equals(ev.get("event")));
    }

    @Test
    void executeHealHeroTimedStatDebuffCleanseCooldownAndBounceAndConditionsAndDeferredWin() {
        CreatureDefinition unit = makeCreature("unit", "LỬA", 50, 12, 6, "", Map.of(
                "usageMode", "ONCE_PER_MATCH",
                "condition", "NONE",
                "effectType", "BUFF",
                "targetMode", "SELF",
                "hpValue", 2
        ), Map.of(
                "trigger", "ON_DEATH",
                "effectType", "DAMAGE_DEBUFF",
                "targetMode", "ENEMY_HERO",
                "hpValue", 20
        ));
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");

        CardDefinition executeSpell = makeSpellCard("spl_exec", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "EXECUTE", "targetMode", "T0", "thresholdPct", 30, "fallbackDamage", 6, "armorPierce", true))
        ));

        CardDefinition timedSetDebuff = makeSpellCard("spl_set_debuff", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "STAT_DEBUFF", "targetMode", "T0", "stat", "ATK", "op", "SET", "amount", 2, "turns", 1),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "STAT_BUFF", "targetMode", "ALL_ALLIES", "stat", "DEF", "amount", 4, "turns", 1)
                )
        ));

        CardDefinition cleanseSpell = makeSpellCard("spl_cleanse", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE")),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "CLEANSE", "targetMode", "T0"))
        ));

        CardDefinition cdDelta = makeSpellCard("spl_cd_delta", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE")),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "MODIFY_COOLDOWN", "targetMode", "T0", "mode", "DELTA", "delta", -2))
        ));

        CardDefinition cdReset = makeSpellCard("spl_cd_reset", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE")),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "MODIFY_COOLDOWN", "targetMode", "T0", "mode", "RESET", "restoreOncePerMatch", true))
        ));

        CardDefinition bounceSpell = makeSpellCard("spl_bounce", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "BOUNCE", "targetMode", "T0"))
        ));

        CardDefinition condSpell = makeSpellCard("spl_cond", 0, Map.of(
                "schemaVersion", 2,
                "castCondition", Map.of("type", "HAS_FACTION", "faction", "FLAME"),
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 1))
        ));

        CardDefinition condTurn = makeSpellCard("spl_cond_turn", 0, Map.of(
                "schemaVersion", 2,
                "castCondition", Map.of("type", "FROM_TURN", "value", 3),
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 1))
        ));

        CardDefinition condHp = makeSpellCard("spl_cond_hp", 0, Map.of(
                "schemaVersion", 2,
                "castCondition", Map.of("type", "HERO_HP_BELOW_PCT", "value", 50),
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "HEAL_HERO", "targetMode", "SELF_HERO", "amount", 80))
        ));

        CardDefinition deferredWin = makeSpellCard("spl_def_win", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE_HERO", "targetMode", "ENEMY_HERO", "amount", 150),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "HEAL_HERO", "targetMode", "SELF_HERO", "amount", 20)
                )
        ));

        Map<String, CardDefinition> cards = new LinkedHashMap<>();
        for (CardDefinition cd : List.of(cUnit, executeSpell, timedSetDebuff, cleanseSpell, cdDelta, cdReset, bounceSpell, condSpell, condTurn, condHp, deferredWin)) {
            cards.put(cd.getCode(), cd);
        }
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 8; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck, deck);

        // castCondition checks (HAS_FACTION, FROM_TURN, HERO_HP_BELOW_PCT)
        int csFail = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, condSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, csFail, "").reason()).contains("LỬA");
        int ctFail = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, condTurn);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, ctFail, "").ok()).isFalse();
        int chFail = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, condHp);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, chFail, "").ok()).isFalse();

        engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0);
        // HAS_FACTION EN "FLAME" matches VN "LỬA" (re-resolve index after summon removed slot 0)
        int csNow = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().indexOf(condSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, csNow, "").ok()).isTrue();
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 1);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST); // Now turn 3

        PvpCreatureInstance ally = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpCreatureInstance enemy1 = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpCreatureInstance enemy2 = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1);

        // Timed STAT_DEBUFF SET + STAT_BUFF DEF
        int sdIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, timedSetDebuff);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, sdIdx, enemy1.getId()).ok()).isTrue();
        assertThat(enemy1.getEffectiveAtk()).isEqualTo(2);
        assertThat(ally.getEffectiveDefense()).isEqualTo(10);

        // CLEANSE emits CREATURE_STATUS_REMOVED
        PvpEffectResolver.applyStatus(ally, PvpStatusRegistry.BURN, 2, 3);
        int clIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, cleanseSpell);
        PvpCombatEngine.ActionOutcome clOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, clIdx, ally.getId());
        assertThat(clOut.ok()).isTrue();
        assertThat(ally.hasStatus(PvpStatusRegistry.BURN)).isFalse();
        assertThat(clOut.events()).anyMatch(ev -> "CREATURE_STATUS_REMOVED".equals(ev.get("event")) && "CLEANSE".equals(ev.get("kind")));

        // MODIFY_COOLDOWN DELTA & RESET
        ally.setSkillCooldownLeft(3);
        ally.setSkillUsedInMatch(true);
        ally.setSkillUsedThisTurn(true);
        int cdIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, cdDelta);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, cdIdx, ally.getId()).ok()).isTrue();
        assertThat(ally.getSkillCooldownLeft()).isEqualTo(1);
        int crIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, cdReset);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, crIdx, ally.getId()).ok()).isTrue();
        assertThat(ally.getSkillCooldownLeft()).isZero();
        assertThat(ally.isSkillUsedInMatch()).isFalse();
        assertThat(ally.isSkillUsedThisTurn()).isFalse();

        // EXECUTE fallback when >30% HP, lethal bypassing DAMAGE_IMMUNE when <=30% HP (15/50)
        int exIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, executeSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, exIdx, enemy1.getId()).ok()).isTrue();
        assertThat(enemy1.getHp()).isEqualTo(44); // fallback 6
        enemy1.setHp(15); // exactly 30%
        PvpEffectResolver.applyStatus(enemy1, PvpStatusRegistry.DAMAGE_IMMUNE, 0, 0, 1);
        int exIdx2 = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, executeSpell);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, exIdx2, enemy1.getId()).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0)).isNull();

        // BOUNCE does NOT trigger ON_DEATH (host hero was 100 - 20 from execute = 80; bounce must keep 80)
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(80);
        int bIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, bounceSpell);
        PvpCombatEngine.ActionOutcome bOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, bIdx, enemy2.getId());
        assertThat(bOut.ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1)).isNull();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(80);
        assertThat(bOut.events()).anyMatch(ev -> "CREATURE_BOUNCED".equals(ev.get("event")) && Boolean.FALSE.equals(ev.get("toDiscard")));

        // BOUNCE overflow to discard when hand is full (7)
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 2);
        PvpCreatureInstance enemy3 = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 2);
        while (engine.getDeck(PvpCombatEngine.TEAM_GUEST).getHand().size() < PvpDeckManager.HAND_LIMIT) {
            engine.getDeck(PvpCombatEngine.TEAM_GUEST).addToHand(cUnit);
        }
        int discBefore = engine.getDeck(PvpCombatEngine.TEAM_GUEST).getDiscardPile().size();
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        int bIdx2 = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, bounceSpell);
        PvpCombatEngine.ActionOutcome bOut2 = engine.castSpell(PvpCombatEngine.TEAM_HOST, bIdx2, enemy3.getId());
        assertThat(bOut2.ok()).isTrue();
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_GUEST).getDiscardPile().size()).isEqualTo(discBefore + 1);
        assertThat(bOut2.events()).anyMatch(ev -> "CREATURE_BOUNCED".equals(ev.get("event")) && Boolean.TRUE.equals(ev.get("toDiscard")));

        // Deferred win condition: Step 1 drops guest HP to 0, Step 2 STILL heals Host Hero (80 -> 100) before MATCH_ENDED
        int dwIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, deferredWin);
        PvpCombatEngine.ActionOutcome dwOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, dwIdx, "");
        assertThat(dwOut.ok()).isTrue();
        assertThat(engine.isGameOver()).isTrue();
        assertThat(engine.getWinnerTeam()).isEqualTo(PvpCombatEngine.TEAM_HOST);
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(100);
        assertThat(dwOut.events()).anyMatch(ev -> "HERO_HEALED".equals(ev.get("event")));
        assertThat(dwOut.events().get(dwOut.events().size() - 1).get("event")).isEqualTo("MATCH_ENDED");
    }

    @Test
    void reviewFixRegressions() {
        CreatureDefinition unit = makeCreature("unit", "LỬA", 40, 10, 0, "", Map.of(), Map.of());
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");

        // 1. Cumulative PAY_HERO_HP suicide guard (60 + 60 = 120 > 100 HP)
        CardDefinition doublePay = makeSpellCard("spl_double_pay", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "PAY_HERO_HP", "targetMode", "SELF_HERO", "amount", 60),
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "PAY_HERO_HP", "targetMode", "SELF_HERO", "amount", 60),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 1)
                )
        ));

        // 2. EFFECT before COST partitioned with COST first + COST runIf ON_KILL coerced to ALWAYS
        CardDefinition reorderedCost = makeSpellCard("spl_reordered_cost", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE_HERO", "targetMode", "SELF_HERO", "amount", 10),
                        step("role", "COST", "runIf", "ON_KILL", "effectType", "PAY_HERO_HP", "targetMode", "SELF_HERO", "amount", 5)
                )
        ));

        // 3. DAMAGE_HERO(SELF_HERO) must NOT trigger ON_HIT
        CardDefinition selfDmgOnHit = makeSpellCard("spl_self_on_hit", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE_HERO", "targetMode", "SELF_HERO", "amount", 10),
                        step("role", "EFFECT", "runIf", "ON_HIT", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 2)
                )
        ));

        // 4. Cumulative SACRIFICE_ALLY (same T0 fails with 2 allies; LOWEST_HP_ALLY x2 fails with 1, succeeds with 2)
        CardDefinition doubleSacT0 = makeSpellCard("spl_dsac_t0", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_CREATURE")),
                "steps", List.of(
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "SACRIFICE_ALLY", "targetMode", "T0"),
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "SACRIFICE_ALLY", "targetMode", "T0"),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 1)
                )
        ));
        CardDefinition doubleSacDyn = makeSpellCard("spl_dsac_dyn", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "SACRIFICE_ALLY", "targetMode", "LOWEST_HP_ALLY"),
                        step("role", "COST", "runIf", "ALWAYS", "effectType", "SACRIFICE_ALLY", "targetMode", "LOWEST_HP_ALLY"),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DRAW", "targetMode", "SELF_PLAYER", "amount", 1)
                )
        ));

        // 5. DAMAGE -> DISPEL -> DAMAGE against 2-charge SPELL_IMMUNE
        CardDefinition breakAndStrike = makeSpellCard("spl_break_strike", 0, Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE")),
                "steps", List.of(
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 10, "armorPierce", true),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DISPEL", "targetMode", "T0"),
                        step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 12, "armorPierce", true)
                )
        ));

        Map<String, CardDefinition> cards = new LinkedHashMap<>();
        for (CardDefinition cd : List.of(cUnit, doublePay, reorderedCost, selfDmgOnHit, doubleSacT0, doubleSacDyn, breakAndStrike)) {
            cards.put(cd.getCode(), cd);
        }
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 8; i++) deck.add(cUnit);

        PvpCombatEngine engine = newEngine(Map.of("unit", unit), cards, deck, deck);

        // Check #1
        int dpIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, doublePay);
        PvpCombatEngine.ActionOutcome dpOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, dpIdx, "");
        assertThat(dpOut.ok()).isFalse();
        assertThat(dpOut.reason()).contains("120 HP");

        // Check #2 normalize + execute
        Map<String, Object> normReordered = PvpSpellSpec.normalize(reorderedCost.getEffectJson(), 0);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> normSteps = (List<Map<String, Object>>) normReordered.get("steps");
        assertThat(normSteps.get(0).get("role")).isEqualTo(PvpSpellSpec.ROLE_COST);
        assertThat(normSteps.get(0).get("runIf")).isEqualTo(PvpSpellSpec.RUN_ALWAYS);
        assertThat(normSteps.get(1).get("role")).isEqualTo(PvpSpellSpec.ROLE_EFFECT);
        int rcIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, reorderedCost);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, rcIdx, "").ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(85); // 100 - 5 - 10

        // Check #3 SELF_HERO damage does NOT trigger ON_HIT
        int handBeforeSelf = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size();
        int shIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, selfDmgOnHit);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, shIdx, "").ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(75);
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().size()).isEqualTo(handBeforeSelf);

        // Check #4 cumulative SACRIFICE_ALLY (new turn required because Check #2/#3 entered SPELL step)
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        int dynFail = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, doubleSacDyn);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, dynFail, "").ok()).isFalse();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 1).ok()).isTrue();
        PvpCreatureInstance ally0 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        int t0Fail = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, doubleSacT0);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, t0Fail, ally0.getId()).ok()).isFalse();
        int dynOkIdx = engine.getDeck(PvpCombatEngine.TEAM_HOST).getHand().indexOf(doubleSacDyn);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, dynOkIdx, "").ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0)).isNull();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1)).isNull();

        // Check #5 DAMAGE -> DISPEL -> DAMAGE vs 2-charge SPELL_IMMUNE
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        PvpCreatureInstance enemy = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpEffectResolver.applyStatus(enemy, PvpStatusRegistry.SPELL_IMMUNE, 0, 0, 2);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        int bsIdx = putSpellInHand(engine, PvpCombatEngine.TEAM_HOST, breakAndStrike);
        PvpCombatEngine.ActionOutcome bsOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, bsIdx, enemy.getId());
        assertThat(bsOut.ok()).isTrue();
        assertThat(enemy.hasStatus(PvpStatusRegistry.SPELL_IMMUNE)).isFalse();
        assertThat(enemy.getHp()).isEqualTo(28); // Step 1 blocked, Step 2 dispelled, Step 3 hit 12

        // Check #6 duplicate slot ID dedup + DISPEL-only omitted slot inference
        Map<String, Object> dupSlots = PvpSpellSpec.normalize(Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(
                        Map.of("id", "T0", "filter", "ENEMY_CREATURE"),
                        Map.of("id", "T0", "filter", "ALLY_CREATURE")
                ),
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DAMAGE", "targetMode", "T0", "amount", 5))
        ), 0);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> dedupedSlots = (List<Map<String, Object>>) dupSlots.get("targetSlots");
        assertThat(dedupedSlots).hasSize(2);
        assertThat(dedupedSlots.get(0).get("id")).isEqualTo("T0");
        assertThat(dedupedSlots.get(1).get("id")).isEqualTo("T1");

        Map<String, Object> dispelInferred = PvpSpellSpec.normalize(Map.of(
                "schemaVersion", 2,
                "steps", List.of(step("role", "EFFECT", "runIf", "ALWAYS", "effectType", "DISPEL", "targetMode", "T0"))
        ), 0);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> inferredSlots = (List<Map<String, Object>>) dispelInferred.get("targetSlots");
        assertThat(inferredSlots).hasSize(1);
        assertThat(inferredSlots.get(0).get("filter")).isEqualTo("ENEMY_CREATURE");
    }
}
