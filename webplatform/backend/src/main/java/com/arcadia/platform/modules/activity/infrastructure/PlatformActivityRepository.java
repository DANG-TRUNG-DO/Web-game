package com.arcadia.platform.modules.activity.infrastructure;

import com.arcadia.platform.modules.activity.domain.PlatformActivity;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface PlatformActivityRepository extends JpaRepository<PlatformActivity, UUID> {

    List<PlatformActivity> findByPlayerIdOrderByOccurredAtDesc(UUID playerId, Pageable pageable);
}
