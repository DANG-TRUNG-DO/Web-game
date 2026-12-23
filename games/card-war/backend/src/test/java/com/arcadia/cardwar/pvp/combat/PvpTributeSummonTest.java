package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

import static org.assertj.core.api.Assertions.assertThat;

class PvpTributeSummonTest {

    private static CreatureDefinition makeCreature(String code, String rarity, int hp, int atk) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(code);
        c.setFaction("PLAINS");
        c.setBaseHp(hp);
        c.setBaseAtk(atk);
        c.setBaseDef(1);
        c.setRarity(rarity);
        c.setSpriteKey(code);
        c.setPassiveCode("NONE");
        return c;
    }

    private static CardDefinition makeMonsterCard(String code, String creatureCode, String rarity) {
        CardDefinition card = new CardDefinition();
        card.setCode(code);
        card.setName(code);
        card.setCardType("CREATURE");
        card.setPower(10);
        card.setRarity(rarity);
        card.setArtworkKey(code);
        card.setDescription(code);
        card.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", creatureCode));
        return card;
    }

    private static PvpCombatEngine createEngineWithCards(
            Map<String, CreatureDefinition> creatures,
            Map<String, CardDefinition> cards,
            List<CardDefinition> hostDeck,
            List<CardDefinition> guestDeck
    ) {
        PvpCombatEngine engine = new PvpCombatEngine(creatures, cards, hostDeck, guestDeck, new Random(123));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        return engine;
    }

    @SuppressWarnings("unchecked")
    private static int findCardInHand(PvpCombatEngine engine, String team, String code) {
        List<String> hand = (List<String>) engine.buildSnapshotFor(team).get("myHand");
        return hand.indexOf(code);
    }

    @Test
    void rarityMappingCoversOneThroughFiveStars() {
        assertThat(PvpCombatEngine.rarityToStars("THƯỜNG")).isEqualTo(1);
        assertThat(PvpCombatEngine.rarityToStars("COMMON")).isEqualTo(1);
        assertThat(PvpCombatEngine.requiredTributeStarsForRarity("1*")).isEqualTo(0);

        assertThat(PvpCombatEngine.rarityToStars("HIẾM")).isEqualTo(2);
        assertThat(PvpCombatEngine.requiredTributeStarsForRarity("RARE")).isEqualTo(1);

        assertThat(PvpCombatEngine.rarityToStars("SỬ THI")).isEqualTo(3);
        assertThat(PvpCombatEngine.requiredTributeStarsForRarity("EPIC")).isEqualTo(2);

        assertThat(PvpCombatEngine.rarityToStars("HUYỀN THOẠI")).isEqualTo(4);
        assertThat(PvpCombatEngine.requiredTributeStarsForRarity("LEGENDARY")).isEqualTo(3);

        assertThat(PvpCombatEngine.rarityToStars("THẦN THOẠI")).isEqualTo(5);
        assertThat(PvpCombatEngine.requiredTributeStarsForRarity("MYTHIC")).isEqualTo(4);
    }

    @Test
    @SuppressWarnings("unchecked")
    void tributeRulesEnforcedForOneThroughThreeStarsAndRecallBlocked() {
        Map<String, CreatureDefinition> creatures = new HashMap<>();
        creatures.put("c1", makeCreature("c1", "THƯỜNG", 30, 8));
        creatures.put("c2", makeCreature("c2", "HIẾM", 40, 11));
        creatures.put("c3", makeCreature("c3", "SỬ THI", 50, 14));

        Map<String, CardDefinition> cards = new HashMap<>();
        CardDefinition m1 = makeMonsterCard("m1", "c1", "THƯỜNG");
        CardDefinition m2 = makeMonsterCard("m2", "c2", "HIẾM");
        CardDefinition m3 = makeMonsterCard("m3", "c3", "SỬ THI");
        cards.put("m1", m1);
        cards.put("m2", m2);
        cards.put("m3", m3);

        List<CardDefinition> hostDeck = List.of(m1, m1, m1, m2, m3);
        List<CardDefinition> guestDeck = List.of(m1, m1, m1, m1, m1);
        PvpCombatEngine engine = createEngineWithCards(creatures, cards, hostDeck, guestDeck);

        // 2-star cannot be summoned with empty board / no tributes
        int idx2 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m2");
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx2, null, 0, List.of()).ok()).isFalse();

        // 1-star summons freely without tributes and can be recalled
        int idx1 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m1");
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx1, null, 0, List.of()).ok()).isTrue();
        assertThat(engine.recallCreature(PvpCombatEngine.TEAM_HOST, 0).ok()).isTrue();

        // Summon 1-star again on Land 0, then reject passing tribute for a 1-star
        idx1 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m1");
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx1, null, 0, List.of()).ok()).isTrue();
        idx1 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m1");
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx1, null, 1, List.of(0)).ok()).isFalse();

        // Summon 2-star by sacrificing 1-star on Land 0 -> placed onto Land 0 (the sacrificed land!)
        idx2 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m2");
        PvpCombatEngine.ActionOutcome sum2 = engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx2, null, 0, List.of(0));
        assertThat(sum2.ok()).isTrue();
        assertThat(sum2.events().stream().anyMatch(e -> "CREATURE_SACRIFICED".equals(e.get("event")))).isTrue();

        // Tributed creature cannot be recalled
        assertThat(engine.recallCreature(PvpCombatEngine.TEAM_HOST, 0).ok()).isFalse();

        // Sacrificed 1-star went to graveyard
        List<Map<String, Object>> grave = (List<Map<String, Object>>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myGraveyard");
        assertThat(grave).hasSize(1);
        assertThat(grave.get(0).get("creatureCode")).isEqualTo("c1");

        // Summon 3-star (requires >= 2 stars) by sacrificing the single 2-star on Land 0 onto Land 2
        int idx3 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m3");
        PvpCombatEngine.ActionOutcome sum3 = engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx3, null, 2, List.of(0));
        assertThat(sum3.ok()).isTrue();

        List<Map<String, Object>> lands = (List<Map<String, Object>>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myLands");
        assertThat(lands.get(0)).isNull();
        assertThat(lands.get(2)).isNotNull();
        assertThat(lands.get(2).get("creatureCode")).isEqualTo("c3");
        assertThat(lands.get(2).get("summonedByTribute")).isEqualTo(true);
    }

    @Test
    @SuppressWarnings("unchecked")
    void fourAndFiveStarTributeCombinationsMinimalSetAndFullBoard() {
        Map<String, CreatureDefinition> creatures = new HashMap<>();
        creatures.put("c1", makeCreature("c1", "THƯỜNG", 25, 7));
        creatures.put("c2", makeCreature("c2", "HIẾM", 35, 10));
        creatures.put("c4", makeCreature("c4", "HUYỀN THOẠI", 60, 16));
        creatures.put("c5", makeCreature("c5", "THẦN THOẠI", 75, 20));

        Map<String, CardDefinition> cards = new HashMap<>();
        CardDefinition m1 = makeMonsterCard("m1", "c1", "THƯỜNG");
        CardDefinition m2 = makeMonsterCard("m2", "c2", "HIẾM");
        CardDefinition m4 = makeMonsterCard("m4", "c4", "HUYỀN THOẠI");
        CardDefinition m5 = makeMonsterCard("m5", "c5", "THẦN THOẠI");
        cards.put("m1", m1);
        cards.put("m2", m2);
        cards.put("m4", m4);
        cards.put("m5", m5);

        // Give Host plenty of 1-stars plus m2, m4, m5 across turns
        List<CardDefinition> hostDeck = new ArrayList<>(List.of(m1, m1, m1, m1, m1, m1, m1, m2, m4, m5));
        List<CardDefinition> guestDeck = List.of(m1, m1, m1, m1, m1);
        PvpCombatEngine engine = createEngineWithCards(creatures, cards, hostDeck, guestDeck);

        // Put five 1-stars onto all 5 lands across turns so we also test full-board tribute summon
        while (engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHand") instanceof List<?> h
                && (!h.contains("m4") || !h.contains("m5") || !h.contains("m2"))) {
            // Summon any available 1-star into an empty land
            for (int land = 0; land < 5; land++) {
                List<Map<String, Object>> lands = (List<Map<String, Object>>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myLands");
                if (lands.get(land) == null) {
                    int i1 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m1");
                    if (i1 >= 0) {
                        engine.summonCreature(PvpCombatEngine.TEAM_HOST, i1, null, land, List.of());
                    }
                }
            }
            engine.endTurn(PvpCombatEngine.TEAM_HOST);
            engine.endTurn(PvpCombatEngine.TEAM_GUEST);
        }

        // Ensure all 5 lands have 1-stars
        for (int land = 0; land < 5; land++) {
            List<Map<String, Object>> lands = (List<Map<String, Object>>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myLands");
            if (lands.get(land) == null) {
                int i1 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m1");
                assertThat(i1).isGreaterThanOrEqualTo(0);
                assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, i1, null, land, List.of()).ok()).isTrue();
            }
        }

        // Full board (five 1-stars on Lands 0..4):
        // Redundant tribute (four 1-stars for a 4-star that only needs 3 stars) must be rejected
        int idx4 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m4");
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx4, null, 0, List.of(0, 1, 2, 3)).ok()).isFalse();

        // Insufficient tribute (two 1-stars for a 4-star) must be rejected
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx4, null, 0, List.of(0, 1)).ok()).isFalse();

        // Duplicate tribute index must be rejected
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx4, null, 0, List.of(0, 0, 1)).ok()).isFalse();

        // Valid minimal tribute for 4-star (three 1-stars: Lands 0, 1, 2) onto Land 0 even though board was full!
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx4, null, 0, List.of(0, 1, 2)).ok()).isTrue();

        // Now board has: Land 0 = 4★, Land 3 = 1★, Land 4 = 1★.
        // Summon 5-star (requires >= 4 stars) by sacrificing ONLY the single 4★ on Land 0 onto Land 1 (empty)
        int idx5 = findCardInHand(engine, PvpCombatEngine.TEAM_HOST, "m5");
        // Selecting 4★ + 1★ is redundant and must fail
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx5, null, 1, List.of(0, 3)).ok()).isFalse();
        // Selecting just Land 0 (4★) succeeds!
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, idx5, null, 1, List.of(0)).ok()).isTrue();

        List<Map<String, Object>> lands = (List<Map<String, Object>>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myLands");
        assertThat(lands.get(0)).isNull();
        assertThat(lands.get(1)).isNotNull();
        assertThat(lands.get(1).get("creatureCode")).isEqualTo("c5");
    }

    @Test
    @SuppressWarnings("unchecked")
    void openingHandPrioritizesOneStarCreatures() {
        Map<String, CreatureDefinition> creatures = new HashMap<>();
        creatures.put("c1", makeCreature("c1", "THƯỜNG", 30, 8));
        creatures.put("c3", makeCreature("c3", "SỬ THI", 50, 14));
        creatures.put("c5", makeCreature("c5", "THẦN THOẠI", 75, 20));

        Map<String, CardDefinition> cards = new HashMap<>();
        CardDefinition m1 = makeMonsterCard("m1", "c1", "THƯỜNG");
        CardDefinition m3 = makeMonsterCard("m3", "c3", "SỬ THI");
        CardDefinition m5 = makeMonsterCard("m5", "c5", "THẦN THOẠI");
        cards.put("m1", m1);
        cards.put("m3", m3);
        cards.put("m5", m5);

        // Deck with mostly high-star monsters and only two 1-star monsters
        List<CardDefinition> deck = List.of(m3, m3, m3, m5, m5, m5, m3, m5, m3, m5, m3, m5, m3, m1, m1);
        PvpCombatEngine engine = createEngineWithCards(creatures, cards, deck, deck);

        List<String> hostHand = (List<String>) engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHand");
        long star1Count = hostHand.stream().filter("m1"::equals).count();
        assertThat(star1Count).isEqualTo(2);
    }
}
