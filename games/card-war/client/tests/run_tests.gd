extends SceneTree

## Bộ Unit Test cho Combat Engine 5-Land (không Energy, Phase State Machine, Nội tại & Kĩ năng).
## Chạy bằng:
##   Godot_v4.8-stable_win64_console.exe --headless --path games/card-war/client --script res://tests/run_tests.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== Kiểm thử Combat Engine 5-Land (Tiếng Việt) ===")

	_test_catalog_completeness()
	_test_unlimited_summon_recall_and_replace()
	_test_star_tribute_summon_rules()
	_test_phase_step_locking()
	_test_opposite_land_attack_and_hero_damage()
	_test_passive_immunity_and_adjacent_buff_recall()
	_test_active_skill_conditions_and_before_attack()
	_test_full_ai_vs_ai_5_land_match()
	_test_end_turn_immediately_on_turn_1_allows_turn_2_actions()
	_test_image_bg_remover_preserves_inner_white_eyes()
	_test_image_bg_remover_global_and_hybrid_wand()
	_test_edit_and_restore_default_cards()
	_test_card_ui_template_layout_and_stars()
	_test_card_dictionary_renders_all_card_uis()
	_test_scenes_instantiate_and_card_creator_edits_default()
	_test_card_creator_archetype_random_and_budget()
	_test_water_candy_factions_and_20_scale_levels()
	_test_skill_ready_vfx_indicators()
	_test_admin_roles_and_remote_catalog_sync()

	print("=== Kết quả: %d đạt, %d lỗi ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[LỖI] %s" % msg)


func _assert_eq(actual, expected, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("[LỖI] %s (kỳ vọng=%s, thực tế=%s)" % [msg, str(expected), str(actual)])


func _test_catalog_completeness() -> void:
	var cat := CatalogData.new()
	_assert_true(cat.creatures.size() >= 5, "Catalog có ít nhất 5 quái vật mặc định")
	_assert_true(cat.cards.size() >= 15, "Catalog có ít nhất 15 lá bài mặc định")
	_assert_eq(cat.stages.size(), 3, "Catalog có 3 màn PvE")
	_assert_eq(cat.get_default_player_deck().size(), 15, "Bộ bài mặc định có 15 lá")


func _test_unlimited_summon_recall_and_replace() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(42)
	var stage := cat.get_stage("stage_novice")
	var deck: Array[CardDef] = [
		cat.get_card("mon_flame_imp"),
		cat.get_card("mon_plains_pup"),
		cat.get_card("mon_swamp_toad"),
		cat.get_card("mon_flame_imp"),
		cat.get_card("mon_plains_pup"),
	]
	engine.start_match(stage, deck, cat.build_card_list(stage.enemy_deck))

	# Đặt cả 5 quái vật 1★ lên 5 ô Land trong cùng 1 lượt (không giới hạn số lần đặt)
	for i in range(5):
		var ok := engine.summon_creature(GameState.TEAM_PLAYER, 0, i, cat)
		_assert_true(ok, "Đặt quái vật 1★ lên Land %d thành công" % i)

	_assert_eq(engine.state.get_alive_creatures(GameState.TEAM_PLAYER).size(), 5, "Cả 5 Land đều có quái vật")
	_assert_eq(engine.state.player_deck.hand.size(), 0, "Tay không còn lá bài nào")

	# Thu hồi quái vật ở Land 2 vì chưa sang bước sau
	var recalled := engine.recall_creature(GameState.TEAM_PLAYER, 2)
	_assert_true(recalled, "Thu hồi quái vật vừa đặt ở Land 2 thành công")
	_assert_eq(engine.state.player_deck.hand.size(), 1, "Lá quái vật quay về tay")
	_assert_true(engine.state.get_creature_at(GameState.TEAM_PLAYER, 2) == null, "Land 2 trống sau thu hồi")

	# Đặt lại vào Land 0 (đang có quái vừa đặt trong lượt) -> thay thế trả lá cũ về tay
	var replaced := engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat)
	_assert_true(replaced, "Kéo thả thay thế quái vật vừa đặt ở Land 0 thành công")
	_assert_eq(engine.state.player_deck.hand.size(), 1, "Lá quái vật cũ ở Land 0 được trả về tay")


