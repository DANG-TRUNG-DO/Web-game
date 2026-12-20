extends Control

## Công cụ Tạo & Chỉnh Sửa Bản Đồ Chiến Đấu (Battlefield Map Creator) — Chỉ dành cho Admin.
## - Kéo thả sắp xếp 5 ô thẻ Địch (nửa trên) và 5 ô thẻ Người Chơi (nửa dưới) trong tọa độ chuẩn hóa (responsive).
## - Gắn thêm các asset UI component trang trí (khung gỗ, ruy-băng, bụi cây, linh vật, biểu tượng hệ...).
## - Lưu cục bộ (Offline) hoặc đồng bộ lên Backend (/api/v1/admin/maps) khi Online.

var _session: GameSession
var _api: ApiClient

var _draft: BattlefieldMapDef
var _editing_code: String = "" # Rỗng = tạo bản đồ mới; Có giá trị = đang sửa bản đồ đã tồn tại

# Header & Status
var _status_lbl: Label
var _save_btn: Button
var _new_btn: Button

# Left Panel — Map settings
var _name_edit: LineEdit
var _default_chk: CheckBox
var _preset_opt: OptionButton
var _mirror_chk: CheckBox
var _snap_chk: CheckBox
var _select_mode_opt: OptionButton # 0: Tự động, 1: Ưu tiên Ô Thẻ, 2: Ưu tiên Trang Trí
var _slot_style_opt: OptionButton
var _slot_size_slider: HSlider
var _slot_size_lbl: Label
var _tilt_slider: HSlider
var _tilt_lbl: Label
var _trap_height_slider: HSlider
var _trap_height_lbl: Label
var _trap_bottom_slider: HSlider
var _trap_bottom_lbl: Label
var _enemy_color_btn: ColorPickerButton
var _player_color_btn: ColorPickerButton
var _divider_color_btn: ColorPickerButton
var _overlay_opt: OptionButton
var _overlay_alpha_slider: HSlider
var _overlay_alpha_lbl: Label
var _bg_img_path_edit: LineEdit
var _bg_file_dialog: FileDialog
var _web_bg_js_cb: JavaScriptObject
var _bg_picker_overlay: Control
var _bg_picker_path_lbl: Label
var _bg_picker_up_btn: Button
var _bg_picker_quick_row: HBoxContainer
var _bg_picker_grid: HFlowContainer
var _bg_picker_current_dir: String = "res://assets/lane"
var _saved_maps_box: VBoxContainer

const ASSETS_BG_ROOT := "res://assets/lane"
const CUSTOM_MAP_BG_DIR := "user://custom_map_bg"

# Center Interactive Canvas
var _canvas: _MapEditorCanvas
var _selection_info_lbl: Label

# Right Panel — Decor Palette & Inspector
var _cat_opt: OptionButton
var _palette_flow: HFlowContainer
var _prop_inspector_box: VBoxContainer
var _prop_title_lbl: Label
var _prop_w_slider: HSlider
var _prop_h_slider: HSlider
var _prop_rot_slider: HSlider
var _prop_alpha_slider: HSlider
var _prop_tint_btn: ColorPickerButton
var _prop_layer_opt: OptionButton
var _suppress_ui_events: bool = false


func _ready() -> void:
	_session = GameSession.get_or_create()
	_api = ApiClient.new(_session.base_url, _session.access_token)
	add_child(_api)

	if not _session.is_admin():
		_build_access_denied_ui()
		return

	_draft = _session.catalog.get_active_map().clone()
	if _draft.is_builtin:
		_editing_code = ""
		_draft.code = _generate_map_code()
		_draft.name = "Bản Đồ Mới"
		_draft.is_default = false
		_draft.is_builtin = false
	else:
		_editing_code = _draft.code

	_build_ui()
	_sync_controls_from_draft()
	_rebuild_palette()
	_refresh_saved_maps_list()
	_canvas.set_draft(_draft)
	_update_inspector()


