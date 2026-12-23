package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;

import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

public class PvpDeckManager {

    public static final int HAND_LIMIT = 7;

    public record GraveEntry(String graveId, String cardCode, String creatureCode, String ownerTeam, int diedTurn) {
        public Map<String, Object> toSnapshotMap() {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("graveId", graveId);
            m.put("cardCode", cardCode);
            m.put("creatureCode", creatureCode);
            m.put("ownerTeam", ownerTeam);
            m.put("diedTurn", diedTurn);
            return m;
        }
    }

    private final List<CardDefinition> drawPile = new ArrayList<>();
    private final List<CardDefinition> hand = new ArrayList<>();
    private final List<String> handInstanceIds = new ArrayList<>();
    private final List<CardDefinition> discardPile = new ArrayList<>();
    private final List<GraveEntry> graveyard = new ArrayList<>();
    private final Random rng;
    private int nextCardUid = 1;
    private int nextGraveUid = 1;

    public PvpDeckManager(List<CardDefinition> initialCards, Random rng) {
        this.rng = rng != null ? rng : new Random();
        this.drawPile.addAll(initialCards);
        shuffleDrawPile();
    }

    public void shuffleDrawPile() {
        Collections.shuffle(drawPile, rng);
    }

    public void drawOpeningHand(int count) {
        List<Integer> star1Indices = new ArrayList<>();
        List<Integer> otherMonsterIndices = new ArrayList<>();
        for (int i = 0; i < drawPile.size(); i++) {
            CardDefinition c = drawPile.get(i);
            if ("CREATURE".equalsIgnoreCase(c.getCardType())) {
                if (PvpCombatEngine.requiredTributeStarsForRarity(c.getRarity()) == 0) {
                    star1Indices.add(i);
                } else {
                    otherMonsterIndices.add(i);
                }
            }
        }
        List<Integer> chosenIndices = new ArrayList<>();
        while (chosenIndices.size() < 2 && !star1Indices.isEmpty()) {
            chosenIndices.add(star1Indices.remove(star1Indices.size() - 1));
        }
        while (chosenIndices.size() < 2 && !otherMonsterIndices.isEmpty()) {
            chosenIndices.add(otherMonsterIndices.remove(otherMonsterIndices.size() - 1));
        }
        if (!chosenIndices.isEmpty()) {
            Collections.sort(chosenIndices);
            List<CardDefinition> picked = new ArrayList<>();
            for (int k = chosenIndices.size() - 1; k >= 0; k--) {
                int idx = chosenIndices.get(k);
                picked.add(drawPile.remove(idx));
            }
            drawPile.addAll(picked); // draw() pops from the end
        }
        draw(count);
    }

    public List<CardDefinition> draw(int count) {
        List<CardDefinition> drawn = new ArrayList<>();
        for (int i = 0; i < count; i++) {
            if (hand.size() >= HAND_LIMIT) {
                break;
            }
            if (drawPile.isEmpty()) {
                if (discardPile.isEmpty()) {
                    break;
                }
                drawPile.addAll(discardPile);
                discardPile.clear();
                shuffleDrawPile();
            }
            if (drawPile.isEmpty()) {
                break;
            }
            CardDefinition card = drawPile.remove(drawPile.size() - 1);
            hand.add(card);
            handInstanceIds.add("C_" + (nextCardUid++));
            drawn.add(card);
        }
        return drawn;
    }

    public void addToHand(CardDefinition card) {
        if (card == null) return;
        hand.add(card);
        handInstanceIds.add("C_" + (nextCardUid++));
    }

    public boolean addToHandOrDiscard(CardDefinition card) {
        if (card == null) return false;
        if (hand.size() >= HAND_LIMIT) {
            discardPile.add(card);
            return true;
        }
        addToHand(card);
        return false;
    }

    public CardDefinition removeFromHand(int handIndex) {
        if (handIndex < 0 || handIndex >= hand.size()) {
            return null;
        }
        if (handIndex < handInstanceIds.size()) {
            handInstanceIds.remove(handIndex);
        }
        return hand.remove(handIndex);
    }

    public CardDefinition discardFromHand(int handIndex) {
        CardDefinition card = removeFromHand(handIndex);
        if (card != null) {
            discardPile.add(card);
        }
        return card;
    }

    public GraveEntry addToGraveyard(String cardCode, String creatureCode, String ownerTeam, int diedTurn) {
        String gid = "G_" + ownerTeam + "_" + (nextGraveUid++);
        GraveEntry entry = new GraveEntry(
                gid,
                cardCode == null ? "" : cardCode,
                creatureCode == null ? "" : creatureCode,
                ownerTeam == null ? "" : ownerTeam,
                diedTurn
        );
        graveyard.add(entry);
        return entry;
    }

    public GraveEntry findGraveEntry(String graveId) {
        if (graveId == null || graveId.isBlank()) return null;
        for (GraveEntry e : graveyard) {
            if (graveId.equals(e.graveId())) {
                return e;
            }
        }
        return null;
    }

    public GraveEntry removeGraveEntry(String graveId) {
        if (graveId == null || graveId.isBlank()) return null;
        for (int i = 0; i < graveyard.size(); i++) {
            if (graveId.equals(graveyard.get(i).graveId())) {
                return graveyard.remove(i);
            }
        }
        return null;
    }

    public List<Map<String, Object>> toGraveyardSnapshot() {
        List<Map<String, Object>> out = new ArrayList<>(graveyard.size());
        for (GraveEntry e : graveyard) {
            out.add(e.toSnapshotMap());
        }
        return out;
    }

    public List<String> getGraveyardIds() {
        List<String> out = new ArrayList<>(graveyard.size());
        for (GraveEntry e : graveyard) {
            out.add(e.graveId());
        }
        return out;
    }

    public int findHandIndexByInstanceId(String instanceId) {
        if (instanceId == null || instanceId.isBlank()) {
            return -1;
        }
        return handInstanceIds.indexOf(instanceId);
    }

    public List<Map<String, Object>> getHandEntries() {
        List<Map<String, Object>> out = new ArrayList<>(hand.size());
        for (int i = 0; i < hand.size(); i++) {
            String iid = i < handInstanceIds.size() ? handInstanceIds.get(i) : ("C_" + i);
            out.add(Map.of("instanceId", iid, "cardCode", hand.get(i).getCode()));
        }
        return out;
    }

    public List<CardDefinition> getHand() { return hand; }
    public List<String> getHandInstanceIds() { return handInstanceIds; }
    public List<CardDefinition> getDrawPile() { return drawPile; }
    public List<CardDefinition> getDiscardPile() { return discardPile; }
    public List<GraveEntry> getGraveyard() { return graveyard; }
    public List<String> getHandCardCodes() { return hand.stream().map(CardDefinition::getCode).toList(); }
}
