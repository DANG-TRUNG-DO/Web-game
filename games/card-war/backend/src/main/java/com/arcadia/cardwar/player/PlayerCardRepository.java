package com.arcadia.cardwar.player;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PlayerCardRepository extends JpaRepository<PlayerCard, UUID> {
    List<PlayerCard> findByPlayerIdOrderByCardCodeAsc(UUID playerId);
    Optional<PlayerCard> findByPlayerIdAndCardCode(UUID playerId, String cardCode);
}
