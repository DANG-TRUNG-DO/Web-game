-- V17: Seed 46 Candy (KẸO) custom creatures & cards from candy_creature/formatted

INSERT INTO creature_definitions (
    code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key,
    passive_code, passive_name, passive_description, passive_spec,
    skill_code, skill_name, skill_description, skill_condition, skill_spec,
    artwork_path, model_scale_level,
    anim_idle, anim_attack, anim_hit, anim_death,
    anim_skill_ready, anim_skill_cast, anim_summon, anim_buff,
    is_custom
) VALUES
    ('custom_candy_tree_unit', 'Cây Kẹo', 'KẸO', 32, 19, 2, 'THƯỜNG', 'img_custom_candy_tree', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/tree_x.png', 14, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_wall_unit', 'Tường Bánh', 'KẸO', 40, 5, 11, 'THƯỜNG', 'img_custom_candy_wall', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/wall_x.png', 13, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_calongden_unit', 'Cá Lồng Đèn', 'KẸO', 44, 14, 4, 'THƯỜNG', 'img_custom_candy_calongden', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/calongden_x.webp', 10, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_chimxanh_unit', 'Chim Xanh', 'KẸO', 76, 6, 1, 'THƯỜNG', 'img_custom_candy_chimxanh', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/chimxanh_x.webp', 9, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_cuu_unit', 'Cừu Kẹo Bông', 'KẸO', 59, 9, 3, 'THƯỜNG', 'img_custom_candy_cuu', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/cuu_x.png', 7, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_demon_unit', 'Tiểu Quỷ Kẹo', 'KẸO', 18, 27, 0, 'THƯỜNG', 'img_custom_candy_demon', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/demon_x.png', 8, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_gau_banh_unit', 'Gấu Bánh', 'KẸO', 63, 8, 4, 'THƯỜNG', 'img_custom_candy_gau_banh', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/gau_banh_x.png', 9, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_gentleman_unit', 'Quý Ông Kẹo', 'KẸO', 38, 7, 11, 'THƯỜNG', 'img_custom_candy_gentleman', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/gentleman_x.png', 6, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_horse_unit', 'Ngựa Kẹo', 'KẸO', 45, 14, 4, 'THƯỜNG', 'img_custom_candy_horse', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/horse_x.png', 10, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_nhim_unit', 'Nhím Kẹo', 'KẸO', 24, 3, 17, 'THƯỜNG', 'img_custom_candy_nhim', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/nhim_x.png', 10, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_nongdan_unit', 'Nông Dân Kẹo', 'KẸO', 77, 4, 2, 'THƯỜNG', 'img_custom_candy_nongdan', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/nongdan_x.png', 6, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_phuong_hoang_unit', 'Phượng Hoàng Kẹo', 'KẸO', 49, 12, 4, 'THƯỜNG', 'img_custom_candy_phuong_hoang', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/phuong_hoang_x.png', 8, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_rua_kem_unit', 'Rùa Kem', 'KẸO', 38, 9, 7, 'THƯỜNG', 'img_custom_candy_rua_kem', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/rua_kem_x.png', 6, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sen_unit', 'Ốc Sên Kẹo', 'KẸO', 40, 8, 7, 'THƯỜNG', 'img_custom_candy_sen', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/sen_x.png', 7, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_tho_ren_unit', 'Thợ Rèn Kẹo', 'KẸO', 43, 6, 9, 'THƯỜNG', 'img_custom_candy_tho_ren', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/tho_ren_x.png', 8, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_vetkeodeo_unit', 'Vẹt Kẹo Dẻo', 'KẸO', 44, 14, 3, 'THƯỜNG', 'img_custom_candy_vetkeodeo', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/vetkeodeo_x.webp', 10, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_xelan_unit', 'Xe Lăn Kẹo', 'KẸO', 80, 6, 0, 'THƯỜNG', 'img_custom_candy_xelan', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/xelan_x.webp', 8, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_dragonfly_unit', 'Chuồn Chuồn Kẹo', 'KẸO', 44, 14, 4, 'THƯỜNG', 'img_custom_candy_dragonfly', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/S_size/dragonfly_x.png', 4, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_mantis_unit', 'Bọ Ngựa Kẹo', 'KẸO', 43, 5, 10, 'THƯỜNG', 'img_custom_candy_mantis', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/S_size/mantis_x.png', 5, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_red_worm_unit', 'Sâu Đỏ Kẹo', 'KẸO', 34, 18, 3, 'THƯỜNG', 'img_custom_candy_red_worm', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/1star/S_size/red_worm_x.png', 3, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_gau_tuyet_unit', 'Gấu Tuyết Kem', 'KẸO', 53, 17, 4, 'HIẾM', 'img_custom_candy_gau_tuyet', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/gau_tuyet_x.png', 13, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_lion_unit', 'Sư Tử Kẹo', 'KẸO', 22, 30, 1, 'HIẾM', 'img_custom_candy_lion', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/lion_x.png', 11, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_maybankeo_unit', 'Máy Bắn Kẹo', 'KẸO', 38, 21, 4, 'HIẾM', 'img_custom_candy_maybankeo', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/maybankeo_x.png', 11, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_pegasus_unit', 'Thiên Mã Kẹo', 'KẸO', 40, 22, 3, 'HIẾM', 'img_custom_candy_pegasus', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/pegasus_x.webp', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_rhino_unit', 'Tê Giác Kẹo', 'KẸO', 51, 14, 6, 'HIẾM', 'img_custom_candy_rhino', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/rhino_x.png', 11, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_rong_unit', 'Rồng Kẹo', 'KẸO', 48, 11, 7, 'HIẾM', 'img_custom_candy_rong', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/rong_x.png', 13, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sillypegasus_unit', 'Thiên Mã Ngố', 'KẸO', 76, 11, 3, 'HIẾM', 'img_custom_candy_sillypegasus', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/sillypegasus_x.webp', 15, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_camapkem_unit', 'Cá Mập Kem', 'KẸO', 52, 13, 7, 'HIẾM', 'img_custom_candy_camapkem', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/M_size/camapkem_x.webp', 10, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_dragon_unit', 'Hỏa Long Kẹo', 'KẸO', 23, 31, 1, 'HIẾM', 'img_custom_candy_dragon', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/M_size/dragon_x.png', 9, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_whale_unit', 'Cá Voi Kẹo', 'KẸO', 22, 30, 2, 'HIẾM', 'img_custom_candy_whale', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/2star/XL_size/whale_x.png', 18, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_khunglonggai_unit', 'Khủng Long Gai', 'KẸO', 82, 12, 6, 'SỬ THI', 'img_custom_candy_khunglonggai', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/L_size/khunglonggai_x.webp', 14, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_quaivathonhop_unit', 'Quái Vật Hỗn Hợp', 'KẸO', 32, 5, 23, 'SỬ THI', 'img_custom_candy_quaivathonhop', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/L_size/quaivathonhop_x.webp', 14, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sillyhydra_unit', 'Thủy Quái Ngố', 'KẸO', 26, 35, 2, 'SỬ THI', 'img_custom_candy_sillyhydra', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/L_size/sillyhydra_x.webp', 12, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_cavoikem_unit', 'Cá Voi Kem', 'KẸO', 86, 9, 6, 'SỬ THI', 'img_custom_candy_cavoikem', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/cavoikem_x.webp', 18, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_elephant_unit', 'Voi Kẹo', 'KẸO', 28, 36, 1, 'SỬ THI', 'img_custom_candy_elephant', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/elephant_x.png', 16, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_griffin_unit', 'Điểu Sư Kẹo', 'KẸO', 32, 5, 24, 'SỬ THI', 'img_custom_candy_griffin', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/griffin_x.png', 16, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_hydra_unit', 'Thủy Quái Kẹo', 'KẸO', 87, 10, 6, 'SỬ THI', 'img_custom_candy_hydra', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/hydra_x.png', 17, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_rua_ca_sau_unit', 'Rùa Cá Sấu', 'KẸO', 45, 28, 3, 'SỬ THI', 'img_custom_candy_rua_ca_sau', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/rua_ca_sau_x.png', 16, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_trau_unit', 'Trâu Kẹo', 'KẸO', 116, 6, 2, 'SỬ THI', 'img_custom_candy_trau', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/trau_x.png', 19, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_t_rex_unit', 'Khủng Long Bạo Chúa', 'KẸO', 70, 14, 9, 'HUYỀN THOẠI', 'img_custom_candy_t_rex', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/T-REX_x.webp', 20, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_khunglong3sung_unit', 'Khủng Long Ba Sừng', 'KẸO', 46, 7, 25, 'HUYỀN THOẠI', 'img_custom_candy_khunglong3sung', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/khunglong3sung_x.webp', 18, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_rongphuongdong_unit', 'Rồng Phương Đông', 'KẸO', 51, 29, 6, 'HUYỀN THOẠI', 'img_custom_candy_rongphuongdong', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/rongphuongdong_x.webp', 20, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sieukhonglo_unit', 'Siêu Khổng Lồ', 'KẸO', 138, 7, 1, 'HUYỀN THOẠI', 'img_custom_candy_sieukhonglo', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/sieukhonglo_x.webp', 19, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sillykhonglo_unit', 'Khổng Lồ Ngố', 'KẸO', 105, 14, 5, 'HUYỀN THOẠI', 'img_custom_candy_sillykhonglo', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/sillykhonglo_x.webp', 19, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_titanquechan_unit', 'Titan Que Chắn', 'KẸO', 69, 19, 10, 'HUYỀN THOẠI', 'img_custom_candy_titanquechan', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/titanquechan_x.webp', 16, 1, 1, 1, 1, 1, 1, 1, 1, TRUE),
    ('custom_candy_sieulinhgac_unit', 'Siêu Lính Gác', 'KẸO', 56, 38, 6, 'THẦN THOẠI', 'img_custom_candy_sieulinhgac', 'NONE', '', '', '{}'::jsonb, 'NONE', '', '', 'ALWAYS', '{}'::jsonb, 'res://assets/art/creatures/candy_creature/formatted/5star/XL_size/sieulinhgac_x.webp', 19, 1, 1, 1, 1, 1, 1, 1, 1, TRUE)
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
    ('custom_candy_tree', 'Cây Kẹo', 'CREATURE', 0, 19, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_tree_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_tree', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/tree.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_wall', 'Tường Bánh', 'CREATURE', 0, 5, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_wall_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_wall', 'res://assets/art/creatures/candy_creature/formatted/1star/L_size/wall.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_calongden', 'Cá Lồng Đèn', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_calongden_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_calongden', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/calongden.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_chimxanh', 'Chim Xanh', 'CREATURE', 0, 6, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_chimxanh_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_chimxanh', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/chimxanh.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_cuu', 'Cừu Kẹo Bông', 'CREATURE', 0, 9, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_cuu_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_cuu', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/cuu.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_demon', 'Tiểu Quỷ Kẹo', 'CREATURE', 0, 27, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_demon_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_demon', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/demon.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_gau_banh', 'Gấu Bánh', 'CREATURE', 0, 8, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_gau_banh_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_gau_banh', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/gau_banh.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_gentleman', 'Quý Ông Kẹo', 'CREATURE', 0, 7, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_gentleman_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_gentleman', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/gentleman.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_horse', 'Ngựa Kẹo', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_horse_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_horse', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/horse.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_nhim', 'Nhím Kẹo', 'CREATURE', 0, 3, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_nhim_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_nhim', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/nhim.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_nongdan', 'Nông Dân Kẹo', 'CREATURE', 0, 4, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_nongdan_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_nongdan', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/nongdan.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_phuong_hoang', 'Phượng Hoàng Kẹo', 'CREATURE', 0, 12, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_phuong_hoang_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_phuong_hoang', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/phuong_hoang.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_rua_kem', 'Rùa Kem', 'CREATURE', 0, 9, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_rua_kem_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_rua_kem', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/rua_kem.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sen', 'Ốc Sên Kẹo', 'CREATURE', 0, 8, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sen_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_sen', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/sen.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_tho_ren', 'Thợ Rèn Kẹo', 'CREATURE', 0, 6, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_tho_ren_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_tho_ren', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/tho_ren.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_vetkeodeo', 'Vẹt Kẹo Dẻo', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_vetkeodeo_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_vetkeodeo', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/vetkeodeo.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_xelan', 'Xe Lăn Kẹo', 'CREATURE', 0, 6, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_xelan_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_xelan', 'res://assets/art/creatures/candy_creature/formatted/1star/M_size/xelan.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_dragonfly', 'Chuồn Chuồn Kẹo', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_dragonfly_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_dragonfly', 'res://assets/art/creatures/candy_creature/formatted/1star/S_size/dragonfly.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_mantis', 'Bọ Ngựa Kẹo', 'CREATURE', 0, 5, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_mantis_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_mantis', 'res://assets/art/creatures/candy_creature/formatted/1star/S_size/mantis.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_red_worm', 'Sâu Đỏ Kẹo', 'CREATURE', 0, 18, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_red_worm_unit"}'::jsonb, 'THƯỜNG', 'custom_candy_red_worm', 'res://assets/art/creatures/candy_creature/formatted/1star/S_size/red_worm.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_gau_tuyet', 'Gấu Tuyết Kem', 'CREATURE', 0, 17, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_gau_tuyet_unit"}'::jsonb, 'HIẾM', 'custom_candy_gau_tuyet', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/gau_tuyet.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_lion', 'Sư Tử Kẹo', 'CREATURE', 0, 30, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_lion_unit"}'::jsonb, 'HIẾM', 'custom_candy_lion', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/lion.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_maybankeo', 'Máy Bắn Kẹo', 'CREATURE', 0, 21, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_maybankeo_unit"}'::jsonb, 'HIẾM', 'custom_candy_maybankeo', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/maybankeo.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_pegasus', 'Thiên Mã Kẹo', 'CREATURE', 0, 22, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_pegasus_unit"}'::jsonb, 'HIẾM', 'custom_candy_pegasus', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/pegasus.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_rhino', 'Tê Giác Kẹo', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_rhino_unit"}'::jsonb, 'HIẾM', 'custom_candy_rhino', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/rhino.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_rong', 'Rồng Kẹo', 'CREATURE', 0, 11, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_rong_unit"}'::jsonb, 'HIẾM', 'custom_candy_rong', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/rong.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sillypegasus', 'Thiên Mã Ngố', 'CREATURE', 0, 11, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sillypegasus_unit"}'::jsonb, 'HIẾM', 'custom_candy_sillypegasus', 'res://assets/art/creatures/candy_creature/formatted/2star/L_size/sillypegasus.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_camapkem', 'Cá Mập Kem', 'CREATURE', 0, 13, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_camapkem_unit"}'::jsonb, 'HIẾM', 'custom_candy_camapkem', 'res://assets/art/creatures/candy_creature/formatted/2star/M_size/camapkem.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_dragon', 'Hỏa Long Kẹo', 'CREATURE', 0, 31, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_dragon_unit"}'::jsonb, 'HIẾM', 'custom_candy_dragon', 'res://assets/art/creatures/candy_creature/formatted/2star/M_size/dragon.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_whale', 'Cá Voi Kẹo', 'CREATURE', 0, 30, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_whale_unit"}'::jsonb, 'HIẾM', 'custom_candy_whale', 'res://assets/art/creatures/candy_creature/formatted/2star/XL_size/whale.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_khunglonggai', 'Khủng Long Gai', 'CREATURE', 0, 12, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_khunglonggai_unit"}'::jsonb, 'SỬ THI', 'custom_candy_khunglonggai', 'res://assets/art/creatures/candy_creature/formatted/3star/L_size/khunglonggai.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_quaivathonhop', 'Quái Vật Hỗn Hợp', 'CREATURE', 0, 5, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_quaivathonhop_unit"}'::jsonb, 'SỬ THI', 'custom_candy_quaivathonhop', 'res://assets/art/creatures/candy_creature/formatted/3star/L_size/quaivathonhop.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sillyhydra', 'Thủy Quái Ngố', 'CREATURE', 0, 35, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sillyhydra_unit"}'::jsonb, 'SỬ THI', 'custom_candy_sillyhydra', 'res://assets/art/creatures/candy_creature/formatted/3star/L_size/sillyhydra.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_cavoikem', 'Cá Voi Kem', 'CREATURE', 0, 9, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_cavoikem_unit"}'::jsonb, 'SỬ THI', 'custom_candy_cavoikem', 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/cavoikem.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_elephant', 'Voi Kẹo', 'CREATURE', 0, 36, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_elephant_unit"}'::jsonb, 'SỬ THI', 'custom_candy_elephant', 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/elephant.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_griffin', 'Điểu Sư Kẹo', 'CREATURE', 0, 5, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_griffin_unit"}'::jsonb, 'SỬ THI', 'custom_candy_griffin', 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/griffin.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_hydra', 'Thủy Quái Kẹo', 'CREATURE', 0, 10, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_hydra_unit"}'::jsonb, 'SỬ THI', 'custom_candy_hydra', 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/hydra.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_rua_ca_sau', 'Rùa Cá Sấu', 'CREATURE', 0, 28, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_rua_ca_sau_unit"}'::jsonb, 'SỬ THI', 'custom_candy_rua_ca_sau', 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/rua_ca_sau.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_trau', 'Trâu Kẹo', 'CREATURE', 0, 6, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_trau_unit"}'::jsonb, 'SỬ THI', 'custom_candy_trau', 'res://assets/art/creatures/candy_creature/formatted/3star/XL_size/trau.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_t_rex', 'Khủng Long Bạo Chúa', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_t_rex_unit"}'::jsonb, 'HUYỀN THOẠI', 'custom_candy_t_rex', 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/T-REX.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_khunglong3sung', 'Khủng Long Ba Sừng', 'CREATURE', 0, 7, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_khunglong3sung_unit"}'::jsonb, 'HUYỀN THOẠI', 'custom_candy_khunglong3sung', 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/khunglong3sung.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_rongphuongdong', 'Rồng Phương Đông', 'CREATURE', 0, 29, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_rongphuongdong_unit"}'::jsonb, 'HUYỀN THOẠI', 'custom_candy_rongphuongdong', 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/rongphuongdong.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sieukhonglo', 'Siêu Khổng Lồ', 'CREATURE', 0, 7, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sieukhonglo_unit"}'::jsonb, 'HUYỀN THOẠI', 'custom_candy_sieukhonglo', 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/sieukhonglo.png', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sillykhonglo', 'Khổng Lồ Ngố', 'CREATURE', 0, 14, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sillykhonglo_unit"}'::jsonb, 'HUYỀN THOẠI', 'custom_candy_sillykhonglo', 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/sillykhonglo.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_titanquechan', 'Titan Que Chắn', 'CREATURE', 0, 19, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_titanquechan_unit"}'::jsonb, 'HUYỀN THOẠI', 'custom_candy_titanquechan', 'res://assets/art/creatures/candy_creature/formatted/4star/XL_size/titanquechan.webp', 'Đặt lên Land trống.', TRUE),
    ('custom_candy_sieulinhgac', 'Siêu Lính Gác', 'CREATURE', 0, 38, '{"target": "EMPTY_LAND", "creatureCode": "custom_candy_sieulinhgac_unit"}'::jsonb, 'THẦN THOẠI', 'custom_candy_sieulinhgac', 'res://assets/art/creatures/candy_creature/formatted/5star/XL_size/sieulinhgac.webp', 'Đặt lên Land trống.', TRUE)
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

-- Grant newly created Candy cards & creatures to all existing players
INSERT INTO player_cards (id, player_id, card_code, quantity)
SELECT gen_random_uuid(), p.player_id, c.code, 3
FROM player_progression p
CROSS JOIN card_definitions c
WHERE c.code LIKE 'custom_candy_%'
  AND NOT EXISTS (
      SELECT 1 FROM player_cards pc
      WHERE pc.player_id = p.player_id AND pc.card_code = c.code
  );

INSERT INTO player_creatures (id, player_id, creature_code, level)
SELECT gen_random_uuid(), p.player_id, cr.code, 1
FROM player_progression p
CROSS JOIN creature_definitions cr
WHERE cr.code LIKE 'custom_candy_%_unit'
  AND NOT EXISTS (
      SELECT 1 FROM player_creatures pcr
      WHERE pcr.player_id = p.player_id AND pcr.creature_code = cr.code
  );
