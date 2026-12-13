-- V5: Sync local custom cards & updated starter creature/card artwork/stats into Card War DB

-- 1. Insert 3 Admin/Custom Creatures from local catalog
INSERT INTO creature_definitions (
    code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key,
    passive_code, passive_name, passive_description,
    skill_code, skill_name, skill_description, skill_condition,
    artwork_path, is_custom
) VALUES
    (
        'custom_card_01_unit', 'Golem', 'NGÔ', 20, 10, 10, 'THƯỜNG', 'img_custom_card_01',
        'TOUGH_HUSK', 'Vỏ Giáp Cứng', 'Khi đặt xuống nhận 8 Giáp và kháng Thiêu Đốt.',
        'SHIELD_BASH', 'Khiên Húc', 'Chuyển Giáp thành +4 ATK trong lượt.', 'ALWAYS',
        'res://assets/art/custom_art/custom_card_01_model.png', TRUE
    ),
    (
        'custom_card_02_unit', 'Slime', 'ĐỒNG BẰNG', 10, 10, 2, 'THƯỜNG', 'custom_card_02',
        'VENOM_SKIN', 'Da Độc', 'Kháng Độc; kẻ đánh trực diện bị Trúng Độc (3 ST, 2 lượt).',
        'TOXIC_SPIT', 'Phun Độc', 'Gây 6 ST xuyên giáp & Độc lên địch đối diện.', 'LOW_HP_70',
        'res://assets/art/custom_art/custom_card_01_clean.png', TRUE
    ),
    (
        'custom_mon_179715761870_unit', 'Wood monster', 'ĐỒNG BẰNG', 40, 10, 2, 'THƯỜNG', 'custom_mon_179715761870',
        'TOUGH_HUSK', 'Vỏ Giáp Cứng', 'Khi đặt xuống nhận 8 Giáp và kháng Thiêu Đốt.',
        'SHIELD_BASH', 'Khiên Húc', 'Chuyển Giáp thành +4 ATK trong lượt.', 'ALWAYS',
        'res://assets/art/custom_art/mdl_972845_model.png', TRUE
    )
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
    skill_code = EXCLUDED.skill_code,
    skill_name = EXCLUDED.skill_name,
    skill_description = EXCLUDED.skill_description,
    skill_condition = EXCLUDED.skill_condition,
    artwork_path = EXCLUDED.artwork_path,
    is_custom = TRUE;

-- 2. Insert 3 Admin/Custom Cards from local catalog
INSERT INTO card_definitions (
    code, name, card_type, energy_cost, power, effect_json, rarity, artwork_key, artwork_path, description, is_custom
) VALUES
    (
        'custom_card_01', 'Golem', 'CREATURE', 0, 10,
        '{"target":"EMPTY_LAND","creatureCode":"custom_card_01_unit"}'::jsonb,
        'THƯỜNG', 'custom_card_01', 'res://assets/art/custom_art/card_3438220.jpg',
        'Đặt lên Land trống. Nội tại [Vỏ Giáp Cứng]: Khi đặt xuống nhận 8 Giáp và kháng Thiêu Đốt.',
        TRUE
    ),
    (
        'custom_card_02', 'Slime', 'CREATURE', 0, 10,
        '{"target":"EMPTY_LAND","creatureCode":"custom_card_02_unit"}'::jsonb,
        'THƯỜNG', 'custom_card_02', 'res://assets/art/custom_art/custom_card_01_clean.png',
        'Đặt lên Land trống. Nội tại [Vỏ Giáp Cứng]: Khi đặt xuống nhận 8 Giáp và kháng Thiêu Đốt.',
        TRUE
    ),
    (
        'custom_mon_179715761870', 'Wood monster', 'CREATURE', 0, 10,
        '{"target":"EMPTY_LAND","creatureCode":"custom_mon_179715761870_unit"}'::jsonb,
        'THƯỜNG', 'custom_mon_179715761870', '',
        'Đặt lên Land trống. Nội tại [Vỏ Giáp Cứng]: Khi đặt xuống nhận 8 Giáp và kháng Thiêu Đốt.',
        TRUE
    )
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name,
    power = EXCLUDED.power,
    effect_json = EXCLUDED.effect_json,
    rarity = EXCLUDED.rarity,
    artwork_key = EXCLUDED.artwork_key,
    artwork_path = EXCLUDED.artwork_path,
    description = EXCLUDED.description,
    is_custom = TRUE,
    updated_at = NOW();

