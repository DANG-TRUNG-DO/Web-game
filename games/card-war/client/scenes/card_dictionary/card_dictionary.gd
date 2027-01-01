class_name CardDictionary
extends Control

## Trang Từ Điển Thẻ Bài (Card Dictionary / Compendium):
## - Hiển thị TẤT CẢ các loại thẻ (Quái Vật & Bài Phép, cả khởi tạo lẫn tự tạo) dưới dạng CardUI trực quan.
## - Hỗ trợ tìm kiếm theo tên/kĩ năng, lọc theo Loại thẻ, Thuộc tính và Độ hiếm (1★..5★).
## - Bấm vào bất kì thẻ nào để xem phóng to CardUI / Model 2D và chuyển nhanh sang chỉnh sửa thẻ.

@export var embedded_in_tab: bool = false

var _session: GameSession
var _selected_card_code: String = ""
var _detail_mode: String = "CARD" # "CARD" | "MODEL"
var _prefer_2d_model: bool = false

var _count_lbl: Label
var _search_edit: LineEdit
var _type_filter_opt: OptionButton
var _attr_filter_opt: OptionButton
var _rarity_filter_opt: OptionButton

var _cards_flow: HFlowContainer
var _detail_preview_holder: Control
var _detail_info_rtl: RichTextLabel
var _detail_edit_btn: Button
var _detail_mode_card_btn: Button
var _detail_mode_model_btn: Button

const ATTR_FILTERS := [
	{"code": "ALL", "label": "Mọi Thuộc Tính"},
	{"code": "NGÔ", "label": "Hệ Ngô"},
	{"code": "LỬA", "label": "Hệ Lửa"},
	{"code": "ĐẦM LẦY", "label": "Hệ Đầm Lầy"},
	{"code": "ĐỒNG BẰNG", "label": "Hệ Đồng Bằng"},
	{"code": "NƯỚC", "label": "Hệ Nước"},
	{"code": "KẸO", "label": "Hệ Kẹo"},
	{"code": "SPELL", "label": "Phép Thuật"},
]

const RARITY_FILTERS := [
	{"stars": 0, "label": "Mọi Độ Hiếm"},
	{"stars": 1, "label": "1★ Thường"},
	{"stars": 2, "label": "2★ Hiếm"},
	{"stars": 3, "label": "3★ Sử Thi"},
	{"stars": 4, "label": "4★ Huyền Thoại"},
	{"stars": 5, "label": "5★ Thần Thoại"},
]


