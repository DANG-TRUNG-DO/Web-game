extends Control

## Phòng Tập 3D (Training Room / Sandbox):
## - Cho phép kiểm thử toàn bộ mô hình 3D (kể cả mẫu thử nghiệm pilot) trực tiếp trên mọi bản đồ 3D/2D.
## - Thả BẤT KÌ lá bài nào (1★..4★, mọi hệ, kể cả Phép) xuống BẤT KÌ ô Đất nào (phe Ta hoặc phe Địch)
##   mà KHÔNG cần hi sinh, KHÔNG giới hạn lượt hay bộ bài.
## - Hỗ trợ kiểm thử nhanh toàn bộ hoạt ảnh 3D/2D: Triệu Hồi, Tấn Công, Kĩ Năng, Buff, Trúng Đòn, Hạ Gục.

const SpellCastOverlayScript = preload("res://scripts/ui/spell_cast_overlay.gd")

const FACTION_FILTERS := [
	{"code": "ALL", "label": "Tất Cả"},
	{"code": "ONLY_3D", "label": "Chỉ 3D"},
	{"code": "KẸO", "label": "Kẹo"},
	{"code": "NGÔ", "label": "Ngô"},
	{"code": "LỬA", "label": "Lửa"},
	{"code": "ĐẦM LẦY", "label": "Đầm Lầy"},
	{"code": "ĐỒNG BẰNG", "label": "Đồng Bằng"},
	{"code": "NƯỚC", "label": "Nước"},
	{"code": "SPELL", "label": "Phép"},
]

const TRAY_CARD_SCALE := 0.62
const TRAY_CARD_SLOT_W := 90.0
const TRAY_CARD_SLOT_H := 124.0
const TRAY_COLLAPSED_SLIDE_Y := 178.0

var _session: GameSession
var _catalog: CatalogData
var _active_map: BattlefieldMapDef
var _arena_view: ArenaView
var _slots_layer: Control
var _map_front_layer: Control
var _fx_layer: Node2D
var _spell_cutin_overlay: SpellCastOverlay
var _drag_overlay: _TrainingDragArrowOverlay

var _player_land_slots: Array[LandSlot] = []
var _enemy_land_slots: Array[LandSlot] = []
var _player_creatures: Array = [] # Array of CreatureInstance or null (size 5)
var _enemy_creatures: Array = [] # Array of CreatureInstance or null (size 5)
var _next_uid: int = 1

# Trạng thái chọn & kéo thả thẻ bài
var _filtered_cards: Array[CardDef] = []
var _selected_card_index: int = -1
var _card_ui_by_index: Dictionary = {} # int -> CardUI
var _drag_active: bool = false
var _drag_moved: bool = false
var _drag_card_index: int = -1
var _drag_start_mouse: Vector2 = Vector2.ZERO
var _drag_origin_pos: Vector2 = Vector2.ZERO
var _drag_last_x: float = 0.0
var _drag_floating_card: CardUI = null
var _drag_source_card: CardUI = null

# Trạng thái quái vật đang được chọn trên sân để test hoạt ảnh
var _inspected_team: String = ""
var _inspected_land_index: int = -1

# Bộ lọc kho bài
var _active_faction_filter: String = "ALL"
var _active_star_filter: int = 0 # 0 = tất cả, 1..4 = số sao
var _search_query: String = ""
var _filter_buttons: Dictionary = {} # code -> Button

# UI Controls
var _map_selector: OptionButton
var _banner_label: Label
var _hint_label: Label
var _inspector_panel: PanelContainer
var _inspector_title: Label
var _inspector_meta: Label

var _tray_dock: Control
var _tray_holder: VBoxContainer
var _tray_panel: PanelContainer
var _tray_peek_btn: Button
var _tray_pin_btn: Button
var _tray_revealed: bool = true
var _tray_pinned: bool = true
var _tray_hide_timer: float = 0.0
var _tray_slide_y: float = 0.0
var _card_scroll: ScrollContainer
var _card_row: HBoxContainer
var _card_count_label: Label
var _star_filter_opt: OptionButton
var _search_edit: LineEdit


func _ready() -> void:
	_session = GameSession.get_or_create()
	_catalog = _session.catalog
	_player_creatures.resize(GameState.LAND_COUNT)
	_enemy_creatures.resize(GameState.LAND_COUNT)
	for i in range(GameState.LAND_COUNT):
		_player_creatures[i] = null
		_enemy_creatures[i] = null

	_active_map = _pick_initial_3d_map()
	_build_layout()
	_rebuild_card_tray()
	_refresh_highlights()
	_update_inspector_bar()
	_set_banner("Phòng Tập 3D — Kéo hoặc bấm chọn BẤT KÌ lá bài nào để thả xuống sân (không cần hi sinh)!")


func _pick_initial_3d_map() -> BattlefieldMapDef:
	if _catalog == null:
		return BattlefieldMapDef.new()
	var current := _catalog.get_active_map()
	if current != null and current.is_3d():
		return current
	for m in _catalog.maps:
		if m != null and m.is_3d():
			return m
	return current if current != null else BattlefieldMapDef.new()


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = CartoonUITheme.get_theme()

	# 1. Lớp Arena 3D / 2D
	_mount_arena_view(_active_map)

	# 2. Lớp 10 ô Land (5 Địch + 5 Ta)
	_slots_layer = Control.new()
	_slots_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slots_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slots_layer)

	_enemy_land_slots.clear()
	_player_land_slots.clear()
	for i in range(GameState.LAND_COUNT):
		var e_slot := LandSlot.new()
		e_slot.setup(GameState.TEAM_ENEMY, i)
		e_slot.arena_view = _arena_view
		e_slot.is_3d_overlay_mode = _arena_view.is_3d_mode()
		e_slot.set_map_slot_style("none" if _arena_view.is_3d_mode() else _active_map.slot_style)
		e_slot.land_clicked.connect(_on_land_clicked)
		_slots_layer.add_child(e_slot)
		_enemy_land_slots.append(e_slot)

		var p_slot := LandSlot.new()
		p_slot.setup(GameState.TEAM_PLAYER, i)
		p_slot.arena_view = _arena_view
		p_slot.is_3d_overlay_mode = _arena_view.is_3d_mode()
		p_slot.set_map_slot_style("none" if _arena_view.is_3d_mode() else _active_map.slot_style)
		p_slot.land_clicked.connect(_on_land_clicked)
		p_slot.recall_pressed.connect(_on_player_slot_remove_pressed)
		p_slot.skill_pressed.connect(_on_slot_skill_pressed)
		p_slot.attack_pressed.connect(_on_slot_attack_pressed)
		_slots_layer.add_child(p_slot)
		_player_land_slots.append(p_slot)

	_attach_arena_front_layer()

	# 3. Thanh HUD trên cùng (2 cụm nổi tối giản)
	_build_top_hud()

	# 4. Thông báo + Thanh test hoạt ảnh cho quái vật đang chọn
	_build_banner_and_inspector()

	# 5. Khay chọn toàn bộ lá bài ở đáy màn hình
	_build_card_tray_dock()

	# 6. Lớp hiệu ứng VFX, Spell cut-in, Mũi tên kéo thả
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 150
	add_child(_fx_layer)

	_spell_cutin_overlay = SpellCastOverlayScript.new()
	add_child(_spell_cutin_overlay)

	_drag_overlay = _TrainingDragArrowOverlay.new()
	_drag_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drag_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_overlay.z_index = 180
	add_child(_drag_overlay)

	if not resized.is_connected(_layout_arena):
		resized.connect(_layout_arena)
	call_deferred("_layout_arena")


