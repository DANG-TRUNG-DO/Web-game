class_name LandSlot
extends Control

## Một ô Land (1..5) trên bản đồ. Hỗ trợ kéo thả Quái vật từ tay lên Land (hoặc thay thế nếu vừa đặt trong lượt).

signal creature_card_dropped(hand_index: int, land_index: int)
signal land_clicked(land_index: int, team: String)
signal recall_pressed(land_index: int)
signal skill_pressed(creature_id: String)
signal attack_pressed(creature_id: String)

var team: String = GameState.TEAM_PLAYER
var land_index: int = 0

var _bg_panel: Panel
var _empty_label: Label
var _creature_holder: Control
var _action_bar: HBoxContainer
var _recall_btn: Button
var _skill_btn: Button
var _attack_btn: Button

var creature_node: CreatureNode
var _drag_hovering: bool = false


func setup(p_team: String, p_land_index: int) -> void:
	team = p_team
	land_index = p_land_index
	custom_minimum_size = Vector2(224, 186)
	pivot_offset = Vector2(112, 93)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_on_mouse_exited)
	_build_ui()


func _build_ui() -> void:
	_bg_panel = Panel.new()
	_bg_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_border_style(Color(0.32, 0.42, 0.62, 0.7) if team == GameState.TEAM_PLAYER else Color(0.66, 0.28, 0.28, 0.7))
	add_child(_bg_panel)

	_empty_label = Label.new()
	_empty_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_empty_label.text = "Ô ĐẤT %d\n%s" % [
		land_index + 1,
		"(Kéo Quái Vật vào)" if team == GameState.TEAM_PLAYER else "(Trống)"
	]
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_size_override("font_size", 12)
	_empty_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.94, 0.75))
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_empty_label)

	_creature_holder = Control.new()
	_creature_holder.position = Vector2(4, 2)
	_creature_holder.size = Vector2(216, 152)
	_creature_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_creature_holder)

	if team == GameState.TEAM_PLAYER:
		_action_bar = HBoxContainer.new()
		_action_bar.position = Vector2(6, 154)
		_action_bar.size = Vector2(212, 28)
		_action_bar.add_theme_constant_override("separation", 4)
		_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_action_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_action_bar)

		_recall_btn = Button.new()
		_recall_btn.text = "Thu hồi"
		_recall_btn.custom_minimum_size = Vector2(64, 26)
		_recall_btn.add_theme_font_size_override("font_size", 11)
		_recall_btn.pressed.connect(func(): recall_pressed.emit(land_index))
		_action_bar.add_child(_recall_btn)

		_skill_btn = Button.new()
		_skill_btn.text = "Kĩ năng"
		_skill_btn.custom_minimum_size = Vector2(68, 26)
		_skill_btn.add_theme_font_size_override("font_size", 11)
		_skill_btn.pressed.connect(func():
			if creature_node != null and creature_node.creature != null:
				skill_pressed.emit(creature_node.creature.id)
		)
		_action_bar.add_child(_skill_btn)

		_attack_btn = Button.new()
		_attack_btn.text = "Đánh"
		_attack_btn.custom_minimum_size = Vector2(62, 26)
		_attack_btn.add_theme_font_size_override("font_size", 11)
		_attack_btn.pressed.connect(func():
			if creature_node != null and creature_node.creature != null:
				attack_pressed.emit(creature_node.creature.id)
		)
		_action_bar.add_child(_attack_btn)
		_action_bar.visible = false


func bind_creature(inst: CreatureInstance) -> CreatureNode:
	if inst == null or not inst.is_alive():
		clear_creature()
		return null
	if is_instance_valid(creature_node) and creature_node.creature != null and creature_node.creature.id == inst.id:
		_empty_label.visible = false
		creature_node.refresh_from_instance()
		if team == GameState.TEAM_PLAYER:
			_action_bar.visible = true
		return creature_node

	clear_creature()
	_empty_label.visible = false
	creature_node = CreatureNode.new()
	_creature_holder.add_child(creature_node)
	creature_node.setup(inst)
	if team == GameState.TEAM_PLAYER:
		_action_bar.visible = true
	return creature_node


func clear_creature() -> void:
	if creature_node != null:
		creature_node.queue_free()
		creature_node = null
	_empty_label.visible = true
	if _action_bar != null:
		_action_bar.visible = false


func update_action_buttons(
	can_recall: bool,
	can_skill: bool,
	skill_reason: String,
	can_attack: bool
) -> void:
	if team != GameState.TEAM_PLAYER or _action_bar == null:
		return
	var has_alive := creature_node != null and creature_node.creature != null and creature_node.creature.is_alive()
	_action_bar.visible = has_alive
	if not has_alive:
		return
	_recall_btn.visible = can_recall
	_skill_btn.disabled = not can_skill
	_skill_btn.tooltip_text = creature_node.creature.def.skill_description if can_skill else skill_reason
	_attack_btn.disabled = not can_attack


func set_land_highlight(active: bool, color: Color = Color(0.32, 0.92, 0.50)) -> void:
	if active:
		_set_border_style(color, 3)
	else:
		_set_border_style(Color(0.32, 0.42, 0.62, 0.7) if team == GameState.TEAM_PLAYER else Color(0.66, 0.28, 0.28, 0.7), 2)


func _set_border_style(col: Color, width: int = 2) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.14, 0.22, 0.55) if team == GameState.TEAM_PLAYER else Color(0.20, 0.10, 0.14, 0.55)
	st.border_width_left = width
	st.border_width_top = width
	st.border_width_right = width
	st.border_width_bottom = width
	st.border_color = col
	st.corner_radius_top_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_bottom_right = 10
	_bg_panel.add_theme_stylebox_override("panel", st)


func play_summon_drop_anim() -> void:
	if not is_instance_valid(creature_node) or not is_inside_tree():
		return
	creature_node.pivot_offset = creature_node.size * 0.5
	creature_node.scale = Vector2(1.32, 1.32)
	var tw := create_tween()
	tw.tween_property(creature_node, "scale", Vector2(0.94, 0.94), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(creature_node, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _on_mouse_exited() -> void:
	set_drag_hover(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		set_drag_hover(false)


func set_drag_hover(active: bool) -> void:
	if _drag_hovering == active:
		return
	_drag_hovering = active
	if _empty_label != null and _empty_label.visible and team == GameState.TEAM_PLAYER:
		_empty_label.text = "Ô ĐẤT %d\n%s" % [
			land_index + 1,
			"▼ THẢ VÀO ĐÂY! ▼" if active else "(Kéo Quái Vật vào)"
		]
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.05, 1.05) if active else Vector2.ONE, 0.08).set_ease(Tween.EASE_OUT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		land_clicked.emit(land_index, team)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if team != GameState.TEAM_PLAYER:
		return false
	var ok: bool = data is Dictionary and data.get("type", "") == "card_play" and str(data.get("card_type", "")) == "CREATURE"
	if ok:
		set_drag_hover(true)
	return ok


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	set_drag_hover(false)
	if data is Dictionary and data.get("type", "") == "card_play":
		creature_card_dropped.emit(int(data.get("hand_index", -1)), land_index)
