-- V15: Retire virtual shield (Khiên ảo) from catalog cards & creatures.
-- Converts shield grants to max_hp / heal bonuses and removes HAS_SHIELD condition.

UPDATE creature_definitions
SET passive_description = 'Khi đặt xuống tăng +8 HP tối đa và miễn nhiễm Thiêu Đốt.',
    skill_description = 'Tăng +4 ATK trong lượt này.',
    skill_condition = 'ALWAYS'
WHERE code = 'corn_knight';

UPDATE card_definitions
SET description = 'Đặt lên Land trống. Nội tại: +8 HP tối đa, kháng Thiêu Đốt.'
WHERE code = 'mon_corn_knight';

UPDATE card_definitions
SET name = 'Sinh Lực Vỏ Cây',
    description = 'Tăng +10 HP tối đa (và hồi 10 HP) cho 1 đồng minh trên Land.',
    effect_json = '{"target":"SINGLE_ALLY","max_hp_buff":10}'::jsonb
WHERE code = 'buf_bark_shield';

UPDATE card_definitions
SET description = 'Hồi 12 HP cho TẤT CẢ đồng minh.',
    effect_json = '{"target":"ALL_ALLIES","heal":12}'::jsonb
WHERE code = 'buf_team_bloom';

-- Normalize any custom spell cards that still carry "shield" in effect_json
UPDATE card_definitions
SET effect_json = (effect_json - 'shield') || jsonb_build_object(
        'max_hp_buff',
        COALESCE((effect_json->>'max_hp_buff')::int, 0) + COALESCE((effect_json->>'shield')::int, 0)
    )
WHERE effect_json ? 'shield';

-- Normalize any custom creature skill_spec / passive_spec carrying shieldValue
UPDATE creature_definitions
SET skill_spec = (skill_spec - 'shieldValue') || jsonb_build_object(
        'maxHpValue',
        COALESCE((skill_spec->>'maxHpValue')::int, 0) + COALESCE((skill_spec->>'shieldValue')::int, 0)
    )
WHERE skill_spec ? 'shieldValue';

UPDATE creature_definitions
SET passive_spec = (passive_spec - 'shieldValue') || jsonb_build_object(
        'maxHpValue',
        COALESCE((passive_spec->>'maxHpValue')::int, 0) + COALESCE((passive_spec->>'shieldValue')::int, 0)
    )
WHERE passive_spec ? 'shieldValue';

UPDATE creature_definitions
SET skill_condition = 'ALWAYS'
WHERE skill_condition = 'HAS_SHIELD';
