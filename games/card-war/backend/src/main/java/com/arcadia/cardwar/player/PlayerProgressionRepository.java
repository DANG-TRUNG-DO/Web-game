package com.arcadia.cardwar.player;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface PlayerProgressionRepository extends JpaRepository<PlayerProgression, UUID> {}
