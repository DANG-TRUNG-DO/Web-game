extends Control

## 2D Cartoon BattleScene — subscribes to CombatEngine signals and plays
## all visual effects sequentially via an Animation Queue.

var _catalog: CatalogData
var _engine: CombatEngine
var _current_stage_index: int = 0

var _creature_nodes: Dictionary = {} # creature_id -> CreatureNode
var _selected_hand_index: int = -1
var _selected_attacker_id: String = ""

var _anim_queue: Array[Dictionary] = []
var _is_animating: bool = false
var _ai_running: bool = false

# UI references (built procedurally for crisp, self-contained 1280x720 layout)
var _stage_selector: OptionButton
var _turn_label: Label
var _energy_label: Label
var _deck_label: Label
var _player_info_label: Label
var _banner_label: Label
var _hint_label: Label
var _end_turn_btn: Button

var _player_slots_box: Control
var _enemy_slots_box: Control
var _hand_container: HBoxContainer
var _fx_layer: Node2D
var _result_overlay: Control
var _result_title: Label
var _result_stats: Label
var _next_stage_btn: Button


func _ready() -> void:
	_catalog = CatalogData.new()
	_build_layout()
	_start_stage(0)


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# 1. Cartoon Battlefield Backdrop
	var backdrop := _BattlefieldBackdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	# 2. Top HUD Bar
	var hud_bar := PanelContainer.new()
	hud_bar.position = Vector2(16, 10)
	hud_bar.size = Vector2(1248, 56)
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.09, 0.11, 0.18, 0.90)
	hud_style.border_width_left = 3
	hud_style.border_width_top = 3
	hud_style.border_width_right = 3
	hud_style.border_width_bottom = 3
	hud_style.border_color = Color(0.24, 0.30, 0.46)
	hud_style.corner_radius_top_left = 12
	hud_style.corner_radius_top_right = 12
	hud_style.corner_radius_bottom_left = 12
	hud_style.corner_radius_bottom_right = 12
	hud_style.content_margin_left = 14
	hud_style.content_margin_right = 14
	hud_bar.add_theme_stylebox_override("panel", hud_style)
	add_child(hud_bar)

	var hud_row := HBoxContainer.new()
	hud_row.add_theme_constant_override("separation", 18)
	hud_bar.add_child(hud_row)

	var session_data: Dictionary = Engine.get_meta("arcadia_session", {}) if Engine.has_meta("arcadia_session") else {}
	var player_name := str(session_data.get("displayName", "Dev Player"))

	_player_info_label = _make_hud_label("%s  •  Lv.1" % player_name, Color(0.95, 0.96, 1.0), 15)
	hud_row.add_child(_player_info_label)

	_stage_selector = OptionButton.new()
	_stage_selector.custom_minimum_size = Vector2(230, 34)
	for s in _catalog.stages:
		_stage_selector.add_item("%s [%s]" % [s.display_name, s.difficulty])
	_stage_selector.item_selected.connect(func(idx: int): _start_stage(idx))
	hud_row.add_child(_stage_selector)

	_turn_label = _make_hud_label("TURN 1", Color(1.0, 0.88, 0.35), 16)
	hud_row.add_child(_turn_label)

	_energy_label = _make_hud_label("ENERGY: 2 / 2", Color(0.35, 0.85, 1.0), 16)
	hud_row.add_child(_energy_label)

	_deck_label = _make_hud_label("Deck: 11 | Discard: 0", Color(0.82, 0.86, 0.94), 14)
	_deck_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_row.add_child(_deck_label)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = "END TURN"
	_end_turn_btn.custom_minimum_size = Vector2(132, 38)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	hud_row.add_child(_end_turn_btn)

	# 3. Action Banner + Control Hint
	_banner_label = Label.new()
	_banner_label.position = Vector2(240, 74)
	_banner_label.size = Vector2(800, 32)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 20)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_banner_label.add_theme_constant_override("outline_size", 5)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_label)

	_hint_label = Label.new()
	_hint_label.position = Vector2(200, 474)
	_hint_label.size = Vector2(880, 24)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_label)

	# 4. Battlefield Drop Zone (for AoE / Instant cards dragged onto arena)
	var arena_drop := _ArenaDropZone.new()
	arena_drop.position = Vector2(40, 108)
	arena_drop.size = Vector2(1200, 360)
	arena_drop.card_dropped_on_arena.connect(_on_card_dropped_on_arena)
	add_child(arena_drop)

	# 5. Player & Enemy 3v3 Creature Containers
	_player_slots_box = Control.new()
	_player_slots_box.position = Vector2(60, 118)
	_player_slots_box.size = Vector2(540, 340)
	_player_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_player_slots_box)

	_enemy_slots_box = Control.new()
	_enemy_slots_box.position = Vector2(680, 118)
	_enemy_slots_box.size = Vector2(540, 340)
	_enemy_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_enemy_slots_box)

	# 6. Hand Tray (Bottom)
	var hand_bg := Panel.new()
	hand_bg.position = Vector2(40, 502)
	hand_bg.size = Vector2(1200, 208)
	var hand_style := StyleBoxFlat.new()
	hand_style.bg_color = Color(0.08, 0.10, 0.16, 0.82)
	hand_style.border_width_top = 3
	hand_style.border_color = Color(0.28, 0.36, 0.56)
	hand_style.corner_radius_top_left = 18
	hand_style.corner_radius_top_right = 18
	hand_bg.add_theme_stylebox_override("panel", hand_style)
	hand_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_bg)

	var hand_center := CenterContainer.new()
	hand_center.position = Vector2(40, 508)
	hand_center.size = Vector2(1200, 200)
	hand_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_center)

	_hand_container = HBoxContainer.new()
	_hand_container.add_theme_constant_override("separation", 12)
	_hand_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_center.add_child(_hand_container)

	# 7. FX Layer (Floating numbers on top of everything)
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 150
	add_child(_fx_layer)

	# 8. Victory / Defeat Overlay
	_build_result_overlay()


