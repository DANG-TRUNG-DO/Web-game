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

class PvpPhase4GraveyardReviveTest {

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
    void deadCreatureGoesToGraveyardSeparateFromDiscardAndRevivesWithStatsAndAura() {
        CreatureDefinition hero = makeCreature("hero", 20, 10, 2);
        CardDefinition cHero = makeMonsterCard("c_hero", "hero");
        CardDefinition nuke = makeSpellCard("spl_nuke", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ANY_CREATURE", "label", "1 Quái", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "DAMAGE", "targetMode", "T0", "amount", 50, "armorPierce", true))
        ));
        CardDefinition revive = makeSpellCard("spl_revive", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "effectType", "REVIVE", "targetMode", "SELF_PLAYER", "revivePool", "SELF", "hpPct", 60, "atkBonus", 3, "defBonus", 1))
        ));
        CardDefinition bless = makeSpellCard("spl_bless", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_BLESSING", "turns", 2, "value", 4, "stat", "ATK"))
        ));

        Map<String, CardDefinition> cards = Map.of("c_hero", cHero, "spl_nuke", nuke, "spl_revive", revive, "spl_bless", bless);
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cHero);

        PvpCombatEngine engine = new PvpCombatEngine(Map.of("hero", hero), cards, deck, deck, new Random(7));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        int uIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, cHero);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, uIdx, 1).ok()).isTrue();
        PvpCreatureInstance ally = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1);

        int discardBefore = engine.getDeck(PvpCombatEngine.TEAM_HOST).getDiscardPile().size();
        String hashBeforeDeath = engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST);

        // Kill ally with nuke spell -> spell goes to discardPile, creature goes to graveyard
        int nIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, nuke);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, nIdx, "", List.of(ally.getId())).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1)).isNull();
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getDiscardPile()).hasSize(discardBefore + 1);
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getGraveyard()).hasSize(1);
        assertThat(engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST)).isNotEqualTo(hashBeforeDeath);

        // Bless ally land 2
        int bIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, bless);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, bIdx, "", List.of("LAND:ALLY:2")).ok()).isTrue();

        // Revive onto blessed land 2 (60% of 20 HP = 12 HP, +3 ATK, +1 DEF, plus +4 LAND_BLESSING aura = 17 ATK)
        String gid = engine.getDeck(PvpCombatEngine.TEAM_HOST).getGraveyard().get(0).graveId();
        int rIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, revive);
        PvpCombatEngine.ActionOutcome revRes = engine.castSpell(PvpCombatEngine.TEAM_HOST, rIdx, "", List.of("GRAVE:" + gid + ":2"));
        assertThat(revRes.ok()).isTrue();
        assertThat(revRes.events()).anyMatch(e -> "CREATURE_REVIVED".equals(e.get("event")));
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_HOST).getGraveyard()).isEmpty();

        PvpCreatureInstance revived = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 2);
        assertThat(revived).isNotNull();
        assertThat(revived.getHp()).isEqualTo(12);
        assertThat(revived.getDefense()).isEqualTo(3);
        assertThat(revived.getEffectiveAtk()).isEqualTo(17);
    }

    @Test
    @SuppressWarnings("unchecked")
    void reviveRespectsLandSealPoolAndSnapshotExposesGraveyards() {
        CreatureDefinition unit = makeCreature("unit", 15, 6, 0);
        CardDefinition cUnit = makeMonsterCard("c_unit", "unit");
        CardDefinition nuke = makeSpellCard("spl_nuke", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ANY_CREATURE", "label", "1 Quái", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "DAMAGE", "targetMode", "T0", "amount", 50, "armorPierce", true))
        ));
        CardDefinition seal = makeSpellCard("spl_seal", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(Map.of("id", "T0", "filter", "ALLY_LAND", "label", "1 Ô Đất Ta", "distinct", false)),
                "steps", List.of(step("role", "EFFECT", "effectType", "APPLY_LAND_STATUS", "targetMode", "T0", "landStatus", "LAND_SEAL", "turns", 2))
        ));
        CardDefinition reviveSelf = makeSpellCard("spl_rev_self", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "effectType", "REVIVE", "targetMode", "SELF_PLAYER", "revivePool", "SELF", "hpPct", 100))
        ));
        CardDefinition reviveEnemy = makeSpellCard("spl_rev_enemy", Map.of(
                "schemaVersion", 2,
                "targetSlots", List.of(),
                "steps", List.of(step("role", "EFFECT", "effectType", "REVIVE", "targetMode", "SELF_PLAYER", "revivePool", "ENEMY", "hpPct", 100))
        ));

        Map<String, CardDefinition> cards = Map.of(
                "c_unit", cUnit, "spl_nuke", nuke, "spl_seal", seal,
                "spl_rev_self", reviveSelf, "spl_rev_enemy", reviveEnemy
        );
        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 10; i++) deck.add(cUnit);

        PvpCombatEngine engine = new PvpCombatEngine(Map.of("unit", unit), cards, deck, deck, new Random(11));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        // Guest summons and host kills it -> enemy graveyard has 1 entry, host graveyard has 0
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        int gU = putCard(engine, PvpCombatEngine.TEAM_GUEST, cUnit);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, gU, 0).ok()).isTrue();
        PvpCreatureInstance gCre = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();

        int nIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, nuke);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, nIdx, "", List.of(gCre.getId())).ok()).isTrue();
        String enemyGid = engine.getDeck(PvpCombatEngine.TEAM_GUEST).getGraveyard().get(0).graveId();

        // Snapshot exposes enemyGraveyard publicly
        Map<String, Object> snap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        assertThat((List<Map<String, Object>>) snap.get("enemyGraveyard")).hasSize(1);
        assertThat((List<Map<String, Object>>) snap.get("myGraveyard")).isEmpty();

        // SELF pool rejects reviving enemy grave
        int rSelf = putCard(engine, PvpCombatEngine.TEAM_HOST, reviveSelf);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, rSelf, "", List.of("GRAVE:" + enemyGid + ":0")).ok()).isFalse();

        // Seal ally land 0 -> ENEMY pool revive onto land 0 rejected, land 1 succeeds
        int sIdx = putCard(engine, PvpCombatEngine.TEAM_HOST, seal);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, sIdx, "", List.of("LAND:ALLY:0")).ok()).isTrue();

        int rEnemy = putCard(engine, PvpCombatEngine.TEAM_HOST, reviveEnemy);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, rEnemy, "", List.of("GRAVE:" + enemyGid + ":0")).ok()).isFalse();
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, rEnemy, "", List.of("GRAVE:" + enemyGid + ":1")).ok()).isTrue();
        assertThat(engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1)).isNotNull();
        assertThat(engine.getDeck(PvpCombatEngine.TEAM_GUEST).getGraveyard()).isEmpty();
    }
}
