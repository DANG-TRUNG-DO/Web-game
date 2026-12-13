package com.arcadia.cardwar.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface CardDefinitionRepository extends JpaRepository<CardDefinition, Long> {
    List<CardDefinition> findAllByOrderByIdAsc();
}
