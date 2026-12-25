package com.arcadia.cardwar.match;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface PveMatchSessionRepository extends JpaRepository<PveMatchSession, UUID> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT s FROM PveMatchSession s WHERE s.id = :id AND s.playerId = :playerId")
    Optional<PveMatchSession> findByIdAndPlayerIdForUpdate(@Param("id") UUID id, @Param("playerId") UUID playerId);

    long countByPlayerIdAndStartedAtAfter(UUID playerId, Instant since);
}
