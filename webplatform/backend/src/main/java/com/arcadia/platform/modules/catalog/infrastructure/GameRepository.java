package com.arcadia.platform.modules.catalog.infrastructure;

import com.arcadia.platform.modules.catalog.domain.Game;
import com.arcadia.platform.modules.catalog.domain.GameStatus;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface GameRepository extends JpaRepository<Game, UUID> {

    Optional<Game> findBySlug(String slug);

    boolean existsBySlug(String slug);

    List<Game> findAllByOrderByCreatedAtDescIdDesc();

    @Query("""
            SELECT g FROM Game g
            WHERE g.status = :status
              AND (:genre IS NULL OR LOWER(g.genre) = CAST(:genre AS string))
              AND (:searchPattern IS NULL
                   OR LOWER(g.title) LIKE CAST(:searchPattern AS string)
                   OR LOWER(g.summary) LIKE CAST(:searchPattern AS string)
                   OR LOWER(g.description) LIKE CAST(:searchPattern AS string))
            ORDER BY g.createdAt DESC, g.id DESC
            """)
    List<Game> findPublishedFirstPage(
            @Param("status") GameStatus status,
            @Param("genre") String genre,
            @Param("searchPattern") String searchPattern,
            Pageable pageable
    );

    @Query("""
            SELECT g FROM Game g
            WHERE g.status = :status
              AND (:genre IS NULL OR LOWER(g.genre) = CAST(:genre AS string))
              AND (:searchPattern IS NULL
                   OR LOWER(g.title) LIKE CAST(:searchPattern AS string)
                   OR LOWER(g.summary) LIKE CAST(:searchPattern AS string)
                   OR LOWER(g.description) LIKE CAST(:searchPattern AS string))
              AND (g.createdAt < :cursorCreatedAt
                   OR (g.createdAt = :cursorCreatedAt AND g.id < :cursorId))
            ORDER BY g.createdAt DESC, g.id DESC
            """)
    List<Game> findPublishedAfterCursor(
            @Param("status") GameStatus status,
            @Param("genre") String genre,
            @Param("searchPattern") String searchPattern,
            @Param("cursorCreatedAt") Instant cursorCreatedAt,
            @Param("cursorId") UUID cursorId,
            Pageable pageable
    );
}
