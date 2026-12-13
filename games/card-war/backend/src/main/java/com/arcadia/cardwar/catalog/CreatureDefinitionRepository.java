package com.arcadia.cardwar.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface CreatureDefinitionRepository extends JpaRepository<CreatureDefinition, Long> {
    List<CreatureDefinition> findAllByOrderByIdAsc();
    Optional<CreatureDefinition> findByCode(String code);
    List<CreatureDefinition> findByCustomTrue();
}