func _build_access_denied_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = CartoonUITheme.get_theme()
	add_child(CartoonUITheme.create_paper_backdrop())

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 210)
	panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(28, 24))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "QUYỀN TRUY CẬP BỊ TỪ CHỐI\nChỉ tài khoản Admin mới có thể tạo và chỉnh sửa Bản Đồ Chiến Đấu."
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_RED)
	vbox.add_child(lbl)

	var back_btn := Button.new()
	back_btn.text = "Quay Lại Sảnh Chính"
	back_btn.custom_minimum_size = Vector2(210, 44)
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	CartoonUITheme.style_button(back_btn, "sun", "back", 18)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	vbox.add_child(back_btn)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = CartoonUITheme.get_theme()
	add_child(CartoonUITheme.create_paper_backdrop())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# ── HEADER BAR ──────────────────────────────────────────────────────────
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(14, 8))
	root.add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_bar)

	var back_btn := Button.new()
	back_btn.text = "Quay Lại Menu"
	back_btn.custom_minimum_size = Vector2(148, 38)
	CartoonUITheme.style_button(back_btn, "paper", "back", 17)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	top_bar.add_child(back_btn)

	var banner := CartoonUITheme.create_ribbon_banner("TẠO BẢN ĐỒ CHIẾN ĐẤU", Vector2(270, 46), 15)
	top_bar.add_child(banner)

	_status_lbl = Label.new()
	_status_lbl.text = "Kéo thả 10 ô thẻ hoặc gắn asset UI trang trí để thiết kế bản đồ!"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.clip_text = true
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
	top_bar.add_child(_status_lbl)

	# ── 3-COLUMN BODY ───────────────────────────────────────────────────────
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	# 1. CỘT TRÁI: Cấu hình bản đồ & danh sách bản đồ (khóa scroll ngang + đệm phải tránh bị cắt)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(294, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(12, 10))
	body.add_child(left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)

	var left_pad := MarginContainer.new()
	left_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_pad.add_theme_constant_override("margin_right", 10)
	left_scroll.add_child(left_pad)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	left_pad.add_child(left_v)

	_add_section_header(left_v, "1. THÔNG TIN BẢN ĐỒ")

	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.placeholder_text = "Tên bản đồ chiến đấu..."
	_name_edit.text_changed.connect(func(t):
		if not _suppress_ui_events:
			_draft.name = t
	)
	left_v.add_child(_name_edit)

	_default_chk = CheckBox.new()
	_default_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_default_chk.clip_text = true
	_default_chk.text = "Đặt làm Bản đồ mặc định"
	_default_chk.toggled.connect(func(b):
		if not _suppress_ui_events:
			_draft.is_default = b
	)
	left_v.add_child(_default_chk)

	_add_section_header(left_v, "2. VỊ TRÍ & KHUNG Ô THẺ")

	var preset_row := HBoxContainer.new()
	preset_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_row.add_theme_constant_override("separation", 6)
	left_v.add_child(preset_row)

	_preset_opt = OptionButton.new()
	_preset_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_opt.clip_text = true
	for p in BattlefieldMapDef.PRESETS:
		_preset_opt.add_item(str(p["label"]))
	preset_row.add_child(_preset_opt)

	var apply_preset_btn := Button.new()
	apply_preset_btn.text = "Áp"
	apply_preset_btn.custom_minimum_size = Vector2(44, 32)
	CartoonUITheme.style_small_button(apply_preset_btn, "sun")
	apply_preset_btn.pressed.connect(func():
		var code := str(BattlefieldMapDef.PRESETS[_preset_opt.selected]["code"])
		_draft.apply_slot_preset(code)
		_canvas.refresh_canvas()
		_status_lbl.text = "Đã áp dụng đội hình: %s" % str(BattlefieldMapDef.PRESETS[_preset_opt.selected]["label"])
	)
	preset_row.add_child(apply_preset_btn)

	_mirror_chk = CheckBox.new()
	_mirror_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mirror_chk.clip_text = true
	_mirror_chk.text = "Đối xứng Địch ↔ Ta khi kéo"
	_mirror_chk.button_pressed = true
	left_v.add_child(_mirror_chk)

	_snap_chk = CheckBox.new()
	_snap_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_snap_chk.clip_text = true
	_snap_chk.text = "Bám lưới vuông (64×36)"
	_snap_chk.button_pressed = true
	_snap_chk.toggled.connect(func(_b): _canvas.queue_redraw())
	left_v.add_child(_snap_chk)

	var style_lbl := Label.new()
	style_lbl.text = "Kiểu khung khi thả thẻ:"
	style_lbl.add_theme_font_size_override("font_size", 12)
	left_v.add_child(style_lbl)

	_slot_style_opt = OptionButton.new()
	_slot_style_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slot_style_opt.clip_text = true
	for ss in BattlefieldMapDef.SLOT_STYLES:
		_slot_style_opt.add_item(str(ss["label"]))
	_slot_style_opt.item_selected.connect(func(idx):
		if not _suppress_ui_events:
			_draft.slot_style = str(BattlefieldMapDef.SLOT_STYLES[idx]["code"])
			_canvas.refresh_canvas()
	)
	left_v.add_child(_slot_style_opt)

	_slot_size_lbl = Label.new()
	_slot_size_lbl.text = "Cỡ Ô Thẻ: Mức 7/20 (97% • DT 95%)"
	_slot_size_lbl.add_theme_font_size_override("font_size", 12)
	_slot_size_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	left_v.add_child(_slot_size_lbl)

	_slot_size_slider = HSlider.new()
	_slot_size_slider.min_value = 1
	_slot_size_slider.max_value = BattlefieldMapDef.SLOT_SIZE_STEPS
	_slot_size_slider.step = 1
	_slot_size_slider.value = BattlefieldMapDef.DEFAULT_SLOT_SIZE_LEVEL
	_slot_size_slider.tick_count = BattlefieldMapDef.SLOT_SIZE_STEPS
	_slot_size_slider.ticks_on_borders = true
	_slot_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slot_size_slider.value_changed.connect(func(v):
		if not _suppress_ui_events:
			_draft.slot_size_level = clampi(int(v), 1, BattlefieldMapDef.SLOT_SIZE_STEPS)
			_update_slot_size_label()
			_canvas.refresh_canvas()
	)
	left_v.add_child(_slot_size_slider)

	# Độ nghiêng phối cảnh 3D (Camera Calibration Homography — Hình thang cân 3/4)
	_tilt_lbl = Label.new()
	_tilt_lbl.text = "Độ nghiêng 3D: 0% (Phẳng)"
	_tilt_lbl.add_theme_font_size_override("font_size", 12)
	_tilt_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	left_v.add_child(_tilt_lbl)

	_tilt_slider = HSlider.new()
	_tilt_slider.min_value = 0.0
	_tilt_slider.max_value = BattlefieldMapDef.MAX_PERSPECTIVE_TILT
	_tilt_slider.step = 0.01
	_tilt_slider.value = 0.0
	_tilt_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tilt_slider.tooltip_text = "Tạo phối cảnh hình thang cân (góc nhìn 3/4): hàng Địch ở xa sẽ thu nhỏ tự nhiên theo chiều sâu 3D."
	_tilt_slider.value_changed.connect(func(v):
		if not _suppress_ui_events:
			_draft.perspective_tilt = clampf(float(v), 0.0, BattlefieldMapDef.MAX_PERSPECTIVE_TILT)
			_update_tilt_label()
			_canvas.refresh_canvas()
	)
	left_v.add_child(_tilt_slider)

	# Chiều cao hình thang phối cảnh (cho phép hạ đỉnh hình thang xuống khỏi mép trên background)
	_trap_height_lbl = Label.new()
	_trap_height_lbl.text = "Chiều cao hình thang: 100%"
	_trap_height_lbl.add_theme_font_size_override("font_size", 12)
	_trap_height_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	left_v.add_child(_trap_height_lbl)

	_trap_height_slider = HSlider.new()
	_trap_height_slider.min_value = BattlefieldMapDef.MIN_PERSPECTIVE_HEIGHT
	_trap_height_slider.max_value = 1.0
	_trap_height_slider.step = 0.01
	_trap_height_slider.value = 1.0
	_trap_height_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trap_height_slider.tooltip_text = "Thu gọn chiều cao hình thang (neo đáy) để cạnh trên không chạm mép trên ảnh nền."
	_trap_height_slider.value_changed.connect(func(v):
		if not _suppress_ui_events:
			_draft.perspective_height = clampf(float(v), BattlefieldMapDef.MIN_PERSPECTIVE_HEIGHT, 1.0)
			_update_trap_height_label()
			_canvas.refresh_canvas()
	)
	left_v.add_child(_trap_height_slider)

	# Vị trí cạnh dưới hình thang (cho phép dịch toàn bộ sàn đấu lên trên)
	_trap_bottom_lbl = Label.new()
	_trap_bottom_lbl.text = "Đáy hình thang: 100% (Sát đáy)"
	_trap_bottom_lbl.add_theme_font_size_override("font_size", 12)
	_trap_bottom_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	left_v.add_child(_trap_bottom_lbl)

	_trap_bottom_slider = HSlider.new()
	_trap_bottom_slider.min_value = BattlefieldMapDef.MIN_PERSPECTIVE_BOTTOM
	_trap_bottom_slider.max_value = 1.0
	_trap_bottom_slider.step = 0.01
	_trap_bottom_slider.value = 1.0
	_trap_bottom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trap_bottom_slider.tooltip_text = "Thay đổi vị trí cạnh dưới hình thang để dịch toàn bộ sàn đấu lên phía trên."
	_trap_bottom_slider.value_changed.connect(func(v):
		if not _suppress_ui_events:
			_draft.perspective_bottom = clampf(float(v), BattlefieldMapDef.MIN_PERSPECTIVE_BOTTOM, 1.0)
			_update_trap_height_label()
			_update_trap_bottom_label()
			_canvas.refresh_canvas()
	)
	left_v.add_child(_trap_bottom_slider)

	_add_section_header(left_v, "3. MÀU NỀN & HOA VĂN")

	var col_row := HBoxContainer.new()
	col_row.add_theme_constant_override("separation", 6)
	left_v.add_child(col_row)

	_enemy_color_btn = _make_color_item(col_row, "Địch", Color(0.32, 0.56, 0.72), func(c: Color):
		if not _suppress_ui_events:
			_draft.enemy_bg_color = "#" + c.to_html(false)
			_canvas.refresh_canvas()
	)
	_player_color_btn = _make_color_item(col_row, "Ta", Color(0.35, 0.62, 0.36), func(c: Color):
		if not _suppress_ui_events:
			_draft.player_bg_color = "#" + c.to_html(false)
			_canvas.refresh_canvas()
	)
	_divider_color_btn = _make_color_item(col_row, "Vạch", Color(0.98, 0.90, 0.58), func(c: Color):
		if not _suppress_ui_events:
			_draft.divider_color = "#" + c.to_html(false)
			_canvas.refresh_canvas()
	)

	_overlay_opt = OptionButton.new()
	_overlay_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_opt.clip_text = true
	for ov in BattlefieldMapDef.BG_OVERLAYS:
		_overlay_opt.add_item(str(ov["label"]))
	_overlay_opt.item_selected.connect(func(idx):
		if not _suppress_ui_events:
			_draft.bg_overlay_asset = str(BattlefieldMapDef.BG_OVERLAYS[idx]["code"])
			_canvas.refresh_canvas()
	)
	left_v.add_child(_overlay_opt)

	var ova_row := HBoxContainer.new()
	ova_row.add_theme_constant_override("separation", 6)
	left_v.add_child(ova_row)
	_overlay_alpha_lbl = Label.new()
	_overlay_alpha_lbl.text = "Độ rõ: 16%"
	_overlay_alpha_lbl.custom_minimum_size = Vector2(88, 0)
	_overlay_alpha_lbl.add_theme_font_size_override("font_size", 12)
	ova_row.add_child(_overlay_alpha_lbl)
	_overlay_alpha_slider = HSlider.new()
	_overlay_alpha_slider.min_value = 0.0
	_overlay_alpha_slider.max_value = 0.75
	_overlay_alpha_slider.step = 0.02
	_overlay_alpha_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_alpha_slider.value_changed.connect(func(v):
		if not _suppress_ui_events:
			_draft.bg_overlay_alpha = v
			_overlay_alpha_lbl.text = "Độ rõ: %d%%" % int(round(v * 100.0))
			_canvas.refresh_canvas()
	)
	ova_row.add_child(_overlay_alpha_slider)

	# Import ảnh nền tùy chỉnh (Background Image)
	var bg_lbl := Label.new()
	bg_lbl.text = "Ảnh nền bản đồ (Background):"
	bg_lbl.add_theme_font_size_override("font_size", 12)
	left_v.add_child(bg_lbl)

	_bg_img_path_edit = LineEdit.new()
	_bg_img_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bg_img_path_edit.editable = false
	_bg_img_path_edit.placeholder_text = "Chưa chọn ảnh nền..."
	left_v.add_child(_bg_img_path_edit)

	var bg_btn_row := HBoxContainer.new()
	bg_btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg_btn_row.add_theme_constant_override("separation", 6)
	left_v.add_child(bg_btn_row)

	var import_bg_btn := Button.new()
	import_bg_btn.text = "Import Background"
	import_bg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_bg_btn.custom_minimum_size = Vector2(0, 32)
	CartoonUITheme.style_small_button(import_bg_btn, "blue", "folder", 14)
	import_bg_btn.pressed.connect(_on_import_bg_pressed)
	bg_btn_row.add_child(import_bg_btn)

	var clear_bg_btn := Button.new()
	clear_bg_btn.text = "Xóa"
	clear_bg_btn.custom_minimum_size = Vector2(54, 32)
	CartoonUITheme.style_small_button(clear_bg_btn, "red")
	clear_bg_btn.pressed.connect(func():
		_draft.background_image_path = ""
		_bg_img_path_edit.text = ""
		_canvas.refresh_canvas()
		_status_lbl.text = "Đã xóa ảnh nền, quay về nền 2 màu."
	)
	bg_btn_row.add_child(clear_bg_btn)

	_bg_file_dialog = FileDialog.new()
	_bg_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_bg_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_bg_file_dialog.title = "Chọn ảnh Background cho Bản Đồ"
	_bg_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Ảnh nền (PNG/JPG/WebP)"])
	_bg_file_dialog.file_selected.connect(_on_bg_file_selected)
	add_child(_bg_file_dialog)
	_build_bg_picker_overlay()

	# Nút hành động Lưu / Mới / Chơi Thử
	var act_row1 := HBoxContainer.new()
	act_row1.add_theme_constant_override("separation", 6)
	left_v.add_child(act_row1)

	_save_btn = Button.new()
	_save_btn.text = "Lưu Bản Đồ"
	_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_btn.custom_minimum_size = Vector2(0, 38)
	CartoonUITheme.style_small_button(_save_btn, "green", "save", 16)
	_save_btn.pressed.connect(_on_save_map_pressed)
	act_row1.add_child(_save_btn)

	_new_btn = Button.new()
	_new_btn.text = "Mới"
	_new_btn.custom_minimum_size = Vector2(68, 38)
	CartoonUITheme.style_small_button(_new_btn, "sun", "plus", 15)
	_new_btn.pressed.connect(_on_new_map_pressed)
	act_row1.add_child(_new_btn)

	var test_btn := Button.new()
	test_btn.text = "Chơi Thử Trên Bản Đồ Này"
	test_btn.custom_minimum_size = Vector2(0, 38)
	CartoonUITheme.style_small_button(test_btn, "blue", "play", 16)
	test_btn.pressed.connect(_on_test_map_pressed)
	left_v.add_child(test_btn)

	_add_section_header(left_v, "4. BẢN ĐỒ HIỆN CÓ")
	_saved_maps_box = VBoxContainer.new()
	_saved_maps_box.add_theme_constant_override("separation", 6)
	left_v.add_child(_saved_maps_box)

	# 2. CỘT GIỮA: Sân thiết kế trực quan (Drag & Drop)
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 8)
	body.add_child(center_col)

	var canvas_toolbar := PanelContainer.new()
	canvas_toolbar.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 10, 6))
	center_col.add_child(canvas_toolbar)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", 8)
	canvas_toolbar.add_child(tb_row)

	var mode_lbl := Label.new()
	mode_lbl.text = "Chế độ kéo:"
	mode_lbl.add_theme_font_size_override("font_size", 12)
	tb_row.add_child(mode_lbl)

	_select_mode_opt = OptionButton.new()
	_select_mode_opt.add_item("Tự động (Thẻ & Trang trí)")
	_select_mode_opt.add_item("Chỉ kéo Ô Thẻ (1..5)")
	_select_mode_opt.add_item("Chỉ kéo Asset Trang Trí")
	_select_mode_opt.custom_minimum_size = Vector2(185, 30)
	tb_row.add_child(_select_mode_opt)

	_selection_info_lbl = Label.new()
	_selection_info_lbl.text = "Chọn 1 ô thẻ hoặc asset để chỉnh"
	_selection_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_info_lbl.clip_text = true
	_selection_info_lbl.add_theme_font_size_override("font_size", 12)
	_selection_info_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	tb_row.add_child(_selection_info_lbl)

	var clear_decor_btn := Button.new()
	clear_decor_btn.text = "Xóa Trang Trí"
	clear_decor_btn.custom_minimum_size = Vector2(108, 30)
	CartoonUITheme.style_small_button(clear_decor_btn, "red")
	clear_decor_btn.pressed.connect(func():
		_draft.decorations.clear()
		_canvas.clear_selection()
		_canvas.refresh_canvas()
		_update_inspector()
	)
	tb_row.add_child(clear_decor_btn)

	var canvas_frame := PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(10, 10))
	center_col.add_child(canvas_frame)

	# Giữ đúng tỷ lệ khung chiến trường thực tế (1280 / 544) để Editor và In-Game khớp nhau 100%
	var aspect_box := AspectRatioContainer.new()
	aspect_box.ratio = BattlefieldMapDef.ARENA_REF_ASPECT
	aspect_box.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_child(aspect_box)

	_canvas = _MapEditorCanvas.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.mirror_checker = func() -> bool: return _mirror_chk != null and _mirror_chk.button_pressed
	_canvas.snap_checker = func() -> bool: return _snap_chk != null and _snap_chk.button_pressed
	_canvas.mode_getter = func() -> int: return _select_mode_opt.selected if _select_mode_opt != null else 0
	_canvas.selection_changed.connect(_on_canvas_selection_changed)
	_canvas.draft_modified.connect(_on_canvas_draft_modified)
	aspect_box.add_child(_canvas)

	# 3. CỘT PHẢI: Kho Asset UI Trang Trí & Thuộc Tính
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(288, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_notebook_panel_style(32, 12, 10))
	body.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_v)

	_add_section_header(right_v, "ASSET UI TRANG TRÍ MAP")

	_cat_opt = OptionButton.new()
	_cat_opt.add_item("Tất cả Asset UI")
	_cat_opt.add_item("Khung & Ruy-băng")
	_cat_opt.add_item("Gỗ & Địa hình")
	_cat_opt.add_item("Linh vật & Icon")
	_cat_opt.add_item("Biểu Tượng Hệ")
	_cat_opt.item_selected.connect(func(_i): _rebuild_palette())
	right_v.add_child(_cat_opt)

	var pal_scroll := ScrollContainer.new()
	pal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(pal_scroll)

	_palette_flow = HFlowContainer.new()
	_palette_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palette_flow.add_theme_constant_override("h_separation", 6)
	_palette_flow.add_theme_constant_override("v_separation", 6)
	pal_scroll.add_child(_palette_flow)

	# Inspector cho Vật Trang Trí đang chọn
	var insp_panel := PanelContainer.new()
	insp_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 10, 8))
	right_v.add_child(insp_panel)

	_prop_inspector_box = VBoxContainer.new()
	_prop_inspector_box.add_theme_constant_override("separation", 6)
	insp_panel.add_child(_prop_inspector_box)

	_prop_title_lbl = Label.new()
	_prop_title_lbl.text = "Chưa chọn vật trang trí"
	_prop_title_lbl.add_theme_font_size_override("font_size", 13)
	_prop_title_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	_prop_inspector_box.add_child(_prop_title_lbl)

	_prop_w_slider = _add_prop_slider(_prop_inspector_box, "Rộng:", 0.03, 0.55, 0.01, func(v): _apply_prop_field("w", v))
	_prop_h_slider = _add_prop_slider(_prop_inspector_box, "Cao:", 0.03, 0.60, 0.01, func(v): _apply_prop_field("h", v))
	_prop_rot_slider = _add_prop_slider(_prop_inspector_box, "Xoay:", -180.0, 180.0, 5.0, func(v): _apply_prop_field("rotation_deg", v))
	_prop_alpha_slider = _add_prop_slider(_prop_inspector_box, "Rõ:", 0.10, 1.0, 0.05, func(v): _apply_prop_field("alpha", v))

	var tint_layer_row := HBoxContainer.new()
	tint_layer_row.add_theme_constant_override("separation", 6)
	_prop_inspector_box.add_child(tint_layer_row)

	var tl_lbl := Label.new()
	tl_lbl.text = "Màu:"
	tl_lbl.add_theme_font_size_override("font_size", 12)
	tint_layer_row.add_child(tl_lbl)

	_prop_tint_btn = ColorPickerButton.new()
	_prop_tint_btn.custom_minimum_size = Vector2(44, 28)
	_prop_tint_btn.color_changed.connect(func(c: Color):
		if not _suppress_ui_events:
			_apply_prop_field("tint", "#" + c.to_html(false))
	)
	tint_layer_row.add_child(_prop_tint_btn)

	_prop_layer_opt = OptionButton.new()
	_prop_layer_opt.add_item("Lớp Nền Sau")
	_prop_layer_opt.add_item("Lớp Phủ Trước")
	_prop_layer_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prop_layer_opt.item_selected.connect(func(idx):
		if not _suppress_ui_events:
			_apply_prop_field("layer", "FRONT" if idx == 1 else "BACK")
	)
	tint_layer_row.add_child(_prop_layer_opt)

	var prop_btn_row := HBoxContainer.new()
	prop_btn_row.add_theme_constant_override("separation", 6)
	_prop_inspector_box.add_child(prop_btn_row)

	var dup_btn := Button.new()
	dup_btn.text = "Nhân Bản"
	dup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dup_btn.custom_minimum_size = Vector2(0, 32)
	CartoonUITheme.style_small_button(dup_btn, "blue")
	dup_btn.pressed.connect(_on_duplicate_prop_pressed)
	prop_btn_row.add_child(dup_btn)

	var del_prop_btn := Button.new()
	del_prop_btn.text = "Xóa Vật"
	del_prop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del_prop_btn.custom_minimum_size = Vector2(0, 32)
	CartoonUITheme.style_small_button(del_prop_btn, "red")
	del_prop_btn.pressed.connect(_on_delete_prop_pressed)
	prop_btn_row.add_child(del_prop_btn)


