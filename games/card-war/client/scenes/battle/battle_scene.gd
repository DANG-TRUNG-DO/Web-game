extends Control

const PvpClientScript = preload("res://scripts/platform/pvp_client.gd")

## BattleScene 5-Land (không Energy, toàn bộ Tiếng Việt).
## Quy trình 1 lượt: Rút bài (tự động) -> Đặt Quái Vật -> Dùng Phép -> Kĩ Năng -> Tấn Công -> Kết Thúc Lượt.

var _session: GameSession
var _api: ApiClient
var _catalog: CatalogData
var _engine: CombatEngine
var _pvp_client: PvpClientScript
var _current_stage_index: int = 0
var _match_idempotency_key: String = ""
var _match_start_msec: int = 0

var _player_land_slots: Array[LandSlot] = []
var _enemy_land_slots: Array[LandSlot] = []
var _creature_nodes: Dictionary = {} # creature_id -> CreatureNode

var _selected_hand_index: int = -1
var _last_attack_land_index: int = 2
var _anim_queue: Array[Dictionary] = []
var _is_animating: bool = false
var _ai_running: bool = false
var _pvp_pending_cmd: bool = false
var _pvp_cmd_sent_msec: int = 0
var _pvp_cmd_retried: bool = false
var _pvp_turn_deadline_local_msec: int = 0
var _pvp_last_timer_sec: int = -1
var _pending_pvp_snapshot: Dictionary = {}
var _pending_pvp_match_end: Dictionary = {}
var _pvp_hand_instance_ids: Array[String] = []

# Smooth Drag Physics state
var _drag_active: bool = false
var _drag_moved: bool = false
var _drag_hand_index: int = -1
var _drag_start_mouse: Vector2 = Vector2.ZERO
var _drag_origin_pos: Vector2 = Vector2.ZERO
var _drag_last_x: float = 0.0
var _drag_floating_card: CardUI = null
var _drag_source_card: CardUI = null

# UI controls
var _stage_selector: OptionButton
var _turn_label: Label
var _step_label: Label
var _player_hero_label: Label
var _enemy_hero_label: Label
var _deck_label: Label
var _banner_label: Label
var _hint_label: Label
var _end_turn_btn: Button
var _attack_all_btn: Button

var _hand_container: HBoxContainer
var _hand_card_uis: Array[CardUI] = []
var _fx_layer: Node2D
var _drag_overlay: _DragArrowOverlay
var _result_overlay: Control
var _result_title: Label
var _result_stats: Label


func _ready() -> void:
	_session = GameSession.get_or_create()
	_catalog = _session.catalog
	_api = ApiClient.new(_session.base_url, _session.access_token)
	add_child(_api)
	_build_layout()
	if _is_pvp():
		_init_pvp_match(_session.pvp_initial_match_data)
	else:
		_start_stage(_session.selected_stage_index)


func _is_pvp() -> bool:
	return _session != null and _session.battle_mode == "PVP" and _session.pvp_client != null


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var backdrop := _BattlefieldBackdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	# 1. Thanh HUD trên cùng (co giãn vừa khít chiều ngang cửa sổ)
	var hud_bar := PanelContainer.new()
	hud_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_bar.offset_left = 12
	hud_bar.offset_top = 8
	hud_bar.offset_right = -12
	hud_bar.offset_bottom = 58
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.09, 0.11, 0.18, 0.92)
	hud_style.border_width_left = 2
	hud_style.border_width_top = 2
	hud_style.border_width_right = 2
	hud_style.border_width_bottom = 2
	hud_style.border_color = Color(0.28, 0.36, 0.54)
	hud_style.corner_radius_top_left = 10
	hud_style.corner_radius_top_right = 10
	hud_style.corner_radius_bottom_left = 10
	hud_style.corner_radius_bottom_right = 10
	hud_style.content_margin_left = 12
	hud_style.content_margin_right = 12
	hud_bar.add_theme_stylebox_override("panel", hud_style)
	add_child(hud_bar)

	var hud_row := HBoxContainer.new()
	hud_row.add_theme_constant_override("separation", 8)
	hud_bar.add_child(hud_row)

	var menu_btn := Button.new()
	menu_btn.text = "Menu"
	menu_btn.custom_minimum_size = Vector2(58, 34)
	menu_btn.pressed.connect(func():
		if _is_pvp():
			if _engine != null and not _engine.turn_manager.is_game_over() and _pvp_client != null:
				_pvp_client.send_surrender()
			_cleanup_pvp_client()
		get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	)
	hud_row.add_child(menu_btn)

	_stage_selector = OptionButton.new()
	_stage_selector.custom_minimum_size = Vector2(165, 32)
	_stage_selector.clip_text = true
	for s in _catalog.stages:
		_stage_selector.add_item("%s [%s]" % [s.display_name, s.difficulty])
	_stage_selector.item_selected.connect(func(idx: int): _start_stage(idx))
	hud_row.add_child(_stage_selector)

	_player_hero_label = _make_hud_label("Ta: 100/100", Color(0.36, 0.92, 0.56), 13)
	hud_row.add_child(_player_hero_label)

	_enemy_hero_label = _make_hud_label("Địch: 100/100", Color(1.0, 0.45, 0.42), 13)
	hud_row.add_child(_enemy_hero_label)

	_turn_label = _make_hud_label("LƯỢT 1", Color(1.0, 0.88, 0.35), 14)
	hud_row.add_child(_turn_label)

	_step_label = _make_hud_label("Bước: 1. Đặt Quái Vật", Color(0.42, 0.86, 1.0), 13)
	_step_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_label.clip_text = true
	hud_row.add_child(_step_label)

	_deck_label = _make_hud_label("Kho: 10 | Bỏ: 0", Color(0.84, 0.88, 0.96), 12)
	hud_row.add_child(_deck_label)

	_attack_all_btn = Button.new()
	_attack_all_btn.text = "Đánh Hết"
	_attack_all_btn.custom_minimum_size = Vector2(90, 34)
	_attack_all_btn.pressed.connect(_on_attack_all_pressed)
	hud_row.add_child(_attack_all_btn)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = "Kết Thúc Lượt"
	_end_turn_btn.custom_minimum_size = Vector2(118, 34)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	hud_row.add_child(_end_turn_btn)

	# 2. Thông báo hành động giữa màn
	_banner_label = Label.new()
	_banner_label.position = Vector2(220, 62)
	_banner_label.size = Vector2(840, 24)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 16)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_banner_label.add_theme_constant_override("outline_size", 4)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_label)

	# 3. Vùng thả Phép toàn sân
	var arena_drop := _ArenaDropZone.new()
	arena_drop.position = Vector2(40, 84)
	arena_drop.size = Vector2(1200, 492)
	arena_drop.card_dropped_on_arena.connect(_on_card_dropped_on_arena)
	add_child(arena_drop)

	# 4. Hàng 5 Ô Land Địch (Trên) & 5 Ô Land Người Chơi (Dưới) đối diện thẳng cột
	var enemy_row := HBoxContainer.new()
	enemy_row.position = Vector2(40, 86)
	enemy_row.size = Vector2(1200, 236)
	enemy_row.add_theme_constant_override("separation", 20)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(enemy_row)

	var player_row := HBoxContainer.new()
	player_row.position = Vector2(40, 334)
	player_row.size = Vector2(1200, 236)
	player_row.add_theme_constant_override("separation", 20)
	player_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(player_row)

	_enemy_land_slots.clear()
	_player_land_slots.clear()
	for i in range(GameState.LAND_COUNT):
		var e_slot := LandSlot.new()
		e_slot.setup(GameState.TEAM_ENEMY, i)
		e_slot.land_clicked.connect(_on_land_clicked)
		enemy_row.add_child(e_slot)
		_enemy_land_slots.append(e_slot)

		var p_slot := LandSlot.new()
		p_slot.setup(GameState.TEAM_PLAYER, i)
		p_slot.creature_card_dropped.connect(_on_creature_card_dropped_on_land)
		p_slot.land_clicked.connect(_on_land_clicked)
		p_slot.recall_pressed.connect(_on_recall_pressed)
		p_slot.skill_pressed.connect(_on_skill_pressed)
		p_slot.attack_pressed.connect(_on_attack_pressed)
		player_row.add_child(p_slot)
		_player_land_slots.append(p_slot)

	# 5. Dòng hướng dẫn
	_hint_label = Label.new()
	_hint_label.position = Vector2(60, 578)
	_hint_label.size = Vector2(1160, 22)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_label)

	# 6. Khay bài trên tay (thu nhỏ chiều cao gấp đôi để dành không gian cho sân đấu)
	var hand_bg := Panel.new()
	hand_bg.position = Vector2(40, 604)
	hand_bg.size = Vector2(1200, 108)
	var hand_style := StyleBoxFlat.new()
	hand_style.bg_color = Color(0.08, 0.10, 0.16, 0.85)
	hand_style.border_width_top = 3
	hand_style.border_color = Color(0.28, 0.36, 0.56)
	hand_style.corner_radius_top_left = 14
	hand_style.corner_radius_top_right = 14
	hand_bg.add_theme_stylebox_override("panel", hand_style)
	hand_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_bg)

	var hand_center := CenterContainer.new()
	hand_center.position = Vector2(40, 608)
	hand_center.size = Vector2(1200, 100)
	hand_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_center)

	_hand_container = HBoxContainer.new()
	_hand_container.add_theme_constant_override("separation", 10)
	_hand_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_center.add_child(_hand_container)

	_fx_layer = Node2D.new()
	_fx_layer.z_index = 150
	add_child(_fx_layer)

	_drag_overlay = _DragArrowOverlay.new()
	_drag_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drag_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_overlay.z_index = 180
	add_child(_drag_overlay)

	_build_result_overlay()


