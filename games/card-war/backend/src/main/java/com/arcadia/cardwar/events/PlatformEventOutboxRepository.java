package com.arcadia.cardwar.events;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PlatformEventOutboxRepository extends JpaRepository<PlatformEventOutbox, UUID> {

    @Query(value = """
            SELECT id FROM platform_event_outbox
            WHERE status = 'PENDING'
              AND next_retry_at <= :now
            ORDER BY created_at ASC
            LIMIT 50
            """, nativeQuery = true)
    List<UUID> findDuePendingIds(@Param("now") Instant now);

    @Query(value = """
            SELECT * FROM platform_event_outbox
            WHERE id = :id
              AND status = 'PENDING'
            FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    Optional<PlatformEventOutbox> findPendingByIdForUpdate(@Param("id") UUID id);
}
