-- V1: Initial Arcadia Platform Schema (Track A - platform_db)

CREATE TABLE platform_users (
    id UUID PRIMARY KEY,
    keycloak_sub UUID NOT NULL UNIQUE,
    email VARCHAR(255),
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',
    roles VARCHAR(255) NOT NULL DEFAULT 'PLAYER',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE player_profiles (
    player_id UUID PRIMARY KEY REFERENCES platform_users(id) ON DELETE CASCADE,
    display_name VARCHAR(64) NOT NULL,
    avatar_url VARCHAR(500),
    bio VARCHAR(300),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE games (
    id UUID PRIMARY KEY,
    slug VARCHAR(64) NOT NULL UNIQUE,
    title VARCHAR(120) NOT NULL,
    summary VARCHAR(280) NOT NULL,
    description TEXT NOT NULL,
    genre VARCHAR(64) NOT NULL,
    cover_url VARCHAR(500),
    game_url VARCHAR(500) NOT NULL,
    allowed_origin VARCHAR(255) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'DRAFT',
    service_api_key_hash VARCHAR(64),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_games_status_genre_created ON games (status, genre, created_at DESC, id DESC);
CREATE INDEX idx_games_status_created ON games (status, created_at DESC, id DESC);

CREATE TABLE game_launch_tickets (
    id UUID PRIMARY KEY,
    ticket_hash VARCHAR(64) NOT NULL UNIQUE,
    game_slug VARCHAR(64) NOT NULL,
    player_id UUID NOT NULL REFERENCES platform_users(id) ON DELETE CASCADE,
    status VARCHAR(32) NOT NULL DEFAULT 'ISSUED',
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    consumed_at TIMESTAMPTZ
);

CREATE INDEX idx_launch_tickets_lookup ON game_launch_tickets (game_slug, status, expires_at);
CREATE INDEX idx_launch_tickets_player ON game_launch_tickets (player_id, issued_at DESC);

CREATE TABLE platform_activity (
    id UUID PRIMARY KEY,
    event_id UUID NOT NULL UNIQUE,
    player_id UUID NOT NULL REFERENCES platform_users(id) ON DELETE CASCADE,
    game_slug VARCHAR(64) NOT NULL,
    match_id UUID NOT NULL,
    result VARCHAR(32) NOT NULL,
    score INTEGER NOT NULL DEFAULT 0,
    exp_gained INTEGER NOT NULL DEFAULT 0,
    occurred_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX idx_platform_activity_player ON platform_activity (player_id, occurred_at DESC);