func _build_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.04, 0.05, 0.09, 0.80)
	_result_overlay.visible = false
	_result_overlay.z_index = 250
	add_child(_result_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 280)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.15, 0.24, 1.0)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(0.96, 0.78, 0.25)
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 18
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 36)
	_result_title.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_result_title.add_theme_constant_override("outline_size", 6)
	vbox.add_child(_result_title)

	_result_stats = Label.new()
	_result_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_stats.add_theme_font_size_override("font_size", 16)
	_result_stats.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	vbox.add_child(_result_stats)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var menu_btn := Button.new()
	menu_btn.text = "Menu Chính"
	menu_btn.custom_minimum_size = Vector2(130, 42)
	menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	btn_row.add_child(menu_btn)

	var replay_btn := Button.new()
	replay_btn.text = "Chơi Lại"
	replay_btn.custom_minimum_size = Vector2(130, 42)
	replay_btn.pressed.connect(func(): _start_stage(_current_stage_index))
	btn_row.add_child(replay_btn)

	var next_btn := Button.new()
	next_btn.text = "Màn Kế Tiếp"
	next_btn.custom_minimum_size = Vector2(130, 42)
	next_btn.pressed.connect(func(): _start_stage((_current_stage_index + 1) % _catalog.stages.size()))
	btn_row.add_child(next_btn)


func _start_stage(stage_index: int) -> void:
	_current_stage_index = clampi(stage_index, 0, _catalog.stages.size() - 1)
	_session.selected_stage_index = _current_stage_index
	_match_idempotency_key = GameSession.generate_uuid_v4()
	_match_start_msec = Time.get_ticks_msec()
	if _stage_selector != null:
		_stage_selector.select(_current_stage_index)

	_anim_queue.clear()
	_is_animating = false
	_ai_running = false
	_selected_hand_index = -1
	_result_overlay.visible = false

	_engine = CombatEngine.new()
	_engine.match_started.connect(func(_s): _sync_board_slots())
	_engine.board_updated.connect(_on_board_updated)
	_engine.turn_changed.connect(_on_turn_changed)
	_engine.step_changed.connect(func(_step):
		if not _is_animating and not _ai_running:
			_sync_board_slots()
		_refresh_hud()
		_rebuild_hand()
		_refresh_highlights()
	)
	_engine.hand_updated.connect(_on_hand_updated)
	_engine.creature_summoned.connect(_on_creature_summoned)
	_engine.creature_recalled.connect(_on_creature_recalled)
	_engine.spell_cast.connect(_on_spell_cast)
	_engine.skill_activated.connect(_on_skill_activated)
	_engine.attack_executed.connect(_on_attack_executed)
	_engine.creature_damaged.connect(_on_creature_damaged)
	_engine.hero_damaged.connect(_on_hero_damaged)
	_engine.creature_healed.connect(_on_creature_healed)
	_engine.creature_shielded.connect(_on_creature_shielded)
	_engine.creature_buffed.connect(_on_creature_buffed)
	_engine.creature_status_applied.connect(_on_creature_status_applied)
	_engine.creature_immune.connect(_on_creature_immune)
	_engine.creature_died.connect(_on_creature_died)
	_engine.match_ended.connect(_on_match_ended)

	var stage := _catalog.stages[_current_stage_index]
	_engine.start_match(
		stage,
		_session.get_active_deck_card_defs(),
		_catalog.build_card_list(stage.enemy_deck)
	)
	_sync_board_slots()
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()


func _on_board_updated() -> void:
	if _is_animating or _ai_running:
		_enqueue_anim({"type": "sync_board"})
	else:
		_sync_board_slots()


func _sync_board_slots() -> void:
	if _engine == null or _engine.state == null:
		return
	_creature_nodes.clear()

	for i in range(GameState.LAND_COUNT):
		var p_inst := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
		var p_slot := _player_land_slots[i]
		if p_inst != null and p_inst.is_alive():
			var p_node := p_slot.bind_creature(p_inst)
			if not p_node.creature_clicked.is_connected(_on_creature_clicked):
				p_node.creature_clicked.connect(_on_creature_clicked)
			if not p_node.card_dropped_on_creature.is_connected(_on_card_dropped_on_creature):
				p_node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
			_creature_nodes[p_inst.id] = p_node
			var interactive := _engine.turn_manager.is_player_active() and not _ai_running
			var skill_chk := _engine.can_activate_skill(GameState.TEAM_PLAYER, p_inst.id)
			var atk_chk := _engine.can_attack_with_creature(GameState.TEAM_PLAYER, p_inst.id)
			p_slot.update_action_buttons(
				interactive and _engine.can_recall_creature(GameState.TEAM_PLAYER, i),
				interactive and bool(skill_chk["ok"]),
				str(skill_chk["reason"]),
				interactive and bool(atk_chk["ok"])
			)
		else:
			p_slot.clear_creature()

		var e_inst := _engine.state.get_creature_at(GameState.TEAM_ENEMY, i)
		var e_slot := _enemy_land_slots[i]
		if e_inst != null and e_inst.is_alive():
			var e_node := e_slot.bind_creature(e_inst)
			if not e_node.creature_clicked.is_connected(_on_creature_clicked):
				e_node.creature_clicked.connect(_on_creature_clicked)
			if not e_node.card_dropped_on_creature.is_connected(_on_card_dropped_on_creature):
				e_node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
			_creature_nodes[e_inst.id] = e_node
		else:
			e_slot.clear_creature()

	_refresh_hud()


func _on_turn_changed(team: String, turn_num: int) -> void:
	_selected_hand_index = -1
	_banner_label.text = "LƯỢT CỦA BẠN (Lượt %d) — Tự động rút 1 lá!" % turn_num if team == GameState.TEAM_PLAYER else "LƯỢT ĐỐI THỦ (Lượt %d)" % turn_num
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()


func _on_hand_updated(team: String) -> void:
	if team == GameState.TEAM_PLAYER and not _is_animating and not _ai_running:
		_rebuild_hand()
		_refresh_hud()


func _on_creature_summoned(team: String, land_idx: int, inst: CreatureInstance) -> void:
	var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
	_banner_label.text = "%s đặt %s lên Ô Đất %d (Nội tại: %s)" % [who, inst.def.display_name, land_idx + 1, inst.def.passive_name]
	if team == GameState.TEAM_ENEMY:
		_enqueue_anim({"type": "sync_board"})
		_enqueue_anim({"type": "pause", "sec": 0.16})


func _on_creature_recalled(_team: String, land_idx: int, card: CardDef) -> void:
	_banner_label.text = "Đã thu hồi %s từ Ô Đất %d về tay." % [card.display_name if card != null else "Quái vật", land_idx + 1]


func _on_spell_cast(team: String, card: CardDef, _target_ids: PackedStringArray) -> void:
	var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
	_enqueue_anim({"type": "banner", "text": "%s dùng phép: %s!" % [who, card.display_name]})


func _on_skill_activated(team: String, creature_id: String, skill_name: String) -> void:
	var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
	_enqueue_anim({
		"type": "skill_cast",
		"team": team,
		"creature_id": creature_id,
		"skill_name": skill_name,
		"banner": "%s kích hoạt kĩ năng đặc biệt: %s!" % [who, skill_name],
	})