func _mount_arena_view(map_def: BattlefieldMapDef) -> void:
	if _arena_view != null:
		if _arena_view.slot_layout_changed.is_connected(_apply_arena_slot_rects):
			_arena_view.slot_layout_changed.disconnect(_apply_arena_slot_rects)
		_arena_view.queue_free()
		_arena_view = null
	if _map_front_layer != null and is_instance_valid(_map_front_layer):
		_map_front_layer.queue_free()
		_map_front_layer = null

	if map_def != null and map_def.is_3d():
		var view3d := Arena3DView.new()
		view3d.enable_pilot_creatures = true
		view3d.free_camera_enabled = true
		_arena_view = view3d
	else:
		_arena_view = Arena2DView.new()
	_arena_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_arena_view)
	move_child(_arena_view, 0)
	_arena_view.setup(map_def)
	_arena_view.slot_layout_changed.connect(_apply_arena_slot_rects)


func _attach_arena_front_layer() -> void:
	if _arena_view == null:
		return
	_map_front_layer = _arena_view.get_front_layer()
	if _map_front_layer != null:
		if _map_front_layer.get_parent() != self:
			_map_front_layer.reparent(self)
		if _slots_layer != null and _slots_layer.get_parent() == self:
			move_child(_map_front_layer, _slots_layer.get_index() + 1)


func _build_top_hud() -> void:
	var top_bar := MarginContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 44
	top_bar.add_theme_constant_override("margin_left", 10)
	top_bar.add_theme_constant_override("margin_right", 10)
	top_bar.add_theme_constant_override("margin_top", 6)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.z_index = 42
	add_child(top_bar)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 8)
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(split)

	# Cụm trên-trái
	var left_pill := PanelContainer.new()
	left_pill.add_theme_stylebox_override("panel", _make_glass_style())
	split.add_child(left_pill)

	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 6)
	left_pill.add_child(left_row)

	var menu_btn := Button.new()
	menu_btn.text = ""
	menu_btn.tooltip_text = "Về Menu chính"
	menu_btn.custom_minimum_size = Vector2(30, 26)
	CartoonUITheme.style_small_button(menu_btn, "paper", "home", 12)
	menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	left_row.add_child(menu_btn)

	var mode_lbl := _make_hud_label("PHÒNG TẬP 3D", Color(0.56, 1.0, 0.72), 12)
	left_row.add_child(mode_lbl)

	var free_lbl := _make_hud_label("• Miễn Hi Sinh", Color(1.0, 0.90, 0.48), 11)
	left_row.add_child(free_lbl)

	var map_lbl := _make_hud_label("Sân:", Color(0.92, 0.94, 1.0), 11)
	left_row.add_child(map_lbl)

	_map_selector = OptionButton.new()
	_map_selector.custom_minimum_size = Vector2(180, 26)
	_map_selector.clip_text = true
	_map_selector.add_theme_font_size_override("font_size", 11)
	var sel_idx := 0
	for i in range(_catalog.maps.size()):
		var m := _catalog.maps[i]
		var tag := "[3D] " if m.is_3d() else "[2D] "
		_map_selector.add_item(tag + m.name)
		if m.code == _active_map.code:
			sel_idx = i
	if _map_selector.item_count > 0:
		_map_selector.select(sel_idx)
	_map_selector.item_selected.connect(_on_map_selected)
	left_row.add_child(_map_selector)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_child(spacer)

	# Cụm trên-phải
	var right_pill := PanelContainer.new()
	right_pill.add_theme_stylebox_override("panel", _make_glass_style())
	split.add_child(right_pill)

	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 6)
	right_pill.add_child(right_row)

	var fill_btn := Button.new()
	fill_btn.text = "🎲 Xếp Mẫu 3D"
	fill_btn.tooltip_text = "Đặt nhanh 10 quái vật có model 3D lên cả 2 bên sân để kiểm thử toàn cảnh"
	fill_btn.custom_minimum_size = Vector2(104, 26)
	CartoonUITheme.style_small_button(fill_btn, "green", "", 11)
	fill_btn.pressed.connect(_on_fill_sample_3d_pressed)
	right_row.add_child(fill_btn)

	var atk_all_btn := Button.new()
	atk_all_btn.text = "⚔ Đánh Hết"
	atk_all_btn.tooltip_text = "Cho toàn bộ quái phe Ta thực hiện hoạt ảnh tấn công"
	atk_all_btn.custom_minimum_size = Vector2(88, 26)
	CartoonUITheme.style_small_button(atk_all_btn, "sun", "", 11)
	atk_all_btn.pressed.connect(_on_attack_all_pressed)
	right_row.add_child(atk_all_btn)

	var clear_btn := Button.new()
	clear_btn.text = "🗑 Xóa Sân"
	clear_btn.tooltip_text = "Xóa toàn bộ quái vật trên cả 10 ô Đất"
	clear_btn.custom_minimum_size = Vector2(84, 26)
	CartoonUITheme.style_small_button(clear_btn, "red", "", 11)
	clear_btn.pressed.connect(clear_board)
	right_row.add_child(clear_btn)


