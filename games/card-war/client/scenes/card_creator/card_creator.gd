extends Control

## Công cụ Tạo Thẻ Bài Mới (Card Creator) — Tiếng Việt 100%.
## Cho phép nhập tên, loại thẻ, ảnh minh họa, thông số Quái vật / Phép,
## xem trước UI trực tiếp (Live Preview), lưu vào game, hoặc xuất ảnh PNG / JSON.

const CUSTOM_ART_DIR := "user://custom_art"

var _session: GameSession

# Form chung
var _code_edit: LineEdit
var _name_edit: LineEdit
var _type_opt: OptionButton
var _rarity_opt: OptionButton
var _art_path_edit: LineEdit
var _desc_edit: TextEdit
var _status_lbl: Label

# Nhóm Quái vật
var _creature_box: VBoxContainer
var _faction_opt: OptionButton
var _sprite_opt: OptionButton
var _hp_spin: SpinBox
var _atk_spin: SpinBox
var _def_spin: SpinBox
var _passive_opt: OptionButton
var _passive_name_edit: LineEdit
var _passive_desc_edit: LineEdit
var _skill_opt: OptionButton
var _skill_name_edit: LineEdit
var _skill_desc_edit: LineEdit
var _skill_cond_opt: OptionButton

# Nhóm Bài phép
var _spell_box: VBoxContainer
var _target_opt: OptionButton
var _power_spin: SpinBox
var _heal_spin: SpinBox
var _shield_spin: SpinBox
var _atk_buff_spin: SpinBox
var _draw_spin: SpinBox
var _status_type_opt: OptionButton
var _status_turns_spin: SpinBox
var _status_val_spin: SpinBox
var _pierce_chk: CheckBox

# Xem trước & Danh sách thẻ đã tạo
var _preview_holder: Control
var _preview_card: CardUI
var _saved_list_box: VBoxContainer
var _file_dialog: FileDialog
var _export_png_dialog: FileDialog

const FACTIONS := ["NGÔ", "LỬA", "ĐẦM LẦY", "ĐỒNG BẰNG"]
const RARITIES := ["THƯỜNG", "HIẾM", "SỬ THI"]
const SPRITE_KEYS := [
	{"code": "corn_knight", "label": "Hiệp Sĩ Bắp"},
	{"code": "flame_imp", "label": "Tiểu Quỷ Lửa"},
	{"code": "swamp_toad", "label": "Ếch Đầm Lầy"},
	{"code": "plains_pup", "label": "Cún Cỏ Ba Lá"},
	{"code": "flame_drake", "label": "Hỏa Long"},
]
const PASSIVES := [
	{"code": "TOUGH_HUSK", "name": "Vỏ Giáp Cứng", "desc": "Khi đặt xuống nhận 8 Giáp và kháng Thiêu Đốt."},
	{"code": "BLAZING_AURA", "name": "Hào Quang Lửa", "desc": "Khi đặt xuống tăng +2 ATK và kháng Độc."},
	{"code": "VENOM_SKIN", "name": "Da Độc", "desc": "Kháng Độc; kẻ đánh trực diện bị Trúng Độc (3 ST, 2 lượt)."},
	{"code": "PACK_SPIRIT", "name": "Tinh Thần Bầy Đàn", "desc": "Hồi 4 HP và +2 ATK cho đồng minh Land bên cạnh."},
	{"code": "PYRO_SCALE", "name": "Vảy Rồng Lửa", "desc": "Tăng +3 ATK, +2 DEF và miễn nhiễm mọi hiệu ứng."},
]
const SKILLS := [
	{"code": "SHIELD_BASH", "name": "Khiên Húc", "desc": "Chuyển Giáp thành +4 ATK trong lượt.", "cond": "HAS_SHIELD"},
	{"code": "EMBER_SPARK", "name": "Tia Lửa Đốt", "desc": "Gây Thiêu Đốt (4/lượt, 2 lượt) lên địch đối diện.", "cond": "NEED_OPPOSITE_ENEMY"},
	{"code": "TOXIC_SPIT", "name": "Phun Độc", "desc": "Gây 6 ST xuyên giáp & Độc lên địch đối diện.", "cond": "LOW_HP_70"},
	{"code": "HOWL_HEAL", "name": "Tiếng Hú Hồi Phục", "desc": "Hồi 6 HP cho toàn bộ đồng minh.", "cond": "NEED_ALLY"},
	{"code": "DRAGON_ROAR", "name": "Long Hống", "desc": "+5 ATK vĩnh viễn và gây 6 ST toàn bộ địch.", "cond": "ONCE_PER_MATCH"},
]
const SKILL_CONDS := [
	{"code": "ALWAYS", "label": "Luôn kích hoạt được"},
	{"code": "HAS_SHIELD", "label": "Cần có ít nhất 1 Giáp"},
	{"code": "LOW_HP_70", "label": "Khi HP dưới 70%"},
	{"code": "NEED_ALLY", "label": "Cần có đồng minh khác trên sân"},
	{"code": "NEED_OPPOSITE_ENEMY", "label": "Cần có quái địch đối diện"},
	{"code": "ONCE_PER_MATCH", "label": "Chỉ dùng 1 lần mỗi trận"},
]
const SPELL_TARGETS := [
	{"code": "SINGLE_ENEMY", "label": "1 Quái Địch"},
	{"code": "ALL_ENEMIES", "label": "Tất Cả Quái Địch"},
	{"code": "SINGLE_ALLY", "label": "1 Đồng Minh"},
	{"code": "ALL_ALLIES", "label": "Tất Cả Đồng Minh"},
	{"code": "NONE", "label": "Tức Thì (Không cần mục tiêu)"},
]