func _on_attack_executed(attacker_id: String, target_id: String, target_land: int, hit_hero: bool) -> void:
	_last_attack_land_index = target_land
	_enqueue_anim({
		"type": "attack",
		"attacker_id": attacker_id,
		"target_id": target_id,
		"target_land": target_land,
		"hit_hero": hit_hero,
	})


func _on_creature_damaged(creature_id: String, hp_dmg: int, shield_abs: int, source_type: String) -> void:
	_enqueue_anim({"type": "hit", "creature_id": creature_id, "hp_dmg": hp_dmg, "shield_abs": shield_abs, "source_type": source_type})


func _on_hero_damaged(team: String, damage: int, _remaining: int) -> void:
	_enqueue_anim({"type": "hero_hit", "team": team, "damage": damage, "land_index": _last_attack_land_index})


func _on_creature_healed(creature_id: String, amount: int) -> void:
	if not _ai_running and not _is_animating and _engine.turn_manager.can_summon():
		if _creature_nodes.has(creature_id) and is_instance_valid(_creature_nodes[creature_id]):
			var node: CreatureNode = _creature_nodes[creature_id]
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -24), "+%d HP" % amount, Color(0.32, 0.96, 0.48))
			node.refresh_from_instance()
		return
	_enqueue_anim({"type": "heal", "creature_id": creature_id, "amount": amount})


func _on_creature_shielded(creature_id: String, amount: int) -> void:
	if not _ai_running and not _is_animating and _engine.turn_manager.can_summon():
		if _creature_nodes.has(creature_id) and is_instance_valid(_creature_nodes[creature_id]):
			var node: CreatureNode = _creature_nodes[creature_id]
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -24), "+%d GIÁP" % amount, Color(0.42, 0.80, 1.0))
			node.refresh_from_instance()
		return
	_enqueue_anim({"type": "shield", "creature_id": creature_id, "amount": amount})


func _on_creature_buffed(creature_id: String, stat_name: String, amount: int) -> void:
	if not _ai_running and not _is_animating and _engine.turn_manager.can_summon():
		if _creature_nodes.has(creature_id) and is_instance_valid(_creature_nodes[creature_id]):
			var node: CreatureNode = _creature_nodes[creature_id]
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -24), "+%d %s" % [amount, stat_name], Color(1.0, 0.86, 0.24))
			node.refresh_from_instance()
		return
	_enqueue_anim({"type": "buff", "creature_id": creature_id, "stat_name": stat_name, "amount": amount})


func _on_creature_status_applied(creature_id: String, status_type: String, _turns: int, _value: int) -> void:
	_enqueue_anim({"type": "status", "creature_id": creature_id, "status_type": status_type})


func _on_creature_immune(creature_id: String, _status_type: String) -> void:
	_enqueue_anim({"type": "immune", "creature_id": creature_id})


func _on_creature_died(_team: String, _land_idx: int, creature_id: String) -> void:
	_enqueue_anim({"type": "death", "creature_id": creature_id})


func _on_match_ended(winner: String, summary: Dictionary) -> void:
	_enqueue_anim({"type": "match_end", "winner": winner, "summary": summary})


func _enqueue_anim(event: Dictionary) -> void:
	_anim_queue.append(event)
	if not _is_animating:
		_process_anim_queue()


func _process_anim_queue() -> void:
	_is_animating = true
	_update_controls_enabled()

	while not _anim_queue.is_empty():
		var ev: Dictionary = _anim_queue.pop_front()
		match str(ev.get("type", "")):
			"sync_board":
				_sync_board_slots()
			"pause":
				await get_tree().create_timer(float(ev.get("sec", 0.14))).timeout
			"banner":
				_banner_label.text = str(ev["text"])
				await get_tree().create_timer(0.14).timeout
			"skill_cast":
				_banner_label.text = str(ev.get("banner", ""))
				var sc_id := str(ev.get("creature_id", ""))
				var s_name := str(ev.get("skill_name", "Kĩ năng"))
				if _creature_nodes.has(sc_id) and is_instance_valid(_creature_nodes[sc_id]):
					var sc_node: CreatureNode = _creature_nodes[sc_id]
					if sc_node.is_inside_tree():
						await sc_node.play_skill_cast_anim(s_name, _fx_layer)
				else:
					await get_tree().create_timer(0.14).timeout
			"attack":
				var atk_id := str(ev["attacker_id"])
				var target_id := str(ev["target_id"])
				if _creature_nodes.has(atk_id):
					var atk_node: CreatureNode = _creature_nodes[atk_id]
					if is_instance_valid(atk_node) and atk_node.is_inside_tree():
						var target_pos := atk_node.get_fx_center() + Vector2(0, -180 if atk_node.creature.team == GameState.TEAM_PLAYER else 180)
						if not target_id.is_empty() and _creature_nodes.has(target_id):
							var t_node: CreatureNode = _creature_nodes[target_id]
							if is_instance_valid(t_node) and t_node.is_inside_tree():
								target_pos = t_node.get_fx_center()
						await atk_node.play_attack_anim(target_pos)
			"hit":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					var h_node: CreatureNode = _creature_nodes[cid]
					if is_instance_valid(h_node) and h_node.is_inside_tree():
						if _is_pvp() and h_node.creature != null and ev.has("hp_after"):
							h_node.creature.hp = int(ev["hp_after"])
							h_node.creature.shield = int(ev.get("shield_after", h_node.creature.shield))
							h_node.refresh_from_instance()
						await h_node.play_hit_anim(
							int(ev["hp_dmg"]), int(ev["shield_abs"]), str(ev["source_type"]), _fx_layer
						)
			"hero_hit":
				var target_team := str(ev["team"])
				var land_idx := clampi(int(ev.get("land_index", 2)), 0, GameState.LAND_COUNT - 1)
				var slot_list := _enemy_land_slots if target_team == GameState.TEAM_ENEMY else _player_land_slots
				var pos := Vector2(640, 120) if target_team == GameState.TEAM_ENEMY else Vector2(640, 440)
				if land_idx < slot_list.size() and is_instance_valid(slot_list[land_idx]):
					pos = slot_list[land_idx].get_global_rect().get_center()
				CombatVfx.spawn_hit_impact(_fx_layer, pos, "ATTACK", false)
				FloatingText.spawn(_fx_layer, pos + Vector2(0, -22), "TRỰC DIỆN -%d HP!" % int(ev["damage"]), Color(1.0, 0.25, 0.25))
				_refresh_hud()
				await get_tree().create_timer(0.24).timeout
			"heal":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					await (_creature_nodes[cid] as CreatureNode).play_heal_anim(int(ev["amount"]), _fx_layer)
			"shield":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					await (_creature_nodes[cid] as CreatureNode).play_shield_anim(int(ev["amount"]), _fx_layer)
			"buff":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					await (_creature_nodes[cid] as CreatureNode).play_buff_anim(str(ev["stat_name"]), int(ev["amount"]), _fx_layer)
			"status":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					var txt := "THIÊU ĐỐT!" if str(ev["status_type"]) == "BURN" else "TRÚNG ĐỘC!"
					FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -34), txt, Color(1.0, 0.56, 0.18))
					await get_tree().create_timer(0.12).timeout
			"immune":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -34), "MIỄN NHIỄM!", Color(0.50, 0.90, 1.0))
					await get_tree().create_timer(0.12).timeout
			"death":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					var d_node: CreatureNode = _creature_nodes[cid]
					if is_instance_valid(d_node) and d_node.is_inside_tree():
						await d_node.play_death_anim(_fx_layer)
			"pvp_summon":
				var team := str(ev.get("team", GameState.TEAM_PLAYER))
				var land_idx := int(ev.get("land_index", 0))
				var raw_creature: Variant = ev.get("creature", null)
				var inst := _hydrate_pvp_creature(raw_creature, team, land_idx)
				if inst != null and _engine != null and _engine.state != null:
					_engine.state.set_creature_at(team, land_idx, inst)
					_sync_board_slots()
					var slot_list := _player_land_slots if team == GameState.TEAM_PLAYER else _enemy_land_slots
					if land_idx >= 0 and land_idx < slot_list.size():
						var slot := slot_list[land_idx]
						slot.play_summon_drop_anim()
						if is_instance_valid(slot.creature_node):
							FloatingText.spawn(_fx_layer, slot.creature_node.get_fx_center() + Vector2(0, -16), "TRIỆU HỒI!", Color(1.0, 0.90, 0.30))
					var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
					_banner_label.text = "%s đặt %s lên Ô Đất %d" % [who, inst.def.display_name, land_idx + 1]
					await get_tree().create_timer(0.18).timeout
			"pvp_recall":
				var team := str(ev.get("team", GameState.TEAM_PLAYER))
				var land_idx := int(ev.get("land_index", 0))
				if _engine != null and _engine.state != null:
					_engine.state.set_creature_at(team, land_idx, null)
					_sync_board_slots()
				_banner_label.text = "Đã thu hồi quái vật từ Ô Đất %d." % (land_idx + 1)
				await get_tree().create_timer(0.10).timeout
			"match_end":
				_show_result_overlay(str(ev["winner"]), ev["summary"])
			"pvp_match_end":
				_show_pvp_result_overlay(ev["data"])

	_is_animating = false
	if _is_pvp() and not _pending_pvp_snapshot.is_empty():
		var snap := _pending_pvp_snapshot
		_pending_pvp_snapshot = {}
		_apply_pvp_snapshot(snap)
	else:
		_sync_board_slots()
		_rebuild_hand()
		_refresh_highlights()
		_update_controls_enabled()

	if not _pending_pvp_match_end.is_empty():
		var end_data := _pending_pvp_match_end
		_pending_pvp_match_end = {}
		_show_pvp_result_overlay(end_data)