func _build_banner_and_inspector() -> void:
	_banner_label = Label.new()
	_banner_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner_label.offset_left = 24
	_banner_label.offset_right = -24
	_banner_label.offset_top = 42
	_banner_label.offset_bottom = 64
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 13)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.86))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_banner_label.add_theme_constant_override("outline_size", 3)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.z_index = 41
	add_child(_banner_label)

	# Thanh kiểm thử hoạt ảnh khi bấm chọn 1 quái vật trên sân
	var insp_center := CenterContainer.new()
	insp_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	insp_center.offset_top = 66
	insp_center.offset_bottom = 114
	insp_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_center.z_index = 43
	add_child(insp_center)

	_inspector_panel = PanelContainer.new()
	_inspector_panel.add_theme_stylebox_override("panel", _make_glass_style(12, 10, 4, 0.78))
	_inspector_panel.visible = false
	insp_center.add_child(_inspector_panel)

	var insp_row := HBoxContainer.new()
	insp_row.add_theme_constant_override("separation", 6)
	_inspector_panel.add_child(insp_row)

	var info_col := VBoxContainer.new()
	info_col.add_theme_constant_override("separation", 0)
	insp_row.add_child(info_col)

	_inspector_title = _make_hud_label("", Color(1.0, 0.94, 0.64), 12)
	info_col.add_child(_inspector_title)

	_inspector_meta = _make_hud_label("", Color(0.84, 0.92, 1.0), 10)
	info_col.add_child(_inspector_meta)

	var anim_specs := [
		{"label": "Triệu Hồi", "style": "paper", "cb": func(): _test_inspected_anim("Summon")},
		{"label": "⚔ Đánh", "style": "red", "cb": func(): _test_inspected_anim("Attack")},
		{"label": "✦ Kĩ Năng", "style": "sun", "cb": func(): _test_inspected_anim("Skill")},
		{"label": "▲ Buff", "style": "green", "cb": func(): _test_inspected_anim("Buff")},
		{"label": "💥 Trúng Đòn", "style": "paper", "cb": func(): _test_inspected_anim("Hit")},
		{"label": "☠ Hạ Gục", "style": "paper", "cb": func(): _test_inspected_anim("Death")},
		{"label": "⇄ Đổi Phe", "style": "blue", "cb": _flip_inspected_creature_side},
		{"label": "✕ Xóa", "style": "red", "cb": _remove_inspected_creature},
	]
	for spec in anim_specs:
		var b := Button.new()
		b.text = str(spec["label"])
		b.custom_minimum_size = Vector2(0, 26)
		CartoonUITheme.style_small_button(b, str(spec["style"]), "", 11)
		b.pressed.connect(spec["cb"])
		insp_row.add_child(b)

	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_label.offset_left = 14
	_hint_label.offset_right = 760
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -12
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.text = "WASD/Mũi tên: Bay quanh map | Q/E: Lên/Xuống | Shift: Nhanh | Chuột phải: Xoay 360° | Chuột giữa: Kéo map | Cuộn: Zoom | R: Reset"
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.88))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.z_index = 40
	add_child(_hint_label)


func _build_card_tray_dock() -> void:
	_tray_dock = Control.new()
	_tray_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_tray_dock.offset_top = -208
	_tray_dock.offset_bottom = 0
	_tray_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_dock.z_index = 45
	add_child(_tray_dock)

	_tray_holder = VBoxContainer.new()
	_tray_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tray_holder.alignment = BoxContainer.ALIGNMENT_END
	_tray_holder.add_theme_constant_override("separation", 3)
	_tray_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_dock.add_child(_tray_holder)

	# Thanh nắm ẩn/hiện & ghim khay bài
	var handle_row := HBoxContainer.new()
	handle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	handle_row.add_theme_constant_override("separation", 4)
	handle_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_holder.add_child(handle_row)

	_tray_peek_btn = Button.new()
	_tray_peek_btn.text = "▼ Ẩn kho bài"
	_tray_peek_btn.tooltip_text = "Bấm để ẩn/hiện kho bài thử nghiệm"
	_tray_peek_btn.custom_minimum_size = Vector2(142, 22)
	_tray_peek_btn.add_theme_font_size_override("font_size", 11)
	_tray_peek_btn.add_theme_stylebox_override("normal", _make_glass_style(10, 8, 2))
	_tray_peek_btn.add_theme_stylebox_override("hover", _make_glass_style(10, 8, 2, 0.80))
	_tray_peek_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_tray_peek_btn.pressed.connect(func():
		_tray_revealed = not _tray_revealed
		if not _tray_revealed:
			_tray_pinned = false
			if _tray_pin_btn != null:
				_tray_pin_btn.set_pressed_no_signal(false)
		_tray_hide_timer = 0.0
	)
	handle_row.add_child(_tray_peek_btn)

	_tray_pin_btn = Button.new()
	_tray_pin_btn.text = "📌"
	_tray_pin_btn.toggle_mode = true
	_tray_pin_btn.button_pressed = true
	_tray_pin_btn.tooltip_text = "Ghim kho bài luôn mở (bỏ ghim để tự ẩn khi rời chuột)"
	_tray_pin_btn.custom_minimum_size = Vector2(26, 22)
	_tray_pin_btn.add_theme_font_size_override("font_size", 11)
	_tray_pin_btn.add_theme_stylebox_override("normal", _make_glass_style(10, 4, 2))
	_tray_pin_btn.add_theme_stylebox_override("pressed", _make_glass_style(10, 4, 2, 0.88))
	_tray_pin_btn.toggled.connect(func(on: bool):
		_tray_pinned = on
		if on:
			_tray_revealed = true
	)
	handle_row.add_child(_tray_pin_btn)

	# Khung chính của kho bài
	var panel_margin := MarginContainer.new()
	panel_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_margin.add_theme_constant_override("margin_left", 10)
	panel_margin.add_theme_constant_override("margin_right", 10)
	panel_margin.add_theme_constant_override("margin_bottom", 6)
	panel_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray_holder.add_child(panel_margin)

	_tray_panel = PanelContainer.new()
	_tray_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_panel.add_theme_stylebox_override("panel", _make_glass_style(14, 10, 6, 0.72))
	panel_margin.add_child(_tray_panel)

	var tray_vbox := VBoxContainer.new()
	tray_vbox.add_theme_constant_override("separation", 6)
	_tray_panel.add_child(tray_vbox)

	# Hàng lọc: hệ + sao + tìm kiếm + bộ đếm
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	tray_vbox.add_child(filter_row)

	for f in FACTION_FILTERS:
		var code := str(f["code"])
		var btn := Button.new()
		btn.text = str(f["label"])
		btn.custom_minimum_size = Vector2(0, 24)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func():
			_active_faction_filter = code
			_selected_card_index = -1
			_update_filter_button_styles()
			_rebuild_card_tray()
			_refresh_highlights()
		)
		filter_row.add_child(btn)
		_filter_buttons[code] = btn
	_update_filter_button_styles()

	_star_filter_opt = OptionButton.new()
	_star_filter_opt.custom_minimum_size = Vector2(74, 24)
	_star_filter_opt.add_theme_font_size_override("font_size", 11)
	_star_filter_opt.add_item("Mọi ★")
	_star_filter_opt.add_item("1★")
	_star_filter_opt.add_item("2★")
	_star_filter_opt.add_item("3★")
	_star_filter_opt.add_item("4★")
	_star_filter_opt.add_item("5★")
	_star_filter_opt.item_selected.connect(func(idx: int):
		_active_star_filter = idx
		_selected_card_index = -1
		_rebuild_card_tray()
		_refresh_highlights()
	)
	filter_row.add_child(_star_filter_opt)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Tìm tên thẻ..."
	_search_edit.custom_minimum_size = Vector2(148, 24)
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.add_theme_font_size_override("font_size", 11)
	_search_edit.text_changed.connect(func(txt: String):
		_search_query = txt.strip_edges().to_lower()
		_selected_card_index = -1
		_rebuild_card_tray()
		_refresh_highlights()
	)
	filter_row.add_child(_search_edit)

	_card_count_label = _make_hud_label("", Color(0.86, 0.94, 1.0), 11)
	filter_row.add_child(_card_count_label)

	# Hàng thẻ bài cuộn ngang
	_card_scroll = ScrollContainer.new()
	_card_scroll.custom_minimum_size = Vector2(0, TRAY_CARD_SLOT_H + 14.0)
	_card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray_vbox.add_child(_card_scroll)

	_card_row = HBoxContainer.new()
	_card_row.add_theme_constant_override("separation", 6)
	_card_scroll.add_child(_card_row)


