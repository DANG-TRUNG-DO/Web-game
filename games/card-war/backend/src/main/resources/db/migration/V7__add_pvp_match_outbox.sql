-- V7: Transactional Outbox for PvP match finalization & idempotent reward persistence

CREATE TABLE pvp_match_outbox (
    id               UUID PRIMARY KEY,
    room_id          UUID NOT NULL UNIQUE,
    room_code        VARCHAR(8) NOT NULL,
    winner_team      VARCHAR(16) NOT NULL,
    winner_player_id UUID,
    host_player_id   UUID NOT NULL,
    guest_player_id  UUID,
    host_deck_id     UUID,
    guest_deck_id    UUID,
    reason           VARCHAR(32) NOT NULL,
    duration_seconds INT NOT NULL,
    status           VARCHAR(16) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'DONE', 'FAILED')),
    retry_count      INT NOT NULL DEFAULT 0,
    next_retry_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_error       TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_pvp_match_outbox_pending ON pvp_match_outbox(status, next_retry_at);