func _rebuild_palette() -> void:
	if _palette_flow == null:
		return
	for ch in _palette_flow.get_children():
		ch.queue_free()

	var cat_filter := ""
	if _cat_opt != null and _cat_opt.selected > 0:
		cat_filter = _cat_opt.get_item_text(_cat_opt.selected)

	for item in BattlefieldMapDef.DECOR_ASSETS:
		if not cat_filter.is_empty() and str(item["cat"]) != cat_filter:
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(72, 68)
		btn.tooltip_text = "%s\nBấm để thêm vào bản đồ (%s)" % [str(item["label"]), str(item["cat"])]
		CartoonUITheme.style_small_button(btn, "paper")
		var tex := CartoonUITheme.load_raw_texture(str(item["path"]))
		if tex != null:
			var tr := TextureRect.new()
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.offset_left = 8
			tr.offset_right = -8
			tr.offset_top = 6
			tr.offset_bottom = -20
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(tr)

		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lbl.offset_top = -18
		lbl.offset_bottom = -3
		lbl.offset_left = 3
		lbl.offset_right = -3
		lbl.text = str(item["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(lbl)

		var asset_copy: Dictionary = item.duplicate(true)
		btn.pressed.connect(func(): _spawn_decoration(asset_copy))
		_palette_flow.add_child(btn)


func _spawn_decoration(asset_info: Dictionary) -> void:
	var new_id := "prop_%d_%d" % [Time.get_ticks_msec() % 100000, randi() % 999]
	var dec := {
		"id": new_id,
		"asset_key": str(asset_info["key"]),
		"asset_path": str(asset_info["path"]),
		"x": 0.50,
		"y": 0.50,
		"w": float(asset_info.get("w", 0.12)),
		"h": float(asset_info.get("h", 0.14)),
		"rotation_deg": 0.0,
		"alpha": 0.95,
		"tint": "#ffffff",
		"layer": "BACK",
	}
	_draft.decorations.append(dec)
	_canvas.select_decor(_draft.decorations.size() - 1)
	_canvas.refresh_canvas()
	_update_inspector()
	_status_lbl.text = "Đã thêm '%s' — kéo thả trên bản đồ để sắp xếp!" % str(asset_info["label"])


func _sync_controls_from_draft() -> void:
	_suppress_ui_events = true
	_name_edit.text = _draft.name
	_default_chk.button_pressed = _draft.is_default
	_slot_size_slider.value = _draft.slot_size_level
	_update_slot_size_label()
	if _tilt_slider != null:
		_tilt_slider.value = _draft.perspective_tilt
		_update_tilt_label()
	if _trap_height_slider != null:
		_trap_height_slider.value = _draft.perspective_height
		_update_trap_height_label()
	if _trap_bottom_slider != null:
		_trap_bottom_slider.value = _draft.perspective_bottom
		_update_trap_bottom_label()
	_enemy_color_btn.color = BattlefieldMapRenderer.parse_hex_color(_draft.enemy_bg_color, Color(0.32, 0.56, 0.72))
	_player_color_btn.color = BattlefieldMapRenderer.parse_hex_color(_draft.player_bg_color, Color(0.35, 0.62, 0.36))
	_divider_color_btn.color = BattlefieldMapRenderer.parse_hex_color(_draft.divider_color, Color(0.98, 0.90, 0.58))
	_overlay_alpha_slider.value = _draft.bg_overlay_alpha
	_overlay_alpha_lbl.text = "Độ rõ: %d%%" % int(round(_draft.bg_overlay_alpha * 100.0))
	if _bg_img_path_edit != null:
		_bg_img_path_edit.text = _draft.background_image_path.get_file() if not _draft.background_image_path.is_empty() else ""

	for i in range(BattlefieldMapDef.SLOT_STYLES.size()):
		if str(BattlefieldMapDef.SLOT_STYLES[i]["code"]) == _draft.slot_style:
			_slot_style_opt.select(i)
			break
	for i in range(BattlefieldMapDef.BG_OVERLAYS.size()):
		if str(BattlefieldMapDef.BG_OVERLAYS[i]["code"]) == _draft.bg_overlay_asset:
			_overlay_opt.select(i)
			break

	_save_btn.text = "Cập Nhật Map" if not _editing_code.is_empty() else "Lưu Bản Đồ"
	_suppress_ui_events = false


func _update_slot_size_label() -> void:
	if _slot_size_lbl == null or _draft == null:
		return
	var lv := clampi(_draft.slot_size_level, 1, BattlefieldMapDef.SLOT_SIZE_STEPS)
	var f := BattlefieldMapDef.slot_level_to_factor(lv)
	var lin_pct := int(round(f * 100.0))
	var area_pct := int(round(f * f * 100.0))
	_slot_size_lbl.text = "Cỡ Ô Thẻ: Mức %d/%d (%d%% • DT %d%%)" % [lv, BattlefieldMapDef.SLOT_SIZE_STEPS, lin_pct, area_pct]


func _update_tilt_label() -> void:
	if _tilt_lbl == null or _draft == null:
		return
	var pct := int(round(_draft.perspective_tilt * 100.0))
	if pct <= 0:
		_tilt_lbl.text = "Độ nghiêng 3D: 0% (Phẳng)"
	else:
		_tilt_lbl.text = "Độ nghiêng 3D: %d%% (Đỉnh %d%%)" % [pct, 100 - pct]


func _update_trap_height_label() -> void:
	if _trap_height_lbl == null or _draft == null:
		return
	var eff_h := BattlefieldMapDef.effective_perspective_height(_draft.perspective_height, _draft.perspective_bottom)
	var h_pct := int(round(eff_h * 100.0))
	var top_pct := maxi(0, int(round((_draft.perspective_bottom - eff_h) * 100.0)))
	if top_pct <= 0:
		_trap_height_lbl.text = "Chiều cao hình thang: %d%% (Chạm đỉnh)" % h_pct
	else:
		_trap_height_lbl.text = "Chiều cao hình thang: %d%% (Cách đỉnh %d%%)" % [h_pct, top_pct]


func _update_trap_bottom_label() -> void:
	if _trap_bottom_lbl == null or _draft == null:
		return
	var b_pct := int(round(_draft.perspective_bottom * 100.0))
	var lift_pct := 100 - b_pct
	if lift_pct <= 0:
		_trap_bottom_lbl.text = "Đáy hình thang: 100% (Sát đáy)"
	else:
		_trap_bottom_lbl.text = "Đáy hình thang: %d%% (Nâng lên %d%%)" % [b_pct, lift_pct]


func _on_canvas_selection_changed(sel_type: String, sel_index: int) -> void:
	if sel_type == "ENEMY_SLOT":
		var pos := _draft.enemy_slots[sel_index]
		var col := int(round(float(pos["x"]) * BattlefieldMapDef.GRID_COLS))
		var row := int(round(float(pos["y"]) * BattlefieldMapDef.GRID_ROWS))
		_selection_info_lbl.text = "Ô Địch #%d  (Lưới: Cột %d, Hàng %d)" % [sel_index + 1, col, row]
	elif sel_type == "PLAYER_SLOT":
		var pos := _draft.player_slots[sel_index]
		var col := int(round(float(pos["x"]) * BattlefieldMapDef.GRID_COLS))
		var row := int(round(float(pos["y"]) * BattlefieldMapDef.GRID_ROWS))
		_selection_info_lbl.text = "Ô Ta #%d  (Lưới: Cột %d, Hàng %d)" % [sel_index + 1, col, row]
	elif sel_type == "DECOR" and sel_index >= 0 and sel_index < _draft.decorations.size():
		var dec := _draft.decorations[sel_index]
		var info := BattlefieldMapDef.find_decor_asset(str(dec.get("asset_key", "")))
		var col := int(round(float(dec["x"]) * BattlefieldMapDef.GRID_COLS))
		var row := int(round(float(dec["y"]) * BattlefieldMapDef.GRID_ROWS))
		_selection_info_lbl.text = "Trang trí: %s (Cột %d, Hàng %d)" % [str(info.get("label", "Asset")), col, row]
	else:
		_selection_info_lbl.text = "Chọn 1 ô thẻ hoặc asset để chỉnh"
	_update_inspector()


func _on_canvas_draft_modified() -> void:
	_on_canvas_selection_changed(_canvas.selected_type, _canvas.selected_index)


func _update_inspector() -> void:
	var has_decor := _canvas != null and _canvas.selected_type == "DECOR" and _canvas.selected_index >= 0 and _canvas.selected_index < _draft.decorations.size()
	_prop_w_slider.editable = has_decor
	_prop_h_slider.editable = has_decor
	_prop_rot_slider.editable = has_decor
	_prop_alpha_slider.editable = has_decor
	_prop_tint_btn.disabled = not has_decor
	_prop_layer_opt.disabled = not has_decor

	if not has_decor:
		_prop_title_lbl.text = "Bấm vào 1 vật trang trí để chỉnh"
		return

	_suppress_ui_events = true
	var dec := _draft.decorations[_canvas.selected_index]
	var info := BattlefieldMapDef.find_decor_asset(str(dec.get("asset_key", "")))
	_prop_title_lbl.text = "Đang chỉnh: %s" % str(info.get("label", "Asset UI"))
	_prop_w_slider.value = float(dec.get("w", 0.12))
	_prop_h_slider.value = float(dec.get("h", 0.14))
	_prop_rot_slider.value = float(dec.get("rotation_deg", 0.0))
	_prop_alpha_slider.value = float(dec.get("alpha", 1.0))
	_prop_tint_btn.color = BattlefieldMapRenderer.parse_hex_color(str(dec.get("tint", "#ffffff")), Color.WHITE)
	_prop_layer_opt.select(1 if str(dec.get("layer", "BACK")).to_upper() == "FRONT" else 0)
	_suppress_ui_events = false


func _apply_prop_field(field_name: String, val: Variant) -> void:
	if _suppress_ui_events or _canvas == null or _canvas.selected_type != "DECOR":
		return
	var idx := _canvas.selected_index
	if idx < 0 or idx >= _draft.decorations.size():
		return
	_draft.decorations[idx][field_name] = val
	_canvas.refresh_canvas()


func _on_duplicate_prop_pressed() -> void:
	if _canvas == null or _canvas.selected_type != "DECOR":
		return
	var idx := _canvas.selected_index
	if idx < 0 or idx >= _draft.decorations.size():
		return
	var copy: Dictionary = _draft.decorations[idx].duplicate(true)
	copy["id"] = "prop_%d_%d" % [Time.get_ticks_msec() % 100000, randi() % 999]
	copy["x"] = clampf(float(copy.get("x", 0.5)) + 0.04, 0.04, 0.96)
	copy["y"] = clampf(float(copy.get("y", 0.5)) + 0.04, 0.04, 0.96)
	_draft.decorations.append(copy)
	_canvas.select_decor(_draft.decorations.size() - 1)
	_canvas.refresh_canvas()
	_update_inspector()


func _on_delete_prop_pressed() -> void:
	if _canvas == null or _canvas.selected_type != "DECOR":
		return
	var idx := _canvas.selected_index
	if idx < 0 or idx >= _draft.decorations.size():
		return
	_draft.decorations.remove_at(idx)
	_canvas.clear_selection()
	_canvas.refresh_canvas()
	_update_inspector()


func _on_import_bg_pressed() -> void:
	_open_bg_picker(ASSETS_BG_ROOT)


func _build_bg_picker_overlay() -> void:
	_bg_picker_overlay = ColorRect.new()
	_bg_picker_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_picker_overlay.color = Color(0.05, 0.06, 0.10, 0.78)
	_bg_picker_overlay.visible = false
	_bg_picker_overlay.z_index = 220
	add_child(_bg_picker_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 42)
	margin.add_theme_constant_override("margin_bottom", 42)
	_bg_picker_overlay.add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(18, 14))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "CHỌN ẢNH BACKGROUND (LANE)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	header.add_child(title)

	var upload_btn := Button.new()
	upload_btn.text = "Tải Từ Máy..."
	upload_btn.custom_minimum_size = Vector2(132, 34)
	CartoonUITheme.style_small_button(upload_btn, "blue", "folder", 14)
	upload_btn.pressed.connect(func():
		_bg_picker_overlay.visible = false
		_open_external_bg_picker()
	)
	header.add_child(upload_btn)

	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.custom_minimum_size = Vector2(80, 34)
	CartoonUITheme.style_small_button(close_btn, "red")
	close_btn.pressed.connect(func(): _bg_picker_overlay.visible = false)
	header.add_child(close_btn)

	# Navigation & Quick folder bar
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 6)
	vbox.add_child(nav_row)

	_bg_picker_up_btn = Button.new()
	_bg_picker_up_btn.text = "↑ Lên"
	_bg_picker_up_btn.custom_minimum_size = Vector2(72, 30)
	CartoonUITheme.style_small_button(_bg_picker_up_btn, "paper")
	_bg_picker_up_btn.pressed.connect(func():
		if _bg_picker_current_dir != ASSETS_BG_ROOT and _bg_picker_current_dir.begins_with(ASSETS_BG_ROOT + "/"):
			_open_bg_picker(_bg_picker_current_dir.get_base_dir())
	)
	nav_row.add_child(_bg_picker_up_btn)

	var root_btn := Button.new()
	root_btn.text = "lane"
	root_btn.custom_minimum_size = Vector2(74, 30)
	CartoonUITheme.style_small_button(root_btn, "sun")
	root_btn.pressed.connect(func(): _open_bg_picker(ASSETS_BG_ROOT))
	nav_row.add_child(root_btn)

	_bg_picker_path_lbl = Label.new()
	_bg_picker_path_lbl.text = ASSETS_BG_ROOT
	_bg_picker_path_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bg_picker_path_lbl.clip_text = true
	_bg_picker_path_lbl.add_theme_font_size_override("font_size", 13)
	_bg_picker_path_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	nav_row.add_child(_bg_picker_path_lbl)

	_bg_picker_quick_row = HBoxContainer.new()
	_bg_picker_quick_row.add_theme_constant_override("separation", 6)
	vbox.add_child(_bg_picker_quick_row)

	# Gallery Grid
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_bg_picker_grid = HFlowContainer.new()
	_bg_picker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bg_picker_grid.add_theme_constant_override("h_separation", 10)
	_bg_picker_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_bg_picker_grid)