func _update_filter_button_styles() -> void:
	for code in _filter_buttons.keys():
		var btn: Button = _filter_buttons[code]
		var active := (str(code) == _active_faction_filter)
		var variant := "sun" if active else ("green" if str(code) == "ONLY_3D" else "paper")
		CartoonUITheme.style_small_button(btn, variant, "", 11)


func _card_has_3d_model(card: CardDef) -> bool:
	if card == null or not card.is_creature_card() or _catalog == null:
		return false
	var cdef := _catalog.get_creature(card.creature_code)
	if cdef == null:
		return false
	return not cdef.resolve_model_3d_path().is_empty()


func _card_is_pilot_3d(card: CardDef) -> bool:
	if not _card_has_3d_model(card):
		return false
	return card.creature_code not in Creature3DHost.RELEASED_CODES


func _rebuild_card_tray() -> void:
	if _card_row == null or _catalog == null:
		return
	for ch in _card_row.get_children():
		ch.queue_free()
	_filtered_cards.clear()
	_card_ui_by_index.clear()

	var total_3d := 0
	var matched: Array[CardDef] = []
	for code in _catalog.get_all_card_codes():
		var card := _catalog.get_card(code)
		if card == null:
			continue
		var has_3d := _card_has_3d_model(card)
		if has_3d:
			total_3d += 1
		if not _matches_card_filters(card, has_3d):
			continue
		matched.append(card)

	# Ưu tiên hiển thị thẻ có model 3D lên đầu, sau đó theo số sao tăng dần rồi theo tên
	matched.sort_custom(func(a: CardDef, b: CardDef) -> bool:
		var a3 := _card_has_3d_model(a)
		var b3 := _card_has_3d_model(b)
		if a3 != b3:
			return a3
		var as_lv := a.get_star_level() if a.is_creature_card() else 99
		var bs_lv := b.get_star_level() if b.is_creature_card() else 99
		if as_lv != bs_lv:
			return as_lv < bs_lv
		return a.display_name < b.display_name
	)

	var shown_3d := 0
	for i in range(matched.size()):
		var card := matched[i]
		_filtered_cards.append(card)
		var has_3d := _card_has_3d_model(card)
		if has_3d:
			shown_3d += 1

		var slot_wrap := Control.new()
		slot_wrap.custom_minimum_size = Vector2(TRAY_CARD_SLOT_W, TRAY_CARD_SLOT_H)
		slot_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_row.add_child(slot_wrap)

		var cui := CardUI.new()
		cui.setup(i, card, true, i == _selected_card_index, _catalog)
		cui.set_display_scale(TRAY_CARD_SCALE, true, false, 1.06)
		cui.position = Vector2(2, 2)
		cui.card_press_started.connect(_on_tray_card_press_started)
		slot_wrap.add_child(cui)
		_card_ui_by_index[i] = cui

		if has_3d:
			var is_pilot := _card_is_pilot_3d(card)
			var badge := PanelContainer.new()
			badge.position = Vector2((TRAY_CARD_SLOT_W - 28.0) * 0.5, 2.0)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.z_index = 6
			var b_st := StyleBoxFlat.new()
			b_st.bg_color = Color(0.92, 0.56, 0.14, 0.94) if is_pilot else Color(0.14, 0.72, 0.36, 0.94)
			b_st.set_corner_radius_all(6)
			b_st.content_margin_left = 4
			b_st.content_margin_right = 4
			b_st.content_margin_top = 1
			b_st.content_margin_bottom = 1
			badge.add_theme_stylebox_override("panel", b_st)
			slot_wrap.add_child(badge)

			var blbl := Label.new()
			blbl.text = "3D*" if is_pilot else "3D"
			blbl.add_theme_font_size_override("font_size", 9)
			blbl.add_theme_color_override("font_color", Color.WHITE)
			blbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_child(blbl)

	if _card_count_label != null:
		_card_count_label.text = "%d lá (%d có 3D / tổng %d)" % [_filtered_cards.size(), shown_3d, total_3d]
	if _tray_peek_btn != null:
		_tray_peek_btn.text = ("▼ Ẩn kho bài (%d)" if _tray_revealed else "▲ Kho bài (%d)") % _filtered_cards.size()


func _matches_card_filters(card: CardDef, has_3d: bool) -> bool:
	if _active_faction_filter == "ONLY_3D":
		if not has_3d:
			return false
	elif _active_faction_filter == "SPELL":
		if not card.is_spell_card():
			return false
	elif _active_faction_filter != "ALL":
		if not card.is_creature_card():
			return false
		var cdef := _catalog.get_creature(card.creature_code)
		var fac := cdef.faction.strip_edges().to_upper() if cdef != null else ""
		if fac != _active_faction_filter:
			return false

	if _active_star_filter > 0:
		if not card.is_creature_card() or card.get_star_level() != _active_star_filter:
			return false

	if not _search_query.is_empty():
		var hay := (card.display_name + " " + card.code + " " + card.creature_code).to_lower()
		if not hay.contains(_search_query):
			return false
	return true


# ==============================================================================
# BỐ CỤC ARENA & ĐỔI BẢN ĐỒ TRỰC TIẾP
# ==============================================================================

func _layout_arena() -> void:
	if _active_map == null or _arena_view == null:
		return
	if size.x <= 4.0 or size.y <= 4.0:
		return
	_active_map.ensure_valid_slots()
	_arena_view.set_safe_area(48.0, 96.0)
	_arena_view.refresh_layout()
	_apply_arena_slot_rects()


