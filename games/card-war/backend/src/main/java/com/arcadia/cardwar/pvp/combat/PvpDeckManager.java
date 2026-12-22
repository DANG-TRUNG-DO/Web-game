package com.arcadia.cardwar.pvp.combat;

import com.arcadia.cardwar.catalog.CardDefinition;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Random;

public class PvpDeckManager {

    public static final int HAND_LIMIT = 7;

    private final List<CardDefinition> drawPile = new ArrayList<>();
    private final List<CardDefinition> hand = new ArrayList<>();
    private final List<String> handInstanceIds = new ArrayList<>();
    private final List<CardDefinition> discardPile = new ArrayList<>();
    private final Random rng;
    private int nextCardUid = 1;

    public PvpDeckManager(List<CardDefinition> initialCards, Random rng) {
        this.rng = rng != null ? rng : new Random();
        this.drawPile.addAll(initialCards);
        shuffleDrawPile();
    }

    public void shuffleDrawPile() {
        Collections.shuffle(drawPile, rng);
    }

    public void drawOpeningHand(int count) {
        List<Integer> monsterIndices = new ArrayList<>();
        for (int i = 0; i < drawPile.size(); i++) {
            if ("CREATURE".equalsIgnoreCase(drawPile.get(i).getCardType())) {
                monsterIndices.add(i);
            }
        }
        if (monsterIndices.size() >= 2) {
            List<CardDefinition> picked = new ArrayList<>();
            for (int k = 0; k < 2; k++) {
                int idx = monsterIndices.remove(monsterIndices.size() - 1);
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
    public List<String> getHandCardCodes() { return hand.stream().map(CardDefinition::getCode).toList(); }
}
