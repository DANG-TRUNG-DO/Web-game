-- V20: Seed 5 new 1★ Candy Striker (Size L) creatures & cards: Rowlet, Bé Mây Kẹo, Chim Bạc Hà, Chim Nắng Vàng, Swablu Nữ

INSERT INTO creature_definitions (
    code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key,
    passive_code, passive_name, passive_description, passive_spec,
    skill_code, skill_name, skill_description, skill_condition, skill_spec,
    artwork_path, model_scale_level,
    anim_idle, anim_attack, anim_hit, anim_death,
    anim_skill_ready, anim_skill_cast, anim_summon, anim_buff,
    is_custom
) VALUES
    ('custom_candy_rowlet_unit', 'Rowlet', 'KẸO', 34, 18, 3, 'THƯỜNG', 'img_custom_candy_rowlet', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/rowlet_x.png', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_cloudy_unit', 'Bé Mây Kẹo', 'KẸO', 32, 20, 2, 'THƯỜNG', 'img_custom_candy_cloudy', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/cloudy_x.png', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_mintbird_unit', 'Chim Bạc Hà', 'KẸO', 30, 18, 4, 'THƯỜNG', 'img_custom_candy_mintbird', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/mintbird_x.png', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sunbird_unit', 'Chim Nắng Vàng', 'KẸO', 28, 20, 3, 'THƯỜNG', 'img_custom_candy_sunbird', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/sunbird_x.png', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_swablu_female_unit', 'Swablu Nữ', 'KẸO', 31, 19, 3, 'THƯỜNG', 'img_custom_candy_swablu_female', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/swablu_female_x.png', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE)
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
    ('custom_candy_rowlet', 'Rowlet', 'CREATURE', 0, 18, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_rowlet_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_rowlet', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/rowlet.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_cloudy', 'Bé Mây Kẹo', 'CREATURE', 0, 20, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_cloudy_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_cloudy', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/cloudy.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_mintbird', 'Chim Bạc Hà', 'CREATURE', 0, 18, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_mintbird_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_mintbird', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/mintbird.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sunbird', 'Chim Nắng Vàng', 'CREATURE', 0, 20, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sunbird_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_sunbird', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/sunbird.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_swablu_female', 'Swablu Nữ', 'CREATURE', 0, 19, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_swablu_female_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_swablu_female', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/swablu_female.webp', 'Đặt lên Land trống.', TRUE)
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name,
    card_type = EXCLUDED.card_type,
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
WHERE c.code IN (
    'custom_candy_rowlet',
    'custom_candy_cloudy',
    'custom_candy_mintbird',
    'custom_candy_sunbird',
    'custom_candy_swablu_female'
)
  AND NOT EXISTS (
      SELECT 1 FROM player_cards pc
      WHERE pc.player_id = p.player_id AND pc.card_code = c.code
  );

INSERT INTO player_creatures (id, player_id, creature_code, level)
SELECT gen_random_uuid(), p.player_id, cr.code, 1
FROM player_progression p
CROSS JOIN creature_definitions cr
WHERE cr.code IN (
    'custom_candy_rowlet_unit',
    'custom_candy_cloudy_unit',
    'custom_candy_mintbird_unit',
    'custom_candy_sunbird_unit',
    'custom_candy_swablu_female_unit'
)
  AND NOT EXISTS (
      SELECT 1 FROM player_creatures pcr
      WHERE pcr.player_id = p.player_id AND pcr.creature_code = cr.code
  );