func _apply_arena_slot_rects() -> void:
	if _active_map == null or _arena_view == null:
		return
	var is_3d := _arena_view.is_3d_mode()
	for i in range(mini(GameState.LAND_COUNT, _enemy_land_slots.size())):
		var e_rect := _arena_view.get_slot_screen_rect(GameState.TEAM_ENEMY, i)
		_enemy_land_slots[i].position = e_rect.position
		_enemy_land_slots[i].size = e_rect.size
		_enemy_land_slots[i].z_index = _arena_view.get_slot_z_index(GameState.TEAM_ENEMY, i)
		_enemy_land_slots[i].is_3d_overlay_mode = is_3d
		_enemy_land_slots[i].hit_polygon_local = _arena_view.get_slot_hit_polygon(GameState.TEAM_ENEMY, i)
		_enemy_land_slots[i].set_map_slot_style("none" if is_3d else _active_map.slot_style)
	for i in range(mini(GameState.LAND_COUNT, _player_land_slots.size())):
		var p_rect := _arena_view.get_slot_screen_rect(GameState.TEAM_PLAYER, i)
		_player_land_slots[i].position = p_rect.position
		_player_land_slots[i].size = p_rect.size
		_player_land_slots[i].z_index = _arena_view.get_slot_z_index(GameState.TEAM_PLAYER, i)
		_player_land_slots[i].is_3d_overlay_mode = is_3d
		_player_land_slots[i].hit_polygon_local = _arena_view.get_slot_hit_polygon(GameState.TEAM_PLAYER, i)
		_player_land_slots[i].set_map_slot_style("none" if is_3d else _active_map.slot_style)


func _on_map_selected(idx: int) -> void:
	if idx < 0 or idx >= _catalog.maps.size():
		return
	switch_map(_catalog.maps[idx])


func switch_map(new_map: BattlefieldMapDef) -> void:
	if new_map == null:
		return
	_active_map = new_map
	_catalog.active_map_code = new_map.code
	_mount_arena_view(_active_map)
	_attach_arena_front_layer()

	var is_3d := _arena_view.is_3d_mode()
	for i in range(GameState.LAND_COUNT):
		_player_land_slots[i].arena_view = _arena_view
		_player_land_slots[i].is_3d_overlay_mode = is_3d
		_player_land_slots[i].set_map_slot_style("none" if is_3d else _active_map.slot_style)
		_enemy_land_slots[i].arena_view = _arena_view
		_enemy_land_slots[i].is_3d_overlay_mode = is_3d
		_enemy_land_slots[i].set_map_slot_style("none" if is_3d else _active_map.slot_style)

	# Gắn lại toàn bộ quái vật đang có trên sân vào Arena mới
	for i in range(GameState.LAND_COUNT):
		var p_inst: CreatureInstance = _player_creatures[i]
		if p_inst != null:
			_rebind_slot_creature(GameState.TEAM_PLAYER, i, p_inst)
		var e_inst: CreatureInstance = _enemy_creatures[i]
		if e_inst != null:
			_rebind_slot_creature(GameState.TEAM_ENEMY, i, e_inst)

	_layout_arena()
	_refresh_highlights()
	_set_banner("Đã chuyển sang sân: %s (%s)" % [_active_map.name, "3D" if is_3d else "2D"])


# ==============================================================================
# THẢ BÀI KHÔNG CẦN HI SINH (CẢ PHE TA & PHE ĐỊCH)
# ==============================================================================

func spawn_card_on_land(card: CardDef, team: String, land_index: int, play_fx: bool = true) -> CreatureInstance:
	if card == null or not card.is_creature_card() or _catalog == null:
		return null
	if land_index < 0 or land_index >= GameState.LAND_COUNT:
		return null
	var c_def := _catalog.get_creature(card.creature_code)
	if c_def == null:
		return null

	var uid := "TR_%s_%d" % ["P" if team == GameState.TEAM_PLAYER else "E", _next_uid]
	_next_uid += 1
	var inst := CreatureInstance.new(uid, team, land_index, c_def, card)
	if team == GameState.TEAM_PLAYER:
		_player_creatures[land_index] = inst
	else:
		_enemy_creatures[land_index] = inst

	var slot := _get_slot(team, land_index)
	var node := _rebind_slot_creature(team, land_index, inst)
	if play_fx and slot != null:
		slot.play_summon_drop_anim()
		if node != null and is_instance_valid(node) and _fx_layer != null:
			var tag := "TRIỆU HỒI 3D!" if node.has_3d_model_active else "TRIỆU HỒI!"
			var col := Color(0.42, 1.0, 0.64) if node.has_3d_model_active else Color(1.0, 0.90, 0.30)
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -16), tag, col)

	_inspected_team = team
	_inspected_land_index = land_index
	_update_inspector_bar()
	var side_vi := "Phe Ta" if team == GameState.TEAM_PLAYER else "Phe Địch"
	var model_status := "Model 3D" if (node != null and node.has_3d_model_active) else "2D"
	_set_banner("Đã thả %s (%d★) lên %s — Ô %d [%s] (Miễn hi sinh!)" % [
		card.display_name, card.get_star_level(), side_vi, land_index + 1, model_status
	])
	return inst


func _rebind_slot_creature(team: String, land_index: int, inst: CreatureInstance) -> CreatureNode:
	var slot := _get_slot(team, land_index)
	if slot == null:
		return null
	var node := slot.bind_creature(inst)
	if node != null:
		if not node.creature_clicked.is_connected(_on_creature_clicked):
			node.creature_clicked.connect(_on_creature_clicked)
	if team == GameState.TEAM_PLAYER:
		slot.update_action_buttons(true, true, "Bấm để chạy thử hoạt ảnh Kĩ Năng", true)
	return node


func remove_creature_at(team: String, land_index: int) -> void:
	if land_index < 0 or land_index >= GameState.LAND_COUNT:
		return
	if team == GameState.TEAM_PLAYER:
		_player_creatures[land_index] = null
	else:
		_enemy_creatures[land_index] = null
	var slot := _get_slot(team, land_index)
	if slot != null:
		slot.clear_creature()
	if _inspected_team == team and _inspected_land_index == land_index:
		_inspected_team = ""
		_inspected_land_index = -1
		_update_inspector_bar()


func clear_board() -> void:
	for i in range(GameState.LAND_COUNT):
		remove_creature_at(GameState.TEAM_PLAYER, i)
		remove_creature_at(GameState.TEAM_ENEMY, i)
	_selected_card_index = -1
	_inspected_team = ""
	_inspected_land_index = -1
	_update_inspector_bar()
	_refresh_highlights()
	_set_banner("Đã xóa sạch sân tập!")


func _get_slot(team: String, land_index: int) -> LandSlot:
	var list := _player_land_slots if team == GameState.TEAM_PLAYER else _enemy_land_slots
	if land_index < 0 or land_index >= list.size():
		return null
	return list[land_index]


