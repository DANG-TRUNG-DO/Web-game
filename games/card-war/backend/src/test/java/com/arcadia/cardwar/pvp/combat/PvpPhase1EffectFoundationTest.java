package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Random;

import static org.assertj.core.api.Assertions.assertThat;

class PvpPhase1EffectFoundationTest {

    private CreatureDefinition makeCreature(String code, int hp, int atk, int def, String passiveCode, Map<String, Object> skillSpec, Map<String, Object> passiveSpec) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(code);
        c.setFaction("NGÔ");
        c.setBaseHp(hp);
        c.setBaseAtk(atk);
        c.setBaseDef(def);
        c.setRarity("THƯỜNG");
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

    private CardDefinition makeCard(String code, String creatureCode) {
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

    private int findInHand(PvpCombatEngine engine, String team, String cardCode) {
        List<CardDefinition> hand = engine.getDeck(team).getHand();
        for (int i = 0; i < hand.size(); i++) {
            if (cardCode.equals(hand.get(i).getCode())) return i;
        }
        return -1;
    }

    @Test
    void dotDoesNotConsumeDamageImmuneWhileDirectChannelsDo() {
        CreatureDefinition def = makeCreature("unit", 40, 10, 2, "", Map.of(), Map.of());
        PvpCreatureInstance c = new PvpCreatureInstance("H_1", PvpCombatEngine.TEAM_HOST, 0, def, "c_unit");

        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.DAMAGE_IMMUNE, 0, 0, 1);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.BURN, 2, 4);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.POISON, 2, 3);

        List<PvpEffectResolver.StatusTickEvent> ticks = PvpEffectResolver.tickStatuses(c);
        assertThat(ticks).hasSize(2);
        assertThat(c.getHp()).isEqualTo(33); // 40 - 4 - 3
        assertThat(c.hasStatus(PvpStatusRegistry.DAMAGE_IMMUNE)).isTrue();
        assertThat(c.getStatusEntry(PvpStatusRegistry.DAMAGE_IMMUNE).charges).isEqualTo(1);

        // Combat attack, skill, and spell channels DO consume DAMAGE_IMMUNE
        assertThat(PvpEffectResolver.applyDamage(c, 10, true, PvpEffectResolver.CHANNEL_COMBAT_ATTACK).immune()).isTrue();
        assertThat(c.hasStatus(PvpStatusRegistry.DAMAGE_IMMUNE)).isFalse();

        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.DAMAGE_IMMUNE, 0, 0, 1);
        assertThat(PvpEffectResolver.applyDamage(c, 10, true, PvpEffectResolver.CHANNEL_ACTIVE_SKILL).immune()).isTrue();

        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.DAMAGE_IMMUNE, 0, 0, 1);
        assertThat(PvpEffectResolver.applyDamage(c, 10, true, PvpEffectResolver.CHANNEL_SPELL).immune()).isTrue();
        assertThat(c.getHp()).isEqualTo(33);

        // Next spell hits HP
        PvpEffectResolver.DamageResult hit = PvpEffectResolver.applyDamage(c, 10, true, PvpEffectResolver.CHANNEL_SPELL);
        assertThat(hit.immune()).isFalse();
        assertThat(hit.hpDamage()).isEqualTo(10);
        assertThat(c.getHp()).isEqualTo(23);
    }

    @Test
    void stunBlocksAttackAttackAllSkillAndRecallAndExpiresAtEndOfStunnedTurn() {
        CreatureDefinition active = makeCreature("active", 40, 10, 2, "", Map.of(
                "effectType", "BUFF",
                "targetMode", "SELF",
                "hpValue", 5
        ), Map.of());
        CardDefinition cActive = makeCard("c_active", "active");
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 6; i++) deck.add(cActive);

        PvpCombatEngine engine = new PvpCombatEngine(Map.of("active", active), Map.of("c_active", cActive), deck, deck, new Random(1));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        // Advance to Turn 2 (Guest turn where attacks are allowed)
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, findInHand(engine, PvpCombatEngine.TEAM_GUEST, "c_active"), 0).ok()).isTrue();
        PvpCreatureInstance g0 = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);

        PvpEffectResolver.applyStatus(g0, PvpStatusRegistry.STUN, 1, 0);
        assertThat(engine.recallCreature(PvpCombatEngine.TEAM_GUEST, 0).ok()).isFalse();
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_GUEST, g0.getId(), "").ok()).isFalse();
        assertThat(engine.attackWithCreature(PvpCombatEngine.TEAM_GUEST, g0.getId()).ok()).isFalse();
        assertThat(engine.attackAll(PvpCombatEngine.TEAM_GUEST).ok()).isFalse();

        // STUN survives Host turn & Guest start-of-turn? Apply on Host turn 3 before Guest turn 4:
        engine.endTurn(PvpCombatEngine.TEAM_GUEST); // clears STUN at end of Guest turn
        assertThat(g0.hasStatus(PvpStatusRegistry.STUN)).isFalse();

        PvpEffectResolver.applyStatus(g0, PvpStatusRegistry.STUN, 1, 0);
        engine.endTurn(PvpCombatEngine.TEAM_HOST); // begins Guest turn -> STUN must remain active!
        assertThat(g0.hasStatus(PvpStatusRegistry.STUN)).isTrue();
        assertThat(engine.attackWithCreature(PvpCombatEngine.TEAM_GUEST, g0.getId()).ok()).isFalse();
        assertThat(engine.attackAll(PvpCombatEngine.TEAM_GUEST).ok()).isFalse();
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_GUEST, g0.getId(), "").ok()).isFalse();

        engine.endTurn(PvpCombatEngine.TEAM_GUEST); // expires at end of stunned unit's turn
        assertThat(g0.hasStatus(PvpStatusRegistry.STUN)).isFalse();
    }

    @Test
    void disarmBlocksAttackOnlyAndRootBlocksRecallOnly() {
        CreatureDefinition active = makeCreature("active", 40, 10, 2, "", Map.of(
                "effectType", "BUFF",
                "targetMode", "SELF",
                "atkValue", 2
        ), Map.of());
        CardDefinition cActive = makeCard("c_active", "active");
        List<CardDefinition> deck = List.of(cActive, cActive, cActive, cActive, cActive);

        PvpCombatEngine engine = new PvpCombatEngine(Map.of("active", active), Map.of("c_active", cActive), deck, deck, new Random(2));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        engine.endTurn(PvpCombatEngine.TEAM_HOST); // Turn 2 (Guest can attack)
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0).ok()).isTrue();
        PvpCreatureInstance g0 = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);

        // ROOT blocks recall only (still allows skill and attack)
        PvpEffectResolver.applyStatus(g0, PvpStatusRegistry.ROOT, 1, 0);
        assertThat(engine.recallCreature(PvpCombatEngine.TEAM_GUEST, 0).ok()).isFalse();
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_GUEST, g0.getId(), "").ok()).isTrue();
        assertThat(engine.attackWithCreature(PvpCombatEngine.TEAM_GUEST, g0.getId()).ok()).isTrue();

        // Advance to Host turn 3 -> DISARM blocks attack only (allows skill)
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        PvpCreatureInstance h0 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpEffectResolver.applyStatus(h0, PvpStatusRegistry.DISARM, 1, 0);
        assertThat(engine.attackWithCreature(PvpCombatEngine.TEAM_HOST, h0.getId()).ok()).isFalse();
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_HOST, h0.getId(), "").ok()).isTrue();
    }

    @Test
    void silenceDisablesImmunityVenomSkinAndOnDeathPassive() {
        CreatureDefinition pyro = makeCreature("pyro", 30, 8, 2, "PYRO_SCALE", Map.of(), Map.of());
        CreatureDefinition toad = makeCreature("toad", 30, 8, 1, "VENOM_SKIN", Map.of(), Map.of());
        CreatureDefinition bomber = makeCreature("bomber", 10, 10, 0, "CUSTOM_PASSIVE", Map.of(), Map.of(
                "trigger", "ON_DEATH",
                "effectType", "DAMAGE_DEBUFF",
                "targetMode", "ENEMY_HERO",
                "hpValue", 15
        ));
        CardDefinition cPyro = makeCard("c_pyro", "pyro");
        CardDefinition cToad = makeCard("c_toad", "toad");
        CardDefinition cBomber = makeCard("c_bomber", "bomber");
        Map<String, CreatureDefinition> creatures = Map.of("pyro", pyro, "toad", toad, "bomber", bomber);
        Map<String, CardDefinition> cards = Map.of("c_pyro", cPyro, "c_toad", cToad, "c_bomber", cBomber);
        List<CardDefinition> hostDeck = List.of(cPyro, cBomber, cPyro, cBomber, cPyro);
        List<CardDefinition> guestDeck = List.of(cToad, cBomber, cToad, cBomber, cToad);

        PvpCombatEngine engine = new PvpCombatEngine(creatures, cards, hostDeck, guestDeck, new Random(3));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, findInHand(engine, PvpCombatEngine.TEAM_HOST, "c_pyro"), 0).ok()).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, findInHand(engine, PvpCombatEngine.TEAM_HOST, "c_bomber"), 1).ok()).isTrue();
        PvpCreatureInstance hPyro = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpCreatureInstance hBomber = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1);

        // Without SILENCE, PYRO_SCALE resists POISON
        assertThat(PvpEffectResolver.applyStatus(hPyro, PvpStatusRegistry.POISON, 2, 3).immune()).isTrue();
        // With SILENCE, PYRO_SCALE loses immunity and receives POISON
        PvpEffectResolver.applyStatus(hPyro, PvpStatusRegistry.SILENCE, 1, 0);
        assertThat(PvpEffectResolver.applyStatus(hPyro, PvpStatusRegistry.POISON, 2, 3).applied()).isTrue();

        // Guest turn 2: summon toad on land 0, silence toad, attack toad with Host bomber/pyro later
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, findInHand(engine, PvpCombatEngine.TEAM_GUEST, "c_toad"), 0).ok()).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, findInHand(engine, PvpCombatEngine.TEAM_GUEST, "c_bomber"), 1).ok()).isTrue();
        PvpCreatureInstance gToad = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpEffectResolver.applyStatus(gToad, PvpStatusRegistry.SILENCE, 2, 0);

        // Silence Host bomber -> when Guest bomber kills it, ON_DEATH must NOT damage Guest hero!
        PvpEffectResolver.applyStatus(hBomber, PvpStatusRegistry.SILENCE, 1, 0);
        PvpCreatureInstance gBomber = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1);
        assertThat(engine.attackWithCreature(PvpCombatEngine.TEAM_GUEST, gBomber.getId()).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1)).isNull();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST).get("myHeroHp")).isEqualTo(100);

        // Host turn 3: Host pyro attacks silenced Guest toad -> attacker must NOT get POISON from VENOM_SKIN
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        PvpEffectResolver.cleanseDebuffs(hPyro, "", 0); // clear earlier poison on hPyro
        assertThat(engine.attackWithCreature(PvpCombatEngine.TEAM_HOST, hPyro.getId()).ok()).isTrue();
        assertThat(hPyro.hasStatus(PvpStatusRegistry.POISON)).isFalse();
    }

    @Test
    void antiHealBlocksHealAndRegenUntilAntiHealExpires() {
        CreatureDefinition def = makeCreature("unit", 40, 10, 2, "", Map.of(), Map.of());
        PvpCreatureInstance c = new PvpCreatureInstance("H_1", PvpCombatEngine.TEAM_HOST, 0, def, "c_unit");
        c.setHp(20);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.REGEN, 2, 5);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.ANTI_HEAL, 1, 0);

        assertThat(PvpEffectResolver.applyHeal(c, 8)).isEqualTo(0);
        List<PvpEffectResolver.StatusTickEvent> t1 = PvpEffectResolver.tickStatuses(c);
        assertThat(t1).isEmpty();
        assertThat(c.getHp()).isEqualTo(20);

        PvpEffectResolver.tickEndOfTurnStatuses(c);
        assertThat(c.hasStatus(PvpStatusRegistry.ANTI_HEAL)).isFalse();

        List<PvpEffectResolver.StatusTickEvent> t2 = PvpEffectResolver.tickStatuses(c);
        assertThat(t2).hasSize(1);
        assertThat(t2.get(0).kind()).isEqualTo("HEAL");
        assertThat(t2.get(0).healAmount()).isEqualTo(5);
        assertThat(c.getHp()).isEqualTo(25);
    }

    @Test
    void vulnerableAndFortifyUseExactIntegerRoundingIgnoreDotAndRespectTiming() {
        CreatureDefinition def = makeCreature("unit", 60, 10, 2, "", Map.of(), Map.of());
        PvpCreatureInstance c = new PvpCreatureInstance("H_1", PvpCombatEngine.TEAM_HOST, 0, def, "c_unit");

        // VULNERABLE (+30% default): base 10 -> (10*130 + 50)/100 = 13; base 5 -> (5*130 + 50)/100 = 7
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.VULNERABLE, 1, 0);
        assertThat(PvpEffectResolver.calculateDamage(10, c, true, PvpEffectResolver.CHANNEL_COMBAT_ATTACK)).isEqualTo(13);
        assertThat(PvpEffectResolver.calculateDamage(5, c, true, PvpEffectResolver.CHANNEL_COMBAT_ATTACK)).isEqualTo(7);
        // STATUS_DOT ignores VULNERABLE
        assertThat(PvpEffectResolver.calculateDamage(5, c, true, PvpEffectResolver.CHANNEL_STATUS_DOT)).isEqualTo(5);

        // FORTIFY (-30% default) combined with VULNERABLE (+30%) -> 100% (base 10)
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.FORTIFY, 1, 0);
        assertThat(PvpEffectResolver.calculateDamage(10, c, true, PvpEffectResolver.CHANNEL_SPELL)).isEqualTo(10);

        // End of turn expires VULNERABLE (TURN_END), keeps FORTIFY (TURN_START) through enemy turn
        PvpEffectResolver.tickEndOfTurnStatuses(c);
        assertThat(c.hasStatus(PvpStatusRegistry.VULNERABLE)).isFalse();
        assertThat(c.hasStatus(PvpStatusRegistry.FORTIFY)).isTrue();
        assertThat(PvpEffectResolver.calculateDamage(10, c, true, PvpEffectResolver.CHANNEL_COMBAT_ATTACK)).isEqualTo(7);

        // Next TURN_START expires FORTIFY
        PvpEffectResolver.tickStatuses(c);
        assertThat(c.hasStatus(PvpStatusRegistry.FORTIFY)).isFalse();
    }

    @Test
    void statModifiersExpireByTimingSerializeAndUpdateStateHash() {
        CreatureDefinition def = makeCreature("unit", 40, 10, 2, "", Map.of(), Map.of());
        CardDefinition cDef = makeCard("c_unit", "unit");
        List<CardDefinition> deck = List.of(cDef, cDef, cDef, cDef, cDef);

        PvpCombatEngine engine = new PvpCombatEngine(Map.of("unit", def), Map.of("c_unit", cDef), deck, deck, new Random(5));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        PvpCreatureInstance h0 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        String hashBase = engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST);

        // +5 ATK (TURN_END, 1 turn) and +3 DEF (TURN_START, 1 turn)
        assertThat(PvpEffectResolver.applyTimedStatModifier(h0, "ATK", "ADD", 5, 1, "", "buff_atk")).isEqualTo(5);
        assertThat(PvpEffectResolver.applyTimedStatModifier(h0, "DEF", "ADD", 3, 1, "", "buff_def")).isEqualTo(3);
        assertThat(h0.getEffectiveAtk()).isEqualTo(15);
        assertThat(h0.getEffectiveDefense()).isEqualTo(5);

        String hashBuffed = engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST);
        assertThat(hashBuffed).isNotEqualTo(hashBase);

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> myLands = (List<Map<String, Object>>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myLands");
        assertThat(myLands.get(0).get("effectiveDefense")).isEqualTo(5);
        assertThat((List<?>) myLands.get(0).get("statModifiers")).hasSize(2);

        // End of Host turn expires +5 ATK (TURN_END), keeps +3 DEF (TURN_START)
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        assertThat(h0.getEffectiveAtk()).isEqualTo(10);
        assertThat(h0.getEffectiveDefense()).isEqualTo(5);

        // SET ATK=1 (TURN_END, 1 turn) + aura (turns=-1)
        PvpEffectResolver.applyTimedStatModifier(h0, "ATK", "ADD", 4, -1, "", "land_aura");
        PvpEffectResolver.applyTimedStatModifier(h0, "ATK", "SET", 1, 1, PvpStatusRegistry.TICK_TURN_END, "hex");
        assertThat(h0.getEffectiveAtk()).isEqualTo(1);
        PvpEffectResolver.tickEndOfTurnStatuses(h0);
        assertThat(h0.getEffectiveAtk()).isEqualTo(14); // 10 base + 4 aura
        assertThat(h0.removeStatModifiersBySource("land_aura")).isEqualTo(1);
        assertThat(h0.getEffectiveAtk()).isEqualTo(10);

        // Next Host TURN_START expires +3 DEF
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        assertThat(h0.getEffectiveDefense()).isEqualTo(2);
    }

    @Test
    void cleanseAndDispelFilterByPolarityAndTag() {
        CreatureDefinition def = makeCreature("unit", 40, 10, 2, "", Map.of(), Map.of());
        PvpCreatureInstance c = new PvpCreatureInstance("H_1", PvpCombatEngine.TEAM_HOST, 0, def, "c_unit");

        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.BURN, 2, 4);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.STUN, 1, 0);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.FORTIFY, 2, 30);
        PvpEffectResolver.applyStatus(c, PvpStatusRegistry.REGEN, 2, 3);

        List<String> ccRemoved = PvpEffectResolver.cleanseDebuffs(c, "CROWD_CONTROL", 0);
        assertThat(ccRemoved).containsExactly(PvpStatusRegistry.STUN);
        assertThat(c.hasStatus(PvpStatusRegistry.BURN)).isTrue();
        assertThat(c.hasStatus(PvpStatusRegistry.FORTIFY)).isTrue();

        List<String> dotRemoved = PvpEffectResolver.cleanseDebuffs(c, "DOT", 0);
        assertThat(dotRemoved).containsExactly(PvpStatusRegistry.BURN);
        assertThat(c.hasStatus(PvpStatusRegistry.FORTIFY)).isTrue();
        assertThat(c.hasStatus(PvpStatusRegistry.REGEN)).isTrue();

        List<String> buffsRemoved = PvpEffectResolver.dispelBuffs(c, "", 0);
        assertThat(buffsRemoved).containsExactlyInAnyOrder(PvpStatusRegistry.FORTIFY, PvpStatusRegistry.REGEN);
        assertThat(c.getStatuses()).isEmpty();
    }

    @Test
    void replacementSummonRespectsBlockRecallAndOnConsumeDoesNotTickTurns() {
        CreatureDefinition def = makeCreature("unit", 40, 10, 2, "", Map.of(), Map.of());
        CardDefinition cDef = makeCard("c_unit", "unit");
        List<CardDefinition> deck = List.of(cDef, cDef, cDef, cDef, cDef);

        PvpCombatEngine engine = new PvpCombatEngine(Map.of("unit", def), Map.of("c_unit", cDef), deck, deck, new Random(11));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        PvpCreatureInstance h0 = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);

        PvpEffectResolver.applyStatus(h0, "root", 1, 0);
        assertThat(h0.hasStatus(PvpStatusRegistry.ROOT)).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isFalse();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0).getId()).isEqualTo(h0.getId());

        // DAMAGE_IMMUNE with turns > 0 must NOT decrement at TURN_START (tickTiming = ON_CONSUME)
        PvpEffectResolver.applyStatus(h0, PvpStatusRegistry.DAMAGE_IMMUNE, 2, 0, 1);
        PvpEffectResolver.tickStatuses(h0);
        assertThat(h0.getStatusEntry(PvpStatusRegistry.DAMAGE_IMMUNE).turns).isEqualTo(2);
    }
}