func _test_star_tribute_summon_rules() -> void:
	var cat := CatalogData.new()
	# Đăng ký thêm quái 4★ và 5★ phục vụ kiểm thử đủ 1★ → 5★
	var c4 := CreatureDef.from_dict({"code": "test_4star", "name": "Huyền Thoại 4★", "baseHp": 60, "baseAtk": 16, "baseDef": 3, "rarity": "HUYỀN THOẠI"})
	var c5 := CreatureDef.from_dict({"code": "test_5star", "name": "Thần Thoại 5★", "baseHp": 75, "baseAtk": 20, "baseDef": 4, "rarity": "THẦN THOẠI"})
	var card4 := CardDef.from_dict({"code": "mon_test_4star", "name": "Huyền Thoại 4★", "cardType": "CREATURE", "creatureCode": "test_4star", "rarity": "HUYỀN THOẠI"})
	var card5 := CardDef.from_dict({"code": "mon_test_5star", "name": "Thần Thoại 5★", "cardType": "CREATURE", "creatureCode": "test_5star", "rarity": "THẦN THOẠI"})
	cat.creatures[c4.code] = c4
	cat.creatures[c5.code] = c5
	cat.cards[card4.code] = card4
	cat.cards[card5.code] = card5

	var engine := CombatEngine.new(77)
	var stage := cat.get_stage("stage_novice")
	var deck: Array[CardDef] = [
		cat.get_card("mon_flame_imp"),   # 1★
		cat.get_card("mon_plains_pup"),  # 1★
		cat.get_card("mon_corn_knight"), # 2★
		cat.get_card("mon_flame_drake"), # 3★
		card4,                           # 4★
	]
	engine.start_match(stage, deck, cat.build_card_list(stage.enemy_deck))

	# 2★ không thể đặt khi chưa hi sinh
	var k_idx := _find_card_idx(engine.state.player_deck.hand, "mon_corn_knight")
	_assert_true(not engine.summon_creature(GameState.TEAM_PLAYER, k_idx, 0, cat), "Quái 2★ bị chặn khi không hi sinh")

	# Đặt hai quái 1★ lên Land 0 và Land 1
	var imp_idx := _find_card_idx(engine.state.player_deck.hand, "mon_flame_imp")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, imp_idx, 0, cat), "Đặt 1★ lên Land 0")
	var pup_idx := _find_card_idx(engine.state.player_deck.hand, "mon_plains_pup")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, pup_idx, 1, cat), "Đặt 1★ lên Land 1")

	# 3★ (cần ≥2★) thất bại nếu chỉ hi sinh 1★
	var drake_idx := _find_card_idx(engine.state.player_deck.hand, "mon_flame_drake")
	_assert_true(not engine.summon_creature(GameState.TEAM_PLAYER, drake_idx, 2, cat, [0]), "Quái 3★ bị chặn nếu chỉ hi sinh 1★")

	# 2★ (cần ≥1★) hi sinh Land 0 (1★) và đặt đè lên chính Land 0; không được thu hồi sau khi hi sinh
	k_idx = _find_card_idx(engine.state.player_deck.hand, "mon_corn_knight")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, k_idx, 0, cat, [0]), "Quái 2★ hi sinh 1★ thành công")
	_assert_true(not engine.can_recall_creature(GameState.TEAM_PLAYER, 0), "Quái đã hi sinh triệu hồi không thể thu hồi")
	_assert_eq(engine.state.player_deck.graveyard.size(), 1, "Quái bị hi sinh đi vào Mộ bài")

	# 3★ (cần ≥2★) bị chặn nếu chọn thừa (2★ ở Land 0 + 1★ ở Land 1), nhưng thành công nếu chỉ hi sinh 2★ ở Land 0
	drake_idx = _find_card_idx(engine.state.player_deck.hand, "mon_flame_drake")
	_assert_true(not engine.summon_creature(GameState.TEAM_PLAYER, drake_idx, 2, cat, [0, 1]), "Quái 3★ chặn chọn thừa sao hi sinh")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, drake_idx, 2, cat, [0]), "Quái 3★ hi sinh 1 lá 2★ thành công")

	# Hiện trên sân có: Land 1 (1★) + Land 2 (3★) = 4★ -> triệu hồi 4★ (cần ≥3★) chỉ cần hi sinh Land 2 (3★)
	var c4_idx := _find_card_idx(engine.state.player_deck.hand, "mon_test_4star")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, c4_idx, 2, cat, [2]), "Quái 4★ hi sinh 1 lá 3★ thành công")

	# Thêm lá 5★ vào tay -> hi sinh Land 2 (4★) để triệu hồi 5★ (cần ≥4★)
	engine.state.player_deck.hand.append(card5)
	var c5_idx := _find_card_idx(engine.state.player_deck.hand, "mon_test_5star")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, c5_idx, 0, cat, [2]), "Quái 5★ hi sinh 1 lá 4★ thành công")


func _test_phase_step_locking() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(99)
	var stage := cat.get_stage("stage_novice")
	var deck: Array[CardDef] = [
		cat.get_card("mon_flame_imp"),
		cat.get_card("mon_plains_pup"),
		cat.get_card("buf_tactical_prep"),
		cat.get_card("mon_swamp_toad"),
		cat.get_card("mon_flame_imp"),
	]
	engine.start_match(stage, deck, cat.build_card_list(stage.enemy_deck))

	# Đặt 1 quái vật 1★ ở bước SUMMON
	var mon_idx := _find_card_idx(engine.state.player_deck.hand, "mon_flame_imp")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, mon_idx, 0, cat), "Đặt quái ở bước SUMMON thành công")

	# Dùng lá phép Mưu Lược Thông Minh (không cần mục tiêu) -> chuyển sang bước SPELL
	var spell_idx := -1
	for i in range(engine.state.player_deck.hand.size()):
		if engine.state.player_deck.hand[i].code == "buf_tactical_prep":
			spell_idx = i
			break
	_assert_true(spell_idx >= 0, "Có lá phép trên tay")
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, spell_idx, ""), "Dùng lá phép thành công")
	_assert_eq(engine.turn_manager.current_step, TurnManager.Step.SPELL, "Bước hiện tại chuyển sang SPELL")

	# Sau khi đã dùng phép -> KHÔNG thể đặt thêm quái vật hoặc thu hồi quái vật đã đặt!
	var summon_check := engine.can_summon_creature(GameState.TEAM_PLAYER, 0, 1)
	_assert_true(not summon_check["ok"], "Không thể đặt thêm quái vật sau khi đã dùng phép")
	_assert_true(not engine.recall_creature(GameState.TEAM_PLAYER, 0), "Không thể thu hồi quái vật sau khi đã dùng phép")

	# Tấn công -> chuyển sang bước ATTACK -> khóa luôn Phép và Kĩ năng
	var attacker := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	_assert_true(engine.attack_opposite_land(GameState.TEAM_PLAYER, attacker.id), "Quái vật tấn công thành công")
	_assert_eq(engine.turn_manager.current_step, TurnManager.Step.ATTACK, "Bước chuyển sang ATTACK")
	_assert_true(not engine.can_activate_skill(GameState.TEAM_PLAYER, attacker.id)["ok"], "Không thể dùng kĩ năng sau khi đã tấn công")


