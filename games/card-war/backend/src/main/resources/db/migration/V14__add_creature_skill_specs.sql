-- V14: Add structured JSONB active skill_spec and passive_spec to creature_definitions
-- Preserves full backward compatibility with legacy skill_code / passive_code when '{}'

ALTER TABLE creature_definitions
    ADD COLUMN IF NOT EXISTS skill_spec JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS passive_spec JSONB NOT NULL DEFAULT '{}'::jsonb;