func _open_bg_picker(dir_path: String) -> void:
	if _bg_picker_overlay == null:
		return
	var target := dir_path.trim_suffix("/")
	if target.is_empty() or not target.begins_with(ASSETS_BG_ROOT):
		target = ASSETS_BG_ROOT
	_bg_picker_current_dir = target
	_bg_picker_path_lbl.text = "Thư mục: %s" % target
	_bg_picker_up_btn.disabled = (target == ASSETS_BG_ROOT)
	_rebuild_bg_picker_quick_links()
	_populate_bg_picker_dir(target)
	_bg_picker_overlay.visible = true


func _rebuild_bg_picker_quick_links() -> void:
	if _bg_picker_quick_row == null:
		return
	for ch in _bg_picker_quick_row.get_children():
		ch.queue_free()

	var quick_dirs: Array[String] = []
	var d_lane := DirAccess.open(ASSETS_BG_ROOT)
	if d_lane != null:
		d_lane.list_dir_begin()
		var sub := d_lane.get_next()
		while not sub.is_empty():
			if d_lane.current_is_dir() and not sub.begins_with("."):
				quick_dirs.append("%s/%s" % [ASSETS_BG_ROOT, sub])
			sub = d_lane.get_next()
		d_lane.list_dir_end()
		quick_dirs.sort()

	if quick_dirs.is_empty():
		_bg_picker_quick_row.visible = false
		return
	_bg_picker_quick_row.visible = true

	var q_lbl := Label.new()
	q_lbl.text = "Mở nhanh:"
	q_lbl.add_theme_font_size_override("font_size", 12)
	q_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	_bg_picker_quick_row.add_child(q_lbl)

	for qd in quick_dirs:
		var btn := Button.new()
		btn.text = qd.trim_prefix(ASSETS_BG_ROOT + "/")
		btn.custom_minimum_size = Vector2(96, 26)
		CartoonUITheme.style_small_button(btn, "green" if qd == _bg_picker_current_dir else "paper")
		var path_copy := qd
		btn.pressed.connect(func(): _open_bg_picker(path_copy))
		_bg_picker_quick_row.add_child(btn)


