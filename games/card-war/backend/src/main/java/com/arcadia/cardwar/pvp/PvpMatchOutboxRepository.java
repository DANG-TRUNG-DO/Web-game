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

    @Query("""
            SELECT o FROM PvpMatchOutbox o
            WHERE o.status = 'PENDING' AND o.nextRetryAt <= :now
            ORDER BY o.nextRetryAt ASC
            """)
    List<PvpMatchOutbox> findDuePending(@Param("now") Instant now);
}
