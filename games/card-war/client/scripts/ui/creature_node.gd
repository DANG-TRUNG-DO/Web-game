class_name CreatureNode
extends Control

## Hiển thị 1 Quái vật trên ô Land (2D Cartoon, hoàn toàn Tiếng Việt).

signal creature_clicked(creature_id: String)
signal card_dropped_on_creature(hand_index: int, creature_id: String)

var creature: CreatureInstance
var is_highlighted: bool = false
var highlight_color: Color = Color(1.0, 0.85, 0.25, 1.0)

const BASE_ANCHOR_POS := Vector2(108, 66)
const BASE_ANCHOR_SCALE := Vector2(0.76, 0.76)

var _sprite_anchor: Node2D
var _sprite: CreatureModelHost
var _highlight_panel: Panel
var _name_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _stats_label: Label
var _status_label: Label
var _is_built: bool = false
var _is_dying: bool = false
var _active_tween: Tween = null


func _ready() -> void:
	custom_minimum_size = Vector2(216, 152)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	if creature != null:
		refresh_from_instance()


func setup(p_creature: CreatureInstance) -> void:
	creature = p_creature
	_is_dying = false
	if not _is_built:
		_build_ui()
	_reset_anchor_transform()
	modulate = Color.WHITE
	_sprite.setup(
		creature.def.sprite_key,
		creature.def.faction,
		1.0 if creature.team == GameState.TEAM_PLAYER else -1.0,
		creature.def.artwork_path
	)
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
	_sprite_anchor.position = BASE_ANCHOR_POS
	_sprite_anchor.scale = BASE_ANCHOR_SCALE
	add_child(_sprite_anchor)

	_sprite = CreatureModelHost.new()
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

	if not _is_dying:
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


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _reset_anchor_transform() -> void:
	_kill_active_tween()
	if _sprite_anchor != null:
		_sprite_anchor.position = BASE_ANCHOR_POS
		_sprite_anchor.scale = BASE_ANCHOR_SCALE
		_sprite_anchor.rotation = 0.0
		_sprite_anchor.modulate = Color.WHITE


func play_attack_anim(target_global_pos: Vector2) -> void:
	if _sprite == null or not is_inside_tree():
		return
	_reset_anchor_transform()
	_sprite.set_anim_state("Attack")

	var dir := (target_global_pos - _sprite_anchor.global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(0.0, -1.0 if (creature != null and creature.team == GameState.TEAM_PLAYER) else 1.0)
	var tilt_sign := 1.0 if (creature == null or creature.team == GameState.TEAM_PLAYER) else -1.0

	var strike_tw := create_tween()
	_active_tween = strike_tw
	# 1) Lấy đà lùi nhẹ + nén người
	strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - dir * 14.0, 0.08).set_ease(Tween.EASE_OUT)
	strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.90, 1.10), 0.08)
	strike_tw.parallel().tween_property(_sprite_anchor, "rotation", -0.10 * tilt_sign, 0.08)
	# 2) Lao mạnh tới điểm va chạm
	strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 66.0, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.16, 0.88), 0.11)
	strike_tw.parallel().tween_property(_sprite_anchor, "rotation", 0.16 * tilt_sign, 0.11)
	await strike_tw.finished

	# 3) Hồi về vị trí cũ song song với lúc mục tiêu bật hiệu ứng trúng đòn
	if is_instance_valid(self) and is_inside_tree():
		var recover_tw := create_tween()
		_active_tween = recover_tw
		recover_tw.set_parallel(true)
		recover_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.17).set_ease(Tween.EASE_IN_OUT)
		recover_tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.17).set_ease(Tween.EASE_IN_OUT)
		recover_tw.tween_property(_sprite_anchor, "rotation", 0.0, 0.17).set_ease(Tween.EASE_IN_OUT)
		recover_tw.finished.connect(func():
			if is_instance_valid(self) and creature != null and creature.is_alive() and not _is_dying:
				_sprite.set_anim_state("Idle")
		)


