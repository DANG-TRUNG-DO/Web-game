package com.arcadia.cardwar.pvp;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PvpMatchOutboxRepository extends JpaRepository<PvpMatchOutbox, UUID> {

    Optional<PvpMatchOutbox> findByRoomId(UUID roomId);

    @Query(value = """
            SELECT * FROM pvp_match_outbox
            WHERE status = 'PENDING' AND next_retry_at <= :now
            ORDER BY next_retry_at ASC
            LIMIT 50
            FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    List<PvpMatchOutbox> findDuePendingForUpdate(@Param("now") Instant now);

    @Query(value = """
            SELECT id FROM pvp_match_outbox
            WHERE status = 'PENDING' AND next_retry_at <= :now
            ORDER BY next_retry_at ASC
            LIMIT 50
            """, nativeQuery = true)
    List<UUID> findDuePendingIds(@Param("now") Instant now);

    @Query(value = """
            SELECT * FROM pvp_match_outbox
            WHERE id = :id AND status = 'PENDING'
            FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    Optional<PvpMatchOutbox> findPendingByIdForUpdate(@Param("id") UUID id);
}