func _build_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.04, 0.05, 0.09, 0.78)
	_result_overlay.visible = false
	_result_overlay.z_index = 250
	add_child(_result_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 280)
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
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var replay_btn := Button.new()
	replay_btn.text = "Play Again"
	replay_btn.custom_minimum_size = Vector2(150, 42)
	replay_btn.pressed.connect(func(): _start_stage(_current_stage_index))
	btn_row.add_child(replay_btn)

	_next_stage_btn = Button.new()
	_next_stage_btn.text = "Next Stage"
	_next_stage_btn.custom_minimum_size = Vector2(150, 42)
	_next_stage_btn.pressed.connect(func(): _start_stage((_current_stage_index + 1) % _catalog.stages.size()))
	btn_row.add_child(_next_stage_btn)


func _start_stage(stage_index: int) -> void:
	_current_stage_index = clampi(stage_index, 0, _catalog.stages.size() - 1)
	if _stage_selector != null:
		_stage_selector.select(_current_stage_index)

	_anim_queue.clear()
	_is_animating = false
	_ai_running = false
	_selected_hand_index = -1
	_result_overlay.visible = false

	_engine = CombatEngine.new()
	_engine.match_started.connect(_on_match_started)
	_engine.turn_changed.connect(_on_turn_changed)
	_engine.hand_updated.connect(_on_hand_updated)
	_engine.card_played.connect(_on_card_played)
	_engine.creature_damaged.connect(_on_creature_damaged)
	_engine.creature_healed.connect(_on_creature_healed)
	_engine.creature_shielded.connect(_on_creature_shielded)
	_engine.creature_buffed.connect(_on_creature_buffed)
	_engine.creature_status_applied.connect(_on_creature_status_applied)
	_engine.creature_died.connect(_on_creature_died)
	_engine.match_ended.connect(_on_match_ended)

	var stage := _catalog.stages[_current_stage_index]
	_engine.start_match(
		stage,
		_catalog.get_default_player_creatures(),
		_catalog.get_default_player_deck(),
		_catalog.build_creature_list(stage.enemy_creatures),
		_catalog.build_card_list(stage.enemy_deck)
	)