func _can_player_act() -> bool:
	return not _is_animating and not _ai_running and not _pvp_pending_cmd and _engine != null and _engine.turn_manager.is_player_active()


func _send_pvp_command(send_fn: Callable) -> void:
	_pvp_pending_cmd = true
	_pvp_cmd_retried = false
	_pvp_cmd_sent_msec = Time.get_ticks_msec()
	_selected_hand_index = -1
	_update_controls_enabled()
	_rebuild_hand()
	_refresh_highlights()
	send_fn.call()


func _on_card_clicked(hand_index: int) -> void:
	if not _can_player_act():
		return
	var hand := _engine.state.player_deck.hand
	if hand_index < 0 or hand_index >= hand.size():
		return
	var card: CardDef = hand[hand_index]
	if card.is_spell_card() and not card.requires_target():
		if _is_pvp():
			var card_iid := _pvp_hand_instance_id(hand_index)
			_send_pvp_command(func(): _pvp_client.send_cast_spell(hand_index, "", card_iid))
			return
		if _engine.cast_spell(GameState.TEAM_PLAYER, hand_index, ""):
			_selected_hand_index = -1
			_rebuild_hand()
			_refresh_highlights()
		return

	_selected_hand_index = -1 if _selected_hand_index == hand_index else hand_index
	_rebuild_hand()
	_refresh_highlights()


func _on_card_press_started(hand_index: int, card_global_rect: Rect2) -> void:
	if not _can_player_act():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	_cleanup_drag_visuals()
	_drag_active = true
	_drag_moved = false
	_drag_hand_index = hand_index
	_drag_start_mouse = get_global_mouse_position()
	_drag_origin_pos = card_global_rect.get_center()
	_drag_last_x = _drag_start_mouse.x
	if hand_index < _hand_card_uis.size():
		_drag_source_card = _hand_card_uis[hand_index]


func _process(delta: float) -> void:
	if _is_pvp():
		if _pvp_pending_cmd:
			var elapsed := Time.get_ticks_msec() - _pvp_cmd_sent_msec
			if not _pvp_cmd_retried and elapsed > 5000:
				_pvp_cmd_retried = true
				if _pvp_client != null:
					_pvp_client.retry_last_command()
			elif elapsed > 10000:
				_pvp_pending_cmd = false
				_pvp_cmd_retried = false
				if _pvp_client != null:
					_pvp_client.request_snapshot()
				_update_controls_enabled()
				_rebuild_hand()
		if _pvp_turn_deadline_local_msec > 0 and _engine != null and _engine.state != null and not _engine.turn_manager.is_game_over():
			var rem_sec := maxi(0, int(ceil(float(_pvp_turn_deadline_local_msec - Time.get_ticks_msec()) / 1000.0)))
			if rem_sec != _pvp_last_timer_sec:
				_pvp_last_timer_sec = rem_sec
				_turn_label.text = "LƯỢT %d • %ds" % [_engine.state.turn_number, rem_sec]

	if not _drag_active:
		return
	var mouse_pos := get_global_mouse_position()
	if not _drag_moved:
		if mouse_pos.distance_to(_drag_start_mouse) < 8.0:
			return
		_begin_floating_card_drag()

	if is_instance_valid(_drag_floating_card):
		var target_pos := mouse_pos - _drag_floating_card.size * 0.5
		_drag_floating_card.global_position = _drag_floating_card.global_position.lerp(target_pos, minf(1.0, delta * 26.0))
		var vx := mouse_pos.x - _drag_last_x
		_drag_last_x = mouse_pos.x
		var target_rot := clampf(vx * 0.018, -0.32, 0.32)
		_drag_floating_card.rotation = lerpf(_drag_floating_card.rotation, target_rot, minf(1.0, delta * 18.0))

	_update_drag_hover_targets(mouse_pos)


func _input(event: InputEvent) -> void:
	if not _drag_active:
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_pos := get_global_mouse_position()
		var was_moved := _drag_moved
		var hand_idx := _drag_hand_index
		_drag_active = false
		_drag_moved = false
		_clear_all_land_hover()
		if _drag_overlay != null:
			_drag_overlay.stop_drag()

		if not was_moved:
			_cleanup_drag_visuals()
			_on_card_clicked(hand_idx)
		else:
			_finish_floating_card_drag(hand_idx, mouse_pos)


func _begin_floating_card_drag() -> void:
	_drag_moved = true
	_selected_hand_index = _drag_hand_index
	if is_instance_valid(_drag_source_card):
		_drag_source_card.set_dragging_hidden(true)

	if _drag_hand_index >= 0 and _drag_hand_index < _engine.state.player_deck.hand.size():
		var card_def: CardDef = _engine.state.player_deck.hand[_drag_hand_index]
		_drag_floating_card = CardUI.new()
		_drag_floating_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drag_floating_card.z_index = 200
		add_child(_drag_floating_card)
		_drag_floating_card.setup(_drag_hand_index, card_def, true, true, _catalog)
		_drag_floating_card.pivot_offset = _drag_floating_card.size * 0.5
		_drag_floating_card.global_position = _drag_origin_pos - _drag_floating_card.size * 0.5
		_drag_floating_card.scale = Vector2(1.06, 1.06)

		if _drag_overlay != null:
			var col := Color(0.36, 0.96, 0.56) if card_def.is_creature_card() else Color(0.86, 0.56, 1.0)
			_drag_overlay.start_drag(_drag_origin_pos, col)
	_refresh_highlights()


func _update_drag_hover_targets(mouse_pos: Vector2) -> void:
	if _drag_hand_index < 0 or _drag_hand_index >= _engine.state.player_deck.hand.size():
		return
	var card_def: CardDef = _engine.state.player_deck.hand[_drag_hand_index]
	if card_def.is_creature_card():
		for i in range(_player_land_slots.size()):
			var slot := _player_land_slots[i]
			var hovered := slot.get_global_rect().has_point(mouse_pos) and bool(_engine.can_summon_creature(GameState.TEAM_PLAYER, _drag_hand_index, i)["ok"])
			slot.set_drag_hover(hovered)


func _clear_all_land_hover() -> void:
	for slot in _player_land_slots:
		slot.set_drag_hover(false)


func _finish_floating_card_drag(hand_idx: int, mouse_pos: Vector2) -> void:
	if hand_idx < 0 or hand_idx >= _engine.state.player_deck.hand.size():
		_animate_card_snap_back()
		return
	var card_def: CardDef = _engine.state.player_deck.hand[hand_idx]

	if card_def.is_creature_card():
		for i in range(_player_land_slots.size()):
			var slot := _player_land_slots[i]
			if slot.get_global_rect().has_point(mouse_pos) and bool(_engine.can_summon_creature(GameState.TEAM_PLAYER, hand_idx, i)["ok"]):
				await _animate_card_drop_to(slot.get_global_rect().get_center())
				_on_creature_card_dropped_on_land(hand_idx, i)
				return
	elif card_def.is_spell_card():
		if not card_def.requires_target() and mouse_pos.y < 596.0:
			await _animate_card_drop_to(Vector2(640, 280))
			if _is_pvp():
				var card_iid := _pvp_hand_instance_id(hand_idx)
				_send_pvp_command(func(): _pvp_client.send_cast_spell(hand_idx, "", card_iid))
				return
			if _engine.cast_spell(GameState.TEAM_PLAYER, hand_idx, ""):
				_selected_hand_index = -1
				_rebuild_hand()
				_refresh_highlights()
			return
		for cid in _creature_nodes.keys():
			var node: CreatureNode = _creature_nodes[cid]
			if is_instance_valid(node) and node.get_global_rect().has_point(mouse_pos):
				if bool(_engine.can_cast_spell(GameState.TEAM_PLAYER, hand_idx, cid)["ok"]):
					await _animate_card_drop_to(node.get_fx_center())
					if _is_pvp():
						var card_iid := _pvp_hand_instance_id(hand_idx)
						_send_pvp_command(func(): _pvp_client.send_cast_spell(hand_idx, cid, card_iid))
						return
					if _engine.cast_spell(GameState.TEAM_PLAYER, hand_idx, cid):
						_selected_hand_index = -1
						_rebuild_hand()
						_refresh_highlights()
					return

	await _animate_card_snap_back()


