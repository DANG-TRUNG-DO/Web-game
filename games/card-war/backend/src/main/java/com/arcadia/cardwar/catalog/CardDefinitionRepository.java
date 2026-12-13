package com.arcadia.cardwar.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface CardDefinitionRepository extends JpaRepository<CardDefinition, Long> {
    List<CardDefinition> findAllByOrderByIdAsc();
    Optional<CardDefinition> findByCode(String code);
    List<CardDefinition> findByCustomTrue();
}
