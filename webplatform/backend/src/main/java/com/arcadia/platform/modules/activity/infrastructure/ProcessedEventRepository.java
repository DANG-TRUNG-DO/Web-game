package com.arcadia.platform.modules.activity.infrastructure;

import com.arcadia.platform.modules.activity.domain.ProcessedEvent;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.UUID;

public interface ProcessedEventRepository extends JpaRepository<ProcessedEvent, UUID> {

    @Modifying
    @Query(
            value = """
                    INSERT INTO processed_events (event_id, event_type, game_slug, processed_at)
                    VALUES (:eventId, :eventType, :gameSlug, :now)
                    ON CONFLICT (event_id) DO NOTHING
                    """,
            nativeQuery = true
    )
    int tryMarkProcessed(
            @Param("eventId") UUID eventId,
            @Param("eventType") String eventType,
            @Param("gameSlug") String gameSlug,
            @Param("now") Instant now
    );
}