func _test_opposite_land_attack_and_hero_damage() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(12)
	var stage := cat.get_stage("stage_novice")
	var p_deck: Array[CardDef] = [cat.get_card("mon_flame_imp"), cat.get_card("mon_plains_pup")]
	var e_deck: Array[CardDef] = [cat.get_card("mon_plains_pup"), cat.get_card("mon_swamp_toad")]
	engine.start_match(stage, p_deck, e_deck)

	engine.summon_creature(GameState.TEAM_PLAYER, 0, 1, cat) # Land 1
	var p_mon := engine.state.get_creature_at(GameState.TEAM_PLAYER, 1)

	# Land 1 đối diện trống -> đánh thẳng vào Máu Chủ Tướng địch
	_assert_true(engine.attack_opposite_land(GameState.TEAM_PLAYER, p_mon.id), "Tấn công Land đối diện trống thành công")
	_assert_eq(engine.state.enemy_hero_hp, 100 - p_mon.get_effective_atk(), "Chủ tướng địch mất máu đúng bằng ATK")

	# Mỗi quái vật chỉ tấn công 1 lần/lượt
	_assert_true(not engine.attack_opposite_land(GameState.TEAM_PLAYER, p_mon.id), "Không thể tấn công lần 2 trong cùng 1 lượt")


func _test_passive_immunity_and_adjacent_buff_recall() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(55)
	var stage := cat.get_stage("stage_novice")
	var p_deck: Array[CardDef] = [
		cat.get_card("mon_flame_imp"),
		cat.get_card("mon_corn_knight"),
		cat.get_card("mon_plains_pup"),
		cat.get_card("mon_flame_drake"),
	]
	engine.start_match(stage, p_deck, cat.build_card_list(stage.enemy_deck))

	# Đặt Tiểu Quỷ Lửa (1★) tại Land 0 rồi hi sinh để triệu hồi Hiệp Sĩ Bắp (2★) tại Land 0
	var imp_idx := _find_card_idx(engine.state.player_deck.hand, "mon_flame_imp")
	engine.summon_creature(GameState.TEAM_PLAYER, imp_idx, 0, cat)
	var knight_idx := _find_card_idx(engine.state.player_deck.hand, "mon_corn_knight")
	engine.summon_creature(GameState.TEAM_PLAYER, knight_idx, 0, cat, [0])
	var knight := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	_assert_eq(knight.max_hp, knight.def.base_hp + 8, "Hiệp Sĩ Bắp nhận +8 HP tối đa ngay khi đặt xuống")
	var burn_res := EffectResolver.apply_status(knight, "BURN", 2, 5)
	_assert_true(burn_res["immune"], "Hiệp Sĩ Bắp miễn nhiễm Thiêu Đốt")

	# Đặt Cún Cỏ Ba Lá (1★) tại Land 1 -> +2 ATK cho Land 0 bên cạnh
	var pup_idx := _find_card_idx(engine.state.player_deck.hand, "mon_plains_pup")
	var atk_before := knight.atk
	engine.summon_creature(GameState.TEAM_PLAYER, pup_idx, 1, cat)
	_assert_eq(knight.atk, atk_before + 2, "Hiệp Sĩ Bắp ở Land 0 được +2 ATK từ Cún Cỏ Ba Lá ở Land 1")

	# Thu hồi Cún Cỏ Ba Lá -> hoàn tác +2 ATK
	engine.recall_creature(GameState.TEAM_PLAYER, 1)
	_assert_eq(knight.atk, atk_before, "Thu hồi Cún Cỏ Ba Lá hoàn tác đúng +2 ATK")


func _test_active_skill_conditions_and_before_attack() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(77)
	var stage := cat.get_stage("stage_novice")
	var p_deck: Array[CardDef] = [cat.get_card("mon_corn_knight"), cat.get_card("mon_plains_pup")]
	engine.start_match(stage, p_deck, cat.build_card_list(stage.enemy_deck))

	var pup_idx := _find_card_idx(engine.state.player_deck.hand, "mon_plains_pup")
	engine.summon_creature(GameState.TEAM_PLAYER, pup_idx, 0, cat)
	var knight_idx := _find_card_idx(engine.state.player_deck.hand, "mon_corn_knight")
	engine.summon_creature(GameState.TEAM_PLAYER, knight_idx, 0, cat, [0])
	var knight := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)

	# Hiệp Sĩ Bắp kích hoạt Húc Giáp (+4 ATK trong lượt này)
	_assert_true(engine.activate_skill(GameState.TEAM_PLAYER, knight.id), "Kích hoạt Húc Giáp thành công")
	_assert_eq(knight.get_effective_atk(), knight.atk + 4, "ATK tăng +4 trong lượt này")


func _test_full_ai_vs_ai_5_land_match() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(2026)
	var stage := cat.get_stage("stage_boss")
	engine.start_match(stage, cat.get_default_player_deck(), cat.build_card_list(stage.enemy_deck))

	var max_turns := 35
	while not engine.turn_manager.is_game_over() and engine.state.turn_number <= max_turns:
		# Lượt Player dùng AI tự đánh để test trọn trận
		for i in range(GameState.LAND_COUNT + 2):
			var act := EnemyAI.pick_next_monster_summon(engine.state, GameState.TEAM_PLAYER, cat)
			if act.is_empty():
				break
			var tributes: Array = act.get("tribute_lands", [])
			if not engine.summon_creature(GameState.TEAM_PLAYER, int(act["hand_index"]), int(act["land_index"]), cat, tributes):
				break

		var spell := EnemyAI.pick_next_spell(engine.state, GameState.TEAM_PLAYER)
		if not spell.is_empty():
			engine.cast_spell(GameState.TEAM_PLAYER, int(spell["hand_index"]), str(spell["target_id"]))

		for i in range(GameState.LAND_COUNT):
			var c := engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
			if c != null and c.is_alive() and engine.can_activate_skill(GameState.TEAM_PLAYER, c.id)["ok"]:
				engine.activate_skill(GameState.TEAM_PLAYER, c.id)

		for i in range(GameState.LAND_COUNT):
			var c := engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
			if c != null and c.is_alive() and not c.has_attacked_this_turn:
				engine.attack_opposite_land(GameState.TEAM_PLAYER, c.id)

		if not engine.turn_manager.is_game_over():
			engine.end_player_turn()
			engine.run_full_ai_turn(cat)

	_assert_true(engine.turn_manager.is_game_over(), "Trận đấu 5-Land kết thúc sạch sẽ trong 35 lượt")
	_assert_true(engine.state.winner == GameState.TEAM_PLAYER or engine.state.winner == GameState.TEAM_ENEMY, "Có bên thắng rõ ràng")