func _animate_card_drop_to(target_center: Vector2) -> void:
	var card_node := _drag_floating_card
	_drag_floating_card = null
	if is_instance_valid(card_node) and card_node.is_inside_tree():
		var dest := target_center - card_node.size * 0.5
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(card_node, "global_position", dest, 0.11).set_ease(Tween.EASE_IN)
		tw.tween_property(card_node, "scale", Vector2(0.45, 0.45), 0.11)
		tw.tween_property(card_node, "rotation", 0.0, 0.11)
		tw.tween_property(card_node, "modulate:a", 0.0, 0.11)
		await tw.finished
		if is_instance_valid(card_node):
			card_node.queue_free()
	_cleanup_drag_visuals()


func _animate_card_snap_back() -> void:
	var card_node := _drag_floating_card
	_drag_floating_card = null
	if is_instance_valid(card_node) and card_node.is_inside_tree():
		var dest := _drag_origin_pos - card_node.size * 0.5
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(card_node, "global_position", dest, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(card_node, "scale", Vector2.ONE, 0.16)
		tw.tween_property(card_node, "rotation", 0.0, 0.16)
		await tw.finished
		if is_instance_valid(card_node):
			card_node.queue_free()
	_cleanup_drag_visuals()
	_selected_hand_index = -1
	_refresh_highlights()


func _cleanup_drag_visuals() -> void:
	if is_instance_valid(_drag_floating_card):
		_drag_floating_card.queue_free()
	_drag_floating_card = null
	if is_instance_valid(_drag_source_card):
		_drag_source_card.set_dragging_hidden(false)
	_drag_source_card = null


func _on_creature_card_dropped_on_land(hand_index: int, land_index: int) -> void:
	if _drag_overlay != null:
		_drag_overlay.stop_drag()
	if not _can_player_act():
		return
	if _is_pvp():
		var card_iid := _pvp_hand_instance_id(hand_index)
		_send_pvp_command(func(): _pvp_client.send_summon(hand_index, land_index, card_iid))
		return
	if _engine.summon_creature(GameState.TEAM_PLAYER, hand_index, land_index, _catalog):
		_selected_hand_index = -1
		_rebuild_hand()
		_refresh_highlights()
		if land_index >= 0 and land_index < _player_land_slots.size():
			var slot := _player_land_slots[land_index]
			slot.play_summon_drop_anim()
			if is_instance_valid(slot.creature_node):
				FloatingText.spawn(_fx_layer, slot.creature_node.get_fx_center() + Vector2(0, -16), "TRIỆU HỒI!", Color(1.0, 0.90, 0.30))
	else:
		var chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, hand_index, land_index)
		_banner_label.text = str(chk.get("reason", "Không thể đặt lên Ô Đất này"))


func _on_land_clicked(land_index: int, team: String) -> void:
	if not _can_player_act():
		return
	if _selected_hand_index < 0 or _selected_hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[_selected_hand_index]
	if card.is_creature_card() and team == GameState.TEAM_PLAYER:
		_on_creature_card_dropped_on_land(_selected_hand_index, land_index)


func _on_creature_clicked(creature_id: String) -> void:
	if not _can_player_act():
		return
	if _selected_hand_index < 0 or _selected_hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[_selected_hand_index]
	if card.is_creature_card():
		var c := _engine.state.get_creature_by_id(creature_id)
		if c != null and c.team == GameState.TEAM_PLAYER:
			_on_creature_card_dropped_on_land(_selected_hand_index, c.land_index)
		return

	if card.is_spell_card():
		if _is_pvp():
			var idx := _selected_hand_index
			var card_iid := _pvp_hand_instance_id(idx)
			_send_pvp_command(func(): _pvp_client.send_cast_spell(idx, creature_id, card_iid))
			return
		if _engine.cast_spell(GameState.TEAM_PLAYER, _selected_hand_index, creature_id):
			_selected_hand_index = -1
			_rebuild_hand()
			_refresh_highlights()


func _on_card_dropped_on_creature(hand_index: int, creature_id: String) -> void:
	if not _can_player_act():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	if card.is_creature_card():
		var c := _engine.state.get_creature_by_id(creature_id)
		if c != null and c.team == GameState.TEAM_PLAYER:
			_on_creature_card_dropped_on_land(hand_index, c.land_index)
	elif card.is_spell_card():
		if _is_pvp():
			var card_iid := _pvp_hand_instance_id(hand_index)
			_send_pvp_command(func(): _pvp_client.send_cast_spell(hand_index, creature_id, card_iid))
			return
		if _engine.cast_spell(GameState.TEAM_PLAYER, hand_index, creature_id):
			_selected_hand_index = -1
			_rebuild_hand()
			_refresh_highlights()


func _on_card_dropped_on_arena(hand_index: int) -> void:
	if not _can_player_act():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	if card.is_spell_card() and not card.requires_target():
		if _is_pvp():
			var card_iid := _pvp_hand_instance_id(hand_index)
			_send_pvp_command(func(): _pvp_client.send_cast_spell(hand_index, "", card_iid))
			return
		if _engine.cast_spell(GameState.TEAM_PLAYER, hand_index, ""):
			_selected_hand_index = -1
			_rebuild_hand()
			_refresh_highlights()


func _on_recall_pressed(land_index: int) -> void:
	if not _can_player_act():
		return
	if _is_pvp():
		_send_pvp_command(func(): _pvp_client.send_recall(land_index))
		return
	_engine.recall_creature(GameState.TEAM_PLAYER, land_index)


func _on_skill_pressed(creature_id: String) -> void:
	if not _can_player_act():
		return
	if _is_pvp():
		_send_pvp_command(func(): _pvp_client.send_activate_skill(creature_id))
		return
	_engine.activate_skill(GameState.TEAM_PLAYER, creature_id)


func _on_attack_pressed(creature_id: String) -> void:
	if not _can_player_act():
		return
	if _is_pvp():
		_send_pvp_command(func(): _pvp_client.send_attack(creature_id))
		return
	if _engine.attack_opposite_land(GameState.TEAM_PLAYER, creature_id):
		if not _engine.turn_manager.is_game_over() and not _has_any_ready_attacker():
			_auto_end_turn_after_attack()


func _on_attack_all_pressed() -> void:
	if not _can_player_act():
		return
	if _is_pvp():
		_send_pvp_command(func(): _pvp_client.send_attack_all())
		return
	var attacked := false
	for i in range(GameState.LAND_COUNT):
		if _engine.turn_manager.is_game_over():
			break
		var c := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
		if c != null and c.is_alive() and not c.has_attacked_this_turn:
			if _engine.attack_opposite_land(GameState.TEAM_PLAYER, c.id):
				attacked = true
	if attacked and not _engine.turn_manager.is_game_over():
		_auto_end_turn_after_attack()


func _has_any_ready_attacker() -> bool:
	for i in range(GameState.LAND_COUNT):
		var c := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
		if c != null and c.is_alive() and not c.has_attacked_this_turn:
			return true
	return false


func _auto_end_turn_after_attack() -> void:
	_ai_running = true
	_selected_hand_index = -1
	_update_controls_enabled()
	while _is_animating:
		await get_tree().process_frame
	if _engine.turn_manager.is_game_over() or not _engine.turn_manager.is_player_active():
		_ai_running = false
		_update_controls_enabled()
		return
	_engine.end_player_turn()
	await _run_ai_turn_async()


func _on_end_turn_pressed() -> void:
	if not _can_player_act():
		return
	_selected_hand_index = -1
	if _is_pvp():
		_send_pvp_command(func(): _pvp_client.send_end_turn())
		return
	_engine.end_player_turn()
	_run_ai_turn_async()


func _run_ai_turn_async() -> void:
	_ai_running = true
	_update_controls_enabled()

	while _is_animating:
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout

	_engine.run_full_ai_turn(_catalog)

	while _is_animating:
		await get_tree().process_frame
	_ai_running = false
	_sync_board_slots()
	_rebuild_hand()
	_refresh_highlights()
	_update_controls_enabled()