func _populate_bg_picker_dir(dir_path: String) -> void:
	if _bg_picker_grid == null:
		return
	for ch in _bg_picker_grid.get_children():
		ch.queue_free()

	var subdirs: PackedStringArray = []
	var image_files: PackedStringArray = []
	var seen_images: Dictionary = {}

	var dir := DirAccess.open(dir_path)
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while not entry.is_empty():
			if not entry.begins_with("."):
				if dir.current_is_dir():
					subdirs.append(entry)
				else:
					var clean_name := entry.trim_suffix(".import") if entry.ends_with(".import") else entry
					var ext := clean_name.get_extension().to_lower()
					if ext in ["png", "jpg", "jpeg", "webp"] and not seen_images.has(clean_name):
						seen_images[clean_name] = true
						image_files.append(clean_name)
			entry = dir.get_next()
		dir.list_dir_end()

	subdirs.sort()
	image_files.sort()

	for sd in subdirs:
		var folder_btn := Button.new()
		folder_btn.custom_minimum_size = Vector2(180, 128)
		folder_btn.tooltip_text = "Mở thư mục %s/%s" % [dir_path, sd]
		CartoonUITheme.style_small_button(folder_btn, "sun")

		var fv := VBoxContainer.new()
		fv.set_anchors_preset(Control.PRESET_FULL_RECT)
		fv.alignment = BoxContainer.ALIGNMENT_CENTER
		fv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		folder_btn.add_child(fv)

		var ico_lbl := Label.new()
		ico_lbl.text = "📁"
		ico_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ico_lbl.add_theme_font_size_override("font_size", 34)
		ico_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fv.add_child(ico_lbl)

		var name_lbl := Label.new()
		name_lbl.text = sd
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fv.add_child(name_lbl)

		var next_path := "%s/%s" % [dir_path, sd]
		folder_btn.pressed.connect(func(): _open_bg_picker(next_path))
		_bg_picker_grid.add_child(folder_btn)

	for fname in image_files:
		var full_res_path := "%s/%s" % [dir_path, fname]
		var tex := BattlefieldMapRenderer.load_custom_image_texture(full_res_path)
		var card_btn := Button.new()
		card_btn.custom_minimum_size = Vector2(204, 140)
		card_btn.tooltip_text = "Chọn làm nền: %s" % full_res_path
		CartoonUITheme.style_small_button(card_btn, "paper")

		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 8
		tr.offset_right = -8
		tr.offset_top = 8
		tr.offset_bottom = -26
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(tr)

		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lbl.offset_top = -22
		lbl.offset_bottom = -4
		lbl.offset_left = 6
		lbl.offset_right = -6
		lbl.text = fname
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(lbl)

		var sel_path := full_res_path
		var sel_name := fname
		card_btn.pressed.connect(func(): _select_asset_bg(sel_path, sel_name))
		_bg_picker_grid.add_child(card_btn)

	if subdirs.is_empty() and image_files.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Không có thư mục hoặc ảnh nào trong %s" % dir_path
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		_bg_picker_grid.add_child(empty_lbl)


