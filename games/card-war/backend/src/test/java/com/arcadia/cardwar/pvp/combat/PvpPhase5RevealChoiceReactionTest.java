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

class PvpPhase5RevealChoiceReactionTest {

    private CreatureDefinition makeCreature(String code, int hp, int atk, int def) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(code);
        c.setFaction("NGÔ");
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

    private CardDefinition makeSpellCard(String code, Map<String, Object> effectJson) {
        CardDefinition c = new CardDefinition();
        c.setCode(code);
        c.setName(code);
        c.setCardType("SPELL");
        c.setPower(0);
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

    private int putCard(PvpCombatEngine engine, String team, CardDefinition card) {
        engine.getDeck(team).addToHand(card);
        return engine.getDeck(team).getHand().size() - 1;
    }

    @Test
    void revealZoneShowsEnemyHandOnlyToCasterAndExpiresAfterUntilTurn() {
        CreatureDefinition hero = makeCreature("hero", 30, 8, 2);
        CardDefinition cHero = makeMonsterCard("c_hero", "hero");
        CardDefinition reveal = makeSpellCard("spl_reveal", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "effectType", "REVEAL_ZONE", "targetMode", "SELF_PLAYER", "turns", 1))
        ));
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cHero);

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("hero", hero),
                Map.of("c_hero", cHero, "spl_reveal", reveal),
                deck, deck, new Random(11)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        int rvIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, reveal);
        PvpCombatEngine.ActionOutcome out = engine.castSpell(PvpCombatEngine.TEAM_HOST, rvIdx, "", List.of());
        assertThat(out.ok()).isTrue();
        assertThat(out.events()).anySatisfy(ev -> {
            assertThat(ev.get("event")).isEqualTo("PRIVATE_REVEAL");
            assertThat(ev.get("viewerTeam")).isEqualTo(PvpCombatEngine.TEAM_HOST);
        });

        Map<String, Object> hostSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        Map<String, Object> guestSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST);
        assertThat(hostSnap).containsKey("enemyHandRevealed");
        assertThat((List<?>) hostSnap.get("enemyHandRevealed")).isNotEmpty();
        assertThat(guestSnap).doesNotContainKey("enemyHandRevealed");

        // End host turn and guest turn -> turnNumber advances beyond untilTurn (1) -> expired
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        Map<String, Object> hostSnapNext = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        assertThat(hostSnapNext).doesNotContainKey("enemyHandRevealed");
    }

    @Test
    void peekAndDiscardEntersAwaitingChoiceValidatesTeamAndResolvesDiscard() {
        CreatureDefinition hero = makeCreature("hero", 30, 8, 2);
        CardDefinition cHero = makeMonsterCard("c_hero", "hero");
        CardDefinition peek = makeSpellCard("spl_peek", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "effectType", "PEEK_AND_DISCARD", "targetMode", "SELF_PLAYER"))
        ));
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cHero);

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("hero", hero),
                Map.of("c_hero", cHero, "spl_peek", peek),
                deck, deck, new Random(12)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        int guestHandBefore = engine.getDeck(PvpCombatEngine.TEAM_GUEST).getHand().size();
        int pIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, peek);
        PvpCombatEngine.ActionOutcome castOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, pIdx, "", List.of());
        assertThat(castOut.ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("step")).isEqualTo("AWAITING_CHOICE");
        assertThat(castOut.events()).anySatisfy(ev -> assertThat(ev.get("event")).isEqualTo("CHOICE_REQUIRED"));

        // Viewer-scoped pendingChoice: visible to host, hidden from guest
        Map<String, Object> hostSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        Map<String, Object> guestSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST);
        assertThat(hostSnap).containsKey("pendingChoice");
        assertThat(guestSnap).doesNotContainKey("pendingChoice");

        @SuppressWarnings("unchecked")
        Map<String, Object> chMap = (Map<String, Object>) hostSnap.get("pendingChoice");
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> opts = (List<Map<String, Object>>) chMap.get("options");
        String firstOptId = String.valueOf(opts.get(0).get("optionId"));

        // Reject wrong team & invalid option
        assertThat(engine.resolveChoice(PvpCombatEngine.TEAM_GUEST, firstOptId).ok()).isFalse();
        assertThat(engine.resolveChoice(PvpCombatEngine.TEAM_HOST, "INVALID_OPT").ok()).isFalse();

        // Resolve choice -> discards enemy card & restores Step.SPELL
        PvpCombatEngine.ActionOutcome res = engine.resolveChoice(PvpCombatEngine.TEAM_HOST, firstOptId);
        assertThat(res.ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("step")).isEqualTo("SPELL");
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_GUEST).getHand()).hasSize(guestHandBefore - 1);
        assertThat(res.events()).anySatisfy(ev -> assertThat(ev.get("event")).isEqualTo("CHOICE_RESOLVED"));
    }

    @Test
    void searchDeckTutorsCardAndForceEndActiveTurnAutoResolvesPendingChoice() {
        CreatureDefinition hero = makeCreature("hero", 30, 8, 2);
        CardDefinition cHero = makeMonsterCard("c_hero", "hero");
        CardDefinition search = makeSpellCard("spl_search", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "effectType", "SEARCH_DECK", "targetMode", "SELF_PLAYER"))
        ));
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 12; i++) deck.add(cHero);

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("hero", hero),
                Map.of("c_hero", cHero, "spl_search", search),
                deck, deck, new Random(13)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        int drawBefore = engine.getDeck(PvpCombatEngine.TEAM_HOST).getDrawPile().size();
        int sIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, search);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, sIdx, "", List.of()).ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("step")).isEqualTo("AWAITING_CHOICE");

        // Force end turn must auto-resolve pending choice so match never hangs
        PvpCombatEngine.ActionOutcome endOut = engine.forceEndActiveTurn();
        assertThat(endOut.ok()).isTrue();
        assertThat(engine.getActiveTeam()).isEqualTo(PvpCombatEngine.TEAM_GUEST);
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getDrawPile()).hasSize(drawBefore - 1);
        assertThat(endOut.events()).anySatisfy(ev -> assertThat(ev.get("event")).isEqualTo("CHOICE_RESOLVED"));
    }

    @Test
    void statusReactionsTriggerVenomExplosionAndThermalShockWithinMaxDepth() {
        CreatureDefinition tank = makeCreature("tank", 60, 5, 10);
        CardDefinition cTank = makeMonsterCard("c_tank", "tank");
        CardDefinition poison = makeSpellCard("spl_poison", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "POISON", "turns", 2, "value", 3))
        ));
        CardDefinition burn = makeSpellCard("spl_burn", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "BURN", "turns", 2, "value", 3))
        ));
        CardDefinition stun = makeSpellCard("spl_stun", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "STUN", "turns", 1, "value", 0))
        ));
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cTank);

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("tank", tank),
                Map.of("c_tank", cTank, "spl_poison", poison, "spl_burn", burn, "spl_stun", stun),
                deck, deck, new Random(14)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        int gIdx = putCard(engine, PvpCombatEngine.TEAM_GUEST, cTank);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, gIdx, 0).ok()).isTrue();
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance enemy = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        // POISON + BURN -> VENOM_EXPLOSION (8 armor-piercing dmg, consumes POISON)
        int pIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, poison);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, pIdx, "", List.of(enemy.getId())).ok()).isTrue();
        assertThat(enemy.hasStatus("POISON")).isTrue();

        int hpBeforeBurn = enemy.getHp();
        int bIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, burn);
        PvpCombatEngine.ActionOutcome burnOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, bIdx, "", List.of(enemy.getId()));
        assertThat(burnOut.ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(hpBeforeBurn - 8);
        assertThat(enemy.hasStatus("POISON")).isFalse();
        assertThat(enemy.hasStatus("BURN")).isTrue();
        assertThat(burnOut.events()).anySatisfy(ev -> {
            assertThat(ev.get("event")).isEqualTo("REACTION_TRIGGERED");
            assertThat(ev.get("reactionId")).isEqualTo("VENOM_EXPLOSION");
        });

        // BURN + STUN -> THERMAL_SHOCK (6 armor-piercing dmg + VULNERABLE)
        int hpBeforeStun = enemy.getHp();
        int stIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, stun);
        PvpCombatEngine.ActionOutcome stunOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, stIdx, "", List.of(enemy.getId()));
        assertThat(stunOut.ok()).isTrue();
        assertThat(enemy.getHp()).isEqualTo(hpBeforeStun - 6);
        assertThat(enemy.hasStatus("VULNERABLE")).isTrue();
        long reactionCount = stunOut.events().stream().filter(ev -> "REACTION_TRIGGERED".equals(ev.get("event"))).count();
        assertThat(reactionCount).isBetween(1L, (long) PvpReactionSystem.MAX_REACTION_DEPTH);
    }

    @Test
    void filterEventsForViewerRedactsPrivateEventsFromOpponent() {
        List<Map<String, Object>> events = List.of(
                Map.of("event", "PRIVATE_REVEAL", "viewerTeam", PvpCombatEngine.TEAM_HOST, "cards", List.of("secret_card"), "untilTurn", 2),
                Map.of("event", "CHOICE_REQUIRED", "viewerTeam", PvpCombatEngine.TEAM_HOST, "choiceId", "CH_1", "kind", "SEARCH_DECK", "options", List.of(Map.of("optionId", "0", "cardCode", "deck_card"))),
                Map.of("event", "CHOICE_RESOLVED", "team", PvpCombatEngine.TEAM_HOST, "choiceId", "CH_1", "kind", "SEARCH_DECK", "optionId", "0", "drawnCardCode", "deck_card"),
                Map.of("event", "CREATURE_DAMAGED", "creatureId", "E_1", "hpDamage", 5)
        );

        List<Map<String, Object>> hostEvents = com.arcadia.cardwar.pvp.ws.PvpMatchCoordinator.filterEventsForViewer(events, PvpCombatEngine.TEAM_HOST);
        assertThat(hostEvents).hasSize(4);

        List<Map<String, Object>> guestEvents = com.arcadia.cardwar.pvp.ws.PvpMatchCoordinator.filterEventsForViewer(events, PvpCombatEngine.TEAM_GUEST);
        assertThat(guestEvents).hasSize(2);
        assertThat(guestEvents).noneSatisfy(ev -> assertThat(ev.get("event")).isIn("PRIVATE_REVEAL", "CHOICE_REQUIRED"));
        assertThat(guestEvents).anySatisfy(ev -> {
            assertThat(ev.get("event")).isEqualTo("CHOICE_RESOLVED");
            assertThat(ev).doesNotContainKeys("optionId", "drawnCardCode");
        });
    }

    @Test
    void elementalReactionsVaporizeFreezeElectroChargeAndMelt() {
        CreatureDefinition tank = makeCreature("tank", 60, 10, 8);
        CardDefinition cTank = makeMonsterCard("c_tank", "tank");
        CardDefinition wet = makeSpellCard("spl_wet", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "WET", "turns", 2, "value", 0))
        ));
        CardDefinition burn = makeSpellCard("spl_burn", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "BURN", "turns", 2, "value", 3))
        ));
        CardDefinition chill = makeSpellCard("spl_chill", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "CHILL", "turns", 2, "value", 2))
        ));
        CardDefinition shock = makeSpellCard("spl_shock", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ENEMY_CREATURE", "label", "1 Quái Địch", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_STATUS", "targetMode", "T0", "status", "SHOCK", "turns", 2, "value", 2))
        ));

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cTank);

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("tank", tank),
                Map.of("c_tank", cTank, "spl_wet", wet, "spl_burn", burn, "spl_chill", chill, "spl_shock", shock),
                deck, deck, new Random(22)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        // Guest summons 3 creatures on lands 0, 1, 2
        for (int land = 0; land < 3; land++) {
            int gIdx = putCard(engine, PvpCombatEngine.TEAM_GUEST, cTank);
            assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, gIdx, land).ok()).isTrue();
        }
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        PvpCreatureInstance left = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpCreatureInstance mid = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1);
        PvpCreatureInstance right = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 2);

        // 1. VAPORIZE: WET + BURN -> +6 dmg, consumes both WET & BURN
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, wet), "", List.of(left.getId())).ok()).isTrue();
        PvpCombatEngine.ActionOutcome vapOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, burn), "", List.of(left.getId()));
        assertThat(vapOut.ok()).isTrue();
        assertThat(left.getHp()).isEqualTo(54);
        assertThat(left.hasStatus(PvpStatusRegistry.WET)).isFalse();
        assertThat(left.hasStatus(PvpStatusRegistry.BURN)).isFalse();
        assertThat(vapOut.events()).anySatisfy(ev -> assertThat(ev.get("reactionId")).isEqualTo("VAPORIZE"));

        // 2. FREEZE: CHILL + WET -> +3 dmg, consumes WET, leaves CHILL, applies STUN(1)
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, chill), "", List.of(right.getId())).ok()).isTrue();
        PvpCombatEngine.ActionOutcome frzOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, wet), "", List.of(right.getId()));
        assertThat(frzOut.ok()).isTrue();
        assertThat(right.getHp()).isEqualTo(57);
        assertThat(right.hasStatus(PvpStatusRegistry.STUN)).isTrue();
        assertThat(right.hasStatus(PvpStatusRegistry.CHILL)).isTrue();
        assertThat(right.hasStatus(PvpStatusRegistry.WET)).isFalse();
        assertThat(frzOut.events()).anySatisfy(ev -> assertThat(ev.get("reactionId")).isEqualTo("FREEZE"));

        // 3. MELT -> chains into ELECTRO_CHARGE on a SHOCKed mid creature, splashing 3 dmg to left & right!
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, shock), "", List.of(mid.getId())).ok()).isTrue();
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, chill), "", List.of(mid.getId())).ok()).isTrue();
        PvpCombatEngine.ActionOutcome meltChainOut = engine.castSpell(PvpCombatEngine.TEAM_HOST, putCard(engine, PvpCombatEngine.TEAM_HOST, burn), "", List.of(mid.getId()));
        assertThat(meltChainOut.ok()).isTrue();
        // mid takes 6 (MELT) + 6 (ELECTRO_CHARGE) = 12 -> 48 HP; has WET, SHOCK, SKILL_LOCK; CHILL & BURN consumed
        assertThat(mid.getHp()).isEqualTo(48);
        assertThat(mid.hasStatus(PvpStatusRegistry.WET)).isTrue();
        assertThat(mid.hasStatus(PvpStatusRegistry.SKILL_LOCK)).isTrue();
        assertThat(mid.hasStatus(PvpStatusRegistry.CHILL)).isFalse();
        assertThat(mid.hasStatus(PvpStatusRegistry.BURN)).isFalse();
        // Adjacent left (54 - 3 = 51) and right (57 - 3 = 54) took ELECTRO_CHARGE splash!
        assertThat(left.getHp()).isEqualTo(51);
        assertThat(right.getHp()).isEqualTo(54);
        assertThat(meltChainOut.events()).anySatisfy(ev -> assertThat(ev.get("reactionId")).isEqualTo("MELT"));
        assertThat(meltChainOut.events()).anySatisfy(ev -> assertThat(ev.get("reactionId")).isEqualTo("ELECTRO_CHARGE"));
    }
}
