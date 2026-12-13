package com.arcadia.cardwar.match;

import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface BattleHistoryRepository extends JpaRepository<BattleHistory, UUID> {

    Optional<BattleHistory> findByIdempotencyKey(UUID idempotencyKey);

    @Query("""
            SELECT b FROM BattleHistory b
            WHERE b.playerId = :playerId
            ORDER BY b.playedAt DESC, b.id DESC
            """)
    List<BattleHistory> findFirstPage(@Param("playerId") UUID playerId, Pageable pageable);

    @Query("""
            SELECT b FROM BattleHistory b
            WHERE b.playerId = :playerId
              AND (b.playedAt < :cursorPlayedAt OR (b.playedAt = :cursorPlayedAt AND b.id < :cursorId))
            ORDER BY b.playedAt DESC, b.id DESC
            """)
    List<BattleHistory> findAfterCursor(
            @Param("playerId") UUID playerId,
            @Param("cursorPlayedAt") Instant cursorPlayedAt,
            @Param("cursorId") UUID cursorId,
            Pageable pageable
    );
}