func _on_match_started(state: GameState) -> void:
	for child in _player_slots_box.get_children():
		child.queue_free()
	for child in _enemy_slots_box.get_children():
		child.queue_free()
	_creature_nodes.clear()

	# Staggered 3v3 formation for clear cartoon depth
	var player_positions := [Vector2(16, 18), Vector2(216, 118), Vector2(36, 140)]
	var enemy_positions := [Vector2(336, 18), Vector2(136, 118), Vector2(316, 140)]

	# Use clean non-overlapping horizontal-staggered layout
	player_positions = [Vector2(0, 74), Vector2(176, 14), Vector2(352, 88)]
	enemy_positions = [Vector2(0, 88), Vector2(176, 14), Vector2(352, 74)]

	for i in range(state.player_creatures.size()):
		var c := state.player_creatures[i]
		var node := CreatureNode.new()
		node.position = player_positions[i]
		_player_slots_box.add_child(node)
		node.setup(c)
		node.creature_clicked.connect(_on_creature_clicked)
		node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
		_creature_nodes[c.id] = node

	for i in range(state.enemy_creatures.size()):
		var c := state.enemy_creatures[i]
		var node := CreatureNode.new()
		node.position = enemy_positions[i]
		_enemy_slots_box.add_child(node)
		node.setup(c)
		node.creature_clicked.connect(_on_creature_clicked)
		node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
		_creature_nodes[c.id] = node

	_ensure_valid_attacker()
	_refresh_hud()
	_refresh_highlights()


func _on_turn_changed(team: String, turn_num: int, _energy: int, _max_energy: int) -> void:
	_selected_hand_index = -1
	_ensure_valid_attacker()
	var banner_text := "YOUR TURN (Turn %d)" % turn_num if team == GameState.TEAM_PLAYER else "ENEMY TURN (Turn %d)" % turn_num
	_enqueue_anim({"type": "banner", "text": banner_text})
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()


func _on_hand_updated(team: String) -> void:
	if team == GameState.TEAM_PLAYER:
		_rebuild_hand()
		_refresh_hud()


func _on_card_played(team: String, card: CardDef, attacker_id: String, target_ids: PackedStringArray) -> void:
	var actor_label := "You" if team == GameState.TEAM_PLAYER else "Enemy AI"
	_enqueue_anim({
		"type": "card_play",
		"banner": "%s played %s!" % [actor_label, card.display_name],
		"attacker_id": attacker_id,
		"target_ids": target_ids,
	})
	_refresh_hud()


func _on_creature_damaged(creature_id: String, hp_dmg: int, shield_abs: int, source_type: String) -> void:
	_enqueue_anim({
		"type": "hit",
		"creature_id": creature_id,
		"hp_dmg": hp_dmg,
		"shield_abs": shield_abs,
		"source_type": source_type,
	})


func _on_creature_healed(creature_id: String, amount: int) -> void:
	_enqueue_anim({"type": "heal", "creature_id": creature_id, "amount": amount})


func _on_creature_shielded(creature_id: String, amount: int) -> void:
	_enqueue_anim({"type": "shield", "creature_id": creature_id, "amount": amount})


func _on_creature_buffed(creature_id: String, stat_name: String, amount: int) -> void:
	_enqueue_anim({"type": "buff", "creature_id": creature_id, "stat_name": stat_name, "amount": amount})


func _on_creature_status_applied(creature_id: String, status_type: String, turns: int, _value: int) -> void:
	_enqueue_anim({"type": "status", "creature_id": creature_id, "status_type": status_type, "turns": turns})


