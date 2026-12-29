-- V21: Seed Golden Swablu (1★ Candy Striker, Size L, no skill/passive) into cardwar_db

INSERT INTO creature_definitions (
    code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key,
    passive_code, passive_name, passive_description, passive_spec,
    skill_code, skill_name, skill_description, skill_condition, skill_spec,
    artwork_path, model_scale_level,
    anim_idle, anim_attack, anim_hit, anim_death,
    anim_skill_ready, anim_skill_cast, anim_summon, anim_buff,
    is_custom
) VALUES
    ('custom_candy_goldenswablu_unit', 'Golden Swablu', 'KẸO', 31, 19, 3, 'THƯỜNG', 'img_custom_candy_goldenswablu', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/goldenswablu_x.png', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE)
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name,
    faction = EXCLUDED.faction,
    base_hp = EXCLUDED.base_hp,
    base_atk = EXCLUDED.base_atk,
    base_def = EXCLUDED.base_def,
    rarity = EXCLUDED.rarity,
    sprite_key = EXCLUDED.sprite_key,
    passive_code = EXCLUDED.passive_code,
    passive_name = EXCLUDED.passive_name,
    passive_description = EXCLUDED.passive_description,
    passive_spec = EXCLUDED.passive_spec,
    skill_code = EXCLUDED.skill_code,
    skill_name = EXCLUDED.skill_name,
    skill_description = EXCLUDED.skill_description,
    skill_condition = EXCLUDED.skill_condition,
    skill_spec = EXCLUDED.skill_spec,
    artwork_path = EXCLUDED.artwork_path,
    model_scale_level = EXCLUDED.model_scale_level,
    anim_idle = EXCLUDED.anim_idle,
    anim_attack = EXCLUDED.anim_attack,
    anim_hit = EXCLUDED.anim_hit,
    anim_death = EXCLUDED.anim_death,
    anim_skill_ready = EXCLUDED.anim_skill_ready,
    anim_skill_cast = EXCLUDED.anim_skill_cast,
    anim_summon = EXCLUDED.anim_summon,
    anim_buff = EXCLUDED.anim_buff,
    is_custom = TRUE;

INSERT INTO card_definitions (
    code, name, card_type, energy_cost, power, effect_json, rarity, artwork_key, artwork_path, description, is_custom
) VALUES
    ('custom_candy_goldenswablu', 'Golden Swablu', 'CREATURE', 0, 19, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_goldenswablu_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_goldenswablu', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/goldenswablu.jpg', 'Đặt lên Land trống.', TRUE)
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name,
    card_type = EXCLUDED.card_type,
    energy_cost = EXCLUDED.energy_cost,
    power = EXCLUDED.power,
    effect_json = EXCLUDED.effect_json,
    rarity = EXCLUDED.rarity,
    artwork_key = EXCLUDED.artwork_key,
    artwork_path = EXCLUDED.artwork_path,
    description = EXCLUDED.description,
    is_custom = TRUE,
    updated_at = NOW();

INSERT INTO player_cards (id, player_id, card_code, quantity)
SELECT gen_random_uuid(), p.player_id, c.code, 3
FROM player_progression p
CROSS JOIN card_definitions c
WHERE c.code = 'custom_candy_goldenswablu'
  AND NOT EXISTS (
      SELECT 1 FROM player_cards pc
      WHERE pc.player_id = p.player_id AND pc.card_code = c.code
  );

INSERT INTO player_creatures (id, player_id, creature_code, level)
SELECT gen_random_uuid(), p.player_id, cr.code, 1
FROM player_progression p
CROSS JOIN creature_definitions cr
WHERE cr.code = 'custom_candy_goldenswablu_unit'
  AND NOT EXISTS (
      SELECT 1 FROM player_creatures pcr
      WHERE pcr.player_id = p.player_id AND pcr.creature_code = cr.code
  );
