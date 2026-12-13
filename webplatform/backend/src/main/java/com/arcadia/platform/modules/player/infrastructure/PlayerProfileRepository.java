package com.arcadia.platform.modules.player.infrastructure;

import com.arcadia.platform.modules.player.domain.PlayerProfile;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface PlayerProfileRepository extends JpaRepository<PlayerProfile, UUID> {
}