func _ready() -> void:
	_session = GameSession.get_or_create()
	var all_codes := _session.catalog.get_all_card_codes()
	if not all_codes.is_empty():
		_selected_card_code = all_codes[0]
	_build_ui()
	refresh_dictionary()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	theme = CartoonUITheme.get_theme()

	var container_parent: Control = self
	if not embedded_in_tab:
		add_child(CartoonUITheme.create_paper_backdrop())

		var margin := MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 18)
		margin.add_theme_constant_override("margin_right", 18)
		margin.add_theme_constant_override("margin_top", 12)
		margin.add_theme_constant_override("margin_bottom", 12)
		add_child(margin)
		container_parent = margin

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	container_parent.add_child(root)

	# 1. Thanh tiêu đề (khi mở dạng Page độc lập)
	if not embedded_in_tab:
		var top_panel := PanelContainer.new()
		top_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(16, 10))
		root.add_child(top_panel)

		var top_bar := HBoxContainer.new()
		top_bar.add_theme_constant_override("separation", 12)
		top_panel.add_child(top_bar)

		var back_btn := Button.new()
		back_btn.text = "Quay Lại Menu"
		back_btn.custom_minimum_size = Vector2(156, 38)
		CartoonUITheme.style_button(back_btn, "paper", "back", 17)
		back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
		top_bar.add_child(back_btn)

		var banner := CartoonUITheme.create_ribbon_banner("TỪ ĐIỂN THẺ BÀI", Vector2(260, 46), 16)
		top_bar.add_child(banner)

		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_bar.add_child(spacer)

		var create_btn := Button.new()
		create_btn.text = "Tạo & Sửa Thẻ"
		create_btn.custom_minimum_size = Vector2(152, 38)
		create_btn.visible = _session.is_admin()
		CartoonUITheme.style_button(create_btn, "sun", "plus", 17)
		create_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/card_creator/card_creator.tscn"))
		top_bar.add_child(create_btn)

	# 2. Thanh tìm kiếm & bộ lọc
	var filter_panel := PanelContainer.new()
	filter_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 12, 8))
	root.add_child(filter_panel)

	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 10)
	filter_panel.add_child(filter_bar)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Tìm kiếm tên thẻ, nội tại, kĩ năng..."
	_search_edit.custom_minimum_size = Vector2(240, 36)
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(_t): refresh_dictionary())
	filter_bar.add_child(_search_edit)

	_type_filter_opt = OptionButton.new()
	_type_filter_opt.add_item("Tất Cả Loại")
	_type_filter_opt.add_item("Quái Vật")
	_type_filter_opt.add_item("Bài Phép")
	_type_filter_opt.custom_minimum_size = Vector2(130, 36)
	_type_filter_opt.item_selected.connect(func(_i): refresh_dictionary())
	filter_bar.add_child(_type_filter_opt)

	_attr_filter_opt = OptionButton.new()
	for af in ATTR_FILTERS:
		_attr_filter_opt.add_item(str(af["label"]))
	_attr_filter_opt.custom_minimum_size = Vector2(146, 36)
	_attr_filter_opt.item_selected.connect(func(_i): refresh_dictionary())
	filter_bar.add_child(_attr_filter_opt)

	_rarity_filter_opt = OptionButton.new()
	for rf in RARITY_FILTERS:
		_rarity_filter_opt.add_item(str(rf["label"]))
	_rarity_filter_opt.custom_minimum_size = Vector2(146, 36)
	_rarity_filter_opt.item_selected.connect(func(_i): refresh_dictionary())
	filter_bar.add_child(_rarity_filter_opt)

	_count_lbl = Label.new()
	_count_lbl.add_theme_font_size_override("font_size", 13)
	_count_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	filter_bar.add_child(_count_lbl)

	# 3. Thân chính: Trái = Lưới CardUI toàn bộ thẻ; Phải = Khung sổ tay chi tiết & nút Sửa Thẻ
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	var gallery_panel := PanelContainer.new()
	gallery_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery_panel.size_flags_stretch_ratio = 2.35
	gallery_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(14, 12, Color(0.995, 0.99, 0.97, 1.0)))
	body.add_child(gallery_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery_panel.add_child(scroll)

	_cards_flow = HFlowContainer.new()
	_cards_flow.name = "CardsFlow"
	_cards_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_flow.add_theme_constant_override("h_separation", 14)
	_cards_flow.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_cards_flow)

	# Cột phải: Chi tiết thẻ đang chọn kiểu sổ tay notebook.png
	var detail_panel := PanelContainer.new()
	detail_panel.custom_minimum_size = Vector2(344, 0)
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_notebook_panel_style(34, 14, 14))
	body.add_child(detail_panel)

	var detail_vbox := VBoxContainer.new()
	detail_vbox.add_theme_constant_override("separation", 8)
	detail_panel.add_child(detail_vbox)

	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 8)
	detail_vbox.add_child(mode_row)

	_detail_mode_card_btn = Button.new()
	_detail_mode_card_btn.text = "Mặt Thẻ Bài"
	CartoonUITheme.style_button(_detail_mode_card_btn, "sun")
	_detail_mode_card_btn.pressed.connect(func():
		_detail_mode = "CARD"
		_refresh_detail_panel()
	)
	mode_row.add_child(_detail_mode_card_btn)

	_detail_mode_model_btn = Button.new()
	_detail_mode_model_btn.text = "Model Trên Sân"
	CartoonUITheme.style_button(_detail_mode_model_btn, "paper")
	_detail_mode_model_btn.pressed.connect(func():
		_detail_mode = "MODEL"
		_refresh_detail_panel()
	)
	mode_row.add_child(_detail_mode_model_btn)

	var pv_center := CenterContainer.new()
	pv_center.custom_minimum_size = Vector2(0, 286)
	detail_vbox.add_child(pv_center)

	_detail_preview_holder = Control.new()
	_detail_preview_holder.custom_minimum_size = Vector2(288, 282)
	pv_center.add_child(_detail_preview_holder)

	_detail_info_rtl = RichTextLabel.new()
	_detail_info_rtl.bbcode_enabled = true
	_detail_info_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_info_rtl.add_theme_font_size_override("normal_font_size", 13)
	_detail_info_rtl.add_theme_font_size_override("bold_font_size", 13)
	_detail_info_rtl.add_theme_color_override("default_color", CartoonUITheme.INK_DARK)
	detail_vbox.add_child(_detail_info_rtl)

	_detail_edit_btn = Button.new()
	_detail_edit_btn.text = "Chỉnh Sửa Thẻ Này"
	_detail_edit_btn.custom_minimum_size = Vector2(0, 42)
	_detail_edit_btn.visible = _session.is_admin()
	CartoonUITheme.style_button(_detail_edit_btn, "sun", "settings", 17)
	_detail_edit_btn.pressed.connect(_on_edit_selected_card_pressed)
	detail_vbox.add_child(_detail_edit_btn)


