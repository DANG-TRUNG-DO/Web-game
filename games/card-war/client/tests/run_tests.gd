extends SceneTree

## Bộ Unit Test cho Combat Engine 5-Land (không Energy, Phase State Machine, Nội tại & Kĩ năng).
## Chạy bằng:
##   Godot_v4.8-stable_win64_console.exe --headless --path games/card-war/client --script res://tests/run_tests.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== Kiểm thử Combat Engine 5-Land (Tiếng Việt) ===")

	_test_catalog_completeness()
	_test_unlimited_summon_recall_and_replace()
	_test_phase_step_locking()
	_test_opposite_land_attack_and_hero_damage()
	_test_passive_immunity_and_adjacent_buff_recall()
	_test_active_skill_conditions_and_before_attack()
	_test_full_ai_vs_ai_5_land_match()
	_test_end_turn_immediately_on_turn_1_allows_turn_2_actions()
	_test_image_bg_remover_preserves_inner_white_eyes()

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
		cat.get_card("mon_corn_knight"),
		cat.get_card("mon_flame_imp"),
		cat.get_card("mon_plains_pup"),
		cat.get_card("mon_swamp_toad"),
		cat.get_card("mon_flame_drake"),
	]
	engine.start_match(stage, deck, cat.build_card_list(stage.enemy_deck))

	# Đặt cả 5 quái vật lên 5 ô Land trong cùng 1 lượt (không giới hạn số lần đặt)
	for i in range(5):
		var ok := engine.summon_creature(GameState.TEAM_PLAYER, 0, i, cat)
		_assert_true(ok, "Đặt quái vật lên Land %d thành công" % i)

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


func _test_phase_step_locking() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(99)
	var stage := cat.get_stage("stage_novice")
	var deck: Array[CardDef] = [
		cat.get_card("mon_corn_knight"),
		cat.get_card("mon_flame_imp"),
		cat.get_card("buf_tactical_prep"),
		cat.get_card("mon_plains_pup"),
		cat.get_card("mon_swamp_toad"),
	]
	engine.start_match(stage, deck, cat.build_card_list(stage.enemy_deck))

	# Đặt 1 quái vật ở bước SUMMON
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat), "Đặt quái ở bước SUMMON thành công")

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
		cat.get_card("mon_corn_knight"),
		cat.get_card("mon_plains_pup"),
		cat.get_card("mon_flame_drake"),
	]
	engine.start_match(stage, p_deck, cat.build_card_list(stage.enemy_deck))

	# Đặt Hiệp Sĩ Bắp tại Land 0 (Nội tại: +8 Giáp, kháng Thiêu Đốt)
	var knight_idx := _find_card_idx(engine.state.player_deck.hand, "mon_corn_knight")
	engine.summon_creature(GameState.TEAM_PLAYER, knight_idx, 0, cat)
	var knight := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	_assert_eq(knight.shield, 8, "Hiệp Sĩ Bắp nhận 8 Giáp ngay khi đặt xuống")
	var burn_res := EffectResolver.apply_status(knight, "BURN", 2, 5)
	_assert_true(burn_res["immune"], "Hiệp Sĩ Bắp miễn nhiễm Thiêu Đốt")

	# Đặt Cún Cỏ Ba Lá tại Land 1 -> +2 ATK cho Land 0 bên cạnh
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

	var knight_idx := _find_card_idx(engine.state.player_deck.hand, "mon_corn_knight")
	engine.summon_creature(GameState.TEAM_PLAYER, knight_idx, 0, cat)
	var knight := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)

	# Hiệp Sĩ Bắp có 8 Giáp -> đủ điều kiện Khiên Húc (+4 ATK, mất giáp)
	_assert_true(engine.activate_skill(GameState.TEAM_PLAYER, knight.id), "Kích hoạt Khiên Húc thành công")
	_assert_eq(knight.shield, 0, "Giáp chuyển thành ATK nên về 0")
	_assert_eq(knight.get_effective_atk(), knight.atk + 4, "ATK tăng +4 trong lượt này")


func _test_full_ai_vs_ai_5_land_match() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(2026)
	var stage := cat.get_stage("stage_boss")
	engine.start_match(stage, cat.get_default_player_deck(), cat.build_card_list(stage.enemy_deck))

	var max_turns := 35
	while not engine.turn_manager.is_game_over() and engine.state.turn_number <= max_turns:
		# Lượt Player dùng AI tự đánh để test trọn trận
		for i in range(GameState.LAND_COUNT):
			var empty := engine.state.get_empty_land_indices(GameState.TEAM_PLAYER)
			if empty.is_empty():
				break
			var act := EnemyAI.pick_next_monster_summon(engine.state, GameState.TEAM_PLAYER, cat)
			if act.is_empty():
				break
			engine.summon_creature(GameState.TEAM_PLAYER, int(act["hand_index"]), int(act["land_index"]), cat)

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

	# Đặt toàn bộ quái vật trên tay xuống các Land trống ở Lượt 2
	var summoned_count := 0
	for land_idx in range(GameState.LAND_COUNT):
		var m_idx := -1
		for h_i in range(engine.state.player_deck.hand.size()):
			if engine.state.player_deck.hand[h_i].is_creature_card():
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
