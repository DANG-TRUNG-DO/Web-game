-- V9: Add creature model_scale_level (1..10) and admin-authored battlefield_maps table

ALTER TABLE creature_definitions
    ADD COLUMN IF NOT EXISTS model_scale_level INT NOT NULL DEFAULT 10;

CREATE TABLE IF NOT EXISTS battlefield_maps (
    id          BIGSERIAL PRIMARY KEY,
    code        VARCHAR(64)  NOT NULL UNIQUE,
    name        VARCHAR(100) NOT NULL,
    layout_json JSONB        NOT NULL,
    is_default  BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_battlefield_maps_default ON battlefield_maps (is_default);