func _ready() -> void:
	_session = GameSession.get_or_create()
	_build_ui()
	_on_type_changed(0)
	_refresh_preview()
	_refresh_saved_list()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.11, 0.19, 1.0)
	add_child(bg)

	var root := VBoxContainer.new()
	root.position = Vector2(20, 14)
	root.size = Vector2(1240, 692)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# Thanh tiêu đề
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	root.add_child(top_bar)

	var back_btn := Button.new()
	back_btn.text = "← Quay Lại Menu"
	back_btn.custom_minimum_size = Vector2(150, 38)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	top_bar.add_child(back_btn)

	var title := Label.new()
	title.text = "CÔNG CỤ TẠO THẺ BÀI MỚI (CARD CREATOR)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	top_bar.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.60))
	top_bar.add_child(_status_lbl)

	# Thân chính chia 2 cột
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)

	# CỘT TRÁI: Form nhập liệu
	var form_scroll := ScrollContainer.new()
	form_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_scroll.size_flags_stretch_ratio = 1.45
	body.add_child(form_scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)
	form_scroll.add_child(form)

	_code_edit = _add_line_row(form, "Mã thẻ (duy nhất):", "custom_card_01")
	_name_edit = _add_line_row(form, "Tên thẻ hiển thị:", "Chiến Binh Bắp Vàng")

	# Loại thẻ & Độ hiếm
	var row_type := HBoxContainer.new()
	row_type.add_theme_constant_override("separation", 10)
	form.add_child(row_type)
	var lbl_t := Label.new()
	lbl_t.text = "Loại thẻ:"
	lbl_t.custom_minimum_size = Vector2(150, 0)
	row_type.add_child(lbl_t)

	_type_opt = OptionButton.new()
	_type_opt.add_item("Quái Vật (CREATURE)")
	_type_opt.add_item("Bài Phép (SPELL)")
	_type_opt.custom_minimum_size = Vector2(210, 32)
	_type_opt.item_selected.connect(_on_type_changed)
	row_type.add_child(_type_opt)

	var lbl_r := Label.new()
	lbl_r.text = "Độ hiếm:"
	row_type.add_child(lbl_r)
	_rarity_opt = OptionButton.new()
	for r in RARITIES:
		_rarity_opt.add_item(r)
	_rarity_opt.item_selected.connect(func(_i): _refresh_preview())
	row_type.add_child(_rarity_opt)

	# Chọn ảnh minh họa
	var row_art := HBoxContainer.new()
	row_art.add_theme_constant_override("separation", 8)
	form.add_child(row_art)
	var lbl_art := Label.new()
	lbl_art.text = "Ảnh minh họa:"
	lbl_art.custom_minimum_size = Vector2(150, 0)
	row_art.add_child(lbl_art)
	_art_path_edit = LineEdit.new()
	_art_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art_path_edit.placeholder_text = "Chọn ảnh PNG / JPG / WebP từ máy..."
	_art_path_edit.text_changed.connect(func(_t): _refresh_preview())
	row_art.add_child(_art_path_edit)

	var pick_art_btn := Button.new()
	pick_art_btn.text = "Chọn Ảnh..."
	pick_art_btn.pressed.connect(func(): _file_dialog.popup_centered_ratio(0.65))
	row_art.add_child(pick_art_btn)

	var clear_art_btn := Button.new()
	clear_art_btn.text = "Xóa Ảnh"
	clear_art_btn.pressed.connect(func(): _art_path_edit.text = ""; _refresh_preview())
	row_art.add_child(clear_art_btn)

	# Nhóm thông số Quái Vật
	_creature_box = VBoxContainer.new()
	_creature_box.add_theme_constant_override("separation", 8)
	form.add_child(_creature_box)
	_build_creature_fields(_creature_box)

	# Nhóm thông số Bài Phép
	_spell_box = VBoxContainer.new()
	_spell_box.add_theme_constant_override("separation", 8)
	form.add_child(_spell_box)
	_build_spell_fields(_spell_box)

	# Mô tả thẻ
	var row_desc := HBoxContainer.new()
	row_desc.add_theme_constant_override("separation", 10)
	form.add_child(row_desc)
	var lbl_d := Label.new()
	lbl_d.text = "Mô tả trên thẻ:"
	lbl_d.custom_minimum_size = Vector2(150, 0)
	row_desc.add_child(lbl_d)
	_desc_edit = TextEdit.new()
	_desc_edit.custom_minimum_size = Vector2(0, 64)
	_desc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_edit.text_changed.connect(_refresh_preview)
	row_desc.add_child(_desc_edit)

	var auto_desc_btn := Button.new()
	auto_desc_btn.text = "Tự Gợi Ý\nMô Tả"
	auto_desc_btn.custom_minimum_size = Vector2(90, 64)
	auto_desc_btn.pressed.connect(_auto_fill_description)
	row_desc.add_child(auto_desc_btn)

	# CỘT PHẢI: Live Preview + Nút Lưu / Xuất + Danh sách thẻ tự tạo
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 12)
	body.add_child(right_col)

	var pv_title := Label.new()
	pv_title.text = "XEM TRƯỚC UI THẺ BÀI"
	pv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv_title.add_theme_font_size_override("font_size", 16)
	pv_title.add_theme_color_override("font_color", Color(0.45, 0.86, 1.0))
	right_col.add_child(pv_title)

	var pv_panel := PanelContainer.new()
	pv_panel.custom_minimum_size = Vector2(0, 326)
	var pv_st := StyleBoxFlat.new()
	pv_st.bg_color = Color(0.11, 0.14, 0.22, 1.0)
	pv_st.border_width_left = 2
	pv_st.border_width_top = 2
	pv_st.border_width_right = 2
	pv_st.border_width_bottom = 2
	pv_st.border_color = Color(0.30, 0.40, 0.62)
	pv_st.corner_radius_top_left = 12
	pv_st.corner_radius_top_right = 12
	pv_st.corner_radius_bottom_left = 12
	pv_st.corner_radius_bottom_right = 12
	pv_panel.add_theme_stylebox_override("panel", pv_st)
	right_col.add_child(pv_panel)

	var pv_center := CenterContainer.new()
	pv_panel.add_child(pv_center)
	_preview_holder = Control.new()
	_preview_holder.custom_minimum_size = Vector2(214, 304)
	pv_center.add_child(_preview_holder)

	# Hàng nút Lưu / Xuất
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	right_col.add_child(btn_row)

	var save_btn := Button.new()
	save_btn.text = "Lưu Thẻ Vào Game"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size = Vector2(0, 42)
	save_btn.pressed.connect(_on_save_card_pressed)
	btn_row.add_child(save_btn)

	var export_png_btn := Button.new()
	export_png_btn.text = "Xuất Ảnh PNG"
	export_png_btn.custom_minimum_size = Vector2(126, 42)
	export_png_btn.pressed.connect(func(): _export_png_dialog.popup_centered_ratio(0.60))
	btn_row.add_child(export_png_btn)

	var copy_json_btn := Button.new()
	copy_json_btn.text = "Chép JSON"
	copy_json_btn.custom_minimum_size = Vector2(104, 42)
	copy_json_btn.pressed.connect(_on_copy_json_pressed)
	btn_row.add_child(copy_json_btn)

	var saved_title := Label.new()
	saved_title.text = "Thẻ Tự Tạo Đã Lưu:"
	saved_title.add_theme_font_size_override("font_size", 15)
	right_col.add_child(saved_title)

	var saved_scroll := ScrollContainer.new()
	saved_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(saved_scroll)

	_saved_list_box = VBoxContainer.new()
	_saved_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saved_list_box.add_theme_constant_override("separation", 6)
	saved_scroll.add_child(_saved_list_box)

	# FileDialog chọn ảnh
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Hình ảnh"])
	_file_dialog.file_selected.connect(_on_art_file_selected)
	add_child(_file_dialog)

	# FileDialog xuất PNG
	_export_png_dialog = FileDialog.new()
	_export_png_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_png_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_png_dialog.filters = PackedStringArray(["*.png ; Ảnh PNG"])
	_export_png_dialog.file_selected.connect(_on_export_png_selected)
	add_child(_export_png_dialog)


