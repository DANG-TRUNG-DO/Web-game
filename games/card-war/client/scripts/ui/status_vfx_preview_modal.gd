class_name StatusVfxPreviewModal
extends CanvasLayer

const StatusVfxLayerScript = preload("res://scripts/ui/status_vfx_layer.gd")

## Bảng xem thử & chọn mẫu (Mẫu 1..8) cho toàn bộ 19 hiệu ứng trên Quái vật & Ô đất.

var _mode_target: int = StatusVfxLayerScript.TARGET_CREATURE
var _selected_code: String = "BURN"

var _list_box: VBoxContainer
var _cards_grid: GridContainer
var _title_lbl: Label
var _tab_creature_btn: Button
var _tab_land_btn: Button


static func open_in(parent: Node) -> StatusVfxPreviewModal:
	var modal := StatusVfxPreviewModal.new()
	parent.add_child(modal)
	return modal


func _ready() -> void:
	layer = 90
	_build_ui()
	_rebuild_list()
	_rebuild_variants()


func _build_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.03, 0.04, 0.08, 0.78)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1080, 620)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.12, 0.19, 0.98)
	sb.border_color = Color(0.95, 0.78, 0.36, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	var h_lbl := Label.new()
	h_lbl.text = "THƯ VIỆN HIỆU ỨNG & CHỌN MẪU ANIMATION (%d MẪU / HIỆU ỨNG)" % StatusVfxLayerScript.VARIANT_COUNT
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_lbl.add_theme_font_size_override("font_size", 16)
	h_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	header.add_child(h_lbl)

	_tab_creature_btn = Button.new()
	_tab_creature_btn.text = "Quái vật (%d)" % StatusVfxLayerScript.CREATURE_EFFECTS.size()
	_tab_creature_btn.custom_minimum_size = Vector2(124, 32)
	_tab_creature_btn.pressed.connect(func():
		_mode_target = StatusVfxLayerScript.TARGET_CREATURE
		_selected_code = StatusVfxLayerScript.CREATURE_EFFECTS[0]
		_rebuild_list()
		_rebuild_variants()
	)
	header.add_child(_tab_creature_btn)

	_tab_land_btn = Button.new()
	_tab_land_btn.text = "Ô Đất (%d)" % StatusVfxLayerScript.LAND_EFFECTS.size()
	_tab_land_btn.custom_minimum_size = Vector2(110, 32)
	_tab_land_btn.pressed.connect(func():
		_mode_target = StatusVfxLayerScript.TARGET_LAND
		_selected_code = StatusVfxLayerScript.LAND_EFFECTS[0]
		_rebuild_list()
		_rebuild_variants()
	)
	header.add_child(_tab_land_btn)

	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.custom_minimum_size = Vector2(84, 32)
	CartoonUITheme.style_small_button(close_btn, "red")
	close_btn.pressed.connect(queue_free)
	header.add_child(close_btn)

	# Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(248, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	right.add_child(_title_lbl)

	var cards_scroll := ScrollContainer.new()
	cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(cards_scroll)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 4
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 10)
	_cards_grid.add_theme_constant_override("v_separation", 10)
	cards_scroll.add_child(_cards_grid)


func _rebuild_list() -> void:
	CartoonUITheme.style_small_button(_tab_creature_btn, "sun" if _mode_target == StatusVfxLayerScript.TARGET_CREATURE else "paper")
	CartoonUITheme.style_small_button(_tab_land_btn, "sun" if _mode_target == StatusVfxLayerScript.TARGET_LAND else "paper")
	for ch in _list_box.get_children():
		ch.queue_free()
	var list := StatusVfxLayerScript.CREATURE_EFFECTS if _mode_target == StatusVfxLayerScript.TARGET_CREATURE else StatusVfxLayerScript.LAND_EFFECTS
	for code in list:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		btn.text = " %s (%s)  [M%d]" % [StatusVfxLayerScript.get_effect_label(code), code, StatusVfxLayerScript.get_variant(code)]
		var tex := StatusVfxLayerScript.get_icon_texture(code)
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
		CartoonUITheme.style_small_button(btn, "sun" if code == _selected_code else "paper")
		var c_copy := code
		btn.pressed.connect(func():
			_selected_code = c_copy
			_rebuild_list()
			_rebuild_variants()
		)
		_list_box.add_child(btn)


