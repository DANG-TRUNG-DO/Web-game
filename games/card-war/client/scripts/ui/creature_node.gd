class_name CreatureNode
extends Control

## Hiển thị 1 Quái vật trên ô Land (2D Cartoon, hoàn toàn Tiếng Việt).

signal creature_clicked(creature_id: String)
signal card_dropped_on_creature(hand_index: int, creature_id: String)

var creature: CreatureInstance
var is_highlighted: bool = false
var highlight_color: Color = Color(1.0, 0.85, 0.25, 1.0)

var _sprite_anchor: Node2D
var _sprite: CartoonCreatureSprite
var _highlight_panel: Panel
var _name_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _stats_label: Label
var _status_label: Label
var _is_built: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(216, 152)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	if creature != null:
		refresh_from_instance()


func setup(p_creature: CreatureInstance) -> void:
	creature = p_creature
	if not _is_built:
		_build_ui()
	_sprite.setup(creature.def.sprite_key, creature.def.faction, 1.0 if creature.team == GameState.TEAM_PLAYER else -1.0)
	refresh_from_instance()


func _build_ui() -> void:
	if _is_built:
		return
	_is_built = true

	_highlight_panel = Panel.new()
	_highlight_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_panel.visible = false
	add_child(_highlight_panel)

	_sprite_anchor = Node2D.new()
	_sprite_anchor.position = Vector2(108, 66)
	_sprite_anchor.scale = Vector2(0.76, 0.76)
	add_child(_sprite_anchor)

	_sprite = CartoonCreatureSprite.new()
	_sprite_anchor.add_child(_sprite)

	_name_label = Label.new()
	_name_label.position = Vector2(4, 2)
	_name_label.size = Vector2(208, 20)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.add_theme_color_override("font_color", Color.WHITE)
	_name_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_name_label.add_theme_constant_override("outline_size", 4)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(14, 100)
	_hp_bar.size = Vector2(188, 18)
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.14, 0.12, 0.18, 0.95)
	bg_style.border_width_left = 2
	bg_style.border_width_top = 2
	bg_style.border_width_right = 2
	bg_style.border_width_bottom = 2
	bg_style.border_color = Color(0.08, 0.06, 0.12)
	bg_style.corner_radius_top_left = 5
	bg_style.corner_radius_top_right = 5
	bg_style.corner_radius_bottom_left = 5
	bg_style.corner_radius_bottom_right = 5
	_hp_bar.add_theme_stylebox_override("background", bg_style)

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.24, 0.82, 0.42)
	fill_style.corner_radius_top_left = 4
	fill_style.corner_radius_top_right = 4
	fill_style.corner_radius_bottom_left = 4
	fill_style.corner_radius_bottom_right = 4
	_hp_bar.add_theme_stylebox_override("fill", fill_style)
	add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.position = Vector2(14, 99)
	_hp_label.size = Vector2(188, 20)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 11)
	_hp_label.add_theme_color_override("font_color", Color.WHITE)
	_hp_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hp_label.add_theme_constant_override("outline_size", 4)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_label)

	_stats_label = Label.new()
	_stats_label.position = Vector2(4, 119)
	_stats_label.size = Vector2(208, 18)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 11)
	_stats_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	_stats_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_stats_label.add_theme_constant_override("outline_size", 3)
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stats_label)

	_status_label = Label.new()
	_status_label.position = Vector2(4, 135)
	_status_label.size = Vector2(208, 16)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.70, 0.35))
	_status_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_status_label.add_theme_constant_override("outline_size", 3)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_label)