func _select_asset_bg(res_path: String, display_name: String) -> void:
	_draft.background_image_path = res_path
	if _bg_img_path_edit != null:
		_bg_img_path_edit.text = display_name
	if _bg_picker_overlay != null:
		_bg_picker_overlay.visible = false
	_canvas.refresh_canvas()
	_status_lbl.text = "Đã chọn ảnh nền [%s] thành công!" % display_name


func _open_external_bg_picker() -> void:
	if OS.has_feature("web"):
		_open_web_bg_picker()
	elif _bg_file_dialog != null:
		_bg_file_dialog.popup_centered_ratio(0.65)


func _on_bg_file_selected(file_path: String) -> void:
	var img := Image.load_from_file(file_path)
	if img == null or img.is_empty():
		_status_lbl.text = "Không thể đọc ảnh: %s" % file_path.get_file()
		return
	_save_imported_bg_image(img, file_path.get_file())


func _open_web_bg_picker() -> void:
	if _web_bg_js_cb == null:
		_web_bg_js_cb = JavaScriptBridge.create_callback(_on_web_bg_file_selected)
	var win := JavaScriptBridge.get_interface("window")
	if win != null:
		win.__cardwarPickMapBgCb = _web_bg_js_cb
	_status_lbl.text = "Đang mở hộp thoại chọn ảnh nền..."
	JavaScriptBridge.eval("""
		(function() {
			var existing = document.getElementById('cardwar-mapbg-picker');
			if (existing) existing.remove();
			var input = document.createElement('input');
			input.id = 'cardwar-mapbg-picker';
			input.type = 'file';
			input.accept = 'image/png,image/jpeg,image/webp';
			input.style.display = 'none';
			input.onchange = function(ev) {
				var file = ev.target && ev.target.files && ev.target.files[0];
				if (!file) { input.remove(); return; }
				var reader = new FileReader();
				reader.onload = function() {
					var res = String(reader.result || '');
					var idx = res.indexOf('base64,');
					var b64 = idx >= 0 ? res.slice(idx + 7) : '';
					if (window.__cardwarPickMapBgCb && b64) {
						window.__cardwarPickMapBgCb(file.name || 'map_bg.png', b64);
					}
					input.remove();
				};
				reader.readAsDataURL(file);
			};
			document.body.appendChild(input);
			input.click();
		})();
	""")


func _on_web_bg_file_selected(args: Array) -> void:
	if args.size() < 2:
		return
	var fname := str(args[0])
	var raw_bytes := Marshalls.base64_to_raw(str(args[1]))
	if raw_bytes.is_empty():
		_status_lbl.text = "Không thể giải mã ảnh nền đã chọn!"
		return
	var img := Image.new()
	var ext := fname.get_extension().to_lower()
	var err := ERR_INVALID_DATA
	if ext == "png":
		err = img.load_png_from_buffer(raw_bytes)
	elif ext == "jpg" or ext == "jpeg":
		err = img.load_jpg_from_buffer(raw_bytes)
	elif ext == "webp":
		err = img.load_webp_from_buffer(raw_bytes)
	else:
		err = img.load_png_from_buffer(raw_bytes)
		if err != OK:
			err = img.load_jpg_from_buffer(raw_bytes)
	if err != OK or img.is_empty():
		_status_lbl.text = "Định dạng ảnh không hợp lệ (hỗ trợ PNG/JPG/WebP)!"
		return
	_save_imported_bg_image(img, fname)


func _save_imported_bg_image(img: Image, orig_name: String) -> void:
	DirAccess.make_dir_recursive_absolute(CUSTOM_MAP_BG_DIR)
	var save_name := "bg_%d.png" % (Time.get_ticks_msec() % 9000000 + 1000000)
	var save_path := "%s/%s" % [CUSTOM_MAP_BG_DIR, save_name]
	var err := img.save_png(save_path)
	if err != OK:
		_status_lbl.text = "Lỗi lưu ảnh nền (%d)!" % err
		return
	_draft.background_image_path = save_path
	if _bg_img_path_edit != null:
		_bg_img_path_edit.text = orig_name
	_canvas.refresh_canvas()
	_status_lbl.text = "Đã import ảnh nền [%s] thành công!" % orig_name


func _on_new_map_pressed() -> void:
	_editing_code = ""
	_draft = BattlefieldMapDef.new()
	_draft.code = _generate_map_code()
	_draft.name = "Bản Đồ Mới %d" % (_session.catalog.maps.size() + 1)
	_draft.is_default = false
	_draft.is_builtin = false
	_sync_controls_from_draft()
	_canvas.set_draft(_draft)
	_update_inspector()
	_status_lbl.text = "Đang tạo bản đồ mới!"


func _on_save_map_pressed() -> void:
	if not _session.is_admin():
		_status_lbl.text = "Từ chối: chỉ Admin mới được lưu bản đồ!"
		return
	_draft.name = _name_edit.text.strip_edges()
	if _draft.name.is_empty():
		_draft.name = "Bản Đồ Chiến Đấu"
	if _editing_code.is_empty():
		_draft.code = _generate_map_code()
	else:
		_draft.code = _editing_code
	_draft.ensure_valid_slots()

	var is_update := not _editing_code.is_empty()
	if _session.online_mode:
		_save_btn.disabled = true
		_status_lbl.text = "Đang lưu bản đồ lên máy chủ..."
		var payload := _draft.to_dict()
		var res: Dictionary
		if is_update:
			res = await _api.update_admin_map(_draft.code, payload)
		else:
			res = await _api.create_admin_map(payload)
		_save_btn.disabled = false
		if res.get("ok", false):
			if res.get("data", null) is Dictionary:
				_session.catalog.upsert_remote_map(res["data"])
			else:
				_session.catalog.save_custom_map(_draft.clone())
			_session.catalog.active_map_code = _draft.code
			_editing_code = _draft.code
			_save_btn.text = "Cập Nhật Map"
			_status_lbl.text = "Đã đồng bộ bản đồ [%s] lên máy chủ cho mọi người chơi!" % _draft.name
			_refresh_saved_maps_list()
			return
		# Fallback lưu cục bộ nếu server báo 404/lỗi mạng
		_status_lbl.text = "Máy chủ lỗi (%d), đã lưu cục bộ bản đồ [%s]!" % [int(res.get("status", 0)), _draft.name]

	if _session.catalog.save_custom_map(_draft.clone()):
		_session.catalog.active_map_code = _draft.code
		_editing_code = _draft.code
		_save_btn.text = "Cập Nhật Map"
		if not _session.online_mode:
			_status_lbl.text = "Đã lưu bản đồ [%s] thành công!" % _draft.name
		_refresh_saved_maps_list()
	else:
		_status_lbl.text = "Lỗi: không thể ghi file custom_maps.json!"


func _on_test_map_pressed() -> void:
	_draft.ensure_valid_slots()
	if _draft.code.is_empty():
		_draft.code = _generate_map_code()
	_session.catalog.save_custom_map(_draft.clone())
	_session.catalog.active_map_code = _draft.code
	_session.battle_mode = "PVE"
	get_tree().change_scene_to_file("res://scenes/battle/battle_scene.tscn")