static func _find_card_idx(hand: Array[CardDef], code: String) -> int:
	for i in range(hand.size()):
		if hand[i].code == code:
			return i
	return 0


func _test_end_turn_immediately_on_turn_1_allows_turn_2_actions() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(1234)
	var stage := cat.get_stage("stage_novice")
	engine.start_match(stage, cat.get_default_player_deck(), cat.build_card_list(stage.enemy_deck))

	# Vào trận bấm Kết Thúc Lượt ngay ở lượt 1 (chưa đặt quái nào)
	_assert_eq(engine.state.turn_number, 1, "Bắt đầu ở Lượt 1")
	engine.end_player_turn()
	engine.run_full_ai_turn(cat)

	_assert_eq(engine.state.turn_number, 2, "Chuyển sang Lượt 2 sau lượt AI")
	_assert_true(engine.turn_manager.is_player_active(), "Người chơi được hành động ở Lượt 2")
	_assert_true(engine.turn_manager.can_summon(), "Bước hiện tại là SUMMON (Đặt Quái Vật)")

	# Đặt toàn bộ quái vật 1★ trên tay xuống các Land trống ở Lượt 2
	var summoned_count := 0
	for land_idx in range(GameState.LAND_COUNT):
		var m_idx := -1
		for h_i in range(engine.state.player_deck.hand.size()):
			var h_card := engine.state.player_deck.hand[h_i]
			if h_card.is_creature_card() and h_card.get_required_tribute_stars() == 0:
				m_idx = h_i
				break
		if m_idx < 0:
			break
		if engine.summon_creature(GameState.TEAM_PLAYER, m_idx, land_idx, cat):
			summoned_count += 1
	_assert_true(summoned_count >= 2, "Đặt được các quái vật lên sân ở Lượt 2 sau khi bỏ qua Lượt 1")


func _test_image_bg_remover_preserves_inner_white_eyes() -> void:
	# Tạo ảnh 64x64 nền trắng, ở giữa có khối đỏ 30x30 và 1 điểm mắt trắng 4x4 bên trong
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	for y in range(17, 47):
		for x in range(17, 47):
			img.set_pixel(x, y, Color(0.85, 0.20, 0.20, 1.0))
	for y in range(24, 28):
		for x in range(24, 28):
			img.set_pixel(x, y, Color.WHITE) # Mắt trắng nằm bên trong nhân vật

	var clean := ImageBgRemover.process_image(img, 0.16, true)
	# Góc ngoài phải trong suốt
	_assert_true(clean.get_pixel(0, 0).a < 0.05, "Góc nền ngoài được tách thành trong suốt")
	# Ảnh được crop gọn nhỏ hơn 64x64
	_assert_true(clean.get_width() < 45 and clean.get_height() < 45, "Ảnh sau tách nền được cắt gọn vừa nhân vật")
	# Tâm nhân vật (nơi có mắt trắng) vẫn giữ alpha == 1.0 (không bị đục lỗ)
	var mid_pixel := clean.get_pixel(clean.get_width() / 2, clean.get_height() / 2)
	_assert_true(mid_pixel.a > 0.95, "Bên trong nhân vật vẫn giữ nguyên độ đục")


func _test_image_bg_remover_global_and_hybrid_wand() -> void:
	# 1) MODE_GLOBAL_KEY: nền xanh lá (0,1,0) + lỗ xanh lá kín bên trong + mắt trắng bên trong
	var green_bg := Color(0.0, 1.0, 0.0, 1.0)
	var img_g := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img_g.fill(green_bg)
	for y in range(16, 48):
		for x in range(16, 48):
			img_g.set_pixel(x, y, Color(0.85, 0.20, 0.20, 1.0))
	# Mắt trắng bên trong (22..26, 22..26) -> phải được giữ nguyên
	for y in range(22, 26):
		for x in range(22, 26):
			img_g.set_pixel(x, y, Color.WHITE)
	# Lỗ xanh lá kín bên trong (34..42, 30..40) -> phải bị xóa
	for y in range(30, 40):
		for x in range(34, 42):
			img_g.set_pixel(x, y, green_bg)

	var meta_g := ImageBgRemover.process_image_with_meta(img_g, 0.16, true, ImageBgRemover.MODE_GLOBAL_KEY)
	var clean_g := meta_g["image"] as Image
	var rect_g: Rect2i = meta_g["crop_rect"]
	_assert_true(clean_g.get_pixel(0, 0).a < 0.05, "Global Key tách sạch nền xanh lá bên ngoài")
	_assert_true(clean_g.get_pixel(38 - rect_g.position.x, 35 - rect_g.position.y).a < 0.05, "Global Key xóa được lỗ nền kín bên trong nhân vật")
	_assert_true(clean_g.get_pixel(24 - rect_g.position.x, 24 - rect_g.position.y).a > 0.95, "Global Key giữ nguyên mắt trắng khác màu nền")

	# 2) MODE_HYBRID_WAND: nền trắng + mắt trắng (22..26, 22..26) + lỗ nền trắng kín (34..42, 30..40)
	var img_w := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img_w.fill(Color.WHITE)
	for y in range(16, 48):
		for x in range(16, 48):
			img_w.set_pixel(x, y, Color(0.18, 0.35, 0.85, 1.0))
	for y in range(22, 26):
		for x in range(22, 26):
			img_w.set_pixel(x, y, Color.WHITE) # Mắt trắng (không click)
	for y in range(30, 40):
		for x in range(34, 42):
			img_w.set_pixel(x, y, Color.WHITE) # Lỗ trắng giữa tay & thân (sẽ click Magic Wand)

	var wand_uv := Vector2(38.5 / 64.0, 35.5 / 64.0)
	var meta_h := ImageBgRemover.process_image_with_meta(img_w, 0.16, true, ImageBgRemover.MODE_HYBRID_WAND, [wand_uv])
	var clean_h := meta_h["image"] as Image
	var rect_h: Rect2i = meta_h["crop_rect"]
	_assert_eq(int(meta_h["wand_erased_count"]), 1, "Hybrid Magic Wand xử lý đúng 1 điểm click xóa lỗ")
	_assert_true(clean_h.get_pixel(0, 0).a < 0.05, "Hybrid tách sạch nền trắng bên ngoài")
	_assert_true(clean_h.get_pixel(38 - rect_h.position.x, 35 - rect_h.position.y).a < 0.05, "Hybrid Magic Wand xóa sạch lỗ trắng được click")
	_assert_true(clean_h.get_pixel(24 - rect_h.position.x, 24 - rect_h.position.y).a > 0.95, "Hybrid Magic Wand vẫn bảo toàn mắt trắng không bị click")
	_assert_true(clean_h.get_pixel(20 - rect_h.position.x, 38 - rect_h.position.y).a > 0.95, "Hybrid Magic Wand giữ nguyên thân nhân vật")


