package com.arcadia.cardwar.pvp;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface PvpRoomRepository extends JpaRepository<PvpRoom, UUID> {

    @Query(value = """
            SELECT * FROM pvp_rooms
            WHERE room_code = :roomCode
              AND status IN ('WAITING', 'LOBBY_READY', 'IN_GAME')
            LIMIT 1
            """, nativeQuery = true)
    Optional<PvpRoom> findActiveByRoomCode(@Param("roomCode") String roomCode);

    @Query(value = """
            UPDATE pvp_rooms
            SET guest_player_id = :guestPlayerId,
                guest_deck_id = :guestDeckId,
                guest_ready = FALSE,
                status = 'LOBBY_READY',
                version = version + 1,
                updated_at = NOW()
            WHERE room_code = :roomCode
              AND status = 'WAITING'
              AND host_player_id <> :guestPlayerId
              AND expires_at > NOW()
            RETURNING *
            """, nativeQuery = true)
    Optional<PvpRoom> atomicJoinRoom(
            @Param("roomCode") String roomCode,
            @Param("guestPlayerId") UUID guestPlayerId,
            @Param("guestDeckId") UUID guestDeckId
    );

    @Modifying
    @Query(value = """
            UPDATE pvp_rooms
            SET status = 'CANCELLED',
                version = version + 1,
                updated_at = NOW()
            WHERE host_player_id = :hostPlayerId
              AND status = 'WAITING'
            """, nativeQuery = true)
    int cancelWaitingRoomsByHost(@Param("hostPlayerId") UUID hostPlayerId);

    @Modifying
    @Query(value = """
            UPDATE pvp_rooms
            SET status = 'EXPIRED',
                version = version + 1,
                updated_at = NOW()
            WHERE status IN ('WAITING', 'LOBBY_READY')
              AND expires_at < NOW()
            """, nativeQuery = true)
    int expireStaleWaitingRooms();

    @Modifying
    @Query(value = """
            UPDATE pvp_rooms
            SET status = 'EXPIRED',
                version = version + 1,
                updated_at = NOW()
            WHERE status = 'IN_GAME'
              AND updated_at < NOW() - INTERVAL '30 minutes'
            """, nativeQuery = true)
    int expireOrphanedInGameRooms();
}