func _build_creature_fields(parent: VBoxContainer) -> void:
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	parent.add_child(r1)
	var l1 := Label.new()
	l1.text = "Hệ & Hình dáng:"
	l1.custom_minimum_size = Vector2(150, 0)
	r1.add_child(l1)

	_faction_opt = OptionButton.new()
	for f in FACTIONS:
		_faction_opt.add_item(f)
	_faction_opt.item_selected.connect(func(_i): _refresh_preview())
	r1.add_child(_faction_opt)

	_sprite_opt = OptionButton.new()
	for s in SPRITE_KEYS:
		_sprite_opt.add_item(str(s["label"]))
	_sprite_opt.item_selected.connect(func(_i): _refresh_preview())
	r1.add_child(_sprite_opt)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	parent.add_child(r2)
	var l2 := Label.new()
	l2.text = "Chỉ số (HP/ATK/DEF):"
	l2.custom_minimum_size = Vector2(150, 0)
	r2.add_child(l2)
	_hp_spin = _add_spin(r2, 10, 120, 40)
	_atk_spin = _add_spin(r2, 1, 40, 10)
	_def_spin = _add_spin(r2, 0, 15, 2)

	# Nội tại
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 8)
	parent.add_child(r3)
	var l3 := Label.new()
	l3.text = "Nội tại (Thụ động):"
	l3.custom_minimum_size = Vector2(150, 0)
	r3.add_child(l3)
	_passive_opt = OptionButton.new()
	for p in PASSIVES:
		_passive_opt.add_item(str(p["name"]))
	_passive_opt.item_selected.connect(_on_passive_preset_selected)
	r3.add_child(_passive_opt)

	_passive_name_edit = _add_line_row(parent, "Tên Nội tại:", PASSIVES[0]["name"])
	_passive_desc_edit = _add_line_row(parent, "Mô tả Nội tại:", PASSIVES[0]["desc"])

	# Kĩ năng đặc biệt
	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 8)
	parent.add_child(r4)
	var l4 := Label.new()
	l4.text = "Kĩ năng đặc biệt:"
	l4.custom_minimum_size = Vector2(150, 0)
	r4.add_child(l4)
	_skill_opt = OptionButton.new()
	for sk in SKILLS:
		_skill_opt.add_item(str(sk["name"]))
	_skill_opt.item_selected.connect(_on_skill_preset_selected)
	r4.add_child(_skill_opt)

	_skill_cond_opt = OptionButton.new()
	for sc in SKILL_CONDS:
		_skill_cond_opt.add_item(str(sc["label"]))
	_skill_cond_opt.item_selected.connect(func(_i): _refresh_preview())
	r4.add_child(_skill_cond_opt)

	_skill_name_edit = _add_line_row(parent, "Tên Kĩ năng:", SKILLS[0]["name"])
	_skill_desc_edit = _add_line_row(parent, "Mô tả Kĩ năng:", SKILLS[0]["desc"])