func _on_creature_died(creature_id: String) -> void:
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
			"banner":
				_banner_label.text = str(ev["text"])
				await get_tree().create_timer(0.20).timeout
			"card_play":
				_banner_label.text = str(ev["banner"])
				var atk_id := str(ev.get("attacker_id", ""))
				var t_ids: PackedStringArray = ev.get("target_ids", PackedStringArray())
				if not atk_id.is_empty() and _creature_nodes.has(atk_id):
					var atk_node: CreatureNode = _creature_nodes[atk_id]
					var target_pos := atk_node.get_fx_center() + Vector2(220 if atk_node.creature.team == GameState.TEAM_PLAYER else -220, 0)
					if not t_ids.is_empty() and _creature_nodes.has(t_ids[0]):
						target_pos = (_creature_nodes[t_ids[0]] as CreatureNode).get_fx_center()
					await atk_node.play_attack_anim(target_pos)
				else:
					await get_tree().create_timer(0.18).timeout
			"hit":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					await (_creature_nodes[cid] as CreatureNode).play_hit_anim(
						int(ev["hp_dmg"]), int(ev["shield_abs"]), str(ev["source_type"]), _fx_layer
					)
			"heal":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					await (_creature_nodes[cid] as CreatureNode).play_heal_anim(int(ev["amount"]), _fx_layer)
			"shield":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					await (_creature_nodes[cid] as CreatureNode).play_shield_anim(int(ev["amount"]), _fx_layer)
			"buff":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					await (_creature_nodes[cid] as CreatureNode).play_buff_anim(str(ev["stat_name"]), int(ev["amount"]), _fx_layer)
			"status":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					var node: CreatureNode = _creature_nodes[cid]
					var col := Color(1.0, 0.52, 0.16) if str(ev["status_type"]) == "BURN" else Color(0.68, 0.36, 1.0)
					FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -48), "%s!" % str(ev["status_type"]), col)
					node.refresh_from_instance()
					await get_tree().create_timer(0.16).timeout
			"death":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					await (_creature_nodes[cid] as CreatureNode).play_death_anim(_fx_layer)
			"match_end":
				_show_result_overlay(str(ev["winner"]), ev["summary"])

	_is_animating = false
	_ensure_valid_attacker()
	_refresh_all_creatures()
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()
	_update_controls_enabled()


func _on_card_clicked(hand_index: int) -> void:
	if _is_animating or _ai_running or not _engine.turn_manager.is_player_turn():
		return
	var hand := _engine.state.player_deck.hand
	if hand_index < 0 or hand_index >= hand.size():
		return

	var card: CardDef = hand[hand_index]
	if not card.requires_target():
		# Instant / AoE card casts immediately on click!
		_try_play_player_card(hand_index, "")
		return

	# Toggle selection for single-target cards
	if _selected_hand_index == hand_index:
		_selected_hand_index = -1
	else:
		_selected_hand_index = hand_index
	_rebuild_hand()
	_refresh_highlights()


func _on_card_drag_started(hand_index: int) -> void:
	if _is_animating or _ai_running or not _engine.turn_manager.is_player_turn():
		return
	_selected_hand_index = hand_index
	_refresh_highlights()


func _on_creature_clicked(creature_id: String) -> void:
	if _is_animating or _ai_running or not _engine.turn_manager.is_player_turn():
		return
	var clicked := _engine.state.get_creature_by_id(creature_id)
	if clicked == null or not clicked.is_alive():
		return

	if _selected_hand_index >= 0 and _selected_hand_index < _engine.state.player_deck.hand.size():
		var card: CardDef = _engine.state.player_deck.hand[_selected_hand_index]
		var mode := card.get_target_mode()
		if mode == "SINGLE_ENEMY" and clicked.team == GameState.TEAM_ENEMY:
			_try_play_player_card(_selected_hand_index, creature_id)
			return
		elif mode == "SINGLE_ALLY" and clicked.team == GameState.TEAM_PLAYER:
			_try_play_player_card(_selected_hand_index, creature_id)
			return

	# Otherwise, clicking an ally switches the active attacker for Attack cards
	if clicked.team == GameState.TEAM_PLAYER:
		_selected_attacker_id = creature_id
		_refresh_highlights()


func _on_card_dropped_on_creature(hand_index: int, creature_id: String) -> void:
	if _is_animating or _ai_running or not _engine.turn_manager.is_player_turn():
		return
	_try_play_player_card(hand_index, creature_id)


func _on_card_dropped_on_arena(hand_index: int) -> void:
	if _is_animating or _ai_running or not _engine.turn_manager.is_player_turn():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	if not card.requires_target():
		_try_play_player_card(hand_index, "")


