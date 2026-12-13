package com.arcadia.platform.modules.gamelaunch.infrastructure;

import com.arcadia.platform.modules.gamelaunch.domain.GameLaunchTicket;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface GameLaunchTicketRepository extends JpaRepository<GameLaunchTicket, UUID> {

    /**
     * Atomically consumes a single-use launch ticket in PostgreSQL.
     * Under concurrent requests for the same ticket, PostgreSQL row-level locking
     * guarantees that at most ONE transaction matches status = 'ISSUED' and returns the row.
     */
    @Query(
            value = """
                    UPDATE game_launch_tickets
                    SET status = 'CONSUMED',
                        consumed_at = :now
                    WHERE ticket_hash = :ticketHash
                      AND game_slug = :gameSlug
                      AND status = 'ISSUED'
                      AND expires_at > :now
                    RETURNING *
                    """,
            nativeQuery = true
    )
    Optional<GameLaunchTicket> consumeValidTicketAtomic(
            @Param("ticketHash") String ticketHash,
            @Param("gameSlug") String gameSlug,
            @Param("now") Instant now
    );

    Optional<GameLaunchTicket> findByTicketHash(String ticketHash);
}