func _rebuild_hand() -> void:
	if _engine == null or _engine.state == null:
		for child in _hand_container.get_children():
			child.queue_free()
		_hand_card_uis.clear()
		return

	var hand := _engine.state.player_deck.hand
	var active := _can_player_act()

	var can_diff := _hand_card_uis.size() == hand.size()
	if can_diff:
		for i in range(hand.size()):
			var ui := _hand_card_uis[i]
			if not is_instance_valid(ui) or ui.card_def == null or ui.card_def.code != hand[i].code:
				can_diff = false
				break

	if can_diff:
		for i in range(hand.size()):
			var card: CardDef = hand[i]
			var playable := _is_hand_card_playable(card, active)
			_hand_card_uis[i].update_state(i, playable, i == _selected_hand_index)
		return

	for child in _hand_container.get_children():
		child.queue_free()
	_hand_card_uis.clear()

	const HAND_SCALE := 0.50
	var slot_w := CardUI.CARD_W * HAND_SCALE + 4.0
	var slot_h := CardUI.CARD_H * HAND_SCALE

	for i in range(hand.size()):
		var card: CardDef = hand[i]
		var playable := _is_hand_card_playable(card, active)

		var slot := Control.new()
		slot.custom_minimum_size = Vector2(slot_w, slot_h)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hand_container.add_child(slot)

		var card_ui := CardUI.new()
		card_ui.setup(i, card, playable, i == _selected_hand_index, _catalog)
		card_ui.position = Vector2(slot_w * 0.5 - CardUI.CARD_W * 0.5, slot_h - CardUI.CARD_H)
		card_ui.set_display_scale(HAND_SCALE, true, false, 1.55)
		card_ui.pivot_offset = Vector2(CardUI.CARD_W * 0.5, CardUI.CARD_H)
		card_ui.card_clicked.connect(_on_card_clicked)
		card_ui.card_press_started.connect(_on_card_press_started)
		slot.add_child(card_ui)
		_hand_card_uis.append(card_ui)


func _is_hand_card_playable(card: CardDef, active: bool) -> bool:
	if not active or card == null:
		return false
	if card.is_creature_card():
		return _engine.turn_manager.can_summon()
	if card.is_spell_card():
		return _engine.turn_manager.can_cast_spell()
	return false


func _refresh_hud() -> void:
	if _engine == null or _engine.state == null:
		return
	var s := _engine.state
	_player_hero_label.text = "Ta: %d/%d" % [s.player_hero_hp, s.player_hero_max_hp]
	_enemy_hero_label.text = "Địch: %d/%d" % [s.enemy_hero_hp, s.enemy_hero_max_hp]
	if _is_pvp() and _pvp_turn_deadline_local_msec > 0:
		var rem_sec := maxi(0, int(ceil(float(_pvp_turn_deadline_local_msec - Time.get_ticks_msec()) / 1000.0)))
		_pvp_last_timer_sec = rem_sec
		_turn_label.text = "LƯỢT %d • %ds" % [s.turn_number, rem_sec]
	else:
		_turn_label.text = "LƯỢT %d" % s.turn_number
	_step_label.text = "Bước: %s" % TurnManager.step_label(_engine.turn_manager.current_step)
	_deck_label.text = "Kho: %d | Bỏ: %d" % [s.player_deck.draw_pile.size(), s.player_deck.discard_pile.size()]
	_update_controls_enabled()


func _refresh_highlights() -> void:
	if _engine == null or _engine.state == null:
		return
	var selected_card: CardDef = null
	if _selected_hand_index >= 0 and _selected_hand_index < _engine.state.player_deck.hand.size():
		selected_card = _engine.state.player_deck.hand[_selected_hand_index]

	for i in range(GameState.LAND_COUNT):
		var p_slot := _player_land_slots[i]
		var e_slot := _enemy_land_slots[i]
		p_slot.set_land_highlight(false)
		e_slot.set_land_highlight(false)
		if selected_card != null and selected_card.is_creature_card():
			var chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, _selected_hand_index, i)
			if chk["ok"]:
				p_slot.set_land_highlight(true, Color(0.32, 0.94, 0.50))

	for cid in _creature_nodes.keys():
		var node: CreatureNode = _creature_nodes[cid]
		node.set_highlight(false)
		if selected_card != null and selected_card.is_spell_card() and node.creature != null and node.creature.is_alive():
			var mode := selected_card.get_target_mode()
			if mode == "SINGLE_ENEMY" and node.creature.team == GameState.TEAM_ENEMY:
				node.set_highlight(true, Color(1.0, 0.34, 0.28))
			elif mode == "ALL_ENEMIES" and node.creature.team == GameState.TEAM_ENEMY:
				node.set_highlight(true, Color(1.0, 0.58, 0.20))
			elif mode == "SINGLE_ALLY" and node.creature.team == GameState.TEAM_PLAYER:
				node.set_highlight(true, Color(0.28, 0.92, 0.48))
			elif mode == "ALL_ALLIES" and node.creature.team == GameState.TEAM_PLAYER:
				node.set_highlight(true, Color(0.28, 0.92, 0.48))

	if selected_card == null:
		match _engine.turn_manager.current_step:
			TurnManager.Step.SUMMON:
				_hint_label.text = "Bước Đặt Quái: Kéo Quái Vật lên Ô Đất trống (hoặc Thu hồi / thay thế nếu đặt nhầm). Sang Phép sẽ khóa bước này!"
			TurnManager.Step.SPELL:
				_hint_label.text = "Bước Dùng Phép: Dùng bài Phép trên tay, hoặc bấm Kĩ năng / Đánh trên quái vật để sang bước tiếp!"
			TurnManager.Step.SKILL:
				_hint_label.text = "Bước Kĩ Năng: Kích hoạt Kĩ năng đặc biệt của quái vật trước khi Tấn Công!"
			TurnManager.Step.ATTACK:
				_hint_label.text = "Bước Tấn Công: Bấm 'Đánh' trên từng quái vật (hoặc 'Đánh Tất Cả') để đánh Ô Đất đối diện!"
			_:
				_hint_label.text = "Đang xử lý lượt đối thủ..."
	elif selected_card.is_creature_card():
		_hint_label.text = "Đang chọn [%s] — Kéo thả hoặc bấm vào Ô Đất sáng màu xanh để đặt!" % selected_card.display_name
	else:
		_hint_label.text = "Đang chọn phép [%s] — Chọn mục tiêu sáng màu hoặc thả lên sân!" % selected_card.display_name


func _update_controls_enabled() -> void:
	if _end_turn_btn == null or _engine == null:
		return
	var active := _can_player_act()
	_end_turn_btn.disabled = not active
	_attack_all_btn.disabled = not active


func _show_result_overlay(winner: String, summary: Dictionary) -> void:
	var is_win := winner == GameState.TEAM_PLAYER
	_result_title.text = "CHIẾN THẮNG!" if is_win else "THẤT BẠI!"
	_result_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if is_win else Color(1.0, 0.36, 0.32))
	_result_stats.text = "Màn: %s\nSố lượt: %d  •  Số phép đã dùng: %d\n%s" % [
		str(summary.get("stageName", "")),
		int(summary.get("turns", 0)),
		int(summary.get("cardsPlayed", 0)),
		"Đang đồng bộ phần thưởng với máy chủ..." if _session.online_mode else (
			"Chế độ Offline: +%d EXP  |  +%d Vàng" % [int(summary.get("expGained", 0)), int(summary.get("goldGained", 0))]
		),
	]
	_result_overlay.visible = true

	if _session.online_mode and not _is_pvp():
		_submit_match_result_async(summary)


