-- V1: Card War Domain Schema (PostgreSQL 16)

CREATE TABLE creature_definitions (
    id                  BIGSERIAL PRIMARY KEY,
    code                VARCHAR(64) NOT NULL UNIQUE,
    name                VARCHAR(100) NOT NULL,
    faction             VARCHAR(32) NOT NULL,
    base_hp             INT NOT NULL CHECK (base_hp > 0),
    base_atk            INT NOT NULL CHECK (base_atk >= 0),
    base_def            INT NOT NULL CHECK (base_def >= 0),
    rarity              VARCHAR(24) NOT NULL,
    sprite_key          VARCHAR(64) NOT NULL,
    passive_code        VARCHAR(64) NOT NULL DEFAULT '',
    passive_description VARCHAR(255) NOT NULL DEFAULT ''
);

CREATE TABLE card_definitions (
    id          BIGSERIAL PRIMARY KEY,
    code        VARCHAR(64) NOT NULL UNIQUE,
    name        VARCHAR(100) NOT NULL,
    card_type   VARCHAR(24) NOT NULL,
    energy_cost INT NOT NULL CHECK (energy_cost >= 0),
    power       INT NOT NULL CHECK (power >= 0),
    effect_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    rarity      VARCHAR(24) NOT NULL,
    artwork_key VARCHAR(64) NOT NULL,
    description VARCHAR(255) NOT NULL DEFAULT ''
);

CREATE TABLE stage_definitions (
    id              BIGSERIAL PRIMARY KEY,
    code            VARCHAR(64) NOT NULL UNIQUE,
    name            VARCHAR(100) NOT NULL,
    difficulty      VARCHAR(24) NOT NULL,
    subtitle        VARCHAR(255) NOT NULL DEFAULT '',
    enemy_creatures JSONB NOT NULL,
    enemy_deck      JSONB NOT NULL,
    reward_exp      INT NOT NULL CHECK (reward_exp >= 0),
    reward_gold     INT NOT NULL CHECK (reward_gold >= 0)
);

CREATE TABLE player_progression (
    player_id    UUID PRIMARY KEY,
    display_name VARCHAR(100) NOT NULL,
    level        INT NOT NULL DEFAULT 1 CHECK (level >= 1),
    exp          INT NOT NULL DEFAULT 0 CHECK (exp >= 0),
    gold         INT NOT NULL DEFAULT 0 CHECK (gold >= 0),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE player_creatures (
    id            UUID PRIMARY KEY,
    player_id     UUID NOT NULL REFERENCES player_progression(player_id) ON DELETE CASCADE,
    creature_code VARCHAR(64) NOT NULL REFERENCES creature_definitions(code),
    level         INT NOT NULL DEFAULT 1 CHECK (level >= 1),
    unlocked_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_player_creature UNIQUE (player_id, creature_code)
);

CREATE TABLE player_cards (
    id        UUID PRIMARY KEY,
    player_id UUID NOT NULL REFERENCES player_progression(player_id) ON DELETE CASCADE,
    card_code VARCHAR(64) NOT NULL REFERENCES card_definitions(code),
    quantity  INT NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_player_card UNIQUE (player_id, card_code)
);

CREATE TABLE player_decks (
    id             UUID PRIMARY KEY,
    player_id      UUID NOT NULL REFERENCES player_progression(player_id) ON DELETE CASCADE,
    name           VARCHAR(80) NOT NULL,
    creature_codes JSONB NOT NULL,
    card_codes     JSONB NOT NULL,
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    version        BIGINT NOT NULL DEFAULT 0,
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_player_decks_player_id ON player_decks(player_id);

CREATE TABLE battle_history (
    id               UUID PRIMARY KEY,
    idempotency_key  UUID NOT NULL UNIQUE,
    player_id        UUID NOT NULL REFERENCES player_progression(player_id) ON DELETE CASCADE,
    stage_code       VARCHAR(64) NOT NULL REFERENCES stage_definitions(code),
    deck_id          UUID NOT NULL,
    result           VARCHAR(16) NOT NULL CHECK (result IN ('WIN', 'LOSS')),
    score            INT NOT NULL DEFAULT 0,
    exp_gained       INT NOT NULL DEFAULT 0,
    gold_gained      INT NOT NULL DEFAULT 0,
    duration_seconds INT NOT NULL CHECK (duration_seconds >= 1),
    played_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_battle_history_player_played_at ON battle_history(player_id, played_at DESC, id DESC);
