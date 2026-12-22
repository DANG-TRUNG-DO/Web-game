-- V11: Persist creature animation style variants (1..4 each for Idle, Attack, Hit, Death)

ALTER TABLE creature_definitions
    ADD COLUMN IF NOT EXISTS anim_idle   INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS anim_attack INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS anim_hit    INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS anim_death  INT NOT NULL DEFAULT 1;