func _test_edit_and_restore_default_cards() -> void:
	# Sao lưu file user://custom_cards.json thực tế của người dùng (nếu có) trước khi kiểm thử
	var had_backup := FileAccess.file_exists(CatalogData.CUSTOM_CARDS_PATH)
	var backup_text := FileAccess.get_file_as_string(CatalogData.CUSTOM_CARDS_PATH) if had_backup else ""

	var cat := CatalogData.new()
	_assert_true(cat.is_default_card("mon_corn_knight"), "mon_corn_knight được nhận diện là thẻ khởi tạo")

	var orig_entry := cat.get_editable_entry("mon_corn_knight")
	_assert_true(orig_entry.has("card") and orig_entry.has("creature"), "Trích xuất được dữ liệu chỉnh sửa của thẻ khởi tạo")
	_assert_eq(str(orig_entry["creature"]["code"]), "corn_knight", "Giữ nguyên mã creature_code gốc corn_knight")

	var orig_hp := int(orig_entry["creature"]["baseHp"])
	var edited := orig_entry.duplicate(true)
	edited["creature"]["baseHp"] = 77
	edited["creature"]["baseAtk"] = 19
	edited["creature"]["baseDef"] = 6
	edited["card"]["rarity"] = "HUYỀN THOẠI"
	_assert_true(cat.save_custom_entry(edited), "Lưu bản chỉnh sửa của thẻ khởi tạo thành công")
	_assert_true(cat.has_custom_override("mon_corn_knight"), "Ghi nhận trạng thái thẻ gốc đã được sửa")
	_assert_eq(cat.get_creature("corn_knight").base_hp, 77, "HP của Hiệp Sĩ Bắp cập nhật trực tiếp lên 77")
	_assert_eq(cat.get_card("mon_corn_knight").rarity, "HUYỀN THOẠI", "Độ hiếm thẻ gốc cập nhật thành HUYỀN THOẠI")

	# Khôi phục thẻ khởi tạo về mặc định
	cat.delete_custom_entry("mon_corn_knight")
	_assert_true(not cat.has_custom_override("mon_corn_knight"), "Đã gỡ bản ghi đè của thẻ khởi tạo")
	_assert_eq(cat.get_creature("corn_knight").base_hp, orig_hp, "Khôi phục đúng HP gốc của Hiệp Sĩ Bắp")

	# Trả lại nguyên trạng user://custom_cards.json
	if had_backup:
		var f := FileAccess.open(CatalogData.CUSTOM_CARDS_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(backup_text)
			f.close()
	elif FileAccess.file_exists(CatalogData.CUSTOM_CARDS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CatalogData.CUSTOM_CARDS_PATH))


