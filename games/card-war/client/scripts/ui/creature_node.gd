class_name CreatureNode
extends Control

## UI wrapper for a single Creature on the 3v3 Battlefield.
## Displays CartoonCreatureSprite, HP/Shield bars, ATK/DEF stats, status chips,
## target/attacker highlights, and handles click + drag-and-drop card targeting.

signal creature_clicked(creature_id: String)
signal card_dropped_on_creature(hand_index: int, creature_id: String)

var creature: CreatureInstance
var is_highlighted: bool = false
var highlight_color: Color = Color(1.0, 0.85, 0.25, 1.0)
var is_selected_attacker: bool = false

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
	custom_minimum_size = Vector2(188, 210)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	if creature != null:
		refresh_from_instance()


func setup(p_creature: CreatureInstance) -> void:
	creature = p_creature
	if not _is_built:
		_build_ui()
	var dir := 1.0 if creature.team == GameState.TEAM_PLAYER else -1.0
	_sprite.setup(creature.def.sprite_key, creature.def.faction, dir)
	refresh_from_instance()


func _build_ui() -> void:
	if _is_built:
		return
	_is_built = true

	# Highlight ring behind creature
	_highlight_panel = Panel.new()
	_highlight_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_panel.visible = false
	add_child(_highlight_panel)

	# Sprite anchor centered in upper area
	_sprite_anchor = Node2D.new()
	_sprite_anchor.position = Vector2(94, 88)
	add_child(_sprite_anchor)

	_sprite = CartoonCreatureSprite.new()
	_sprite_anchor.add_child(_sprite)

	# Name banner at top
	_name_label = Label.new()
	_name_label.position = Vector2(4, 2)
	_name_label.size = Vector2(180, 22)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color.WHITE)
	_name_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_name_label.add_theme_constant_override("outline_size", 4)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

	# HP bar
	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(14, 142)
	_hp_bar.size = Vector2(160, 20)
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.14, 0.12, 0.18, 0.95)
	bg_style.border_width_left = 2
	bg_style.border_width_top = 2
	bg_style.border_width_right = 2
	bg_style.border_width_bottom = 2
	bg_style.border_color = Color(0.08, 0.06, 0.12)
	bg_style.corner_radius_top_left = 6
	bg_style.corner_radius_top_right = 6
	bg_style.corner_radius_bottom_left = 6
	bg_style.corner_radius_bottom_right = 6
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
	_hp_label.position = Vector2(14, 141)
	_hp_label.size = Vector2(160, 22)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.add_theme_color_override("font_color", Color.WHITE)
	_hp_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hp_label.add_theme_constant_override("outline_size", 4)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_label)

	# Stats row (ATK / DEF / SHIELD)
	_stats_label = Label.new()
	_stats_label.position = Vector2(4, 165)
	_stats_label.size = Vector2(180, 20)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 12)
	_stats_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	_stats_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_stats_label.add_theme_constant_override("outline_size", 3)
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stats_label)

	# Status chips row (BURN / POISON)
	_status_label = Label.new()
	_status_label.position = Vector2(4, 185)
	_status_label.size = Vector2(180, 20)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 11)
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

	var shield_part := "  [+%d SHD]" % creature.shield if creature.shield > 0 else ""
	_hp_label.text = "HP %d/%d%s" % [creature.hp, creature.max_hp, shield_part]
	_stats_label.text = "ATK %d  |  DEF %d  |  %s" % [creature.atk, creature.defense, creature.def.faction]

	if creature.statuses.is_empty():
		_status_label.text = ""
	else:
		var chips: PackedStringArray = PackedStringArray()
		for s in creature.statuses:
			chips.append("%s(%dT)" % [str(s["type"]), int(s["turns"])])
		_status_label.text = " ".join(chips)

	tooltip_text = "%s (%s)\nPassive: %s" % [creature.def.display_name, creature.def.faction, creature.def.passive_description]

	if not creature.is_alive():
		_sprite.set_anim_state("Death")
		modulate = Color(0.55, 0.55, 0.62, 0.65)
	else:
		modulate = Color.WHITE


func set_highlight(active: bool, color: Color = Color(1.0, 0.85, 0.25, 1.0)) -> void:
	is_highlighted = active
	highlight_color = color
	_update_highlight_style()


