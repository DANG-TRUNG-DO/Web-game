package com.arcadia.cardwar.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface CreatureDefinitionRepository extends JpaRepository<CreatureDefinition, Long> {
    List<CreatureDefinition> findAllByOrderByIdAsc();
}