func _test_card_ui_template_layout_and_stars() -> void:
	_assert_eq(CardUI.rarity_to_stars("THƯỜNG"), 1, "Thẻ Thường / Normal có 1 sao")
	_assert_eq(CardUI.rarity_to_stars("NORMAL"), 1, "NORMAL có 1 sao")
	_assert_eq(CardUI.rarity_to_stars("HIẾM"), 2, "Thẻ Hiếm có 2 sao")
	_assert_eq(CardUI.rarity_to_stars("SỬ THI"), 3, "Thẻ Sử Thi có 3 sao")
	_assert_eq(CardUI.rarity_to_stars("HUYỀN THOẠI"), 4, "Thẻ Huyền Thoại có 4 sao")
	_assert_eq(CardUI.rarity_to_stars("THẦN THOẠI"), 5, "Thẻ Thần Thoại có 5 sao")

	var cat := CatalogData.new()
	var card_ui := CardUI.new()
	root.add_child(card_ui)
	card_ui.setup(0, cat.get_card("mon_corn_knight"), true, false, cat)

	var art_box := card_ui.get_node_or_null("ArtworkBox") as Control
	_assert_true(art_box != null, "CardUI có khung ảnh ArtworkBox")
	if art_box != null:
		_assert_eq(int(round(art_box.size.y)), int(round(CardUI.CARD_H * 0.5)), "Chiều cao ảnh bằng đúng 1/2 chiều cao card (98/196)")

	var name_lbl := card_ui.get_node_or_null("NameLabel") as Label
	var hp_lbl := card_ui.get_node_or_null("HpLabel") as Label
	var atk_lbl := card_ui.get_node_or_null("AtkLabel") as Label
	var def_lbl := card_ui.get_node_or_null("DefLabel") as Label
	var elem_icon := card_ui.get_node_or_null("ElementIcon") as TextureRect
	var atk_icon := card_ui.get_node_or_null("AtkIcon") as TextureRect
	var def_icon := card_ui.get_node_or_null("DefIcon") as TextureRect
	var star_icon := card_ui.get_node_or_null("StarIcon_0") as TextureRect
	var sp_box := card_ui.get_node_or_null("SkillPassiveBox") as RichTextLabel
	var cdef := cat.get_creature("corn_knight")
	_assert_true(name_lbl != null, "CardUI có NameLabel")
	if name_lbl != null:
		_assert_eq(name_lbl.vertical_alignment, VERTICAL_ALIGNMENT_CENTER, "Tên card căn giữa dọc")
		_assert_true(name_lbl.get_theme_font_size("font_size") <= 7, "Tên card cỡ chữ nhỏ <= 7 (thực tế=%d)" % name_lbl.get_theme_font_size("font_size"))
		_assert_true(name_lbl.size.y <= 14.0, "Ô tên card giảm 1/3 chiều cao (size.y=%s)" % str(name_lbl.size.y))
	_assert_true(hp_lbl != null and hp_lbl.text == str(cdef.base_hp), "Góc trên trái hiển thị đúng HP")
	_assert_true(atk_lbl != null and atk_lbl.text == str(cdef.base_atk), "Góc dưới trái hiển thị đúng ATK")
	_assert_true(def_lbl != null and def_lbl.text == str(cdef.base_def), "Góc dưới phải hiển thị đúng DEF")
	_assert_true(elem_icon != null and elem_icon.texture != null, "Hiển thị icon thuộc tính mới từ assets/art/icons")
	_assert_true(atk_icon != null and atk_icon.texture != null and def_icon != null and def_icon.texture != null, "Hiển thị icon ATK/DEF mới từ assets/art/icons")
	_assert_true(star_icon != null and star_icon.texture != null, "Hiển thị icon sao độ hiếm từ star.svg")
	_assert_true(sp_box != null and sp_box.text.find(cdef.passive_name) >= 0 and sp_box.text.find(cdef.skill_name) >= 0, "Nửa dưới hiển thị đầy đủ Nội tại và Kĩ năng")
	card_ui.free()

	# Kiểm tra bài phép không vẽ vòng tròn HP góc trên trái & bỏ góc trên phải
	var spell_ui := CardUI.new()
	spell_ui.setup(0, cat.get_card("spl_fireball"), true, false, cat)
	_assert_true(spell_ui.get_node_or_null("HpLabel") == null, "Bài phép không có nhãn/huy hiệu tròn góc trên trái")
	_assert_true(spell_ui.get_node_or_null("ElementIcon") == null, "Bài phép bỏ phần góc trên bên phải")
	spell_ui.free()


func _test_card_dictionary_renders_all_card_uis() -> void:
	var packed := load("res://scenes/card_dictionary/card_dictionary.tscn") as PackedScene
	_assert_true(packed != null, "Nạp được scene Từ Điển Thẻ card_dictionary.tscn")
	if packed == null:
		return
	var dict_scene: Control = packed.instantiate()
	root.add_child(dict_scene)
	var flow: HFlowContainer = dict_scene._cards_flow
	var expected_count := GameSession.get_or_create().catalog.cards.size()
	_assert_eq(flow.get_child_count(), expected_count, "Từ Điển Thẻ hiển thị đủ toàn bộ các loại thẻ trong Catalog")
	var card_ui_count := 0
	for slot in flow.get_children():
		for sub in slot.get_children():
			if sub is CardUI:
				card_ui_count += 1
	_assert_eq(card_ui_count, expected_count, "Mỗi thẻ trong Từ Điển đều được hiển thị dưới dạng CardUI")
	dict_scene.free()


func _test_scenes_instantiate_and_card_creator_edits_default() -> void:
	var menu_packed := load("res://scenes/main_menu/main_menu.tscn") as PackedScene
	_assert_true(menu_packed != null, "Nạp được main_menu.tscn")
	var menu := menu_packed.instantiate()
	root.add_child(menu)
	_assert_true(menu._dictionary_tab != null, "MainMenu có tab Từ Điển Thẻ")
	menu.free()

	var session := GameSession.get_or_create()
	session.set_roles(["PLAYER"])
	var creator_packed := load("res://scenes/card_creator/card_creator.tscn") as PackedScene
	_assert_true(creator_packed != null, "Nạp được card_creator.tscn")
	var blocked_creator := creator_packed.instantiate()
	root.add_child(blocked_creator)
	_assert_true(blocked_creator._save_btn.disabled, "Người chơi thường bị khóa nút lưu trong CardCreator")
	blocked_creator.free()

	session.set_roles(["PLAYER", "ADMIN"])
	session.pending_edit_card_code = "mon_flame_drake"
	var creator := creator_packed.instantiate()
	root.add_child(creator)
	_assert_eq(creator._editing_code, "mon_flame_drake", "CardCreator mở trực tiếp thẻ khởi tạo mon_flame_drake để sửa")
	_assert_eq(creator._editing_creature_code, "flame_drake", "CardCreator giữ đúng creature_code flame_drake")
	var built: Dictionary = creator._build_entry_dict(true)
	_assert_eq(str(built["creature"]["code"]), "flame_drake", "Khi lưu thẻ gốc không bị đổi mã thành _unit")
	_assert_eq(str(built["creature"]["passiveCode"]), "PYRO_SCALE", "Giữ đúng passiveCode của thẻ khởi tạo")
	_assert_eq(str(built["creature"]["skillCode"]), "DRAGON_ROAR", "Giữ đúng skillCode của thẻ khởi tạo")
	creator.free()
	session.set_roles(["PLAYER"])


