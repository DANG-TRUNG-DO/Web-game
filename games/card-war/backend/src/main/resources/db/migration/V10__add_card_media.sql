-- V10: Persistent media storage for Admin-uploaded card & creature artwork synced across all players

CREATE TABLE IF NOT EXISTS card_media (
    id           VARCHAR(64) PRIMARY KEY,
    content_type VARCHAR(64) NOT NULL,
    data         BYTEA       NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