func refresh_from_instance() -> void:
	if creature == null or not _is_built:
		return

	_name_label.text = creature.def.display_name
	_hp_bar.max_value = creature.max_hp
	_hp_bar.value = creature.hp

	var fill := _hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		var ratio := creature.hp_ratio()
		if ratio > 0.5:
			fill.bg_color = Color(0.24, 0.82, 0.42)
		elif ratio > 0.25:
			fill.bg_color = Color(0.96, 0.72, 0.20)
		else:
			fill.bg_color = Color(0.92, 0.26, 0.26)

	var shield_part := " [+%d GIÁP]" % creature.shield if creature.shield > 0 else ""
	_hp_label.text = "HP %d/%d%s" % [creature.hp, creature.max_hp, shield_part]
	_stats_label.text = "ATK %d | DEF %d | %s" % [creature.get_effective_atk(), creature.defense, creature.def.faction]

	if creature.statuses.is_empty():
		_status_label.text = "Đã đánh" if creature.has_attacked_this_turn else ""
	else:
		var chips := PackedStringArray()
		for s in creature.statuses:
			var label := "THIÊU ĐỐT" if str(s["type"]) == "BURN" else "ĐỘC"
			chips.append("%s(%dL)" % [label, int(s["turns"])])
		_status_label.text = " ".join(chips)

	tooltip_text = "%s [%s]\nNội tại (%s): %s\nKĩ năng (%s): %s" % [
		creature.def.display_name, creature.def.faction,
		creature.def.passive_name, creature.def.passive_description,
		creature.def.skill_name, creature.def.skill_description
	]

	if not creature.is_alive():
		_sprite.set_anim_state("Death")
		modulate = Color(0.55, 0.55, 0.62, 0.65)
	else:
		modulate = Color.WHITE


func set_highlight(active: bool, color: Color = Color(1.0, 0.85, 0.25, 1.0)) -> void:
	is_highlighted = active
	highlight_color = color
	_highlight_panel.visible = active
	if not active:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, 0.16)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = color
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	_highlight_panel.add_theme_stylebox_override("panel", style)


func get_fx_center() -> Vector2:
	return _sprite_anchor.global_position


func play_attack_anim(target_global_pos: Vector2) -> void:
	if _sprite == null or not is_inside_tree():
		return
	_sprite.set_anim_state("Attack")
	var start_pos := _sprite_anchor.position
	var delta_vec := (target_global_pos - _sprite_anchor.global_position).normalized() * 48.0
	var tw := create_tween()
	tw.tween_property(_sprite_anchor, "position", start_pos + delta_vec, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_sprite_anchor, "position", start_pos, 0.16).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if is_instance_valid(self) and creature != null and creature.is_alive():
		_sprite.set_anim_state("Idle")


func play_hit_anim(hp_dmg: int, shield_abs: int, source_type: String, fx_layer: Node) -> void:
	if _sprite == null or not is_inside_tree():
		return
	_sprite.set_anim_state("Hit")
	_sprite.trigger_hit_flash()

	if shield_abs > 0 and hp_dmg == 0:
		FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "CHẶN %d" % shield_abs, Color(0.45, 0.82, 1.0))
	elif hp_dmg > 0:
		var prefix := ""
		var col := Color(1.0, 0.34, 0.30)
		if source_type == "BURN":
			prefix = "CHÁY "
			col = Color(1.0, 0.56, 0.16)
		elif source_type == "POISON":
			prefix = "ĐỘC "
			col = Color(0.68, 0.38, 1.0)
		FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "%s-%d" % [prefix, hp_dmg], col)

	var base_x := _sprite_anchor.position.x
	var tw := create_tween()
	tw.tween_property(_sprite_anchor, "position:x", base_x - 8.0, 0.04)
	tw.tween_property(_sprite_anchor, "position:x", base_x + 8.0, 0.04)
	tw.tween_property(_sprite_anchor, "position:x", base_x, 0.04)
	await tw.finished
	if not is_instance_valid(self):
		return
	refresh_from_instance()
	if creature != null and creature.is_alive():
		_sprite.set_anim_state("Idle")


func play_heal_anim(amount: int, fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "+%d HP" % amount, Color(0.32, 0.96, 0.48))
	refresh_from_instance()
	await get_tree().create_timer(0.16).timeout


func play_shield_anim(amount: int, fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "+%d GIÁP" % amount, Color(0.42, 0.80, 1.0))
	refresh_from_instance()
	await get_tree().create_timer(0.16).timeout


func play_buff_anim(stat_name: String, amount: int, fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "+%d %s" % [amount, stat_name], Color(1.0, 0.86, 0.24))
	refresh_from_instance()
	await get_tree().create_timer(0.16).timeout


func play_death_anim(fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	_sprite.set_anim_state("Death")
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -18), "BẠI TRẬN!", Color(1.0, 0.25, 0.25))
	await get_tree().create_timer(0.24).timeout


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if creature != null and creature.is_alive():
			creature_clicked.emit(creature.id)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "card_play" and creature != null and creature.is_alive()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary and data.get("type", "") == "card_play":
		card_dropped_on_creature.emit(int(data.get("hand_index", -1)), creature.id)