func _test_card_creator_archetype_random_and_budget() -> void:
	var creator_script := load("res://scenes/card_creator/card_creator.gd")
	_assert_true(creator_script != null, "Nạp được script card_creator.gd")
	_assert_eq(creator_script.compute_stat_budget(60, 16, 8), 140, "Budget 3★ Balanced (60/16/8) bằng 140")
	_assert_eq(creator_script.compute_stat_budget(43, 11, 6), 100, "Budget 1★ Balanced (43/11/6) bằng 100")

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var all_valid := true
	var checked_count := 0
	for arch in creator_script.get_archetypes():
		var code := str(arch["code"])
		for star in range(1, 6):
			var spec: Dictionary = creator_script.get_archetype_tier_spec(code, star)
			var target_budget := int(spec["budget"])
			var hp_r: Array = spec["hp"]
			var atk_r: Array = spec["atk"]
			var def_r: Array = spec["def"]
			for _t in range(15):
				var res: Dictionary = creator_script.generate_random_stats_for_archetype(code, star, rng)
				var hp := int(res["hp"])
				var atk := int(res["atk"])
				var def_v := int(res["def"])
				var budget := int(res["budget"])
				checked_count += 1
				if hp < int(hp_r[0]) or hp > int(hp_r[1]) \
					or atk < int(atk_r[0]) or atk > int(atk_r[1]) \
					or def_v < int(def_r[0]) or def_v > int(def_r[1]) \
					or abs(budget - target_budget) > creator_script.STAT_BUDGET_TOLERANCE:
					all_valid = false
					printerr("[LỖI] Random sai chuẩn %s %d★: HP=%d ATK=%d DEF=%d Budget=%d/%d" % [code, star, hp, atk, def_v, budget, target_budget])
	_assert_true(all_valid and checked_count == 9 * 5 * 15, "Toàn bộ 9 nhóm × 5 sao × 15 lần random đều thỏa mãn khoảng chỉ số và Budget ±3")

	var session := GameSession.get_or_create()
	session.set_roles(["PLAYER", "ADMIN"])
	var creator_packed := load("res://scenes/card_creator/card_creator.tscn") as PackedScene
	var creator := creator_packed.instantiate()
	root.add_child(creator)
	_assert_true(creator._archetype_opt != null and creator._archetype_opt.item_count == 9, "CardCreator có OptionButton đủ 9 nhóm nhân vật")
	_assert_true(creator._random_stats_btn != null and creator._budget_lbl != null, "CardCreator có nút Random Chỉ Số và nhãn Điểm sức mạnh")

	# Chọn 5★ (index 4) + Siêu Phòng thủ (FORTRESS, index 8) và bấm Random
	creator._rarity_opt.select(4)
	creator._archetype_opt.select(8)
	creator._on_random_stats_pressed()
	var r_hp := int(creator._hp_spin.value)
	var r_atk := int(creator._atk_spin.value)
	var r_def := int(creator._def_spin.value)
	var r_budget: int = int(creator_script.compute_stat_budget(r_hp, r_atk, r_def))
	var f5_spec: Dictionary = creator_script.get_archetype_tier_spec("FORTRESS", 5)
	_assert_true(r_hp >= int(f5_spec["hp"][0]) and r_hp <= int(f5_spec["hp"][1]) and r_atk >= int(f5_spec["atk"][0]) and r_atk <= int(f5_spec["atk"][1]) and r_def >= int(f5_spec["def"][0]) and r_def <= int(f5_spec["def"][1]), "Random 5★ Fortress ra đúng khoảng chỉ số")
	_assert_true(abs(r_budget - 195) <= 3, "Random 5★ Fortress đạt chuẩn Budget 195 ± 3")
	_assert_true(creator._budget_lbl.text.begins_with("%d / 195đ" % r_budget), "Nhãn Budget hiển thị đúng điểm vừa random")

	# Người dùng tự chỉnh tay HP sau khi random -> Budget tự cập nhật theo số mới
	creator._hp_spin.value = r_hp + 10
	var new_budget: int = r_budget + 10
	_assert_true(creator._budget_lbl.text.begins_with("%d / 195đ" % new_budget), "Chỉnh tay chỉ số sau khi random tự động cập nhật Điểm sức mạnh")
	creator.free()
	session.set_roles(["PLAYER"])


func _test_water_candy_factions_and_20_scale_levels() -> void:
	# 1. Kiểm thử 2 hệ mới: NƯỚC & KẸO
	_assert_eq(SpellSpec.normalize_faction("NƯỚC"), "WATER", "SpellSpec chuẩn hóa NƯỚC -> WATER")
	_assert_eq(SpellSpec.normalize_faction("KẸO"), "CANDY", "SpellSpec chuẩn hóa KẸO -> CANDY")
	_assert_eq(SpellSpec.faction_label("WATER"), "NƯỚC", "SpellSpec hiển thị nhãn WATER -> NƯỚC")
	_assert_eq(SpellSpec.faction_label("CANDY"), "KẸO", "SpellSpec hiển thị nhãn CANDY -> KẸO")
	_assert_true(CardUI.ELEMENT_ICON_PATHS.has("NƯỚC") and CardUI.ELEMENT_ICON_PATHS.has("KẸO"), "CardUI có cấu hình icon cho NƯỚC và KẸO")

	# 2. Kiểm thử thang kích thước Model 40 mức (50% .. 400%)
	_assert_eq(CreatureDef.MODEL_SCALE_STEPS, 40, "MODEL_SCALE_STEPS mở rộng thành 40 mức")
	_assert_true(is_equal_approx(CreatureDef.scale_level_to_factor(1), 0.5), "Mức 1 giữ nguyên 50% (0.5)")
	_assert_true(is_equal_approx(CreatureDef.scale_level_to_factor(40), 4.0), "Mức 40 đạt 400% (4.0)")
	var big_def := CreatureDef.from_dict({"code": "giant_candy", "name": "Kẹo Khổng Lồ", "faction": "KẸO", "modelScaleLevel": 40})
	_assert_eq(big_def.model_scale_level, 40, "CreatureDef giữ nguyên mức scale 40")
	_assert_eq(big_def.faction, "KẸO", "CreatureDef giữ nguyên hệ KẸO")

	var session := GameSession.get_or_create()
	session.set_roles(["PLAYER", "ADMIN"])
	var creator_packed := load("res://scenes/card_creator/card_creator.tscn") as PackedScene
	var creator := creator_packed.instantiate()
	root.add_child(creator)
	_assert_eq(creator._faction_opt.item_count, 6, "CardCreator có đủ 6 hệ (gồm NƯỚC và KẸO)")
	_assert_eq(int(creator._model_scale_slider.min_value), 1, "Slider cỡ model bắt đầu từ mức 1")
	_assert_eq(int(creator._model_scale_slider.max_value), 40, "Slider cỡ model mở rộng tới mức 40")
	creator._model_scale_slider.value = 40
	_assert_true(creator._model_scale_lbl.text.find("40/40") >= 0 and creator._model_scale_lbl.text.find("400%") >= 0, "Nhãn cỡ model hiển thị đúng Mức 40/40 (400%)")
	creator.free()
	session.set_roles(["PLAYER"])


