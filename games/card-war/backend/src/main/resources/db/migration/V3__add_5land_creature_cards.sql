-- V3: Add 5 Creature Cards (mon_*) for 5-Land gameplay & grant copies to existing players

INSERT INTO card_definitions (code, name, card_type, energy_cost, power, effect_json, rarity, artwork_key, description) VALUES
    ('mon_corn_knight', 'Hiệp Sĩ Bắp',   'CREATURE', 0, 10, '{"target":"EMPTY_LAND","creatureCode":"corn_knight"}'::jsonb, 'RARE',   'mon_corn_knight', 'Đặt lên Land trống. Nội tại: +8 Giáp, kháng Thiêu Đốt.'),
    ('mon_flame_imp',   'Tiểu Quỷ Lửa',  'CREATURE', 0, 12, '{"target":"EMPTY_LAND","creatureCode":"flame_imp"}'::jsonb,   'COMMON', 'mon_flame_imp',   'Đặt lên Land trống. Nội tại: +2 ATK, kháng Độc.'),
    ('mon_swamp_toad',  'Ếch Đầm Lầy',   'CREATURE', 0,  8, '{"target":"EMPTY_LAND","creatureCode":"swamp_toad"}'::jsonb,  'COMMON', 'mon_swamp_toad',  'Đặt lên Land trống. Nội tại: Phản Độc khi bị đánh.'),
    ('mon_plains_pup',  'Cún Cỏ Ba Lá',  'CREATURE', 0,  9, '{"target":"EMPTY_LAND","creatureCode":"plains_pup"}'::jsonb,  'COMMON', 'mon_plains_pup',  'Đặt lên Land trống. Nội tại: +2 ATK cho Land kề bên.'),
    ('mon_flame_drake', 'Hỏa Long',      'CREATURE', 0, 13, '{"target":"EMPTY_LAND","creatureCode":"flame_drake"}'::jsonb, 'EPIC',   'mon_flame_drake', 'Đặt lên Land trống. Nội tại: +3 ATK, +2 DEF, miễn nhiễm hiệu ứng.')
ON CONFLICT (code) DO NOTHING;

-- Grant 3 copies of each creature card to any already-provisioned players
INSERT INTO player_cards (id, player_id, card_code, quantity)
SELECT
    (md5(p.player_id::text || ':' || c.code))::uuid,
    p.player_id,
    c.code,
    3
FROM player_progression p
CROSS JOIN card_definitions c
WHERE c.code IN ('mon_corn_knight', 'mon_flame_imp', 'mon_swamp_toad', 'mon_plains_pup', 'mon_flame_drake')
ON CONFLICT (player_id, card_code) DO NOTHING;
