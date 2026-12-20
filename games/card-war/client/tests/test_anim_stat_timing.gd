extends SceneTree

## Kiểm thử thời điểm cập nhật chỉ số trên UI:
## - HP, Giáp, ATK, Trạng thái, và HP Chủ Tướng KHÔNG được thay đổi trước khi animation chạy xong.
## - Sau khi animation chạy xong, các chỉ số phải cập nhật đúng bằng giá trị thực tế.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/battle/battle_scene.tscn")
	var scene := packed.instantiate()
	root.add_child(scene)

	await process_frame
	await create_timer(0.10).timeout

	var ok := true

	# Chuẩn bị Lượt 2 (để được tấn công) với 2 quái vật cụ thể ở Ô 0 và Ô 1
	scene._engine.state.turn_number = 2
	scene._engine.state.active_team = GameState.TEAM_PLAYER
	scene._engine.turn_manager.current_step = TurnManager.Step.SPELL

	var p_def: CreatureDef = scene._catalog.get_creature("flame_imp")
	var e_def: CreatureDef = scene._catalog.get_creature("corn_knight")
	var p_c := CreatureInstance.new("P_TEST_1", GameState.TEAM_PLAYER, 0, p_def)
	p_c.summoned_this_turn = false
	p_c.atk = 10
	p_c.hp = 20
	p_c.max_hp = 30
	p_c.shield = 0

	var e_c := CreatureInstance.new("E_TEST_1", GameState.TEAM_ENEMY, 0, e_def)
	e_c.summoned_this_turn = false
	e_c.hp = 35
	e_c.max_hp = 35
	e_c.defense = 2
	e_c.shield = 4

	var p_c2 := CreatureInstance.new("P_TEST_2", GameState.TEAM_PLAYER, 1, p_def)
	p_c2.summoned_this_turn = false
	p_c2.atk = 12

	scene._engine.state.set_creature_at(GameState.TEAM_PLAYER, 0, p_c)
	scene._engine.state.set_creature_at(GameState.TEAM_ENEMY, 0, e_c)
	scene._engine.state.set_creature_at(GameState.TEAM_PLAYER, 1, p_c2)
	scene._engine.state.set_creature_at(GameState.TEAM_ENEMY, 1, null)
	scene._sync_board_slots()
	await process_frame

	var p_node: CreatureNode = scene._creature_nodes["P_TEST_1"]
	var e_node: CreatureNode = scene._creature_nodes["E_TEST_1"]
	var pre_enemy_hp_text := e_node._hp_label.text
	var pre_attacker_status := p_node._status_label.text

	# 1. Tấn công quái vật địch (Ô 0): kiểm tra giữa animation tấn công (0.12s và 0.25s)
	scene._engine.attack_opposite_land(GameState.TEAM_PLAYER, p_c.id)

	await create_timer(0.12).timeout
	if e_node._hp_label.text != pre_enemy_hp_text:
		printerr("[LỖI] HP/Giáp địch bị trừ quá sớm ở 0.12s (trước khi anim tấn công xong)! Trước='%s', Hiện='%s'" % [pre_enemy_hp_text, e_node._hp_label.text])
		ok = false
	if p_node._status_label.text != pre_attacker_status:
		printerr("[LỖI] Trạng thái 'Đã đánh' hiện trước khi anim tấn công xong! Hiện='%s'" % p_node._status_label.text)
		ok = false

	await create_timer(0.13).timeout # tổng 0.25s — vẫn đang trong recover_tw của play_attack_anim (0.36s)
	if e_node._hp_label.text != pre_enemy_hp_text:
		printerr("[LỖI] HP/Giáp địch bị trừ quá sớm ở 0.25s (khi recover_tw tấn công chưa xong)! Trước='%s', Hiện='%s'" % [pre_enemy_hp_text, e_node._hp_label.text])
		ok = false

	# Chờ animation tấn công + trúng đòn hoàn tất
	var wait_sec := 0.0
	while scene._is_animating and wait_sec < 4.0:
		await create_timer(0.05).timeout
		wait_sec += 0.05

	var expected_hp_text := "HP %d/%d" % [e_c.hp, e_c.max_hp]
	if e_node._hp_label.text.find(expected_hp_text) < 0:
		printerr("[LỖI] Sau khi anim xong, HP địch không khớp! Kỳ vọng chứa '%s', Thực tế='%s'" % [expected_hp_text, e_node._hp_label.text])
		ok = false

	# 2. Tấn công Ô 1 trống -> trừ máu Chủ Tướng địch: kiểm tra giữa anim không bị trừ sớm
	var pre_hero_text: String = scene._enemy_hero_label.text
	scene._engine.attack_opposite_land(GameState.TEAM_PLAYER, p_c2.id)

	await create_timer(0.20).timeout
	if scene._enemy_hero_label.text != pre_hero_text:
		printerr("[LỖI] HP Chủ Tướng địch bị trừ trước khi anim tấn công xong! Trước='%s', Hiện='%s'" % [pre_hero_text, scene._enemy_hero_label.text])
		ok = false

	wait_sec = 0.0
	while scene._is_animating and wait_sec < 4.0:
		await create_timer(0.05).timeout
		wait_sec += 0.05

	if scene._enemy_hero_label.text != "Địch: 88/100":
		printerr("[LỖI] Sau khi anim xong, HP Chủ Tướng địch không đúng! Kỳ vọng='Địch: 88/100', Thực tế='%s'" % scene._enemy_hero_label.text)
		ok = false

	# 3. Các thuộc tính khác (Heal, Shield, ATK buff, Status BURN) trong bước SPELL: không đổi trước khi anim xong
	scene._engine.turn_manager.current_step = TurnManager.Step.SPELL
	var pre_p_hp := p_node._hp_label.text
	var pre_p_stats := p_node._stats_label.text
	var pre_e_status := e_node._status_label.text

	# Mô phỏng thay đổi chỉ số + phát signal giống CombatEngine
	p_c.hp = 26
	scene._on_creature_healed(p_c.id, 6)
	p_c.shield = 5
	scene._on_creature_shielded(p_c.id, 5)
	p_c.atk = 14
	scene._on_creature_buffed(p_c.id, "ATK", 4)
	e_c.statuses.append({"type": "BURN", "turns": 2, "value": 4})
	scene._on_creature_status_applied(e_c.id, "BURN", 2, 4)

	await create_timer(0.05).timeout
	if p_node._hp_label.text != pre_p_hp:
		printerr("[LỖI] HP/Giáp tăng trước khi anim heal/shield xong! Trước='%s', Hiện='%s'" % [pre_p_hp, p_node._hp_label.text])
		ok = false
	if p_node._stats_label.text != pre_p_stats:
		printerr("[LỖI] ATK tăng trước khi anim buff xong! Trước='%s', Hiện='%s'" % [pre_p_stats, p_node._stats_label.text])
		ok = false
	if e_node._status_label.text != pre_e_status:
		printerr("[LỖI] Trạng thái THIÊU ĐỐT hiện trước khi anim status xong! Trước='%s', Hiện='%s'" % [pre_e_status, e_node._status_label.text])
		ok = false

	wait_sec = 0.0
	while scene._is_animating and wait_sec < 4.0:
		await create_timer(0.05).timeout
		wait_sec += 0.05

	if p_node._hp_label.text != "HP 26/30 [+5 GIÁP]":
		printerr("[LỖI] Sau anim heal+shield, nhãn HP/Giáp sai! Thực tế='%s'" % p_node._hp_label.text)
		ok = false
	if p_node._stats_label.text.find("ATK 14") < 0:
		printerr("[LỖI] Sau anim buff, nhãn ATK sai! Thực tế='%s'" % p_node._stats_label.text)
		ok = false
	if e_node._status_label.text.find("THIÊU ĐỐT(2L)") < 0:
		printerr("[LỖI] Sau anim status, nhãn trạng thái sai! Thực tế='%s'" % e_node._status_label.text)
		ok = false

	print("=== Animation Stat Timing Test: %s ===" % ("ĐẠT" if ok else "THẤT BẠI"))
	quit(0 if ok else 1)
