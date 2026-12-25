-- V16: Add PvE anti-cheat match sessions and transactional outbox for Platform Kafka events

CREATE TABLE IF NOT EXISTS pve_match_sessions (
    id UUID PRIMARY KEY,
    player_id UUID NOT NULL,
    stage_code VARCHAR(64) NOT NULL,
    deck_id UUID NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'IN_PROGRESS',
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_pve_match_sessions_player_started
    ON pve_match_sessions (player_id, started_at DESC);

CREATE TABLE IF NOT EXISTS platform_event_outbox (
    id UUID PRIMARY KEY,
    event_id UUID NOT NULL UNIQUE,
    event_type VARCHAR(64) NOT NULL,
    payload_json JSONB NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    retry_count INT NOT NULL DEFAULT 0,
    next_retry_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_error TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_platform_event_outbox_due
    ON platform_event_outbox (status, next_retry_at);