func _init_pvp_match(initial_data: Dictionary) -> void:
	if _stage_selector != null:
		_stage_selector.visible = false
	_pvp_pending_cmd = false
	_pvp_cmd_retried = false
	_pending_pvp_snapshot = {}
	_pending_pvp_match_end = {}
	_pvp_last_timer_sec = -1
	_update_pvp_turn_deadline(initial_data)

	_pvp_client = _session.pvp_client as PvpClientScript
	_pvp_client.action_result.connect(_on_pvp_action_result)
	_pvp_client.state_snapshot.connect(_on_pvp_state_snapshot)
	_pvp_client.match_ended.connect(_on_pvp_match_ended)
	_pvp_client.ws_error.connect(_on_pvp_ws_error)
	_pvp_client.player_disconnected.connect(func(_t, grace):
		_banner_label.text = "Đối thủ mất kết nối — chờ %d giây để kết nối lại..." % grace
	)
	_pvp_client.player_reconnected.connect(func(_t):
		_banner_label.text = "Đối thủ đã kết nối lại!"
	)
	_pvp_client.connection_closed.connect(func():
		_pvp_pending_cmd = false
		_update_controls_enabled()
		_banner_label.text = "Mất kết nối máy chủ PvP — đang tự động kết nối lại..."
	)
	_pvp_client.reconnecting.connect(func(attempt: int, delay_sec: float):
		_banner_label.text = "Đang kết nối lại PvP (lần %d, sau %.0fs)..." % [attempt, delay_sec]
	)
	_pvp_client.reconnected.connect(func():
		_pvp_pending_cmd = false
		_update_controls_enabled()
		_banner_label.text = "Đã kết nối lại phòng đấu!"
	)

	_engine = CombatEngine.new()
	_engine.state = GameState.new()
	_engine.state.player_deck = DeckManager.new([], null)
	_engine.state.enemy_deck = DeckManager.new([], null)
	_result_overlay.visible = false
	_apply_pvp_snapshot(initial_data.get("snapshot", {}))
	_pvp_client.resume_dispatch()


func _update_pvp_turn_deadline(data: Dictionary) -> void:
	if data.has("turnRemainingMs"):
		_pvp_turn_deadline_local_msec = Time.get_ticks_msec() + maxi(0, int(data.get("turnRemainingMs", 0)))
		_pvp_last_timer_sec = -1
	elif data.has("turnDeadlineEpochMs"):
		var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
		var rem := maxi(0, int(data.get("turnDeadlineEpochMs", 0)) - now_ms)
		_pvp_turn_deadline_local_msec = Time.get_ticks_msec() + rem
		_pvp_last_timer_sec = -1


func _on_pvp_action_result(data: Dictionary) -> void:
	_pvp_pending_cmd = false
	_pvp_cmd_retried = false
	_update_pvp_turn_deadline(data)

	var events: Array = data.get("events", [])
	var snap: Dictionary = data.get("snapshot", {})
	if events.is_empty():
		if _is_animating:
			_pending_pvp_snapshot = snap
		else:
			_apply_pvp_snapshot(snap)
		return

	_pending_pvp_snapshot = snap
	_enqueue_pvp_events(events)
	if not _is_animating and not _pending_pvp_snapshot.is_empty():
		var s := _pending_pvp_snapshot
		_pending_pvp_snapshot = {}
		_apply_pvp_snapshot(s)


func _on_pvp_state_snapshot(data: Dictionary) -> void:
	_pvp_pending_cmd = false
	_pvp_cmd_retried = false
	_update_pvp_turn_deadline(data)
	var snap: Dictionary = data.get("snapshot", {})
	if _is_animating:
		_pending_pvp_snapshot = snap
	else:
		_apply_pvp_snapshot(snap)


func _on_pvp_ws_error(_code: String, msg: String) -> void:
	_pvp_pending_cmd = false
	_update_controls_enabled()
	_rebuild_hand()
	_refresh_highlights()
	_banner_label.text = msg


func _on_pvp_match_ended(data: Dictionary) -> void:
	_pvp_pending_cmd = false
	if _is_animating or not _anim_queue.is_empty():
		_pending_pvp_match_end = data
		return
	_show_pvp_result_overlay(data)


func _show_pvp_result_overlay(data: Dictionary) -> void:
	var winner_team := str(data.get("winnerTeam", ""))
	var is_win := winner_team == _session.pvp_my_team
	var reward: Dictionary = data.get("reward", {})
	_session.level = int(reward.get("newLevel", _session.level))
	_session.exp = int(reward.get("newExp", _session.exp))
	_session.gold = int(reward.get("newGold", _session.gold))

	_result_title.text = "CHIẾN THẮNG PvP!" if is_win else "THẤT BẠI PvP!"
	_result_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if is_win else Color(1.0, 0.36, 0.32))
	_result_stats.text = "Phòng: %s\nLý do: %s\n+%d EXP  |  +%d Vàng\nHồ sơ: Cấp %d (%d EXP, %d Vàng)" % [
		_session.pvp_room_code,
		str(data.get("reason", "")),
		int(reward.get("expGained", 0)),
		int(reward.get("goldGained", 0)),
		_session.level,
		_session.exp,
		_session.gold,
	]
	_result_overlay.visible = true
	_cleanup_pvp_client()


func _cleanup_pvp_client() -> void:
	if _pvp_client != null and is_instance_valid(_pvp_client):
		_pvp_client.close_connection()
		_pvp_client.queue_free()
	_pvp_client = null
	if _session != null:
		_session.pvp_client = null
		_session.battle_mode = "PVE"


func _pvp_hand_instance_id(hand_index: int) -> String:
	if hand_index >= 0 and hand_index < _pvp_hand_instance_ids.size():
		return _pvp_hand_instance_ids[hand_index]
	return ""


func _pvp_team_to_local(server_team: String) -> String:
	return GameState.TEAM_PLAYER if server_team == _session.pvp_my_team else GameState.TEAM_ENEMY


func _enqueue_pvp_events(events: Array) -> void:
	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev
		var ev_type := str(ev.get("event", ""))
		match ev_type:
			"CREATURE_SUMMONED":
				var local_team := _pvp_team_to_local(str(ev.get("team", "")))
				_enqueue_anim({
					"type": "pvp_summon",
					"team": local_team,
					"land_index": int(ev.get("landIndex", 0)),
					"creature": ev.get("creature", {}),
				})
			"CREATURE_RECALLED":
				var local_team := _pvp_team_to_local(str(ev.get("team", "")))
				_enqueue_anim({
					"type": "pvp_recall",
					"team": local_team,
					"land_index": int(ev.get("landIndex", 0)),
				})
			"SPELL_CAST":
				var local_team := _pvp_team_to_local(str(ev.get("team", "")))
				var who := "Bạn" if local_team == GameState.TEAM_PLAYER else "Đối thủ"
				var card := _catalog.get_card(str(ev.get("cardCode", "")))
				var card_name := card.display_name if card != null else str(ev.get("cardCode", "Phép"))
				_enqueue_anim({"type": "banner", "text": "%s dùng phép: %s!" % [who, card_name]})
			"SKILL_ACTIVATED":
				var local_team := _pvp_team_to_local(str(ev.get("team", "")))
				var who := "Bạn" if local_team == GameState.TEAM_PLAYER else "Đối thủ"
				var s_name := str(ev.get("skillName", "Kĩ năng"))
				_enqueue_anim({
					"type": "skill_cast",
					"team": local_team,
					"creature_id": str(ev.get("creatureId", "")),
					"skill_name": s_name,
					"banner": "%s kích hoạt kĩ năng đặc biệt: %s!" % [who, s_name],
				})
			"ATTACK_EXECUTED":
				var target_land := int(ev.get("targetLand", 2))
				_last_attack_land_index = target_land
				_enqueue_anim({
					"type": "attack",
					"attacker_id": str(ev.get("attackerId", "")),
					"target_id": str(ev.get("targetId", "")),
					"target_land": target_land,
					"hit_hero": bool(ev.get("hitHero", false)),
				})
			"CREATURE_DAMAGED":
				var dmg_ev := {
					"type": "hit",
					"creature_id": str(ev.get("creatureId", "")),
					"hp_dmg": int(ev.get("hpDamage", 0)),
					"shield_abs": int(ev.get("shieldAbsorbed", 0)),
					"source_type": str(ev.get("sourceType", "ATTACK")),
				}
				if ev.has("hpAfter"):
					dmg_ev["hp_after"] = int(ev.get("hpAfter", 0))
				if ev.has("shieldAfter"):
					dmg_ev["shield_after"] = int(ev.get("shieldAfter", 0))
				_enqueue_anim(dmg_ev)
			"HERO_DAMAGED":
				var local_team := _pvp_team_to_local(str(ev.get("team", "")))
				_enqueue_anim({
					"type": "hero_hit",
					"team": local_team,
					"damage": int(ev.get("damage", 0)),
					"land_index": _last_attack_land_index,
				})
			"CREATURE_HEALED":
				_enqueue_anim({
					"type": "heal",
					"creature_id": str(ev.get("creatureId", "")),
					"amount": int(ev.get("amount", 0)),
				})
			"CREATURE_SHIELDED":
				_enqueue_anim({
					"type": "shield",
					"creature_id": str(ev.get("creatureId", "")),
					"amount": int(ev.get("amount", 0)),
				})
			"CREATURE_BUFFED":
				_enqueue_anim({
					"type": "buff",
					"creature_id": str(ev.get("creatureId", "")),
					"stat_name": str(ev.get("stat", "ATK")),
					"amount": int(ev.get("amount", 0)),
				})
			"CREATURE_STATUS_APPLIED":
				_enqueue_anim({
					"type": "status",
					"creature_id": str(ev.get("creatureId", "")),
					"status_type": str(ev.get("statusType", "")),
				})
			"CREATURE_IMMUNE":
				_enqueue_anim({
					"type": "immune",
					"creature_id": str(ev.get("creatureId", "")),
				})
			"CREATURE_DIED":
				_enqueue_anim({
					"type": "death",
					"creature_id": str(ev.get("creatureId", "")),
				})
			"TURN_CHANGED":
				var local_team := _pvp_team_to_local(str(ev.get("activeTeam", "")))
				var turn_num := int(ev.get("turnNumber", 1))
				var msg := "LƯỢT CỦA BẠN (Lượt %d) — Tự động rút 1 lá!" % turn_num if local_team == GameState.TEAM_PLAYER else "LƯỢT ĐỐI THỦ (Lượt %d)" % turn_num
				_enqueue_anim({"type": "banner", "text": msg})