func _try_play_player_card(hand_index: int, target_id: String) -> void:
	_ensure_valid_attacker()
	var ok := _engine.play_card(GameState.TEAM_PLAYER, hand_index, _selected_attacker_id, target_id)
	if ok:
		_selected_hand_index = -1
		_rebuild_hand()
		_refresh_highlights()


func _on_end_turn_pressed() -> void:
	if _is_animating or _ai_running or not _engine.turn_manager.is_player_turn():
		return
	_selected_hand_index = -1
	_engine.end_player_turn()
	_run_ai_turn_async()


func _run_ai_turn_async() -> void:
	_ai_running = true
	_update_controls_enabled()

	while _is_animating:
		await get_tree().process_frame

	await get_tree().create_timer(0.45).timeout

	var guard := 0
	while _engine.turn_manager.is_ai_turn() and guard < 10:
		var acted := _engine.step_ai_action()
		if not acted:
			break
		guard += 1
		while _is_animating:
			await get_tree().process_frame
		await get_tree().create_timer(0.40).timeout

	if _engine.turn_manager.is_ai_turn():
		_engine.end_ai_turn()

	_ai_running = false
	_update_controls_enabled()


func _ensure_valid_attacker() -> void:
	if _engine == null or _engine.state == null:
		return
	var cur := _engine.state.get_creature_by_id(_selected_attacker_id)
	if cur != null and cur.is_alive() and cur.team == GameState.TEAM_PLAYER:
		return
	var alive := _engine.state.get_alive_creatures(GameState.TEAM_PLAYER)
	_selected_attacker_id = alive[0].id if not alive.is_empty() else ""


func _rebuild_hand() -> void:
	for child in _hand_container.get_children():
		child.queue_free()
	if _engine == null or _engine.state == null:
		return

	var hand := _engine.state.player_deck.hand
	var can_act := _engine.turn_manager.is_player_turn() and not _is_animating and not _ai_running
	var energy := _engine.state.player_energy

	for i in range(hand.size()):
		var card: CardDef = hand[i]
		var card_ui := CardUI.new()
		_hand_container.add_child(card_ui)
		card_ui.setup(i, card, can_act and card.energy_cost <= energy, i == _selected_hand_index)
		card_ui.card_clicked.connect(_on_card_clicked)
		card_ui.card_drag_started.connect(_on_card_drag_started)


func _refresh_hud() -> void:
	if _engine == null or _engine.state == null:
		return
	var s := _engine.state
	_turn_label.text = "TURN %d" % s.turn_number
	_energy_label.text = "ENERGY: %d / %d" % [s.player_energy, s.player_max_energy]
	_deck_label.text = "Deck: %d  |  Discard: %d" % [s.player_deck.draw_pile.size(), s.player_deck.discard_pile.size()]
	_update_controls_enabled()


func _refresh_all_creatures() -> void:
	for node in _creature_nodes.values():
		(node as CreatureNode).refresh_from_instance()


func _refresh_highlights() -> void:
	if _engine == null or _engine.state == null:
		return
	var selected_card: CardDef = null
	if _selected_hand_index >= 0 and _selected_hand_index < _engine.state.player_deck.hand.size():
		selected_card = _engine.state.player_deck.hand[_selected_hand_index]

	var target_mode := selected_card.get_target_mode() if selected_card != null else ""

	for cid in _creature_nodes.keys():
		var node: CreatureNode = _creature_nodes[cid]
		var alive := node.creature != null and node.creature.is_alive()
		node.set_selected_attacker(alive and cid == _selected_attacker_id)
		if not alive or selected_card == null:
			node.set_highlight(false)
		elif target_mode == "SINGLE_ENEMY" and node.creature.team == GameState.TEAM_ENEMY:
			node.set_highlight(true, Color(1.0, 0.34, 0.28))
		elif target_mode == "ALL_ENEMIES" and node.creature.team == GameState.TEAM_ENEMY:
			node.set_highlight(true, Color(1.0, 0.58, 0.20))
		elif target_mode == "SINGLE_ALLY" and node.creature.team == GameState.TEAM_PLAYER:
			node.set_highlight(true, Color(0.28, 0.92, 0.48))
		elif target_mode == "ALL_ALLIES" and node.creature.team == GameState.TEAM_PLAYER:
			node.set_highlight(true, Color(0.28, 0.92, 0.48))
		else:
			node.set_highlight(false)

	if selected_card == null:
		_hint_label.text = "Click an ally to pick Attacker (cyan) • Click or Drag a card to play!"
	elif target_mode == "SINGLE_ENEMY":
		_hint_label.text = "Selected [%s] — Click a highlighted ENEMY to strike!" % selected_card.display_name
	elif target_mode == "SINGLE_ALLY":
		_hint_label.text = "Selected [%s] — Click a highlighted ALLY to buff/heal!" % selected_card.display_name
	else:
		_hint_label.text = "Click or drop [%s] on the battlefield to cast!" % selected_card.display_name


