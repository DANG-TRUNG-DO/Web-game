class_name CardUI
extends Control

## Thẻ bài 2D Cartoon (không dùng Energy, toàn bộ tiếng Việt).
## Hỗ trợ kéo-thả Quái Vật xuống Land và click/kéo-thả Phép.

signal card_clicked(hand_index: int)
signal card_drag_started(hand_index: int)

var hand_index: int = -1
var card_def: CardDef
var catalog: CatalogData
var is_playable: bool = false
var is_selected: bool = false

var _panel: Panel
var _is_hovered: bool = false


func setup(p_index: int, p_card: CardDef, p_playable: bool, p_selected: bool, p_catalog: CatalogData = null) -> void:
	hand_index = p_index
	card_def = p_card
	is_playable = p_playable
	is_selected = p_selected
	catalog = p_catalog
	custom_minimum_size = Vector2(138, 196)
	pivot_offset = Vector2(69, 196)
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

	var theme_col := _type_color(card_def)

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

	# Thanh tiêu đề
	var header := ColorRect.new()
	header.position = Vector2(4, 4)
	header.size = Vector2(130, 34)
	header.color = theme_col
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)

	var name_lbl := Label.new()
	name_lbl.position = Vector2(6, 5)
	name_lbl.size = Vector2(126, 32)
	name_lbl.text = card_def.display_name
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	name_lbl.add_theme_constant_override("outline_size", 3)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_lbl)

	# Khung thông số chính & Ảnh artwork (nếu có)
	var art_box := ColorRect.new()
	art_box.position = Vector2(10, 44)
	art_box.size = Vector2(118, 56)
	art_box.color = Color(theme_col.r * 0.38, theme_col.g * 0.38, theme_col.b * 0.38, 1.0)
	art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_box)

	var tex := _load_custom_texture(card_def.artwork_path)
	if tex != null:
		var tex_rect := TextureRect.new()
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.texture = tex
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_box.add_child(tex_rect)

		var badge_lbl := Label.new()
		badge_lbl.position = Vector2(2, 36)
		badge_lbl.size = Vector2(114, 18)
		badge_lbl.text = _badge_text(card_def, catalog)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 11)
		badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
		badge_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
		badge_lbl.add_theme_constant_override("outline_size", 4)
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_box.add_child(badge_lbl)
	else:
		var icon_lbl := Label.new()
		icon_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_lbl.text = _badge_text(card_def, catalog)
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 14)
		icon_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
		icon_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
		icon_lbl.add_theme_constant_override("outline_size", 4)
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_box.add_child(icon_lbl)

	# Mô tả tiếng Việt
	var desc_lbl := Label.new()
	desc_lbl.position = Vector2(8, 102)
	desc_lbl.size = Vector2(122, 68)
	desc_lbl.text = card_def.description
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc_lbl.add_theme_font_size_override("font_size", 10)
	desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desc_lbl)

	# Nhãn loại bài dưới đáy
	var tag_lbl := Label.new()
	tag_lbl.position = Vector2(6, 174)
	tag_lbl.size = Vector2(126, 18)
	tag_lbl.text = _footer_label(card_def)
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 10)
	tag_lbl.add_theme_color_override("font_color", theme_col.lightened(0.35))
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag_lbl)

	if card_def.is_creature_card() and catalog != null:
		var cdef := catalog.get_creature(card_def.creature_code)
		if cdef != null:
			tooltip_text = "%s (%s)\nNội tại [%s]: %s\nKĩ năng [%s]: %s" % [
				cdef.display_name, cdef.faction,
				cdef.passive_name, cdef.passive_description,
				cdef.skill_name, cdef.skill_description
			]

	modulate = Color.WHITE if is_playable else Color(0.62, 0.65, 0.72, 0.85)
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
	var target_scale := Vector2(1.10, 1.10) if lifted else Vector2.ONE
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
	lbl.text = " %s " % card_def.display_name
	lbl.add_theme_font_size_override("font_size", 14)
	preview.add_child(lbl)
	set_drag_preview(preview)
	return {
		"type": "card_play",
		"hand_index": hand_index,
		"card_type": card_def.card_type,
	}


static func _load_custom_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("user://") or path.begins_with("res://") else path
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


static func _type_color(card: CardDef) -> Color:
	if card.is_creature_card():
		return Color(0.86, 0.56, 0.18)
	if card.power > 0:
		return Color(0.62, 0.30, 0.90)
	return Color(0.18, 0.72, 0.44)


static func _badge_text(card: CardDef, cat: CatalogData) -> String:
	if card.is_creature_card():
		if cat != null:
			var cdef := cat.get_creature(card.creature_code)
			if cdef != null:
				return "ATK %d  |  HP %d" % [cdef.base_atk, cdef.base_hp]
		return "QUÁI VẬT"
	if card.power > 0:
		return "GÂY %d ST" % card.power
	if int(card.effect.get("heal", 0)) > 0:
		return "+%d HP" % int(card.effect.get("heal", 0))
	if int(card.effect.get("shield", 0)) > 0:
		return "+%d GIÁP" % int(card.effect.get("shield", 0))
	if int(card.effect.get("atk_buff", 0)) > 0:
		return "+%d ATK" % int(card.effect.get("atk_buff", 0))
	if int(card.effect.get("draw", 0)) > 0:
		return "RÚT %d LÁ" % int(card.effect.get("draw", 0))
	return "PHÉP"


static func _footer_label(card: CardDef) -> String:
	if card.is_creature_card():
		return "QUÁI VẬT • KÉO LÊN LAND"
	match card.get_target_mode():
		"SINGLE_ENEMY":
			return "PHÉP • 1 QUÁI ĐỊCH"
		"ALL_ENEMIES":
			return "PHÉP • TOÀN ĐỊCH"
		"SINGLE_ALLY":
			return "PHÉP • 1 ĐỒNG MINH"
		"ALL_ALLIES":
			return "PHÉP • TOÀN ĐỒNG MINH"
		_:
			return "PHÉP • TỨC THÌ"