func _get_creature_at(team: String, land_index: int) -> CreatureInstance:
	var list := _player_creatures if team == GameState.TEAM_PLAYER else _enemy_creatures
	if land_index < 0 or land_index >= list.size():
		return null
	return list[land_index] as CreatureInstance


func _cast_spell_preview(card: CardDef, target_pos: Vector2) -> void:
	if card == null or not card.is_spell_card():
		return
	var vfx_style := SpellSpec.get_vfx_style(card)
	if vfx_style.is_empty():
		vfx_style = "ARCANE"
	_set_banner("Thử hiệu ứng phép: [%s]" % card.display_name)
	var targets: Array[Vector2] = [target_pos]
	if _spell_cutin_overlay != null and is_instance_valid(_spell_cutin_overlay):
		await _spell_cutin_overlay.play_cutin(GameState.TEAM_PLAYER, card, card.display_name, vfx_style, targets, _catalog)
	if _fx_layer != null and is_instance_valid(_fx_layer):
		CombatVfx.spawn_spell_vfx(_fx_layer, target_pos, vfx_style)


# ==============================================================================
# XẾP MẪU 3D & TEST HOẠT ẢNH
# ==============================================================================

func _on_fill_sample_3d_pressed() -> void:
	var pool: Array[CardDef] = []
	for c in _filtered_cards:
		if _card_has_3d_model(c):
			pool.append(c)
	if pool.is_empty():
		for code in _catalog.get_all_card_codes():
			var c := _catalog.get_card(code)
			if _card_has_3d_model(c):
				pool.append(c)
	if pool.is_empty():
		_set_banner("Không tìm thấy lá bài có model 3D trong danh mục!")
		return
	pool.shuffle()
	var cursor := 0
	for i in range(GameState.LAND_COUNT):
		spawn_card_on_land(pool[cursor % pool.size()], GameState.TEAM_PLAYER, i, false)
		cursor += 1
		spawn_card_on_land(pool[cursor % pool.size()], GameState.TEAM_ENEMY, i, false)
		cursor += 1
	_set_banner("Đã xếp mẫu 10 quái vật 3D lên cả 2 bên sân! Bấm vào từng quái để test hoạt ảnh.")


func _on_attack_all_pressed() -> void:
	var any := false
	for i in range(GameState.LAND_COUNT):
		if _player_creatures[i] != null:
			any = true
			_play_creature_anim(GameState.TEAM_PLAYER, i, "Attack")
	if not any:
		_set_banner("Chưa có quái vật phe Ta trên sân để tấn công!")


func _on_player_slot_remove_pressed(land_index: int) -> void:
	remove_creature_at(GameState.TEAM_PLAYER, land_index)
	_set_banner("Đã thu hồi quái vật tại Ô Đất %d." % (land_index + 1))


func _on_slot_skill_pressed(creature_id: String) -> void:
	var loc := _find_creature_location_by_id(creature_id)
	if loc.is_empty():
		return
	_inspected_team = str(loc["team"])
	_inspected_land_index = int(loc["land_index"])
	_update_inspector_bar()
	_play_creature_anim(_inspected_team, _inspected_land_index, "Skill")


func _on_slot_attack_pressed(creature_id: String) -> void:
	var loc := _find_creature_location_by_id(creature_id)
	if loc.is_empty():
		return
	_inspected_team = str(loc["team"])
	_inspected_land_index = int(loc["land_index"])
	_update_inspector_bar()
	_play_creature_anim(_inspected_team, _inspected_land_index, "Attack")


func _find_creature_location_by_id(creature_id: String) -> Dictionary:
	for i in range(GameState.LAND_COUNT):
		var p: CreatureInstance = _player_creatures[i]
		if p != null and p.id == creature_id:
			return {"team": GameState.TEAM_PLAYER, "land_index": i}
		var e: CreatureInstance = _enemy_creatures[i]
		if e != null and e.id == creature_id:
			return {"team": GameState.TEAM_ENEMY, "land_index": i}
	return {}


func _test_inspected_anim(anim_name: String) -> void:
	if _inspected_team.is_empty() or _inspected_land_index < 0:
		return
	_play_creature_anim(_inspected_team, _inspected_land_index, anim_name)


func _play_creature_anim(team: String, land_index: int, anim_name: String) -> void:
	var inst := _get_creature_at(team, land_index)
	var slot := _get_slot(team, land_index)
	if inst == null or slot == null or slot.creature_node == null or not is_instance_valid(slot.creature_node):
		return
	var node := slot.creature_node
	var opp_team := GameState.TEAM_ENEMY if team == GameState.TEAM_PLAYER else GameState.TEAM_PLAYER
	var opp_slot := _get_slot(opp_team, land_index)
	var target_pos := node.get_fx_center() + Vector2(0, -180 if team == GameState.TEAM_PLAYER else 180)
	if opp_slot != null and opp_slot.creature_node != null and is_instance_valid(opp_slot.creature_node):
		target_pos = opp_slot.creature_node.get_fx_center()

	match anim_name:
		"Summon":
			slot.play_summon_drop_anim()
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -18), "TRIỆU HỒI!", Color(0.50, 1.0, 0.72))
		"Attack":
			node.play_attack_anim(target_pos)
			if opp_slot != null and opp_slot.creature_node != null and is_instance_valid(opp_slot.creature_node):
				var opp_node := opp_slot.creature_node
				get_tree().create_timer(0.18).timeout.connect(func():
					if is_instance_valid(opp_node) and opp_node.is_inside_tree():
						opp_node.play_hit_anim(inst.atk, 0, "ATTACK", _fx_layer)
				)
		"Skill":
			var sname := inst.def.skill_name if (inst.def != null and not inst.def.skill_name.is_empty()) else "Kĩ Năng"
			node.play_skill_cast_anim(sname, _fx_layer)
		"Buff":
			node.play_buff_anim("ATK", 5, _fx_layer)
		"Hit":
			node.play_hit_anim(10, 0, "ATTACK", _fx_layer)
		"Death":
			if _arena_view != null and node.has_3d_model_active:
				_arena_view.play_creature_3d_anim(team, land_index, "Death")
			else:
				node.play_death_anim(_fx_layer)
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -18), "HẠ GỤC (tự hồi sinh)", Color(1.0, 0.55, 0.55))
			# Tự hồi lại trạng thái Idle sau 1.2s để người chơi tiếp tục test dễ dàng
			var saved_id := inst.id
			get_tree().create_timer(1.2).timeout.connect(func():
				var cur := _get_creature_at(team, land_index)
				if cur != null and cur.id == saved_id:
					var cur_slot := _get_slot(team, land_index)
					if cur_slot != null:
						cur_slot.clear_creature()
						_rebind_slot_creature(team, land_index, cur)
			)