func _apply_pvp_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var st := _engine.state
	st.turn_number = int(snap.get("turnNumber", 1))
	var is_my_turn := bool(snap.get("isMyTurn", false))
	st.active_team = GameState.TEAM_PLAYER if is_my_turn else GameState.TEAM_ENEMY
	st.player_hero_hp = int(snap.get("myHeroHp", 100))
	st.player_hero_max_hp = int(snap.get("myHeroMaxHp", 100))
	st.enemy_hero_hp = int(snap.get("enemyHeroHp", 100))
	st.enemy_hero_max_hp = int(snap.get("enemyHeroMaxHp", 100))
	st.cards_played_count = int(snap.get("cardsPlayedCount", 0))

	var step_str := str(snap.get("step", "SUMMON"))
	if not is_my_turn:
		_engine.turn_manager.current_step = TurnManager.Step.AI_TURN
	elif step_str == "SPELL":
		_engine.turn_manager.current_step = TurnManager.Step.SPELL
	elif step_str == "SKILL":
		_engine.turn_manager.current_step = TurnManager.Step.SKILL
	elif step_str == "ATTACK":
		_engine.turn_manager.current_step = TurnManager.Step.ATTACK
	elif step_str == "GAME_OVER":
		_engine.turn_manager.current_step = TurnManager.Step.GAME_OVER
	else:
		_engine.turn_manager.current_step = TurnManager.Step.SUMMON

	st.player_deck.hand.clear()
	_pvp_hand_instance_ids.clear()
	var hand_entries: Array = snap.get("myHandEntries", [])
	if not hand_entries.is_empty():
		for entry in hand_entries:
			if entry is Dictionary:
				var card := _catalog.get_card(str(entry.get("cardCode", "")))
				if card != null:
					st.player_deck.hand.append(card)
					_pvp_hand_instance_ids.append(str(entry.get("instanceId", "")))
	else:
		for code in snap.get("myHand", []):
			var card := _catalog.get_card(str(code))
			if card != null:
				st.player_deck.hand.append(card)
				_pvp_hand_instance_ids.append("")

	var my_lands: Array = snap.get("myLands", [])
	var opp_lands: Array = snap.get("enemyLands", [])
	for i in range(GameState.LAND_COUNT):
		st.set_creature_at(GameState.TEAM_PLAYER, i, _hydrate_pvp_creature(my_lands[i] if i < my_lands.size() else null, GameState.TEAM_PLAYER, i))
		st.set_creature_at(GameState.TEAM_ENEMY, i, _hydrate_pvp_creature(opp_lands[i] if i < opp_lands.size() else null, GameState.TEAM_ENEMY, i))

	_sync_board_slots()
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()
	_update_controls_enabled()
	_banner_label.text = "LƯỢT CỦA BẠN (Phòng %s)" % _session.pvp_room_code if is_my_turn else "LƯỢT ĐỐI THỦ — Đang chờ..."


func _hydrate_pvp_creature(raw: Variant, local_team: String, land_idx: int) -> CreatureInstance:
	if not (raw is Dictionary):
		return null
	var d: Dictionary = raw
	var c_def := _catalog.get_creature(str(d.get("creatureCode", "")))
	if c_def == null:
		return null
	var src_card := _catalog.get_card(str(d.get("sourceCardCode", "")))
	var inst := CreatureInstance.new(str(d.get("id", "")), local_team, land_idx, c_def, src_card)
	inst.max_hp = int(d.get("maxHp", c_def.base_hp))
	inst.hp = int(d.get("hp", c_def.base_hp))
	inst.atk = int(d.get("atk", c_def.base_atk))
	inst.defense = int(d.get("defense", c_def.base_def))
	inst.shield = int(d.get("shield", 0))
	inst.summoned_this_turn = bool(d.get("summonedThisTurn", false))
	inst.has_attacked_this_turn = bool(d.get("hasAttackedThisTurn", false))
	inst.skill_used_this_turn = bool(d.get("skillUsedThisTurn", false))
	inst.skill_cooldown_left = int(d.get("skillCooldownLeft", 0))
	inst.skill_used_in_match = bool(d.get("skillUsedInMatch", false))
	inst.statuses.clear()
	for s in d.get("statuses", []):
		if s is Dictionary:
			inst.statuses.append(s)
	return inst


func _submit_match_result_async(summary: Dictionary) -> void:
	var duration_sec := maxi(1, int((Time.get_ticks_msec() - _match_start_msec) / 1000))
	var deck_id := str(_session.get_active_deck().get("id", ""))
	var res := await _api.complete_match(
		_match_idempotency_key,
		str(summary.get("stageCode", "stage_novice")),
		deck_id,
		str(summary.get("result", "LOSS")),
		duration_sec
	)
	if res["ok"] and res["data"] is Dictionary:
		var d: Dictionary = res["data"]
		_session.level = int(d.get("newLevel", _session.level))
		_session.exp = int(d.get("totalExp", _session.exp))
		_session.gold = int(d.get("totalGold", _session.gold))
		_result_stats.text = "Màn: %s  (Đã lưu!)\nĐiểm: %d  •  +%d EXP  |  +%d Vàng\nHồ sơ: Cấp %d (%d EXP, %d Vàng)" % [
			str(summary.get("stageName", "")),
			int(d.get("score", 0)),
			int(d.get("expGained", 0)),
			int(d.get("goldGained", 0)),
			_session.level,
			_session.exp,
			_session.gold,
		]
	else:
		_result_stats.text += "\n(Lưu thất bại: %s)" % str(res["error"])


static func _make_hud_label(text: String, color: Color, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


class _BattlefieldBackdrop extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h * 0.46), Color(0.16, 0.28, 0.50))
		draw_rect(Rect2(0, h * 0.455, w, h * 0.545), Color(0.20, 0.44, 0.28))
		draw_line(Vector2(36, 328), Vector2(w - 36, 328), Color(0.95, 0.85, 0.45, 0.45), 3.0)


class _ArenaDropZone extends Control:
	signal card_dropped_on_arena(hand_index: int)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("type", "") == "card_play" and str(data.get("card_type", "")) == "SPELL"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if data is Dictionary and data.get("type", "") == "card_play":
			card_dropped_on_arena.emit(int(data.get("hand_index", -1)))


class _DragArrowOverlay extends Control:
	var _active: bool = false
	var _origin: Vector2 = Vector2.ZERO
	var _color: Color = Color(0.36, 0.96, 0.56)

	func start_drag(origin_pos: Vector2, col: Color) -> void:
		_active = true
		_origin = origin_pos
		_color = col
		queue_redraw()

	func stop_drag() -> void:
		_active = false
		queue_redraw()

	func _process(_delta: float) -> void:
		if _active:
			queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var target := get_global_mouse_position()
		var ctrl := (_origin + target) * 0.5 + Vector2(0, -70)
		var steps := 14
		for i in range(steps):
			var t := float(i) / float(steps)
			var p := _bezier(_origin, ctrl, target, t)
			var r := lerpf(4.0, 9.0, t)
			draw_circle(p, r + 2.0, Color(0.06, 0.08, 0.12, 0.65))
			draw_circle(p, r, _color)
		# Vòng tâm ngắm tại đầu con trỏ
		draw_arc(target, 18.0, 0.0, TAU, 24, _color, 3.0)
		draw_circle(target, 5.0, Color.WHITE)

	static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
		var u := 1.0 - t
		return u * u * a + 2.0 * u * t * b + t * t * c
