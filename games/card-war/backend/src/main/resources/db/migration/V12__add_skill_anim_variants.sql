-- V12: Persist skill ready (reload) and skill cast animation style variants (1..3)

ALTER TABLE creature_definitions
    ADD COLUMN IF NOT EXISTS anim_skill_ready INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS anim_skill_cast  INT NOT NULL DEFAULT 1;
