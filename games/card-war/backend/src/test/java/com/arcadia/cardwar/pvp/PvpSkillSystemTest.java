package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.arcadia.cardwar.pvp.combat.PvpCombatEngine;
import com.arcadia.cardwar.pvp.combat.PvpCreatureInstance;
import com.arcadia.cardwar.pvp.combat.PvpEffectResolver;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.Random;

import static org.assertj.core.api.Assertions.assertThat;

class PvpSkillSystemTest {

    private CreatureDefinition makeCreature(String code, int hp, int atk, int def, Map<String, Object> skillSpec, Map<String, Object> passiveSpec) {
        CreatureDefinition c = new CreatureDefinition();
        c.setCode(code);
        c.setName(code);
        c.setFaction("NGÔ");
        c.setBaseHp(hp);
        c.setBaseAtk(atk);
        c.setBaseDef(def);
        c.setRarity("THƯỜNG");
        c.setSpriteKey(code);
        c.setSkillCode(skillSpec.isEmpty() ? "" : "CUSTOM_SKILL");
        c.setSkillName("Skill_" + code);
        c.setSkillCondition("ALWAYS");
        c.setSkillSpec(skillSpec);
        c.setPassiveCode(passiveSpec.isEmpty() ? "" : "CUSTOM_PASSIVE");
        c.setPassiveName("Passive_" + code);
        c.setPassiveSpec(passiveSpec);
        return c;
    }

