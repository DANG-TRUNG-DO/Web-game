-- V13: Persist summon and buff animation style variants (1..6)

ALTER TABLE creature_definitions
    ADD COLUMN IF NOT EXISTS anim_summon INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS anim_buff   INT NOT NULL DEFAULT 1;