func refresh_dictionary() -> void:
	if _cards_flow == null:
		return
	for ch in _cards_flow.get_children():
		ch.queue_free()

	var all_codes := _session.catalog.get_all_card_codes()
	var query := _search_edit.text.strip_edges().to_lower() if _search_edit != null else ""
	var type_sel := _type_filter_opt.selected if _type_filter_opt != null else 0
	var attr_code := str(ATTR_FILTERS[_attr_filter_opt.selected]["code"]) if _attr_filter_opt != null else "ALL"
	var rarity_stars := int(RARITY_FILTERS[_rarity_filter_opt.selected]["stars"]) if _rarity_filter_opt != null else 0

	var matched_codes: Array[String] = []
	var total_creatures := 0
	var total_spells := 0

	for code in all_codes:
		var card := _session.catalog.get_card(code)
		if card == null:
			continue
		if card.is_creature_card():
			total_creatures += 1
		else:
			total_spells += 1

		if not _matches_filters(card, query, type_sel, attr_code, rarity_stars):
			continue
		matched_codes.append(code)

	if (_selected_card_code.is_empty() or not matched_codes.has(_selected_card_code)) and not matched_codes.is_empty():
		_selected_card_code = matched_codes[0]

	_count_lbl.text = "Hiển thị %d / %d thẻ (%d Quái • %d Phép)" % [
		matched_codes.size(), all_codes.size(), total_creatures, total_spells,
	]

	const SLOT_SCALE := 1.18
	var scaled_w := CardUI.CARD_W * SLOT_SCALE
	var scaled_h := CardUI.CARD_H * SLOT_SCALE

	for idx in range(matched_codes.size()):
		var c_code := matched_codes[idx]
		var card := _session.catalog.get_card(c_code)

		var slot := Control.new()
		slot.custom_minimum_size = Vector2(scaled_w + 4, scaled_h + 22)
		_cards_flow.add_child(slot)

		var card_ui := CardUI.new()
		card_ui.position = Vector2(2, 0)
		slot.add_child(card_ui)
		card_ui.setup(idx, card, true, c_code == _selected_card_code, _session.catalog)
		card_ui.set_display_scale(SLOT_SCALE, true, false)
		card_ui.card_inspected.connect(_on_card_selected)

		var badge_lbl := Label.new()
		badge_lbl.position = Vector2(0, scaled_h + 3)
		badge_lbl.size = Vector2(scaled_w + 4, 17)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 11)
		if _session.catalog.is_default_card(c_code):
			if _session.catalog.has_custom_override(c_code):
				badge_lbl.text = "Khởi Tạo • Đã Sửa"
				badge_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
			else:
				badge_lbl.text = "Thẻ Khởi Tạo"
				badge_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		else:
			badge_lbl.text = "Thẻ Tự Tạo"
			badge_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
		slot.add_child(badge_lbl)

	if matched_codes.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Không tìm thấy thẻ bài nào khớp bộ lọc hiện tại."
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		_cards_flow.add_child(empty_lbl)

	_refresh_detail_panel()