    private CardDefinition makeCreatureCard(String code, String creatureCode) {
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

    private CardDefinition makeSpellCard(String code, int power) {
        CardDefinition c = new CardDefinition();
        c.setCode(code);
        c.setName(code);
        c.setCardType("SPELL");
        c.setPower(power);
        c.setRarity("HIẾM");
        c.setArtworkKey(code);
        c.setDescription("");
        c.setEffectJson(Map.of("target", "SINGLE_ENEMY", "armor_pierce", true));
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
    void activeAndPassiveSkillsWorkWithTargetingImmunitiesAndSkillLock() {
        CreatureDefinition nuker = makeCreature("nuker", 40, 10, 2, Map.of(
                "effectType", "DAMAGE_DEBUFF",
                "targetMode", "MANUAL_ENEMY",
                "hpValue", 10,
                "atkValue", 3,
                "defValue", 2,
                "armorPierce", true,
                "cooldown", 1
        ), Map.of());

        CreatureDefinition tank = makeCreature("tank", 40, 6, 2, Map.of(
                "effectType", "DAMAGE_IMMUNE",
                "targetMode", "SELF",
                "charges", 2
        ), Map.of());

        CreatureDefinition mage = makeCreature("mage", 40, 8, 2, Map.of(
                "effectType", "SPELL_IMMUNE",
                "targetMode", "SELF",
                "durationMode", "HITS",
                "charges", 1
        ), Map.of());

        CreatureDefinition locker = makeCreature("locker", 40, 8, 2, Map.of(
                "usageMode", "COOLDOWN",
                "condition", "NONE",
                "effectType", "SKILL_LOCK",
                "targetMode", "MANUAL_ENEMY",
                "turns", 1
        ), Map.of());

        Map<String, CreatureDefinition> creatures = Map.of(
                "nuker", nuker, "tank", tank, "mage", mage, "locker", locker
        );
        CardDefinition cNuker = makeCreatureCard("c_nuker", "nuker");
        CardDefinition cTank = makeCreatureCard("c_tank", "tank");
        CardDefinition cMage = makeCreatureCard("c_mage", "mage");
        CardDefinition cLocker = makeCreatureCard("c_locker", "locker");
        CardDefinition spFire = makeSpellCard("sp_fire", 12);

        Map<String, CardDefinition> cards = Map.of(
                "c_nuker", cNuker, "c_tank", cTank, "c_mage", cMage, "c_locker", cLocker, "sp_fire", spFire
        );

        List<CardDefinition> hostDeck = List.of(cNuker, cLocker, spFire, cTank, cNuker);
        List<CardDefinition> guestDeck = List.of(cMage, cTank, cNuker, cMage, cTank);

        PvpCombatEngine engine = new PvpCombatEngine(creatures, cards, hostDeck, guestDeck, new Random(1));
        engine.startMatch(PvpCombatEngine.TEAM_HOST);

        // Host summons nuker on land 0 and locker on land 1
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, findInHand(engine, PvpCombatEngine.TEAM_HOST, "c_nuker"), 0).ok()).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_HOST, findInHand(engine, PvpCombatEngine.TEAM_HOST, "c_locker"), 1).ok()).isTrue();
        engine.endTurn(PvpCombatEngine.TEAM_HOST);

        // Guest summons mage on land 0 and tank on land 1, activates mage SPELL_IMMUNE (1 hit) and tank DAMAGE_IMMUNE (2 hits)
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, findInHand(engine, PvpCombatEngine.TEAM_GUEST, "c_mage"), 0).ok()).isTrue();
        assertThat(engine.summonCreature(PvpCombatEngine.TEAM_GUEST, findInHand(engine, PvpCombatEngine.TEAM_GUEST, "c_tank"), 1).ok()).isTrue();
        PvpCreatureInstance gMage = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 0);
        PvpCreatureInstance gTank = engine.getCreatureAt(PvpCombatEngine.TEAM_GUEST, 1);
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_GUEST, gMage.getId(), "").ok()).isTrue();
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_GUEST, gTank.getId(), "").ok()).isTrue();
        engine.endTurn(PvpCombatEngine.TEAM_GUEST);

        // Host turn: cast spell on gMage -> blocked by SPELL_IMMUNE!
        int spellIdx = findInHand(engine, PvpCombatEngine.TEAM_HOST, "sp_fire");
        assertThat(spellIdx).isGreaterThanOrEqualTo(0);
        assertThat(engine.castSpell(PvpCombatEngine.TEAM_HOST, spellIdx, gMage.getId()).ok()).isTrue();
        assertThat(gMage.getHp()).isEqualTo(40); // Blocked by SPELL_IMMUNE

        // Host nuker manually targets gMage -> SPELL_IMMUNE already consumed, so takes 10 dmg + -3 ATK + -2 DEF!
        PvpCreatureInstance hNuker = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 0);
        PvpCreatureInstance hLocker = engine.getCreatureAt(PvpCombatEngine.TEAM_HOST, 1);
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_HOST, hNuker.getId(), gMage.getId()).ok()).isTrue();
        assertThat(gMage.getHp()).isEqualTo(30);
        assertThat(gMage.getAtk()).isEqualTo(5);
        assertThat(gMage.getDefense()).isEqualTo(0);

        // Host locker locks gTank's skill
        assertThat(engine.activateSkill(PvpCombatEngine.TEAM_HOST, hLocker.getId(), gTank.getId()).ok()).isTrue();
        assertThat(gTank.hasStatus("SKILL_LOCK")).isTrue();

        // DAMAGE_IMMUNE on gTank blocks 2 hits then 3rd deals damage
        assertThat(PvpEffectResolver.applyDamage(gTank, 10, true).immune()).isTrue();
        assertThat(PvpEffectResolver.applyDamage(gTank, 10, true).immune()).isTrue();
        assertThat(PvpEffectResolver.applyDamage(gTank, 10, true).immune()).isFalse();
        assertThat(gTank.getHp()).isEqualTo(30);

        // Guest turn: gTank cannot activate skill due to SKILL_LOCK
        engine.endTurn(PvpCombatEngine.TEAM_HOST);
        PvpCombatEngine.ActionOutcome locked = engine.activateSkill(PvpCombatEngine.TEAM_GUEST, gTank.getId(), "");
        assertThat(locked.ok()).isFalse();
        assertThat(locked.reason()).contains("khóa");
    }
}