func _build_spell_fields(parent: VBoxContainer) -> void:
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	parent.add_child(r1)
	var l1 := Label.new()
	l1.text = "Mục tiêu phép:"
	l1.custom_minimum_size = Vector2(150, 0)
	r1.add_child(l1)
	_target_opt = OptionButton.new()
	for t in SPELL_TARGETS:
		_target_opt.add_item(str(t["label"]))
	_target_opt.item_selected.connect(func(_i): _refresh_preview())
	r1.add_child(_target_opt)

	_pierce_chk = CheckBox.new()
	_pierce_chk.text = "Xuyên Giáp"
	_pierce_chk.toggled.connect(func(_b): _refresh_preview())
	r1.add_child(_pierce_chk)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	parent.add_child(r2)
	var l2 := Label.new()
	l2.text = "Sát thương / Hồi / Giáp:"
	l2.custom_minimum_size = Vector2(150, 0)
	r2.add_child(l2)
	_power_spin = _add_spin(r2, 0, 60, 10)
	_heal_spin = _add_spin(r2, 0, 50, 0)
	_shield_spin = _add_spin(r2, 0, 50, 0)

	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 8)
	parent.add_child(r3)
	var l3 := Label.new()
	l3.text = "+ATK / Rút bài:"
	l3.custom_minimum_size = Vector2(150, 0)
	r3.add_child(l3)
	_atk_buff_spin = _add_spin(r3, 0, 20, 0)
	_draw_spin = _add_spin(r3, 0, 5, 0)

	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 8)
	parent.add_child(r4)
	var l4 := Label.new()
	l4.text = "Hiệu ứng (Lượt / ST):"
	l4.custom_minimum_size = Vector2(150, 0)
	r4.add_child(l4)
	_status_type_opt = OptionButton.new()
	_status_type_opt.add_item("Không")
	_status_type_opt.add_item("THIÊU ĐỐT (BURN)")
	_status_type_opt.add_item("TRÚNG ĐỘC (POISON)")
	_status_type_opt.item_selected.connect(func(_i): _refresh_preview())
	r4.add_child(_status_type_opt)
	_status_turns_spin = _add_spin(r4, 1, 5, 2)
	_status_val_spin = _add_spin(r4, 1, 15, 4)


