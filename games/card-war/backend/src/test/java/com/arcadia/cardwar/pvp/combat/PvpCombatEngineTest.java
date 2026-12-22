package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Random;

import static org.assertj.core.api.Assertions.assertThat;

class PvpCombatEngineTest {

    @Test
    void openingHandHidesOpponentCardsAndAllowsSummonAttackAndTurnSwitch() {
        CreatureDefinition imp = new CreatureDefinition();
        imp.setCode("flame_imp");
        imp.setName("Flame Imp");
        imp.setFaction("FLAME");
        imp.setBaseHp(30);
        imp.setBaseAtk(10);
        imp.setBaseDef(1);
        imp.setRarity("COMMON");
        imp.setSpriteKey("flame_imp");
        imp.setPassiveCode("BLAZING_AURA");

        CardDefinition monCard = new CardDefinition();
        monCard.setCode("mon_flame_imp");
        monCard.setName("Tiểu Quỷ Lửa");
        monCard.setCardType("CREATURE");
        monCard.setPower(12);
        monCard.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", "flame_imp"));
        monCard.setRarity("COMMON");
        monCard.setArtworkKey("mon_flame_imp");
        monCard.setDescription("Monster");

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 15; i++) {
            deck.add(monCard);
        }

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("flame_imp", imp),
                Map.of("mon_flame_imp", monCard),
                deck,
                deck,
                new Random(42)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        Map<String, Object> hostSnap = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        assertThat(hostSnap.get("isMyTurn")).isEqualTo(true);
        assertThat((List<?>) hostSnap.get("myHand")).hasSize(5);
        assertThat(hostSnap.get("enemyHandCount")).isEqualTo(5);
        assertThat(hostSnap).doesNotContainKey("enemyHand");

        // Guest cannot act on Host's turn
        PvpCombatEngine.ActionOutcome wrongTurn = engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 0);
        assertThat(wrongTurn.ok()).isFalse();

        // Host summons on land 0; Turn 1 first player cannot attack
        PvpCombatEngine.ActionOutcome summon = engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0);
        assertThat(summon.ok()).isTrue();

        PvpCombatEngine.ActionOutcome turn1Attack = engine.attackWithCreature(PvpCombatEngine.TEAM_HOST, "H_1");
        assertThat(turn1Attack.ok()).isFalse();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST).get("myHeroHp")).isEqualTo(100);

        PvpCombatEngine.ActionOutcome endTurn = engine.endTurn(PvpCombatEngine.TEAM_HOST);
        assertThat(endTurn.ok()).isTrue();
        assertThat(engine.getActiveTeam()).isEqualTo(PvpCombatEngine.TEAM_GUEST);

        // Guest (second player, Turn 2) summons on land 1 and CAN attack empty opposite land -> damages Host hero
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, 0, 1).ok()).isTrue();
        PvpCombatEngine.ActionOutcome guestAttack = engine.attackWithCreature(PvpCombatEngine.TEAM_GUEST, "G_2");
        assertThat(guestAttack.ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST).get("myHeroHp")).isEqualTo(88); // 100 - (10+2)
    }

    @Test
    void attackAllExecutesReadyCreaturesInSingleCommand() {
        CreatureDefinition imp = new CreatureDefinition();
        imp.setCode("flame_imp");
        imp.setName("Flame Imp");
        imp.setFaction("FLAME");
        imp.setBaseHp(30);
        imp.setBaseAtk(10);
        imp.setBaseDef(1);
        imp.setRarity("COMMON");
        imp.setSpriteKey("flame_imp");
        imp.setPassiveCode("BLAZING_AURA");

        CardDefinition monCard = new CardDefinition();
        monCard.setCode("mon_flame_imp");
        monCard.setName("Tiểu Quỷ Lửa");
        monCard.setCardType("CREATURE");
        monCard.setPower(12);
        monCard.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", "flame_imp"));
        monCard.setRarity("COMMON");
        monCard.setArtworkKey("mon_flame_imp");
        monCard.setDescription("Monster");

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 15; i++) {
            deck.add(monCard);
        }

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("flame_imp", imp),
                Map.of("mon_flame_imp", monCard),
                deck,
                deck,
                new Random(7)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 0).ok()).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, 0, 1).ok()).isTrue();

        // Turn 1 first player cannot attackAll
        assertThat(engine.attackAll(PvpCombatEngine.TEAM_HOST).ok()).isFalse();

        // Advance to Host's second turn (Turn 3)
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_HOST).ok()).isTrue();
        assertThat(engine.endTurn(PvpCombatEngine.TEAM_GUEST).ok()).isTrue();

        PvpCombatEngine.ActionOutcome allAtk = engine.attackAll(PvpCombatEngine.TEAM_HOST);
        assertThat(allAtk.ok()).isTrue();
        assertThat(engine.buildSnapshotFor(PvpCombatEngine.TEAM_GUEST).get("myHeroHp")).isEqualTo(76); // 100 - 12 - 12
        assertThat(engine.attackAll(PvpCombatEngine.TEAM_HOST).ok()).isFalse();
    }

    @Test
    void summonByCardInstanceIdUpdatesStateHashAndEmitsHpAfter() {
        CreatureDefinition imp = new CreatureDefinition();
        imp.setCode("flame_imp");
        imp.setName("Flame Imp");
        imp.setFaction("FLAME");
        imp.setBaseHp(30);
        imp.setBaseAtk(10);
        imp.setBaseDef(1);
        imp.setRarity("COMMON");
        imp.setSpriteKey("flame_imp");
        imp.setPassiveCode("BLAZING_AURA");

        CardDefinition monCard = new CardDefinition();
        monCard.setCode("mon_flame_imp");
        monCard.setName("Tiểu Quỷ Lửa");
        monCard.setCardType("CREATURE");
        monCard.setPower(12);
        monCard.setEffectJson(Map.of("target", "EMPTY_LAND", "creatureCode", "flame_imp"));
        monCard.setRarity("COMMON");
        monCard.setArtworkKey("mon_flame_imp");
        monCard.setDescription("Monster");

        List<CardDefinition> deck = new ArrayList<>();
        for (int i = 0; i < 15; i++) {
            deck.add(monCard);
        }

        PvpCombatEngine engine = new PvpCombatEngine(
                Map.of("flame_imp", imp),
                Map.of("mon_flame_imp", monCard),
                deck,
                deck,
                new Random(9)
        );
        engine.startMatch(PvpCombatEngine.TEAM_HOST);
        Map<String, Object> snapBefore = engine.buildSnapshotFor(PvpCombatEngine.TEAM_HOST);
        String hashBefore = String.valueOf(snapBefore.get("stateHash"));
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> entries = (List<Map<String, Object>>) snapBefore.get("myHandEntries");
        assertThat(entries).hasSize(5);
        String firstInstanceId = String.valueOf(entries.get(0).get("instanceId"));

        PvpCombatEngine.ActionOutcome summon = engine.summonCreature(PvpCombatEngine.TEAM_HOST, -1, firstInstanceId, 2);
        assertThat(summon.ok()).isTrue();
        String hashAfter = engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST);
        assertThat(hashAfter).isNotEqualTo(hashBefore);
        assertThat(engine.computeStateHashFor(PvpCombatEngine.TEAM_HOST))
                .isNotEqualTo(engine.computeStateHashFor(PvpCombatEngine.TEAM_GUEST));
    }
}
