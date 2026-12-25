package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Random;

import static org.assertj.core.api.Assertions.assertThat;

class CombatVectorParityTest {

    private final ObjectMapper mapper = new ObjectMapper();

    @Test
    @SuppressWarnings("unchecked")
    void sharedCombatVectorsMatchJavaEngine() throws Exception {
        Path vectorPath = Path.of("../../../contracts/card-war/combat-test-vectors.json").normalize();
        if (!Files.exists(vectorPath)) {
            vectorPath = Path.of("../../contracts/card-war/combat-test-vectors.json").normalize();
        }
        if (!Files.exists(vectorPath)) {
            vectorPath = Path.of("contracts/card-war/combat-test-vectors.json");
        }
        Map<String, Object> root = mapper.readValue(Files.readString(vectorPath), new TypeReference<>() {});
        List<Map<String, Object>> scenarios = (List<Map<String, Object>>) root.get("scenarios");

        Map<String, CreatureDefinition> creatures = defaultCreatures();
        Map<String, CardDefinition> cards = defaultCards();

        for (Map<String, Object> scenario : scenarios) {
            String name = String.valueOf(scenario.get("name"));
            List<CardDefinition> p1Deck = toDeck((List<String>) scenario.get("p1Deck"), cards);
            List<CardDefinition> p2Deck = toDeck((List<String>) scenario.get("p2Deck"), cards);

            PvpCombatEngine engine = new PvpCombatEngine(creatures, cards, p1Deck, p2Deck, new Random(1));
            engine.startMatch(PvpCombatEngine.TEAM_HOST);

            List<Map<String, Object>> steps = (List<Map<String, Object>>) scenario.get("steps");
            for (Map<String, Object> step : steps) {
                if (step.containsKey("cmd")) {
                    String team = "P1".equals(step.get("actor")) ? PvpCombatEngine.TEAM_HOST : PvpCombatEngine.TEAM_GUEST;
                    String cmd = String.valueOf(step.get("cmd"));
                    switch (cmd) {
                        case "SUMMON" -> {
                            String cardCode = String.valueOf(step.get("cardCode"));
                            int land = ((Number) step.get("landIndex")).intValue();
                            int idx = findCardIndex(engine, team, cardCode);
                            assertThat(idx).as("[%s] card %s in hand", name, cardCode).isGreaterThanOrEqualTo(0);
                            assertThat(engine.summonCreature(team, idx, land).ok()).as("[%s] summon %s", name, cardCode).isTrue();
                        }
                        case "RECALL" -> {
                            int land = ((Number) step.get("landIndex")).intValue();
                            assertThat(engine.recallCreature(team, land).ok()).as("[%s] recall land %d", name, land).isTrue();
                        }
                        case "SKILL" -> {
                            int land = ((Number) step.get("landIndex")).intValue();
                            String cid = getCreatureId(engine, team, land);
                            assertThat(engine.activateSkill(team, cid).ok()).as("[%s] skill land %d", name, land).isTrue();
                        }
                        case "ATTACK" -> {
                            int land = ((Number) step.get("landIndex")).intValue();
                            String cid = getCreatureId(engine, team, land);
                            assertThat(engine.attackWithCreature(team, cid).ok()).as("[%s] attack land %d", name, land).isTrue();
                        }
                        case "END_TURN" -> assertThat(engine.endTurn(team).ok()).isTrue();
                    }
                } else if (step.containsKey("assert")) {
                    String assertType = String.valueOf(step.get("assert"));
                    String team = "P1".equals(step.get("team")) ? PvpCombatEngine.TEAM_HOST : PvpCombatEngine.TEAM_GUEST;
                    Map<String, Object> snap = engine.buildSnapshotFor(team);
                    switch (assertType) {
                        case "CREATURE" -> {
                            int land = ((Number) step.get("landIndex")).intValue();
                            List<Map<String, Object>> lands = (List<Map<String, Object>>) snap.get("myLands");
                            Map<String, Object> c = lands.get(land);
                            assertThat(c).as("[%s] creature at %d", name, land).isNotNull();
                            if (step.containsKey("hp")) {
                                assertThat(((Number) c.get("hp")).intValue()).isEqualTo(((Number) step.get("hp")).intValue());
                            }
                            if (step.containsKey("shield")) {
                                assertThat(((Number) c.get("shield")).intValue()).isEqualTo(((Number) step.get("shield")).intValue());
                            }
                            if (step.containsKey("effectiveAtk")) {
                                assertThat(((Number) c.get("effectiveAtk")).intValue()).isEqualTo(((Number) step.get("effectiveAtk")).intValue());
                            }
                        }
                        case "EMPTY_LAND" -> {
                            int land = ((Number) step.get("landIndex")).intValue();
                            List<Map<String, Object>> lands = (List<Map<String, Object>>) snap.get("myLands");
                            assertThat(lands.get(land)).as("[%s] empty land %d", name, land).isNull();
                        }
                        case "HERO_HP" -> {
                            int expectedHp = ((Number) step.get("hp")).intValue();
                            assertThat(((Number) snap.get("myHeroHp")).intValue()).as("[%s] hero hp", name).isEqualTo(expectedHp);
                        }
                    }
                }
            }
        }
    }

