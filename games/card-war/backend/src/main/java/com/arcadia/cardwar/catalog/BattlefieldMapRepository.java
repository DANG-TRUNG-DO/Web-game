package com.arcadia.cardwar.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface BattlefieldMapRepository extends JpaRepository<BattlefieldMapDefinition, Long> {
    Optional<BattlefieldMapDefinition> findByCode(String code);
    List<BattlefieldMapDefinition> findAllByOrderByIdAsc();
}