func play_hit_anim(hp_dmg: int, shield_abs: int, source_type: String, fx_layer: Node) -> void:
	if _sprite == null or not is_inside_tree():
		return
	_reset_anchor_transform()
	_sprite.set_anim_state("Hit")
	_sprite.trigger_hit_flash()

	var blocked: bool = shield_abs > 0 and hp_dmg == 0
	var fx_pos := get_fx_center()
	CombatVfx.spawn_hit_impact(fx_layer, fx_pos, source_type, blocked)

	if blocked:
		FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -28), "CHẶN %d" % shield_abs, Color(0.45, 0.88, 1.0))
	elif hp_dmg > 0:
		var prefix := ""
		var col := Color(1.0, 0.32, 0.28)
		if source_type == "BURN":
			prefix = "CHÁY "
			col = Color(1.0, 0.56, 0.16)
		elif source_type == "POISON":
			prefix = "ĐỘC "
			col = Color(0.68, 0.38, 1.0)
		FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -28), "%s-%d" % [prefix, hp_dmg], col)

	refresh_from_instance()

	var knock_y := -15.0 if (creature != null and creature.team == GameState.TEAM_ENEMY) else 15.0
	var knock_vec := Vector2(0.0, knock_y)
	_sprite_anchor.modulate = Color(0.65, 1.75, 2.2, 1.0) if blocked else Color(2.15, 0.52, 0.48, 1.0)

	var tw := create_tween()
	_active_tween = tw
	# Giật lùi + bẹp nhẹ + lắc ngang mạnh khi trúng đòn
	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec + Vector2(-12.0, 0.0), 0.05).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.20, 0.80), 0.05)
	tw.parallel().tween_property(_sprite_anchor, "rotation", -0.17, 0.05)

	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec * 0.65 + Vector2(11.0, 0.0), 0.05)
	tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.90, 1.10), 0.05)
	tw.parallel().tween_property(_sprite_anchor, "rotation", 0.14, 0.05)

	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec * 0.30 + Vector2(-7.0, 0.0), 0.05)
	tw.parallel().tween_property(_sprite_anchor, "rotation", -0.08, 0.05)
	tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)

	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.10).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.10).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.10).set_ease(Tween.EASE_OUT)
	await tw.finished

	if not is_instance_valid(self):
		return
	if creature != null and creature.is_alive() and not _is_dying:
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
	if not is_inside_tree() or _sprite == null:
		return
	_is_dying = true
	_reset_anchor_transform()
	_sprite.set_anim_state("Death")

	var fx_pos := get_fx_center()
	CombatVfx.spawn_ko_explosion(fx_layer, fx_pos)
	FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -26), "BẠI TRẬN!", Color(1.0, 0.26, 0.22))

	var fall_dir := -1.0 if (creature == null or creature.team == GameState.TEAM_PLAYER) else 1.0
	_sprite_anchor.modulate = Color(2.2, 0.55, 0.42, 1.0)

	var tw := create_tween()
	_active_tween = tw
	# Giai đoạn 1 (0.14s): Giật rung dữ dội & bật nảy lên khi trúng đòn kết liễu
	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-11.0, -10.0), 0.045)
	tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.16, 0.86), 0.045)
	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(11.0, -12.0), 0.045)
	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-6.0, -8.0), 0.045)

	# Giai đoạn 2 (0.38s): Ngã nghiêng văng ra sau + thu nhỏ + tan biến mượt trong khói nổ
	tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(18.0 * fall_dir, 22.0), 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(_sprite_anchor, "rotation", 0.82 * fall_dir, 0.38).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 0.20, 0.38).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_sprite_anchor, "modulate", Color(0.45, 0.42, 0.48, 1.0), 0.24)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.36).set_ease(Tween.EASE_IN)
	await tw.finished


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if creature != null and creature.is_alive():
			creature_clicked.emit(creature.id)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "card_play" and creature != null and creature.is_alive()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary and data.get("type", "") == "card_play":
		card_dropped_on_creature.emit(int(data.get("hand_index", -1)), creature.id)