func _refresh_saved_maps_list() -> void:
	if _saved_maps_box == null:
		return
	for ch in _saved_maps_box.get_children():
		ch.queue_free()

	for m in _session.catalog.maps:
		var row_panel := PanelContainer.new()
		var is_cur := (m.code == _editing_code)
		var bg := Color(0.95, 0.99, 0.92, 1.0) if is_cur else CartoonUITheme.PAPER_CREAM
		var bd := CartoonUITheme.ACCENT_GREEN if is_cur else Color(0.75, 0.70, 0.62, 1.0)
		row_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(bg, bd, 8, 5))
		_saved_maps_box.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row_panel.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		var tag := " ★" if m.is_default else ""
		lbl.text = "%s%s" % [m.name, tag]
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		row.add_child(lbl)

		var map_ref: BattlefieldMapDef = m
		var edit_btn := Button.new()
		edit_btn.text = "Mở" if map_ref.is_builtin else "Sửa"
		edit_btn.custom_minimum_size = Vector2(44, 26)
		edit_btn.add_theme_font_size_override("font_size", 11)
		CartoonUITheme.style_small_button(edit_btn, "paper")
		edit_btn.pressed.connect(func():
			_draft = map_ref.clone()
			if map_ref.is_builtin:
				_editing_code = ""
				_draft.code = _generate_map_code()
				_draft.name = map_ref.name + " (Bản Sao)"
				_draft.is_builtin = false
				_status_lbl.text = "Đã mở bản sao từ [%s] để chỉnh sửa!" % map_ref.name
			else:
				_editing_code = map_ref.code
				_status_lbl.text = "Đang chỉnh sửa bản đồ [%s]." % map_ref.name
			_sync_controls_from_draft()
			_canvas.set_draft(_draft)
			_update_inspector()
			_refresh_saved_maps_list()
		)
		row.add_child(edit_btn)

		if not map_ref.is_builtin:
			var del_btn := Button.new()
			del_btn.text = "X"
			del_btn.custom_minimum_size = Vector2(28, 26)
			del_btn.add_theme_font_size_override("font_size", 11)
			CartoonUITheme.style_small_button(del_btn, "red")
			del_btn.pressed.connect(func(): _delete_map(map_ref.code))
			row.add_child(del_btn)


func _delete_map(map_code: String) -> void:
	if _session.online_mode:
		await _api.delete_admin_map(map_code)
	_session.catalog.delete_custom_map(map_code)
	if _editing_code == map_code:
		_on_new_map_pressed()
	_refresh_saved_maps_list()
	_status_lbl.text = "Đã xóa bản đồ [%s]." % map_code


static func _generate_map_code() -> String:
	return "map_%d" % (Time.get_ticks_msec() % 900000 + 100000)


