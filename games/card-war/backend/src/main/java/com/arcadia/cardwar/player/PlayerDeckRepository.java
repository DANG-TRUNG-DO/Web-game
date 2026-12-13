package com.arcadia.cardwar.player;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PlayerDeckRepository extends JpaRepository<PlayerDeck, UUID> {
    List<PlayerDeck> findByPlayerIdOrderByUpdatedAtDesc(UUID playerId);
    Optional<PlayerDeck> findByIdAndPlayerId(UUID id, UUID playerId);
}