func _add_line_row(parent: VBoxContainer, label_text: String, default_val: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(150, 0)
	row.add_child(lbl)
	var edit := LineEdit.new()
	edit.text = default_val
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(func(_t): _refresh_preview())
	row.add_child(edit)
	return edit


func _add_spin(parent: Control, min_v: int, max_v: int, val: int) -> SpinBox:
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.value = val
	sb.custom_minimum_size = Vector2(82, 30)
	sb.value_changed.connect(func(_v): _refresh_preview())
	parent.add_child(sb)
	return sb


func _on_type_changed(idx: int) -> void:
	var is_creature := idx == 0
	_creature_box.visible = is_creature
	_spell_box.visible = not is_creature
	_auto_fill_description()
	_refresh_preview()


func _on_passive_preset_selected(idx: int) -> void:
	var p: Dictionary = PASSIVES[idx]
	_passive_name_edit.text = str(p["name"])
	_passive_desc_edit.text = str(p["desc"])
	_refresh_preview()


func _on_skill_preset_selected(idx: int) -> void:
	var sk: Dictionary = SKILLS[idx]
	_skill_name_edit.text = str(sk["name"])
	_skill_desc_edit.text = str(sk["desc"])
	for i in range(SKILL_CONDS.size()):
		if str(SKILL_CONDS[i]["code"]) == str(sk["cond"]):
			_skill_cond_opt.select(i)
			break
	_refresh_preview()


func _auto_fill_description() -> void:
	if _type_opt.selected == 0:
		_desc_edit.text = "Đặt lên Land trống. Nội tại [%s]: %s" % [_passive_name_edit.text, _passive_desc_edit.text]
	else:
		var parts: PackedStringArray = PackedStringArray()
		if int(_power_spin.value) > 0:
			parts.append("Gây %d ST%s" % [int(_power_spin.value), " xuyên giáp" if _pierce_chk.button_pressed else ""])
		if int(_heal_spin.value) > 0:
			parts.append("Hồi %d HP" % int(_heal_spin.value))
		if int(_shield_spin.value) > 0:
			parts.append("+%d Giáp" % int(_shield_spin.value))
		if int(_atk_buff_spin.value) > 0:
			parts.append("+%d ATK" % int(_atk_buff_spin.value))
		if int(_draw_spin.value) > 0:
			parts.append("Rút %d lá" % int(_draw_spin.value))
		if _status_type_opt.selected == 1:
			parts.append("Thiêu Đốt (%d/lượt, %d lượt)" % [int(_status_val_spin.value), int(_status_turns_spin.value)])
		elif _status_type_opt.selected == 2:
			parts.append("Trúng Độc (%d/lượt, %d lượt)" % [int(_status_val_spin.value), int(_status_turns_spin.value)])
		_desc_edit.text = ", ".join(parts) + "." if not parts.is_empty() else "Lá bài phép tùy chỉnh."
	_refresh_preview()


func _on_art_file_selected(src_path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CUSTOM_ART_DIR))
	var ext := src_path.get_extension().to_lower()
	var safe_code := _code_edit.text.strip_edges().to_lower().replace(" ", "_")
	if safe_code.is_empty():
		safe_code = "art_%d" % Time.get_unix_time_from_system()
	var dest_virtual := "%s/%s.%s" % [CUSTOM_ART_DIR, safe_code, ext]
	var dest_abs := ProjectSettings.globalize_path(dest_virtual)
	var bytes := FileAccess.get_file_as_bytes(src_path)
	if not bytes.is_empty():
		var f := FileAccess.open(dest_abs, FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()
			_art_path_edit.text = dest_virtual
			_status_lbl.text = "Đã nạp ảnh: %s" % src_path.get_file()
			_refresh_preview()
			return
	_art_path_edit.text = src_path
	_refresh_preview()


func _build_entry_dict() -> Dictionary:
	var code := _code_edit.text.strip_edges().to_lower().replace(" ", "_")
	if code.is_empty():
		code = "custom_%d" % Time.get_unix_time_from_system()
	var display_name := _name_edit.text.strip_edges()
	if display_name.is_empty():
		display_name = "Thẻ Mới"
	var rarity: String = str(RARITIES[_rarity_opt.selected])
	var art_path := _art_path_edit.text.strip_edges()
	var desc := _desc_edit.text.strip_edges()

	if _type_opt.selected == 0:
		var creature_code := code + "_unit"
		var passive_code := str(PASSIVES[_passive_opt.selected]["code"])
		var skill_code := str(SKILLS[_skill_opt.selected]["code"])
		var skill_cond := str(SKILL_CONDS[_skill_cond_opt.selected]["code"])
		var sprite_key := str(SPRITE_KEYS[_sprite_opt.selected]["code"])
		return {
			"creature": {
				"code": creature_code,
				"name": display_name,
				"faction": FACTIONS[_faction_opt.selected],
				"baseHp": int(_hp_spin.value),
				"baseAtk": int(_atk_spin.value),
				"baseDef": int(_def_spin.value),
				"rarity": rarity,
				"spriteKey": sprite_key,
				"passiveCode": passive_code,
				"passiveName": _passive_name_edit.text.strip_edges(),
				"passiveDescription": _passive_desc_edit.text.strip_edges(),
				"skillCode": skill_code,
				"skillName": _skill_name_edit.text.strip_edges(),
				"skillDescription": _skill_desc_edit.text.strip_edges(),
				"skillCondition": skill_cond,
			},
			"card": {
				"code": code,
				"name": display_name,
				"cardType": "CREATURE",
				"creatureCode": creature_code,
				"power": int(_atk_spin.value),
				"rarity": rarity,
				"artworkKey": code,
				"artworkPath": art_path,
				"description": desc,
				"effect": {"target": "EMPTY_LAND"},
			},
		}
	else:
		var eff: Dictionary = {"target": str(SPELL_TARGETS[_target_opt.selected]["code"])}
		if int(_heal_spin.value) > 0:
			eff["heal"] = int(_heal_spin.value)
		if int(_shield_spin.value) > 0:
			eff["shield"] = int(_shield_spin.value)
		if int(_atk_buff_spin.value) > 0:
			eff["atk_buff"] = int(_atk_buff_spin.value)
		if int(_draw_spin.value) > 0:
			eff["draw"] = int(_draw_spin.value)
		if _pierce_chk.button_pressed:
			eff["armor_pierce"] = true
		if _status_type_opt.selected == 1:
			eff["status"] = "BURN"
			eff["status_turns"] = int(_status_turns_spin.value)
			eff["status_value"] = int(_status_val_spin.value)
		elif _status_type_opt.selected == 2:
			eff["status"] = "POISON"
			eff["status_turns"] = int(_status_turns_spin.value)
			eff["status_value"] = int(_status_val_spin.value)

		return {
			"card": {
				"code": code,
				"name": display_name,
				"cardType": "SPELL",
				"power": int(_power_spin.value),
				"rarity": rarity,
				"artworkKey": code,
				"artworkPath": art_path,
				"description": desc,
				"effect": eff,
			},
		}


func _refresh_preview() -> void:
	if _preview_holder == null:
		return
	for ch in _preview_holder.get_children():
		ch.queue_free()

	var entry := _build_entry_dict()
	var temp_cat := CatalogData.new()
	temp_cat.register_custom_entry(entry)
	var card_def := CardDef.from_dict(entry["card"])

	_preview_card = CardUI.new()
	_preview_holder.add_child(_preview_card)
	_preview_card.setup(0, card_def, true, false, temp_cat)
	_preview_card.pivot_offset = Vector2.ZERO
	_preview_card.scale = Vector2(1.55, 1.55)


func _on_save_card_pressed() -> void:
	var entry := _build_entry_dict()
	var card_code := str(entry["card"]["code"])
	if _session.catalog.save_custom_entry(entry):
		_session.owned_cards[card_code] = 3
		if entry.has("creature"):
			var c_code := str(entry["creature"]["code"])
			if not _session.owned_creatures.has(c_code):
				_session.owned_creatures.append(c_code)
		_status_lbl.text = "Đã lưu thẻ [%s] vào Bộ Sưu Tập & Xây Bộ Bài!" % str(entry["card"]["name"])
		_refresh_saved_list()
	else:
		_status_lbl.text = "Lỗi: không thể lưu file custom_cards.json!"


func _on_copy_json_pressed() -> void:
	var json_str := JSON.stringify(_build_entry_dict(), "\t")
	DisplayServer.clipboard_set(json_str)
	_status_lbl.text = "Đã sao chép JSON của thẻ vào Clipboard!"


func _on_export_png_selected(dest_path: String) -> void:
	var final_path := dest_path if dest_path.to_lower().ends_with(".png") else dest_path + ".png"
	var vp := SubViewport.new()
	vp.size = Vector2i(276, 392)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)

	var entry := _build_entry_dict()
	var temp_cat := CatalogData.new()
	temp_cat.register_custom_entry(entry)
	var card_def := CardDef.from_dict(entry["card"])

	var shot_card := CardUI.new()
	vp.add_child(shot_card)
	shot_card.setup(0, card_def, true, false, temp_cat)
	shot_card.pivot_offset = Vector2.ZERO
	shot_card.scale = Vector2(2.0, 2.0)

	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(final_path)
		_status_lbl.text = "Đã xuất ảnh thẻ PNG: %s" % final_path.get_file()
	vp.queue_free()


func _refresh_saved_list() -> void:
	for ch in _saved_list_box.get_children():
		ch.queue_free()
	if _session.catalog.custom_entries.is_empty():
		var lbl := Label.new()
		lbl.text = "Chưa có thẻ tự tạo nào. Hãy nhập thông số và bấm 'Lưu Thẻ Vào Game'."
		lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80))
		_saved_list_box.add_child(lbl)
		return

	for entry in _session.catalog.custom_entries:
		var c: Dictionary = entry.get("card", {})
		var c_code := str(c.get("code", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_saved_list_box.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "[%s] %s (%s)" % [
			"QUÁI" if str(c.get("cardType", "")) == "CREATURE" else "PHÉP",
			str(c.get("name", c_code)),
			c_code
		]
		row.add_child(lbl)

		var del_btn := Button.new()
		del_btn.text = "Xóa"
		del_btn.pressed.connect(func():
			_session.catalog.delete_custom_entry(c_code)
			_session.owned_cards.erase(c_code)
			_refresh_saved_list()
			_status_lbl.text = "Đã xóa thẻ %s" % c_code
		)
		row.add_child(del_btn)