func _matches_filters(card: CardDef, query: String, type_sel: int, attr_code: String, rarity_stars: int) -> bool:
	if type_sel == 1 and not card.is_creature_card():
		return false
	if type_sel == 2 and not card.is_spell_card():
		return false

	var cdef: CreatureDef = _session.catalog.get_creature(card.creature_code) if card.is_creature_card() else null

	if attr_code != "ALL":
		if attr_code == "SPELL":
			if not card.is_spell_card():
				return false
		else:
			if not card.is_creature_card() or cdef == null or cdef.faction.to_upper() != attr_code:
				return false

	if rarity_stars > 0 and CardUI.rarity_to_stars(card.rarity) != rarity_stars:
		return false

	if not query.is_empty():
		var hay := (card.display_name + " " + card.description + " " + card.code).to_lower()
		if cdef != null:
			hay += (" " + cdef.passive_name + " " + cdef.passive_description + " " + cdef.skill_name + " " + cdef.skill_description + " " + cdef.faction).to_lower()
		if hay.find(query) < 0:
			return false

	return true


func _on_card_selected(card: CardDef) -> void:
	if card == null:
		return
	_selected_card_code = card.code
	if not card.is_creature_card() and _detail_mode == "MODEL":
		_detail_mode = "CARD"
	refresh_dictionary()


