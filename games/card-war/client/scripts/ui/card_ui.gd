class_name CardUI
extends Control

## Interactive 2D Cartoon Card widget with hover zoom, playable glow,
## click-to-select, and drag-and-drop support.

signal card_clicked(hand_index: int)
signal card_drag_started(hand_index: int)

var hand_index: int = -1
var card_def: CardDef
var is_playable: bool = false
var is_selected: bool = false

var _panel: Panel
var _is_hovered: bool = false


func setup(p_index: int, p_card: CardDef, p_playable: bool, p_selected: bool) -> void:
	hand_index = p_index
	card_def = p_card
	is_playable = p_playable
	is_selected = p_selected
	custom_minimum_size = Vector2(138, 192)
	pivot_offset = Vector2(69, 192)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rebuild_visuals()


func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _rebuild_visuals() -> void:
	for child in get_children():
		child.queue_free()

	if card_def == null:
		return

	var theme_col := _type_color(card_def.card_type)

	_panel = Panel.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.16, 0.24, 1.0)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(1.0, 0.90, 0.25) if is_selected else (theme_col if is_playable else Color(0.32, 0.34, 0.42))
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	# Colored header banner
	var header := ColorRect.new()
	header.position = Vector2(4, 4)
	header.size = Vector2(130, 34)
	header.color = theme_col
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)

	# Energy crystal badge
	var cost_bg := Panel.new()
	cost_bg.position = Vector2(-4, -4)
	cost_bg.size = Vector2(34, 34)
	cost_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost_style := StyleBoxFlat.new()
	cost_style.bg_color = Color(0.14, 0.62, 0.98) if is_playable else Color(0.35, 0.38, 0.45)
	cost_style.border_width_left = 3
	cost_style.border_width_top = 3
	cost_style.border_width_right = 3
	cost_style.border_width_bottom = 3
	cost_style.border_color = Color(0.08, 0.06, 0.12)
	cost_style.corner_radius_top_left = 17
	cost_style.corner_radius_top_right = 17
	cost_style.corner_radius_bottom_left = 17
	cost_style.corner_radius_bottom_right = 17
	cost_bg.add_theme_stylebox_override("panel", cost_style)
	add_child(cost_bg)

	var cost_lbl := Label.new()
	cost_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cost_lbl.text = str(card_def.energy_cost)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 18)
	cost_lbl.add_theme_color_override("font_color", Color.WHITE)
	cost_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	cost_lbl.add_theme_constant_override("outline_size", 4)
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_bg.add_child(cost_lbl)

	# Card Name
	var name_lbl := Label.new()
	name_lbl.position = Vector2(32, 6)
	name_lbl.size = Vector2(100, 30)
	name_lbl.text = card_def.display_name
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	name_lbl.add_theme_constant_override("outline_size", 3)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_lbl)

	# Artwork / badge window
	var art_box := ColorRect.new()
	art_box.position = Vector2(10, 44)
	art_box.size = Vector2(118, 54)
	art_box.color = Color(theme_col.r * 0.38, theme_col.g * 0.38, theme_col.b * 0.38, 1.0)
	art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_box)

	var icon_lbl := Label.new()
	icon_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_lbl.text = _type_badge_text(card_def)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", 16)
	icon_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	icon_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	icon_lbl.add_theme_constant_override("outline_size", 4)
	icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_box.add_child(icon_lbl)

	# Description
	var desc_lbl := Label.new()
	desc_lbl.position = Vector2(10, 102)
	desc_lbl.size = Vector2(118, 66)
	desc_lbl.text = card_def.description
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desc_lbl)

	# Footer tag
	var tag_lbl := Label.new()
	tag_lbl.position = Vector2(8, 170)
	tag_lbl.size = Vector2(122, 18)
	tag_lbl.text = "%s  •  %s" % [card_def.card_type, _target_short_label(card_def.get_target_mode())]
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 10)
	tag_lbl.add_theme_color_override("font_color", theme_col.lightened(0.35))
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag_lbl)

	modulate = Color.WHITE if is_playable else Color(0.66, 0.68, 0.74, 0.92)
	_apply_hover_transform()


func _on_mouse_entered() -> void:
	_is_hovered = true
	_apply_hover_transform()


func _on_mouse_exited() -> void:
	_is_hovered = false
	_apply_hover_transform()


func _apply_hover_transform() -> void:
	var lifted := _is_hovered or is_selected
	z_index = 40 if lifted else 1
	var target_scale := Vector2(1.12, 1.12) if lifted else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(self, "scale", target_scale, 0.10).set_ease(Tween.EASE_OUT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_playable:
			card_clicked.emit(hand_index)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_playable or card_def == null:
		return null
	card_drag_started.emit(hand_index)
	var preview := PanelContainer.new()
	var lbl := Label.new()
	lbl.text = " %s (%d E) " % [card_def.display_name, card_def.energy_cost]
	lbl.add_theme_font_size_override("font_size", 14)
	preview.add_child(lbl)
	set_drag_preview(preview)
	return {"type": "card_play", "hand_index": hand_index}


static func _type_color(card_type: String) -> Color:
	match card_type:
		"ATTACK":
			return Color(0.90, 0.30, 0.24)
		"SPELL":
			return Color(0.56, 0.34, 0.92)
		"BUFF":
			return Color(0.20, 0.76, 0.44)
		_:
			return Color(0.45, 0.55, 0.75)


static func _type_badge_text(card: CardDef) -> String:
	match card.card_type:
		"ATTACK":
			return "ATK +%d" % card.power
		"SPELL":
			return "DMG %d" % card.power
		"BUFF":
			if int(card.effect.get("heal", 0)) > 0:
				return "+%d HP" % int(card.effect.get("heal", 0))
			if int(card.effect.get("shield", 0)) > 0:
				return "+%d SHD" % int(card.effect.get("shield", 0))
			if int(card.effect.get("atk_buff", 0)) > 0:
				return "+%d ATK" % int(card.effect.get("atk_buff", 0))
			if int(card.effect.get("draw", 0)) > 0:
				return "DRAW %d" % int(card.effect.get("draw", 0))
			return "BUFF"
		_:
			return card.card_type


static func _target_short_label(mode: String) -> String:
	match mode:
		"SINGLE_ENEMY":
			return "1 ENEMY"
		"ALL_ENEMIES":
			return "ALL ENEMIES"
		"SINGLE_ALLY":
			return "1 ALLY"
		"ALL_ALLIES":
			return "ALL ALLIES"
		_:
			return "INSTANT"