func _flip_inspected_creature_side() -> void:
	if _inspected_team.is_empty() or _inspected_land_index < 0:
		return
	var inst := _get_creature_at(_inspected_team, _inspected_land_index)
	if inst == null or inst.source_card == null:
		return
	var other_team := GameState.TEAM_ENEMY if _inspected_team == GameState.TEAM_PLAYER else GameState.TEAM_PLAYER
	var idx := _inspected_land_index
	var card := inst.source_card
	remove_creature_at(_inspected_team, idx)
	spawn_card_on_land(card, other_team, idx, true)


func _remove_inspected_creature() -> void:
	if _inspected_team.is_empty() or _inspected_land_index < 0:
		return
	remove_creature_at(_inspected_team, _inspected_land_index)
	_set_banner("Đã xóa quái vật khỏi ô đất.")


func _update_inspector_bar() -> void:
	if _inspector_panel == null:
		return
	var inst := _get_creature_at(_inspected_team, _inspected_land_index)
	if inst == null or inst.def == null:
		_inspector_panel.visible = false
		return
	_inspector_panel.visible = true
	var side_vi := "Phe Ta" if _inspected_team == GameState.TEAM_PLAYER else "Phe Địch"
	_inspector_title.text = "%s (%d★) — %s • Ô %d" % [
		inst.def.display_name, inst.get_star_level(), side_vi, _inspected_land_index + 1
	]
	var model_path := inst.def.resolve_model_3d_path()
	var model_info := ("3D: %s" % model_path.get_file()) if not model_path.is_empty() else "2D (chưa có .glb)"
	_inspector_meta.text = "%s | Cỡ: %d/40 | HP %d  ATK %d  DEF %d" % [
		model_info, inst.def.model_scale_level, inst.max_hp, inst.atk, inst.defense
	]


# ==============================================================================
# TƯƠNG TÁC KÉO THẢ & BẤM CHỌN THẺ BÀI
# ==============================================================================

func _on_tray_card_press_started(card_idx: int, card_global_rect: Rect2) -> void:
	if card_idx < 0 or card_idx >= _filtered_cards.size():
		return
	_cleanup_drag_visuals()
	_drag_active = true
	_drag_moved = false
	_drag_card_index = card_idx
	_drag_start_mouse = get_global_mouse_position()
	_drag_origin_pos = card_global_rect.get_center()
	_drag_last_x = _drag_start_mouse.x
	_drag_source_card = _card_ui_by_index.get(card_idx, null)


func _on_tray_card_clicked(card_idx: int) -> void:
	if card_idx < 0 or card_idx >= _filtered_cards.size():
		return
	if _selected_card_index == card_idx:
		_selected_card_index = -1
		_update_tray_selection_visuals()
		_refresh_highlights()
		_set_banner("Đã bỏ chọn thẻ bài.")
		return
	_selected_card_index = card_idx
	var card := _filtered_cards[card_idx]
	_update_tray_selection_visuals()
	_refresh_highlights()
	if card.is_creature_card():
		_set_banner("Đang chọn [%s] (%d★) — Bấm vào BẤT KÌ ô Đất nào (Ta hoặc Địch) để thả ngay (Chuột phải/ESC để hủy)." % [
			card.display_name, card.get_star_level()
		])
	else:
		_set_banner("Đang chọn phép [%s] — Bấm vào sân hoặc ô Đất để xem hiệu ứng phép." % card.display_name)


func _update_tray_selection_visuals() -> void:
	for idx in _card_ui_by_index.keys():
		var cui: CardUI = _card_ui_by_index[idx]
		if is_instance_valid(cui):
			cui.update_state(int(idx), true, int(idx) == _selected_card_index)


func _on_land_clicked(land_index: int, team: String) -> void:
	if _selected_card_index >= 0 and _selected_card_index < _filtered_cards.size():
		var card := _filtered_cards[_selected_card_index]
		if card.is_creature_card():
			spawn_card_on_land(card, team, land_index, true)
			_selected_card_index = -1
			_update_tray_selection_visuals()
			_refresh_highlights()
			return
		var slot := _get_slot(team, land_index)
		var pos := slot.get_global_rect().get_center() if slot != null else size * 0.5
		_selected_card_index = -1
		_update_tray_selection_visuals()
		_refresh_highlights()
		_cast_spell_preview(card, pos)
		return

	# Nếu không chọn thẻ -> bấm vào ô có quái sẽ chọn quái đó lên thanh Inspector
	var inst := _get_creature_at(team, land_index)
	if inst != null:
		_inspected_team = team
		_inspected_land_index = land_index
		_update_inspector_bar()


func _on_creature_clicked(creature_id: String) -> void:
	var loc := _find_creature_location_by_id(creature_id)
	if loc.is_empty():
		return
	var team := str(loc["team"])
	var land_index := int(loc["land_index"])
	if _selected_card_index >= 0 and _selected_card_index < _filtered_cards.size():
		_on_land_clicked(land_index, team)
		return
	_inspected_team = team
	_inspected_land_index = land_index
	_update_inspector_bar()


func _process(delta: float) -> void:
	_update_tray_auto_hide(delta)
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


func _update_tray_auto_hide(delta: float) -> void:
	if _tray_holder == null or size.y <= 10.0:
		return
	var mp := get_local_mouse_position()
	var in_bottom_zone := mp.y >= size.y - (210.0 if _tray_revealed else 56.0)
	var must_show := _tray_pinned or _drag_active or in_bottom_zone or (_search_edit != null and _search_edit.has_focus())
	if must_show:
		_tray_revealed = true
		_tray_hide_timer = 0.0
	else:
		_tray_hide_timer += delta
		if _tray_hide_timer >= 0.25:
			_tray_revealed = false

	var target_slide := 0.0 if _tray_revealed else TRAY_COLLAPSED_SLIDE_Y
	if absf(_tray_slide_y - target_slide) > 0.25:
		_tray_slide_y = lerpf(_tray_slide_y, target_slide, clampf(delta * 14.0, 0.0, 1.0))
		_tray_holder.position.y = _tray_slide_y
	elif not is_equal_approx(_tray_holder.position.y, target_slide):
		_tray_slide_y = target_slide
		_tray_holder.position.y = target_slide

	if _tray_peek_btn != null:
		_tray_peek_btn.text = ("▼ Ẩn kho bài (%d)" if _tray_revealed else "▲ Kho bài (%d)") % _filtered_cards.size()


