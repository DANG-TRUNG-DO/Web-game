-- V8: Add optimistic locking version column to player_progression

ALTER TABLE player_progression
    ADD COLUMN version BIGINT NOT NULL DEFAULT 0;