    @SuppressWarnings("unchecked")
    private int findCardIndex(PvpCombatEngine engine, String team, String cardCode) {
        List<String> hand = (List<String>) engine.buildSnapshotFor(team).get("myHand");
        return hand.indexOf(cardCode);
    }

    @SuppressWarnings("unchecked")
    private String getCreatureId(PvpCombatEngine engine, String team, int land) {
        List<Map<String, Object>> lands = (List<Map<String, Object>>) engine.buildSnapshotFor(team).get("myLands");
        return String.valueOf(lands.get(land).get("id"));
    }

    private List<CardDefinition> toDeck(List<String> codes, Map<String, CardDefinition> cards) {
        List<CardDefinition> out = new ArrayList<>();
        for (String code : codes) {
            out.add(cards.get(code));
        }
        return out;
    }

    private Map<String, CreatureDefinition> defaultCreatures() {
        return Map.of(
                "corn_knight", cr("corn_knight", "Hiệp Sĩ Bắp", "CORN", 44, 10, 3, "TOUGH_HUSK", "SHIELD_BASH", "NONE"),
                "flame_imp", cr("flame_imp", "Tiểu Quỷ Lửa", "FLAME", 32, 12, 1, "BLAZING_AURA", "EMBER_SPARK", "NONE"),
                "swamp_toad", cr("swamp_toad", "Cóc Đầm Lầy", "SWAMP", 38, 8, 2, "VENOM_SKIN", "TOXIC_SPIT", "NONE"),
                "plains_pup", cr("plains_pup", "Cún Cỏ Ba Lá", "PLAINS", 34, 8, 2, "PACK_SPIRIT", "HOWL_HEAL", "NONE"),
                "flame_drake", cr("flame_drake", "Rồng Lửa Nhỏ", "FLAME", 46, 13, 3, "PYRO_SCALE", "DRAGON_ROAR", "ONCE_PER_MATCH")
        );
    }

    private Map<String, CardDefinition> defaultCards() {
        return Map.of(
                "mon_corn_knight", card("mon_corn_knight", "corn_knight"),
                "mon_flame_imp", card("mon_flame_imp", "flame_imp"),
                "mon_swamp_toad", card("mon_swamp_toad", "swamp_toad"),
                "mon_plains_pup", card("mon_plains_pup", "plains_pup"),
                "mon_flame_drake", card("mon_flame_drake", "flame_drake")
        );
    }

    private CreatureDefinition cr(String code, String name, String faction, int hp, int atk, int def, String passive, String skill, String cond) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(name);
        c.setFaction(faction);
        c.setBaseHp(hp);
        c.setBaseAtk(atk);
        c.setBaseDef(def);
        c.setPassiveCode(passive);
        c.setSkillCode(skill);
        c.setSkillName(skill);
        c.setSkillCondition(cond);
        c.setRarity("COMMON");
        c.setSpriteKey(code);
        return c;
    }

    private CardDefinition card(String code, String creatureCode) {
        CardDefinition c = new CardDefinition();
        c.setCode(code);
        c.setName(code);
        c.setCardType("CREATURE");
        c.setPower(8);
        c.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", creatureCode));
        c.setRarity("COMMON");
        c.setArtworkKey(code);
        c.setDescription(code);
        return c;
    }
}