func _test_skill_ready_vfx_indicators() -> void:
	var cat := CatalogData.new()
	var slot := LandSlot.new()
	root.add_child(slot)
	slot.setup(GameState.TEAM_PLAYER, 0)

	var knight_def := cat.get_creature("corn_knight")
	var inst := CreatureInstance.new("P_test_1", GameState.TEAM_PLAYER, 0, knight_def)
	inst.shield = 8
	var c_node := slot.bind_creature(inst)
	_assert_true(c_node._hp_bar_bg.size.y <= 3.0 and is_equal_approx(c_node._hp_bar_bg.size.x, 168.0), "Thanh HP dạng line mỏng 2px và giữ đủ chiều rộng 168px")

	# 1. Khi đủ điều kiện kĩ năng -> bật hào quang, hạt sao & nút ✦ Kĩ năng phát sáng
	slot.update_action_buttons(true, true, "", true)
	_assert_true(slot.is_skill_ready, "LandSlot bật trạng thái is_skill_ready khi kĩ năng sẵn sàng")
	_assert_true(c_node.is_skill_ready, "CreatureNode bật trạng thái is_skill_ready")
	_assert_true(c_node._skill_aura_back.visible and c_node._skill_sparks_front.visible, "Hào quang ma trận & hạt sao hiển thị quanh quái vật")
	_assert_eq(slot._skill_btn.text, "✦ Kĩ năng", "Nút kĩ năng đổi sang ✦ Kĩ năng phát sáng")

	# 2. Sau khi đã dùng kĩ năng trong lượt -> tắt hào quang & đổi nhãn Đã dùng
	inst.skill_used_this_turn = true
	slot.update_action_buttons(false, false, "Đã dùng kĩ năng trong lượt này", true)
	_assert_true(not slot.is_skill_ready and not c_node.is_skill_ready, "Tắt hào quang sau khi đã kích hoạt kĩ năng")
	_assert_true(not c_node._skill_aura_back.visible and not c_node._skill_sparks_front.visible, "Ẩn vòng ma trận & hạt sao khi kĩ năng không còn sẵn sàng")
	_assert_eq(slot._skill_btn.text, "Đã dùng", "Nút kĩ năng hiển thị trạng thái Đã dùng")

	# 3. Khi đang hồi chiêu -> hiển thị số lượt hồi
	inst.skill_used_this_turn = false
	inst.skill_cooldown_left = 2
	slot.update_action_buttons(false, false, "Đang hồi chiêu (2 lượt)", true)
	_assert_eq(slot._skill_btn.text, "Hồi (2L)", "Nút kĩ năng hiển thị số lượt hồi chiêu còn lại")

	slot.free()


func _test_admin_roles_and_remote_catalog_sync() -> void:
	var sess := GameSession.new()
	_assert_true(not sess.is_admin(), "Mặc định phiên người chơi không có quyền ADMIN")
	sess.set_roles(["PLAYER", "ADMIN"])
	_assert_true(sess.is_admin(), "GameSession nhận diện đúng quyền ADMIN")
	sess.set_roles(["PLAYER"])
	_assert_true(not sess.is_admin(), "Hạ quyền về PLAYER thì is_admin() trả về false")

	var cat := CatalogData.new()
	cat.apply_remote_catalog({
		"creatures": [{
			"code": "sky_phoenix",
			"name": "Phượng Hoàng Bầu Trời",
			"faction": "LỬA",
			"baseHp": 46,
			"baseAtk": 14,
			"baseDef": 3,
			"rarity": "HUYỀN THOẠI",
			"spriteKey": "flame_drake",
			"isCustom": true,
		}],
		"cards": [{
			"code": "mon_sky_phoenix",
			"name": "Phượng Hoàng Bầu Trời",
			"cardType": "CREATURE",
			"power": 14,
			"rarity": "HUYỀN THOẠI",
			"artworkKey": "mon_sky_phoenix",
			"description": "Thẻ do Admin tạo",
			"effect": {"target": "EMPTY_LAND", "creatureCode": "sky_phoenix"},
			"isCustom": true,
		}],
	})
	var remote_card := cat.get_card("mon_sky_phoenix")
	_assert_true(remote_card != null, "CatalogData đồng bộ được thẻ mới do Admin tạo")
	if remote_card != null:
		_assert_eq(remote_card.creature_code, "sky_phoenix", "CardDef tự trích xuất creature_code từ effect.creatureCode")
		_assert_eq(remote_card.display_name, "Phượng Hoàng Bầu Trời", "Tên thẻ đồng bộ chính xác")
	var remote_cr := cat.get_creature("sky_phoenix")
	_assert_true(remote_cr != null, "CatalogData đồng bộ được quái vật mới do Admin tạo")
	_assert_true(cat.is_server_synced_card("mon_sky_phoenix"), "Thẻ từ remote catalog được đánh dấu đã đồng bộ server")
	_assert_true(not cat.is_server_synced_card("local_only_unregistered_card"), "Thẻ chỉ tồn tại ở local không được phép gửi khi lưu bộ bài Online")
	_assert_true(cat.is_server_synced_creature("sky_phoenix"), "Quái vật từ remote catalog được đánh dấu đã đồng bộ server")
	_assert_true(not cat.is_server_synced_creature("local_only_unregistered_unit"), "Quái vật chỉ tồn tại ở local bị lọc khi lưu bộ bài Online")
