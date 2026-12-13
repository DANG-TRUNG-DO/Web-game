-- V6: Add PvP Rooms & extend battle_history for PvP mode

CREATE TABLE pvp_rooms (
    id               UUID PRIMARY KEY,
    room_code        VARCHAR(8) NOT NULL,
    host_player_id   UUID NOT NULL REFERENCES player_progression(player_id) ON DELETE CASCADE,
    guest_player_id  UUID REFERENCES player_progression(player_id) ON DELETE SET NULL,
    host_deck_id     UUID NOT NULL,
    guest_deck_id    UUID,
    host_ready       BOOLEAN NOT NULL DEFAULT FALSE,
    guest_ready      BOOLEAN NOT NULL DEFAULT FALSE,
    status           VARCHAR(24) NOT NULL CHECK (status IN ('WAITING', 'LOBBY_READY', 'IN_GAME', 'FINISHED', 'CANCELLED', 'EXPIRED')),
    winner_player_id UUID,
    version          BIGINT NOT NULL DEFAULT 0,
    expires_at       TIMESTAMPTZ NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Only one active room can hold a given room_code at a time
CREATE UNIQUE INDEX uq_pvp_rooms_active_code
    ON pvp_rooms(room_code)
    WHERE status IN ('WAITING', 'LOBBY_READY', 'IN_GAME');

CREATE INDEX idx_pvp_rooms_host_status ON pvp_rooms(host_player_id, status);
CREATE INDEX idx_pvp_rooms_guest_status ON pvp_rooms(guest_player_id, status);

ALTER TABLE battle_history
    ADD COLUMN mode VARCHAR(16) NOT NULL DEFAULT 'PVE' CHECK (mode IN ('PVE', 'PVP')),
    ADD COLUMN room_id UUID,
    ADD COLUMN opponent_player_id UUID;

ALTER TABLE battle_history
    ALTER COLUMN stage_code DROP NOT NULL;