func _rebuild_variants() -> void:
	for ch in _cards_grid.get_children():
		ch.queue_free()

	var col := StatusVfxLayerScript.get_effect_color(_selected_code)
	var lbl := StatusVfxLayerScript.get_effect_label(_selected_code)
	var active_v := StatusVfxLayerScript.get_variant(_selected_code)
	var names := StatusVfxLayerScript.get_variant_names(_selected_code)
	var scope_txt := "QUÁI VẬT" if _mode_target == StatusVfxLayerScript.TARGET_CREATURE else "Ô ĐẤT"
	_title_lbl.text = "%s (%s) — Hiển thị trên %s | Đang dùng: Mẫu %d/%d" % [lbl, _selected_code, scope_txt, active_v, StatusVfxLayerScript.VARIANT_COUNT]
	_title_lbl.add_theme_color_override("font_color", col.lightened(0.22))

	for v in range(1, StatusVfxLayerScript.VARIANT_COUNT + 1):
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(180, 245)
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.13, 0.16, 0.24, 0.96)
		csb.border_color = col if v == active_v else Color(0.32, 0.38, 0.52, 0.7)
		csb.set_border_width_all(3 if v == active_v else 1)
		csb.set_corner_radius_all(10)
		csb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", csb)
		_cards_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var v_name := names[v - 1] if (v - 1) < names.size() else ("Mẫu %d" % v)
		var v_title := Label.new()
		v_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v_title.text = "M%d: %s" % [v, v_name]
		v_title.add_theme_font_size_override("font_size", 12)
		v_title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if v == active_v else Color.WHITE)
		vb.add_child(v_title)

		# Stage preview
		var stage := Panel.new()
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.custom_minimum_size = Vector2(160, 170)
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.18, 0.26, 0.20, 0.95) if _mode_target == StatusVfxLayerScript.TARGET_LAND else Color(0.10, 0.13, 0.20, 0.95)
		ssb.border_color = col if _mode_target == StatusVfxLayerScript.TARGET_LAND else Color(0.26, 0.32, 0.44, 0.85)
		ssb.set_border_width_all(2)
		ssb.set_corner_radius_all(8)
		stage.add_theme_stylebox_override("panel", ssb)
		vb.add_child(stage)

		# Right-side SVG icon badge preview (outside creature body)
		var badge_vb := VBoxContainer.new()
		badge_vb.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		badge_vb.offset_left = -30
		badge_vb.offset_right = -4
		badge_vb.offset_top = 6
		badge_vb.offset_bottom = -6
		badge_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
		stage.add_child(badge_vb)

		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_END
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.06, 0.08, 0.14, 0.90)
		psb.border_color = col
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(3)
		psb.content_margin_left = 3
		psb.content_margin_right = 4
		psb.content_margin_top = 1
		psb.content_margin_bottom = 1
		pill.add_theme_stylebox_override("panel", psb)
		badge_vb.add_child(pill)

		var p_hb := HBoxContainer.new()
		p_hb.add_theme_constant_override("separation", 2)
		pill.add_child(p_hb)
		var ico_tex := StatusVfxLayerScript.get_icon_texture(_selected_code)
		if ico_tex != null:
			var ico := TextureRect.new()
			ico.texture = ico_tex
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.custom_minimum_size = Vector2(8, 8)
			p_hb.add_child(ico)
		var p_lbl := Label.new()
		p_lbl.text = "2"
		p_lbl.add_theme_font_size_override("font_size", 8)
		p_lbl.add_theme_color_override("font_color", col.lightened(0.2))
		p_hb.add_child(p_lbl)

		# Mock creature body (for TARGET_CREATURE)
		var dummy: ColorRect = null
		if _mode_target == StatusVfxLayerScript.TARGET_CREATURE:
			dummy = ColorRect.new()
			dummy.color = Color(0.28, 0.34, 0.46, 0.72)
			dummy.size = Vector2(64, 78)
			dummy.position = Vector2(52, 56)
			stage.add_child(dummy)
			var d_lbl := Label.new()
			d_lbl.text = "QUÁI\nMẪU"
			d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			d_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			d_lbl.add_theme_font_size_override("font_size", 10)
			dummy.add_child(d_lbl)
		else:
			var l_lbl := Label.new()
			l_lbl.text = "Ô ĐẤT MẪU"
			l_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			l_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			l_lbl.offset_bottom = -8
			l_lbl.add_theme_font_size_override("font_size", 10)
			l_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.78, 0.8))
			stage.add_child(l_lbl)

		# Live StatusVfxLayer forced to variant v
		var vfx := StatusVfxLayerScript.new()
		vfx.target_kind = _mode_target
		vfx.forced_variant = v
		vfx.position = Vector2(84, 96)
		vfx.set_area(Vector2(140, 136))
		vfx.set_statuses([_selected_code])
		stage.add_child(vfx)
		var dummy_ref := dummy
		stage.resized.connect(func():
			if is_instance_valid(vfx) and is_instance_valid(stage):
				var center_pos := stage.size * 0.5 + Vector2(0, 10)
				vfx.position = center_pos
				vfx.set_area(stage.size * 0.84)
				if dummy_ref != null and is_instance_valid(dummy_ref):
					dummy_ref.position = center_pos - dummy_ref.size * 0.5
		)

		var pick_btn := Button.new()
		pick_btn.text = "★ Đang chọn" if v == active_v else "Chọn Mẫu %d" % v
		pick_btn.custom_minimum_size = Vector2(0, 28)
		CartoonUITheme.style_small_button(pick_btn, "sun" if v == active_v else "blue")
		var v_copy: int = int(v)
		pick_btn.pressed.connect(func():
			StatusVfxLayerScript.set_variant(_selected_code, v_copy)
			_rebuild_list()
			_rebuild_variants()
		)
		vb.add_child(pick_btn)
