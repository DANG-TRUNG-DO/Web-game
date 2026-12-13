-- V3: Phase 3 Distributed Event Deduplication & Durable Leaderboard Backing Table

CREATE TABLE processed_events (
    event_id UUID PRIMARY KEY,
    event_type VARCHAR(64) NOT NULL,
    game_slug VARCHAR(64) NOT NULL,
    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE leaderboard_scores (
    game_slug VARCHAR(64) NOT NULL,
    player_id UUID NOT NULL REFERENCES platform_users(id) ON DELETE CASCADE,
    total_score BIGINT NOT NULL DEFAULT 0,
    matches_played INTEGER NOT NULL DEFAULT 0,
    wins INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (game_slug, player_id)
);

CREATE INDEX idx_leaderboard_game_score
    ON leaderboard_scores (game_slug, total_score DESC, updated_at ASC);
