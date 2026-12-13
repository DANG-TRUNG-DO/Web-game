package com.arcadia.cardwar.player;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface PlayerCreatureRepository extends JpaRepository<PlayerCreature, UUID> {
    List<PlayerCreature> findByPlayerIdOrderByUnlockedAtAsc(UUID playerId);
    boolean existsByPlayerIdAndCreatureCode(UUID playerId, String creatureCode);
}