-- 3. Update customized artwork/names for existing starter creatures & cards
UPDATE creature_definitions SET
    name = 'Ếch Đầm Lầy', faction = 'ĐẦM LẦY', base_hp = 40, base_atk = 8, base_def = 2,
    rarity = 'THƯỜNG', sprite_key = 'img_mon_swamp_toad',
    passive_code = 'VENOM_SKIN', passive_name = 'Da Độc',
    passive_description = 'Khi đặt xuống kháng Độc; kẻ tấn công trực diện sẽ bị Trúng Độc (3 ST, 2 lượt).',
    skill_code = 'TOXIC_SPIT', skill_name = 'Phun Độc',
    skill_description = 'Khi HP dưới 70%: Gây 6 ST xuyên giáp và Độc lên quái vật đối diện.',
    skill_condition = 'LOW_HP_70',
    artwork_path = 'res://assets/art/custom_art/mon_swamp_toad_model.png'
WHERE code = 'swamp_toad';

UPDATE creature_definitions SET
    name = 'Hỏa Long', faction = 'LỬA', base_hp = 48, base_atk = 13, base_def = 2,
    rarity = 'SỬ THI', sprite_key = 'img_mon_flame_drake',
    passive_code = 'PYRO_SCALE', passive_name = 'Vảy Rồng Lửa',
    passive_description = 'Khi đặt xuống tăng +3 ATK, +2 DEF và miễn nhiễm mọi hiệu ứng bất lợi.',
    skill_code = 'DRAGON_ROAR', skill_name = 'Long Hống',
    skill_description = 'Dùng 1 lần mỗi trận: Tăng +5 ATK vĩnh viễn và gây 6 ST lên toàn bộ quái địch.',
    skill_condition = 'ONCE_PER_MATCH',
    artwork_path = 'res://assets/art/custom_art/mon_flame_drake_model.png'
WHERE code = 'flame_drake';

UPDATE creature_definitions SET
    name = 'Cún Cỏ Ba Lá', faction = 'ĐỒNG BẰNG', base_hp = 36, base_atk = 9, base_def = 2,
    rarity = 'THƯỜNG', sprite_key = 'img_mon_plains_pup',
    passive_code = 'PACK_SPIRIT', passive_name = 'Tinh Thần Bầy Đàn',
    passive_description = 'Khi đặt xuống hồi 4 HP cho bản thân và +2 ATK cho đồng minh ở Land bên cạnh.',
    skill_code = 'HOWL_HEAL', skill_name = 'Tiếng Hú Hồi Phục',
    skill_description = 'Cần có ít nhất 1 đồng minh khác trên sân: Hồi 6 HP cho toàn bộ đồng minh.',
    skill_condition = 'NEED_ALLY',
    artwork_path = 'res://assets/art/custom_art/mon_plains_pup_model.png'
WHERE code = 'plains_pup';

UPDATE creature_definitions SET
    name = 'Lửa chùa', faction = 'LỬA', base_hp = 32, base_atk = 12, base_def = 1,
    rarity = 'THƯỜNG', sprite_key = 'img_mon_flame_imp',
    passive_code = 'BLAZING_AURA', passive_name = 'Hào Quang Lửa',
    passive_description = 'Khi đặt xuống nhận +2 ATK và kháng hiệu ứng Độc.',
    skill_code = 'EMBER_SPARK', skill_name = 'Tia Lửa Đốt',
    skill_description = 'Hồi chiêu 2 lượt: Gây Thiêu Đốt (4 ST/lượt, 2 lượt) lên quái vật đối diện.',
    skill_condition = 'NEED_OPPOSITE_ENEMY',
    artwork_path = 'res://assets/art/custom_art/mon_flame_imp_model.png'
WHERE code = 'flame_imp';

UPDATE card_definitions SET
    name = 'Ếch Đầm Lầy', rarity = 'THƯỜNG', artwork_path = 'res://assets/art/custom_art/card_2570531.webp',
    updated_at = NOW()
WHERE code = 'mon_swamp_toad';

UPDATE card_definitions SET
    name = 'Hỏa Long', rarity = 'SỬ THI', artwork_path = 'res://assets/art/custom_art/card_3082968.jpg',
    updated_at = NOW()
WHERE code = 'mon_flame_drake';

UPDATE card_definitions SET
    name = 'Cún Cỏ Ba Lá', rarity = 'THƯỜNG', artwork_path = 'res://assets/art/custom_art/card_322962.jpg',
    updated_at = NOW()
WHERE code = 'mon_plains_pup';

UPDATE card_definitions SET
    name = 'Lửa chùa', rarity = 'THƯỜNG', artwork_path = 'res://assets/art/custom_art/card_782884.jpg',
    updated_at = NOW()
WHERE code = 'mon_flame_imp';
