package com.arcadia.platform.modules.player.infrastructure;

import com.arcadia.platform.modules.player.domain.PlayerProfile;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.UUID;

public interface PlayerProfileRepository extends JpaRepository<PlayerProfile, UUID> {

    @Modifying
    @Query(
            value = """
                    INSERT INTO player_profiles (player_id, display_name, updated_at)
                    VALUES (:playerId, :displayName, :now)
                    ON CONFLICT (player_id) DO NOTHING
                    """,
            nativeQuery = true
    )
    void insertIfAbsent(
            @Param("playerId") UUID playerId,
            @Param("displayName") String displayName,
            @Param("now") Instant now
    );
}
