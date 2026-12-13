package com.arcadia.cardwar.player;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.util.UUID;

@Entity
@Table(name = "player_cards")
public class PlayerCard {

    @Id
    private UUID id;

    @Column(name = "player_id", nullable = false)
    private UUID playerId;

    @Column(name = "card_code", nullable = false)
    private String cardCode;

    @Column(nullable = false)
    private int quantity;

    protected PlayerCard() {}

    public PlayerCard(UUID playerId, String cardCode, int quantity) {
        this.id = UUID.randomUUID();
        this.playerId = playerId;
        this.cardCode = cardCode;
        this.quantity = quantity;
    }

    public UUID getId() { return id; }
    public UUID getPlayerId() { return playerId; }
    public String getCardCode() { return cardCode; }
    public int getQuantity() { return quantity; }
    public void setQuantity(int quantity) { this.quantity = quantity; }
}