func set_selected_attacker(active: bool) -> void:
	is_selected_attacker = active
	_update_highlight_style()


func _update_highlight_style() -> void:
	if not _is_built:
		return
	var show_panel := is_highlighted or is_selected_attacker
	_highlight_panel.visible = show_panel
	if not show_panel:
		return
	var col := highlight_color if is_highlighted else Color(0.32, 0.82, 1.0, 1.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(col.r, col.g, col.b, 0.16)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = col
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	_highlight_panel.add_theme_stylebox_override("panel", style)


func get_fx_center() -> Vector2:
	return _sprite_anchor.global_position


func play_attack_anim(target_global_pos: Vector2) -> void:
	if _sprite == null:
		return
	_sprite.set_anim_state("Attack")
	var start_pos := _sprite_anchor.position
	var delta_vec := (target_global_pos - _sprite_anchor.global_position).normalized() * 64.0
	var tw := create_tween()
	tw.tween_property(_sprite_anchor, "position", start_pos + delta_vec, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_sprite_anchor, "position", start_pos, 0.18).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if creature != null and creature.is_alive():
		_sprite.set_anim_state("Idle")


func play_hit_anim(hp_dmg: int, shield_abs: int, source_type: String, fx_layer: Node) -> void:
	if _sprite == null:
		return
	_sprite.set_anim_state("Hit")
	_sprite.trigger_hit_flash()

	if shield_abs > 0 and hp_dmg == 0:
		FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -28), "BLOCKED %d" % shield_abs, Color(0.45, 0.82, 1.0))
	elif hp_dmg > 0:
		var prefix := ""
		var col := Color(1.0, 0.34, 0.30)
		if source_type == "BURN":
			prefix = "BURN "
			col = Color(1.0, 0.56, 0.16)
		elif source_type == "POISON":
			prefix = "PSN "
			col = Color(0.68, 0.38, 1.0)
		FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -28), "%s-%d" % [prefix, hp_dmg], col)

	var base_x := _sprite_anchor.position.x
	var tw := create_tween()
	tw.tween_property(_sprite_anchor, "position:x", base_x - 10.0, 0.05)
	tw.tween_property(_sprite_anchor, "position:x", base_x + 10.0, 0.05)
	tw.tween_property(_sprite_anchor, "position:x", base_x - 6.0, 0.05)
	tw.tween_property(_sprite_anchor, "position:x", base_x, 0.05)
	await tw.finished
	refresh_from_instance()
	if creature != null and creature.is_alive():
		_sprite.set_anim_state("Idle")


func play_heal_anim(amount: int, fx_layer: Node) -> void:
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -28), "+%d HP" % amount, Color(0.32, 0.96, 0.48))
	var tw := create_tween()
	tw.tween_property(_sprite_anchor, "scale", Vector2(1.12, 1.12), 0.12)
	tw.tween_property(_sprite_anchor, "scale", Vector2.ONE, 0.14)
	await tw.finished
	refresh_from_instance()


func play_shield_anim(amount: int, fx_layer: Node) -> void:
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -28), "+%d SHD" % amount, Color(0.42, 0.80, 1.0))
	refresh_from_instance()
	await get_tree().create_timer(0.18).timeout


func play_buff_anim(stat_name: String, amount: int, fx_layer: Node) -> void:
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -28), "+%d %s" % [amount, stat_name], Color(1.0, 0.86, 0.24))
	refresh_from_instance()
	await get_tree().create_timer(0.18).timeout


func play_death_anim(fx_layer: Node) -> void:
	_sprite.set_anim_state("Death")
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -18), "K.O.!", Color(1.0, 0.25, 0.25))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_sprite_anchor, "rotation", 0.35 if creature.team == GameState.TEAM_ENEMY else -0.35, 0.25)
	tw.tween_property(self, "modulate", Color(0.55, 0.55, 0.62, 0.65), 0.28)
	await tw.finished
	refresh_from_instance()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if creature != null and creature.is_alive():
			creature_clicked.emit(creature.id)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "card_play" and creature != null and creature.is_alive()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary and data.get("type", "") == "card_play":
		card_dropped_on_creature.emit(int(data.get("hand_index", -1)), creature.id)