func _update_controls_enabled() -> void:
	if _end_turn_btn == null or _engine == null:
		return
	_end_turn_btn.disabled = _is_animating or _ai_running or not _engine.turn_manager.is_player_turn()


func _show_result_overlay(winner: String, summary: Dictionary) -> void:
	var is_win := winner == GameState.TEAM_PLAYER
	_result_title.text = "VICTORY!" if is_win else "DEFEAT"
	_result_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if is_win else Color(1.0, 0.36, 0.32))
	_result_stats.text = "Stage: %s\nTurns: %d   •   Cards Played: %d\nOffline Reward Preview: +%d EXP  |  +%d Gold" % [
		str(summary.get("stageName", "")),
		int(summary.get("turns", 0)),
		int(summary.get("cardsPlayed", 0)),
		int(summary.get("expGained", 0)),
		int(summary.get("goldGained", 0)),
	]
	_result_overlay.visible = true


static func _make_hud_label(text: String, color: Color, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


## Inner helper: Cartoon 2D Battlefield sky, hills & arena floor
class _BattlefieldBackdrop extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Vibrant fantasy sky bands
		draw_rect(Rect2(0, 0, w, h * 0.45), Color(0.18, 0.36, 0.66))
		draw_rect(Rect2(0, h * 0.22, w, h * 0.25), Color(0.28, 0.52, 0.78))
		# Soft cartoon clouds
		for cx in [180.0, 520.0, 940.0, 1140.0]:
			draw_circle(Vector2(cx, 92), 34, Color(0.95, 0.98, 1.0, 0.30))
			draw_circle(Vector2(cx + 28, 98), 26, Color(0.95, 0.98, 1.0, 0.28))
			draw_circle(Vector2(cx - 26, 100), 24, Color(0.95, 0.98, 1.0, 0.25))
		# Rolling meadow hills
		draw_circle(Vector2(260, h * 0.58), 320, Color(0.22, 0.52, 0.34))
		draw_circle(Vector2(1020, h * 0.58), 340, Color(0.20, 0.46, 0.32))
		# Arena ground
		draw_rect(Rect2(0, h * 0.38, w, h * 0.62), Color(0.24, 0.56, 0.32))
		draw_rect(Rect2(0, h * 0.40, w, 6), Color(0.14, 0.34, 0.20))
		# Left (Player) & Right (Enemy) cartoon battlefield pads
		var player_pad := Rect2(44, 116, 566, 344)
		var enemy_pad := Rect2(670, 116, 566, 344)
		draw_rect(player_pad, Color(0.22, 0.48, 0.72, 0.28))
		draw_rect(player_pad, Color(0.45, 0.80, 1.0, 0.45), false, 3.0)
		draw_rect(enemy_pad, Color(0.76, 0.26, 0.26, 0.26))
		draw_rect(enemy_pad, Color(1.0, 0.46, 0.42, 0.45), false, 3.0)


## Inner helper: Drop zone for AoE / Instant cards dragged onto the battlefield
class _ArenaDropZone extends Control:
	signal card_dropped_on_arena(hand_index: int)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("type", "") == "card_play"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if data is Dictionary and data.get("type", "") == "card_play":
			card_dropped_on_arena.emit(int(data.get("hand_index", -1)))
