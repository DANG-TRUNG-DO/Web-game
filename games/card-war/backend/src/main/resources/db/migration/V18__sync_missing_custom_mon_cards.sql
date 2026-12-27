-- V18: Sync 6 custom_mon creature cards (originally created locally) into cardwar_db for all players

INSERT INTO creature_definitions (
    code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key,
    passive_code, passive_name, passive_description, passive_spec,
    skill_code, skill_name, skill_description, skill_condition, skill_spec,
    artwork_path, model_scale_level,
    anim_idle, anim_attack, anim_hit, anim_death,
    anim_skill_ready, anim_skill_cast, anim_summon, anim_buff,
    is_custom
) VALUES
    ('custom_mon_179820748403_unit', 'Dơi Một Mắt Waffle', 'ĐỒNG BẰNG', 50, 18, 4, 'HIẾM', 'img_custom_mon_179820748403', 'NONE', '', '', '{}'::jsonb, 'CUSTOM_SKILL', 'Đuôi trùy', 'khi HP dưới 80% kích hoạt đuôi trùy phá 3 giáp kẻ thù đối diện', 'ALWAYS', '{"armorPierce": true, "atkValue": 0, "condition": "HP_BELOW_PCT", "conditionValue": 80, "defValue": 3, "effectType": "DAMAGE_DEBUFF", "hpValue": 0, "targetMode": "OPPOSITE_ENEMY", "usageMode": "ONCE_PER_MATCH"}'::jsonb, 'res://assets/art/custom_art/custom_mon_179820748403_model.png', 5, 5, 5, 5, 5, 1, 1, 2, 2, TRUE),
    ('custom_mon_179820868405_unit', 'Bọ hung bánh quế', 'ĐỒNG BẰNG', 20, 10, 12, 'THƯỜNG', 'img_custom_mon_179820868405', 'CUSTOM_PASSIVE', 'Giáp bọ hung', 'Mỗi lần chịu đòn tăng 2 giáp', '{"atkValue": 0, "defValue": 2, "effectType": "BUFF", "hpValue": 0, "maxHpValue": 0, "targetMode": "SELF", "trigger": "ON_HIT"}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/custom_art/custom_mon_179820868405_model.png', 1, 9, 9, 4, 4, 1, 1, 1, 2, TRUE),
    ('custom_mon_179820958031_unit', 'Bướm Mứt Quế', 'ĐỒNG BẰNG', 30, 10, 5, 'THƯỜNG', 'img_custom_mon_179820958031', 'NONE', '', '', '{}'::jsonb, 'CUSTOM_SKILL', '', '', 'ALWAYS', '{"atkValue": 0, "condition": "NONE", "conditionValue": 0, "cooldown": 2, "defValue": 0, "effectType": "BUFF", "hpValue": 2, "maxHpValue": 0, "targetMode": "ADJACENT_ALLIES", "usageMode": "COOLDOWN"}'::jsonb, 'res://assets/art/custom_art/custom_mon_179820958031_model.png', 1, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_mon_179821012803_unit', 'Hiệp Sĩ Bánh Gừng', 'ĐỒNG BẰNG', 40, 14, 5, 'THƯỜNG', 'img_custom_mon_179821012803', 'NONE', '', '', '{}'::jsonb, 'CUSTOM_SKILL', '', '', 'ALWAYS', '{"charges": 1, "condition": "HP_BELOW_PCT", "conditionValue": 50, "durationMode": "HITS", "effectType": "SPELL_IMMUNE", "targetMode": "ADJACENT_ALLIES", "usageMode": "ONCE_PER_MATCH"}'::jsonb, 'res://assets/art/custom_art/custom_mon_179821012803_model.png', 6, 1, 4, 9, 1, 1, 1, 1, 1, TRUE),
    ('custom_mon_179821063352_unit', 'Sâu dóm chocolate', 'ĐỒNG BẰNG', 40, 8, 6, 'THƯỜNG', 'img_custom_mon_179821063352', 'CUSTOM_PASSIVE', '', '', '{"armorPierce": true, "atkValue": 0, "defValue": 0, "effectType": "DAMAGE_DEBUFF", "hpValue": 2, "targetMode": "OPPOSITE_ENEMY", "trigger": "ON_HIT"}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/custom_art/custom_mon_179821063352_model.png', 2, 3, 6, 9, 4, 1, 1, 1, 2, TRUE),
    ('custom_mon_179821069335_unit', 'Cảnh sát donut', 'ĐỒNG BẰNG', 15, 20, 5, 'THƯỜNG', 'img_custom_mon_179821069335', 'NONE', '', '', '{}'::jsonb, 'CUSTOM_SKILL', '', '', 'ALWAYS', '{"armorPierce": false, "atkValue": 0, "condition": "NONE", "conditionValue": 0, "defValue": 0, "effectType": "DAMAGE_DEBUFF", "hpValue": 0, "status": "STUN", "statusTurns": 1, "statusValue": 0, "targetMode": "OPPOSITE_ENEMY", "usageMode": "ONCE_PER_MATCH"}'::jsonb, 'res://assets/art/custom_art/custom_mon_179821069335_model.png', 8, 1, 2, 1, 1, 1, 1, 1, 1, TRUE)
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
    ('custom_mon_179820748403', 'Dơi Một Mắt Waffle', 'CREATURE', 0, 18, '{"target": "EMPTY_LAND", "creatureCode": "custom_mon_179820748403_unit"}'::jsonb, 'HIẾM', 'custom_mon_179820748403', 'res://assets/art/custom_art/custom_mon_179820748403_card.png', 'Đặt lên Land trống.', TRUE),
    ('custom_mon_179820868405', 'Bọ hung bánh quế', 'CREATURE', 0, 10, '{"target": "EMPTY_LAND", "creatureCode": "custom_mon_179820868405_unit"}'::jsonb, 'THƯỜNG', 'custom_mon_179820868405', 'res://assets/art/custom_art/custom_mon_179820868405_card.png', 'Đặt lên Land trống.', TRUE),
    ('custom_mon_179820958031', 'Bướm Mứt Quế', 'CREATURE', 0, 10, '{"target": "EMPTY_LAND", "creatureCode": "custom_mon_179820958031_unit"}'::jsonb, 'THƯỜNG', 'custom_mon_179820958031', 'res://assets/art/custom_art/custom_mon_179820958031_card.png', 'Kĩ năng: Buff 2 HP 2 lá bên cạnh', TRUE),
    ('custom_mon_179821012803', 'Hiệp Sĩ Bánh Gừng', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_mon_179821012803_unit"}'::jsonb, 'THƯỜNG', 'custom_mon_179821012803', 'res://assets/art/custom_art/custom_mon_179821012803_card.png', 'Kĩ năng: HP dưới 50% có thể kích hoạt khiên để đỡ đòn 1 lần', TRUE),
    ('custom_mon_179821063352', 'Sâu dóm chocolate', 'CREATURE', 0, 8, '{"target": "EMPTY_LAND", "creatureCode": "custom_mon_179821063352_unit"}'::jsonb, 'THƯỜNG', 'custom_mon_179821063352', 'res://assets/art/custom_art/custom_mon_179821063352_card.png', 'Nội tại: Khi bị tấn công phản lại 2 sát thương chuẩn', TRUE),
    ('custom_mon_179821069335', 'Cảnh sát donut', 'CREATURE', 0, 20, '{"target": "EMPTY_LAND", "creatureCode": "custom_mon_179821069335_unit"}'::jsonb, 'THƯỜNG', 'custom_mon_179821069335', 'res://assets/art/custom_art/custom_mon_179821069335_card.png', 'Kĩ năng: Công an đánh dân, gây choáng (STUN) cho lá đối diện trong 1 lượt', TRUE)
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
    is_custom = TRUE;