func _input(event: InputEvent) -> void:
	# Cuộn chuột ngang trên kho bài mà không làm zoom camera 3D
	if event is InputEventMouseButton and event.pressed and _tray_revealed and _tray_panel != null:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _tray_panel.get_global_rect().has_point(get_global_mouse_position()):
				if _card_scroll != null:
					var step := -110 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 110
					_card_scroll.scroll_horizontal = maxi(0, _card_scroll.scroll_horizontal + step)
				get_viewport().set_input_as_handled()
				return

	if not _drag_active:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
			if _selected_card_index >= 0:
				_selected_card_index = -1
				_update_tray_selection_visuals()
				_refresh_highlights()
				_set_banner("Đã hủy chọn thẻ bài.")
		return

	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_pos := get_global_mouse_position()
		var was_moved := _drag_moved
		var card_idx := _drag_card_index
		_drag_active = false
		_drag_moved = false
		_clear_all_land_hover()
		if _drag_overlay != null:
			_drag_overlay.stop_drag()

		if not was_moved:
			_cleanup_drag_visuals()
			_on_tray_card_clicked(card_idx)
		else:
			_finish_floating_card_drag(card_idx, mouse_pos)


func _begin_floating_card_drag() -> void:
	_drag_moved = true
	_selected_card_index = _drag_card_index
	if is_instance_valid(_drag_source_card):
		_drag_source_card.set_dragging_hidden(true)

	if _drag_card_index >= 0 and _drag_card_index < _filtered_cards.size():
		var card_def := _filtered_cards[_drag_card_index]
		_drag_floating_card = CardUI.new()
		_drag_floating_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drag_floating_card.z_index = 200
		add_child(_drag_floating_card)
		_drag_floating_card.setup(_drag_card_index, card_def, true, true, _catalog)
		_drag_floating_card.pivot_offset = _drag_floating_card.size * 0.5
		_drag_floating_card.global_position = _drag_origin_pos - _drag_floating_card.size * 0.5
		_drag_floating_card.scale = Vector2(0.86, 0.86)

		if _drag_overlay != null:
			var col := Color(0.36, 0.96, 0.56) if card_def.is_creature_card() else Color(0.86, 0.56, 1.0)
			_drag_overlay.start_drag(_drag_origin_pos, col)
	_refresh_highlights()


func _update_drag_hover_targets(mouse_pos: Vector2) -> void:
	for slot in _player_land_slots:
		slot.set_drag_hover(slot.get_global_rect().has_point(mouse_pos))
	for slot in _enemy_land_slots:
		slot.set_drag_hover(slot.get_global_rect().has_point(mouse_pos))


func _clear_all_land_hover() -> void:
	for slot in _player_land_slots:
		slot.set_drag_hover(false)
	for slot in _enemy_land_slots:
		slot.set_drag_hover(false)


func _finish_floating_card_drag(card_idx: int, mouse_pos: Vector2) -> void:
	if card_idx < 0 or card_idx >= _filtered_cards.size():
		await _animate_card_snap_back()
		return
	var card_def := _filtered_cards[card_idx]

	# Kiểm tra thả lên 1 trong 10 ô Đất (ưu tiên ô có z_index cao hơn nếu chồng nhẹ)
	var hit_slot := _find_land_slot_at(mouse_pos)
	if hit_slot != null:
		await _animate_card_drop_to(hit_slot.get_global_rect().get_center())
		_selected_card_index = -1
		_update_tray_selection_visuals()
		_refresh_highlights()
		if card_def.is_creature_card():
			spawn_card_on_land(card_def, hit_slot.team, hit_slot.land_index, true)
		else:
			_cast_spell_preview(card_def, hit_slot.get_global_rect().get_center())
		return

	# Thả lá Phép vào bất kì vùng sân nào phía trên khay bài
	if card_def.is_spell_card() and (_tray_panel == null or not _tray_panel.get_global_rect().has_point(mouse_pos)):
		await _animate_card_drop_to(mouse_pos)
		_selected_card_index = -1
		_update_tray_selection_visuals()
		_refresh_highlights()
		_cast_spell_preview(card_def, mouse_pos)
		return

	await _animate_card_snap_back()


func _find_land_slot_at(mouse_pos: Vector2) -> LandSlot:
	var best: LandSlot = null
	var best_z := -9999
	for slot in _player_land_slots:
		if slot.get_global_rect().has_point(mouse_pos) and slot.z_index >= best_z:
			best = slot
			best_z = slot.z_index
	for slot in _enemy_land_slots:
		if slot.get_global_rect().has_point(mouse_pos) and slot.z_index >= best_z:
			best = slot
			best_z = slot.z_index
	return best


func _animate_card_drop_to(target_center: Vector2) -> void:
	var card_node := _drag_floating_card
	_drag_floating_card = null
	if is_instance_valid(card_node) and card_node.is_inside_tree():
		var dest := target_center - card_node.size * 0.5
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(card_node, "global_position", dest, 0.11).set_ease(Tween.EASE_IN)
		tw.tween_property(card_node, "scale", Vector2(0.42, 0.42), 0.11)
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
		tw.tween_property(card_node, "global_position", dest, 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(card_node, "scale", Vector2(TRAY_CARD_SCALE, TRAY_CARD_SCALE), 0.15)
		tw.tween_property(card_node, "rotation", 0.0, 0.15)
		await tw.finished
		if is_instance_valid(card_node):
			card_node.queue_free()
	_cleanup_drag_visuals()
	_selected_card_index = -1
	_update_tray_selection_visuals()
	_refresh_highlights()


func _cleanup_drag_visuals() -> void:
	if is_instance_valid(_drag_floating_card):
		_drag_floating_card.queue_free()
	_drag_floating_card = null
	if is_instance_valid(_drag_source_card):
		_drag_source_card.set_dragging_hidden(false)
	_drag_source_card = null


func _refresh_highlights() -> void:
	var has_sel := _selected_card_index >= 0 and _selected_card_index < _filtered_cards.size()
	var col := Color(0.32, 0.94, 0.54)
	if has_sel and _filtered_cards[_selected_card_index].is_spell_card():
		col = Color(0.84, 0.54, 1.0)
	for slot in _player_land_slots:
		slot.set_land_highlight(has_sel, col)
	for slot in _enemy_land_slots:
		slot.set_land_highlight(has_sel, col)


func _set_banner(msg: String) -> void:
	if _banner_label != null:
		_banner_label.text = msg


func _make_glass_style(radius: int = 12, pad_x: int = 8, pad_y: int = 4, alpha: float = 0.68) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.08, 0.15, alpha)
	st.border_color = Color(1.0, 0.88, 0.68, 0.50)
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	return st


func _make_hud_label(txt: String, col: Color, font_sz: int) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.10))
	lbl.add_theme_constant_override("outline_size", 2)
	return lbl


class _TrainingDragArrowOverlay extends Control:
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
		draw_arc(target, 18.0, 0.0, TAU, 24, _color, 3.0)
		draw_circle(target, 5.0, Color.WHITE)

	static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
		var u := 1.0 - t
		return u * u * a + 2.0 * u * t * b + t * t * c