func _refresh_detail_panel() -> void:
	if _detail_preview_holder == null:
		return
	for ch in _detail_preview_holder.get_children():
		ch.queue_free()

	var card := _session.catalog.get_card(_selected_card_code)
	if card == null:
		_detail_info_rtl.text = "Hãy chọn 1 thẻ bài bên trái để xem chi tiết."
		_detail_edit_btn.disabled = true
		return

	_detail_edit_btn.disabled = false
	var cdef: CreatureDef = _session.catalog.get_creature(card.creature_code) if card.is_creature_card() else null
	var model_3d_path := cdef.resolve_model_3d_path() if cdef != null else ""
	var has_3d := not model_3d_path.is_empty() and ResourceLoader.exists(model_3d_path)
	_detail_mode_model_btn.visible = card.is_creature_card()
	_detail_mode_model_btn.text = "Model 3D" if has_3d else "Model Trên Sân"
	if not card.is_creature_card():
		_detail_mode = "CARD"
	CartoonUITheme.style_button(_detail_mode_card_btn, "sun" if _detail_mode == "CARD" else "paper")
	CartoonUITheme.style_button(_detail_mode_model_btn, "sun" if _detail_mode == "MODEL" else "paper")

	if _detail_mode == "MODEL" and cdef != null:
		if has_3d and not _prefer_2d_model:
			var pv3d := Creature3DPreview.new()
			pv3d.position = Vector2(0, 7)
			pv3d.size = Vector2(288, 268)
			_detail_preview_holder.add_child(pv3d)
			pv3d.setup_creature(cdef, model_3d_path)

			var to_2d_btn := Button.new()
			to_2d_btn.text = "2D"
			to_2d_btn.tooltip_text = "Chuyển sang xem ảnh 2D trên sân"
			to_2d_btn.position = Vector2(240, 14)
			to_2d_btn.custom_minimum_size = Vector2(40, 26)
			CartoonUITheme.style_button(to_2d_btn, "paper")
			to_2d_btn.pressed.connect(func():
				_prefer_2d_model = true
				_refresh_detail_panel()
			)
			_detail_preview_holder.add_child(to_2d_btn)
		else:
			var arena_bg := Panel.new()
			arena_bg.position = Vector2(39, 42)
			arena_bg.size = Vector2(210, 190)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.20, 0.44, 0.28, 1.0)
			st.border_width_left = 3
			st.border_width_top = 3
			st.border_width_right = 3
			st.border_width_bottom = 3
			st.border_color = Color(0.36, 0.88, 0.50)
			st.corner_radius_top_left = 12
			st.corner_radius_top_right = 12
			st.corner_radius_bottom_left = 12
			st.corner_radius_bottom_right = 12
			arena_bg.add_theme_stylebox_override("panel", st)
			_detail_preview_holder.add_child(arena_bg)

			var host := CreatureModelHost.new()
			var mf := cdef.get_model_scale_factor()
			var y_drop := (1.0 - mf) * 28.0
			host.position = Vector2(105, 96 + y_drop)
			host.scale = Vector2(1.22 * mf, 1.22 * mf)
			arena_bg.add_child(host)
			host.setup(cdef.sprite_key, cdef.faction, 1.0, cdef.artwork_path)

			if has_3d:
				var to_3d_btn := Button.new()
				to_3d_btn.text = "3D"
				to_3d_btn.tooltip_text = "Chuyển sang xem Model 3D"
				to_3d_btn.position = Vector2(201, 48)
				to_3d_btn.custom_minimum_size = Vector2(40, 26)
				CartoonUITheme.style_button(to_3d_btn, "sun")
				to_3d_btn.pressed.connect(func():
					_prefer_2d_model = false
					_refresh_detail_panel()
				)
				_detail_preview_holder.add_child(to_3d_btn)
	else:
		var big_card := CardUI.new()
		big_card.position = Vector2(43, 0)
		_detail_preview_holder.add_child(big_card)
		big_card.setup(0, card, true, false, _session.catalog)
		big_card.set_display_scale(1.44, false, false)

	var stars := CardUI.rarity_stars_text(card.rarity)
	var origin_txt := "Thẻ Tự Tạo"
	if _session.catalog.is_default_card(card.code):
		origin_txt = "Thẻ Khởi Tạo (Đã chỉnh sửa)" if _session.catalog.has_custom_override(card.code) else "Thẻ Khởi Tạo Mặc Định"

	if card.is_creature_card() and cdef != null:
		var req_tribute := card.get_required_tribute_stars()
		var tribute_txt := "Miễn phí (không cần hi sinh)" if req_tribute <= 0 else "Hi sinh ít nhất %d★ trên sân" % req_tribute
		_detail_info_rtl.text = (
			"[b]%s[/b]  [color=#c26e0a]%s[/color]\n" % [card.display_name, stars]
			+ "[color=#2470c7]%s  •  Hệ: %s  •  %s[/color]\n" % [origin_txt, cdef.faction, card.rarity]
			+ "[b]Triệu hồi:[/b] %s\n" % tribute_txt
			+ "[b]HP:[/b] %d   |   [b]ATK:[/b] %d   |   [b]DEF:[/b] %d\n" % [cdef.base_hp, cdef.base_atk, cdef.base_def]
			+ "[b]Cỡ Model trên sân:[/b] Mức %d/%d (%d%%)\n\n" % [cdef.model_scale_level, CreatureDef.MODEL_SCALE_STEPS, int(round(cdef.get_model_scale_factor() * 100.0))]
			+ "[color=#1c8f47][b]Nội tại — %s:[/b][/color]\n%s\n\n" % [cdef.passive_name, cdef.passive_description]
			+ "[color=#b84a00][b]Kĩ năng — %s:[/b][/color]\n%s" % [cdef.skill_name, cdef.skill_description]
		)
	else:
		_detail_info_rtl.text = (
			"[b]%s[/b]  [color=#c26e0a]%s[/color]\n" % [card.display_name, stars]
			+ "[color=#2470c7]%s  •  Bài Phép  •  %s[/color]\n" % [origin_txt, card.rarity]
			+ "[b]Mục tiêu:[/b] %s\n\n" % CardUI._spell_target_short(card)
			+ "[color=#753dad][b]Hiệu ứng:[/b][/color]\n%s" % card.description
		)


func _on_edit_selected_card_pressed() -> void:
	if _selected_card_code.is_empty():
		return
	_session.pending_edit_card_code = _selected_card_code
	get_tree().change_scene_to_file("res://scenes/card_creator/card_creator.tscn")