static func _add_section_header(parent: VBoxContainer, title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	parent.add_child(lbl)


static func _make_color_item(parent: HBoxContainer, text: String, init_col: Color, cb: Callable) -> ColorPickerButton:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	parent.add_child(vb)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(lbl)

	var btn := ColorPickerButton.new()
	btn.color = init_col
	btn.edit_alpha = false
	btn.custom_minimum_size = Vector2(0, 28)
	btn.color_changed.connect(cb)
	vb.add_child(btn)
	return btn


static func _add_prop_slider(parent: VBoxContainer, label_txt: String, min_v: float, max_v: float, step_v: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(42, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(cb)
	row.add_child(sl)
	return sl


class _MapEditorCanvas extends Control:
	signal selection_changed(sel_type: String, sel_index: int)
	signal draft_modified()

	var draft: BattlefieldMapDef
	var selected_type: String = "" # "" | "ENEMY_SLOT" | "PLAYER_SLOT" | "DECOR"
	var selected_index: int = -1
	var mirror_checker: Callable
	var snap_checker: Callable
	var mode_getter: Callable

	var _back_layer: Control
	var _slot_layer: Control
	var _front_layer: Control
	var _selection_overlay: Control
	var _dragging: bool = false
	var _drag_offset: Vector2 = Vector2.ZERO

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(refresh_canvas)

		_back_layer = Control.new()
		_back_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_back_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_back_layer)

		_slot_layer = Control.new()
		_slot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_slot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_slot_layer)

		_front_layer = Control.new()
		_front_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_front_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_front_layer)

		_selection_overlay = Control.new()
		_selection_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_selection_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_selection_overlay.draw.connect(_draw_selection_overlay)
		add_child(_selection_overlay)

	func set_draft(p_draft: BattlefieldMapDef) -> void:
		draft = p_draft
		clear_selection()
		refresh_canvas()

	func clear_selection() -> void:
		selected_type = ""
		selected_index = -1
		selection_changed.emit("", -1)
		_redraw_all()

	func select_decor(idx: int) -> void:
		selected_type = "DECOR"
		selected_index = idx
		selection_changed.emit("DECOR", idx)
		_redraw_all()

	func refresh_canvas() -> void:
		if draft == null or size.x <= 4.0 or size.y <= 4.0:
			return
		BattlefieldMapRenderer.rebuild_overlay_and_decorations(_back_layer, _front_layer, draft, size)
		_rebuild_slot_previews()
		_redraw_all()

	func _redraw_all() -> void:
		queue_redraw()
		if _selection_overlay != null:
			_selection_overlay.queue_redraw()

	func _rebuild_slot_previews() -> void:
		for ch in _slot_layer.get_children():
			ch.queue_free()
		if draft == null:
			return

		for i in range(5):
			_add_slot_preview("ENEMY_SLOT", i, draft.enemy_slots[i], false)
			_add_slot_preview("PLAYER_SLOT", i, draft.player_slots[i], true)

	func _add_slot_preview(s_type: String, idx: int, slot_pos: Dictionary, is_player: bool) -> void:
		var rect := BattlefieldMapRenderer.compute_slot_rect(slot_pos, draft, size)
		var p := Panel.new()
		p.position = rect.position
		p.size = rect.size
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := BattlefieldMapRenderer.build_slot_style(draft.slot_style, is_player)
		if draft.slot_style == "none":
			var ghost := StyleBoxFlat.new()
			ghost.bg_color = Color(0.20, 0.72, 0.34, 0.16) if is_player else Color(0.85, 0.32, 0.28, 0.16)
			ghost.border_color = Color(0.75, 1.0, 0.78, 0.65) if is_player else Color(1.0, 0.76, 0.72, 0.65)
			ghost.set_border_width_all(2)
			ghost.set_corner_radius_all(10)
			sb = ghost
		p.add_theme_stylebox_override("panel", sb)
		_slot_layer.add_child(p)

		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.text = "%s #%d" % ["TA" if is_player else "ĐỊCH", idx + 1]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.08, 0.14))
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(lbl)

	func _draw() -> void:
		if draft == null:
			return
		BattlefieldMapRenderer.draw_map_backdrop(self, draft, size.y * 0.5, Rect2(Vector2.ZERO, size), true)

	func _draw_selection_overlay() -> void:
		if draft == null or _selection_overlay == null:
			return
		var tilt := draft.perspective_tilt
		var p_height := draft.perspective_height
		var p_bottom := draft.perspective_bottom
		var has_bg := not draft.background_image_path.is_empty()
		if size.x > 16.0 and size.y > 16.0:
			var tl := BattlefieldMapDef.project_to_px(0.0, 0.0, tilt, size, p_height, p_bottom)
			var tr := BattlefieldMapDef.project_to_px(1.0, 0.0, tilt, size, p_height, p_bottom)
			var ml := BattlefieldMapDef.project_to_px(0.0, 0.5, tilt, size, p_height, p_bottom)
			var mr := BattlefieldMapDef.project_to_px(1.0, 0.5, tilt, size, p_height, p_bottom)
			var bl := BattlefieldMapDef.project_to_px(0.0, 1.0, tilt, size, p_height, p_bottom)
			var br := BattlefieldMapDef.project_to_px(1.0, 1.0, tilt, size, p_height, p_bottom)

			# Khi có ảnh nền import và chỉnh độ nghiêng / chiều cao / vị trí đáy: vẽ vùng phủ tối ngoài hình thang + viền hình thang (chỉ hiện trong Map Creator)
			if has_bg and (tilt > 0.001 or p_height < 0.999 or p_bottom < 0.999):
				var mask_col := Color(0.04, 0.05, 0.08, 0.45)
				if tl.y > 0.5:
					_selection_overlay.draw_rect(Rect2(0.0, 0.0, size.x, tl.y), mask_col)
				if bl.y < size.y - 0.5:
					_selection_overlay.draw_rect(Rect2(0.0, bl.y, size.x, maxf(0.0, size.y - bl.y)), mask_col)
				if tilt > 0.001:
					_selection_overlay.draw_colored_polygon(PackedVector2Array([Vector2(0.0, tl.y), tl, bl]), mask_col)
					_selection_overlay.draw_colored_polygon(PackedVector2Array([Vector2(size.x, tl.y), br, tr]), mask_col)
				_selection_overlay.draw_polyline(PackedVector2Array([bl, tl, tr, br, bl]), Color(1.0, 0.90, 0.42, 0.85), 2.5, true)

			# Thanh chia đôi 2 phe Địch / Ta CHỈ hiển thị trong Trình Tạo Bản Đồ (khi có ảnh nền vẽ trực tiếp ở đây)
			if has_bg and draft.divider_thickness > 0.1:
				var div_col := BattlefieldMapRenderer.parse_hex_color(draft.divider_color, Color(0.98, 0.90, 0.58))
				_selection_overlay.draw_line(ml, mr, Color(div_col.r, div_col.g, div_col.b, 0.85), draft.divider_thickness)

		# Vẽ lưới 64x36 chiếu phối cảnh hình thang cân (Camera Homography) nổi trên cả ảnh nền
		var show_grid: bool = bool(snap_checker.call()) if snap_checker.is_valid() else true
		if show_grid and size.x > 16.0 and size.y > 16.0:
			var minor_col := Color(1.0, 1.0, 1.0, 0.08)
			var major_col := Color(1.0, 1.0, 1.0, 0.22)
			for c in range(1, BattlefieldMapDef.GRID_COLS):
				var u := float(c) / float(BattlefieldMapDef.GRID_COLS)
				var p_top := BattlefieldMapDef.project_to_px(u, 0.0, tilt, size, p_height, p_bottom)
				var p_bot := BattlefieldMapDef.project_to_px(u, 1.0, tilt, size, p_height, p_bottom)
				_selection_overlay.draw_line(p_top, p_bot, major_col if c % 4 == 0 else minor_col, 1.0)
			for r in range(1, BattlefieldMapDef.GRID_ROWS):
				if r == int(BattlefieldMapDef.GRID_ROWS / 2):
					continue
				var v := float(r) / float(BattlefieldMapDef.GRID_ROWS)
				var p_l := BattlefieldMapDef.project_to_px(0.0, v, tilt, size, p_height, p_bottom)
				var p_r := BattlefieldMapDef.project_to_px(1.0, v, tilt, size, p_height, p_bottom)
				_selection_overlay.draw_line(p_l, p_r, major_col if r % 4 == 0 else minor_col, 1.0)

		var sel_rect := _get_selected_rect()
		if sel_rect.size.x > 1.0:
			_selection_overlay.draw_rect(sel_rect.grow(3.0), Color(1.0, 0.88, 0.20, 0.95), false, 3.0)
			for corner in [
				sel_rect.position,
				Vector2(sel_rect.end.x, sel_rect.position.y),
				Vector2(sel_rect.position.x, sel_rect.end.y),
				sel_rect.end,
			]:
				_selection_overlay.draw_circle(corner, 5.0, Color(1.0, 0.90, 0.25))

	func _get_selected_rect() -> Rect2:
		if draft == null:
			return Rect2()
		if selected_type == "ENEMY_SLOT" and selected_index >= 0 and selected_index < 5:
			return BattlefieldMapRenderer.compute_slot_rect(draft.enemy_slots[selected_index], draft, size)
		if selected_type == "PLAYER_SLOT" and selected_index >= 0 and selected_index < 5:
			return BattlefieldMapRenderer.compute_slot_rect(draft.player_slots[selected_index], draft, size)
		if selected_type == "DECOR" and selected_index >= 0 and selected_index < draft.decorations.size():
			return _decor_rect(draft.decorations[selected_index])
		return Rect2()

	func _decor_rect(dec: Dictionary) -> Rect2:
		var u := clampf(float(dec.get("x", 0.5)), 0.0, 1.0)
		var v := clampf(float(dec.get("y", 0.5)), 0.0, 1.0)
		var tilt := draft.perspective_tilt if draft != null else 0.0
		var p_height := draft.perspective_height if draft != null else 1.0
		var p_bottom := draft.perspective_bottom if draft != null else 1.0
		var eff_h := BattlefieldMapDef.effective_perspective_height(p_height, p_bottom)
		var p_scale := BattlefieldMapDef.perspective_scale(v, tilt)
		var center := BattlefieldMapDef.project_to_px(u, v, tilt, size, p_height, p_bottom)
		var dw := maxf(12.0, float(dec.get("w", 0.10)) * size.x * p_scale)
		var dh := maxf(12.0, float(dec.get("h", 0.12)) * size.y * eff_h * p_scale)
		return Rect2(Vector2(center.x - dw * 0.5, center.y - dh * 0.5), Vector2(dw, dh))

	func _gui_input(event: InputEvent) -> void:
		if draft == null or size.x <= 4.0 or size.y <= 4.0:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pick_at(event.position)
				if not selected_type.is_empty():
					_dragging = true
					var r := _get_selected_rect()
					_drag_offset = event.position - r.get_center()
			else:
				_dragging = false
		elif event is InputEventMouseMotion and _dragging:
			_drag_selected_to(event.position - _drag_offset)

	func _pick_at(pos: Vector2) -> void:
		var mode: int = int(mode_getter.call()) if mode_getter.is_valid() else 0

		# Mode 2: chỉ chọn Trang Trí; Mode 0: kiểm tra FRONT decor trước -> Slot -> BACK decor
		if mode == 2 or mode == 0:
			for i in range(draft.decorations.size() - 1, -1, -1):
				var dec := draft.decorations[i]
				if mode == 0 and str(dec.get("layer", "BACK")).to_upper() != "FRONT":
					continue
				if _decor_rect(dec).has_point(pos):
					selected_type = "DECOR"
					selected_index = i
					selection_changed.emit(selected_type, selected_index)
					_redraw_all()
					return

		if mode == 1 or mode == 0:
			for i in range(4, -1, -1):
				if BattlefieldMapRenderer.compute_slot_rect(draft.player_slots[i], draft, size).has_point(pos):
					selected_type = "PLAYER_SLOT"
					selected_index = i
					selection_changed.emit(selected_type, selected_index)
					_redraw_all()
					return
				if BattlefieldMapRenderer.compute_slot_rect(draft.enemy_slots[i], draft, size).has_point(pos):
					selected_type = "ENEMY_SLOT"
					selected_index = i
					selection_changed.emit(selected_type, selected_index)
					_redraw_all()
					return

		if mode == 0:
			for i in range(draft.decorations.size() - 1, -1, -1):
				if _decor_rect(draft.decorations[i]).has_point(pos):
					selected_type = "DECOR"
					selected_index = i
					selection_changed.emit(selected_type, selected_index)
					_redraw_all()
					return

		clear_selection()

	func _drag_selected_to(center_px: Vector2) -> void:
		var sx := clampf(center_px.x / size.x, 0.01, 0.99)
		var sy := clampf(center_px.y / size.y, 0.01, 0.99)
		# Nghịch đảo phép chiếu Homography: đổi tọa độ chuột trên màn hình về tọa độ mặt phẳng bản đồ (u, v)
		var board_uv := BattlefieldMapDef.unproject_normalized(sx, sy, draft.perspective_tilt, draft.perspective_height, draft.perspective_bottom)
		var nx := clampf(board_uv.x, 0.02, 0.98)
		var ny := clampf(board_uv.y, 0.02, 0.98)
		var do_snap: bool = bool(snap_checker.call()) if snap_checker.is_valid() else true
		if do_snap:
			var snapped := BattlefieldMapDef.snap_to_grid(nx, ny)
			nx = snapped.x
			ny = snapped.y

		var min_col_x := 4.0 / float(BattlefieldMapDef.GRID_COLS)
		var max_col_x := float(BattlefieldMapDef.GRID_COLS - 4) / float(BattlefieldMapDef.GRID_COLS)
		var e_min_y := 4.0 / float(BattlefieldMapDef.GRID_ROWS)
		var e_max_y := 14.0 / float(BattlefieldMapDef.GRID_ROWS)
		var p_min_y := 22.0 / float(BattlefieldMapDef.GRID_ROWS)
		var p_max_y := 32.0 / float(BattlefieldMapDef.GRID_ROWS)

		var do_mirror: bool = bool(mirror_checker.call()) if mirror_checker.is_valid() else false
		if selected_type == "ENEMY_SLOT" and selected_index >= 0 and selected_index < 5:
			nx = clampf(nx, min_col_x, max_col_x)
			ny = clampf(ny, e_min_y, e_max_y)
			draft.enemy_slots[selected_index]["x"] = nx
			draft.enemy_slots[selected_index]["y"] = ny
			if do_mirror:
				draft.player_slots[selected_index]["x"] = nx
				draft.player_slots[selected_index]["y"] = clampf(1.0 - ny, p_min_y, p_max_y)
			refresh_canvas()
			draft_modified.emit()
		elif selected_type == "PLAYER_SLOT" and selected_index >= 0 and selected_index < 5:
			nx = clampf(nx, min_col_x, max_col_x)
			ny = clampf(ny, p_min_y, p_max_y)
			draft.player_slots[selected_index]["x"] = nx
			draft.player_slots[selected_index]["y"] = ny
			if do_mirror:
				draft.enemy_slots[selected_index]["x"] = nx
				draft.enemy_slots[selected_index]["y"] = clampf(1.0 - ny, e_min_y, e_max_y)
			refresh_canvas()
			draft_modified.emit()
		elif selected_type == "DECOR" and selected_index >= 0 and selected_index < draft.decorations.size():
			draft.decorations[selected_index]["x"] = nx
			draft.decorations[selected_index]["y"] = ny
			refresh_canvas()
			draft_modified.emit()
