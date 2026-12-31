extends Control

## Sảnh chính (MainMenu) hoàn toàn Tiếng Việt với giao diện 2D Cartoon (assets/ui).

var _session: GameSession
var _api: ApiClient

var _profile_name_label: Label
var _profile_level_label: Label
var _profile_exp_holder: Control
var _profile_gold_label: Label
var _status_badge: Label
var _status_pill: PanelContainer
var _creator_btn: Button
var _map_creator_btn: Button
var _map_selector_opt: OptionButton
var _tab_container: TabContainer

# Bộ bài đang chỉnh sửa
var _deck_name_edit: LineEdit
var _draft_creatures: Array[String] = []
var _draft_cards: Array[String] = []
var _deck_status_label: Label
var _deck_cards_grid: HFlowContainer
var _deck_count_label: Label
var _deck_filter_count_label: Label
var _deck_faction_filter: String = "ALL"
var _deck_filter_buttons: Dictionary = {} # code -> Button

const DECK_FACTION_FILTERS := [
	{"code": "ALL", "label": "Tất Cả"},
	{"code": "NGÔ", "label": "Ngô"},
	{"code": "LỬA", "label": "Lửa"},
	{"code": "ĐẦM LẦY", "label": "Đầm Lầy"},
	{"code": "ĐỒNG BẰNG", "label": "Đồng Bằng"},
	{"code": "NƯỚC", "label": "Nước"},
	{"code": "KẸO", "label": "Kẹo"},
	{"code": "SPELL", "label": "Phép"},
]

const CardDictionaryScene = preload("res://scenes/card_dictionary/card_dictionary.gd")
const PvpClientScript = preload("res://scripts/platform/pvp_client.gd")
const StatusVfxPreviewModalScript = preload("res://scripts/ui/status_vfx_preview_modal.gd")

var _collection_box: VBoxContainer
var _history_box: VBoxContainer
var _dictionary_tab: Control

# PvP Online Room UI
var _pvp_client: PvpClientScript
var _pvp_room_code_input: LineEdit
var _pvp_status_label: Label
var _pvp_code_label: Label
var _pvp_link_label: Label
var _pvp_lobby_box: PanelContainer
var _pvp_host_label: Label
var _pvp_guest_label: Label
var _pvp_ready_btn: Button
var _pvp_cancel_btn: Button
var _pvp_copy_code_btn: Button
var _pvp_copy_link_btn: Button
var _pvp_paste_js_cb: JavaScriptObject
var _pvp_current_room: Dictionary = {}
var _pvp_is_ready: bool = false


func _ready() -> void:
	_session = GameSession.get_or_create()
	_api = ApiClient.new(_session.base_url, _session.access_token)
	add_child(_api)

	_load_deck_draft_from_session()
	_build_ui()
	_refresh_profile_bar()
	_rebuild_deck_builder()
	_rebuild_collection()
	_load_history()
	if _session.online_mode:
		call_deferred("_on_sync_pressed")

	if not _session.pending_room_code.is_empty():
		var code_to_join := _session.pending_room_code
		_session.pending_room_code = ""
		_tab_container.current_tab = 1
		if _pvp_room_code_input != null:
			_pvp_room_code_input.text = code_to_join
		_on_pvp_join_pressed()


func _load_deck_draft_from_session() -> void:
	var active := _session.get_active_deck()
	_draft_creatures.clear()
	for c in active.get("creatureCodes", []):
		_draft_creatures.append(str(c))
	_draft_cards.clear()
	for c in active.get("cardCodes", []):
		var code := str(c)
		if _session.catalog.get_card(code) != null:
			_draft_cards.append(code)
	if _draft_cards.size() < 15:
		_draft_cards.clear()
		for card in _session.catalog.get_default_player_deck():
			_draft_cards.append(card.code)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = CartoonUITheme.get_theme()

	# Nền giấy kẻ ô 2D Cartoon + tia nắng nhẹ
	add_child(CartoonUITheme.create_paper_backdrop())

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# ── THANH TIÊU ĐỀ (HEADER) ──────────────────────────────────────────────
	var header_panel := PanelContainer.new()
	header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(14, 8))
	root.add_child(header_panel)

	var header_vbox := VBoxContainer.new()
	header_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_vbox.add_theme_constant_override("separation", 6)
	header_panel.add_child(header_vbox)

	# Hàng 1: Ruy-băng tên game + Thông tin người chơi + Trạng thái kết nối
	var h_row := HBoxContainer.new()
	h_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_row.add_theme_constant_override("separation", 10)
	h_row.alignment = BoxContainer.ALIGNMENT_CENTER
	header_vbox.add_child(h_row)

	# Ruy-băng tên game
	var title_banner := CartoonUITheme.create_ribbon_banner("ARCADIA: CARD WAR", Vector2(228, 42), 15)
	h_row.add_child(title_banner)

	# Cụm thông tin người chơi (Tên + Cấp/EXP + Vàng)
	var profile_row := HBoxContainer.new()
	profile_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_row.alignment = BoxContainer.ALIGNMENT_CENTER
	profile_row.add_theme_constant_override("separation", 8)
	h_row.add_child(profile_row)

	var name_pill := PanelContainer.new()
	name_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 10, 4))
	profile_row.add_child(name_pill)

	var name_in := HBoxContainer.new()
	name_in.add_theme_constant_override("separation", 6)
	name_pill.add_child(name_in)

	var user_ico := _make_icon_rect("home", 18)
	if user_ico != null:
		name_in.add_child(user_ico)

	_profile_name_label = Label.new()
	_profile_name_label.add_theme_font_size_override("font_size", 14)
	_profile_name_label.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	name_in.add_child(_profile_name_label)

	# Cấp & thanh EXP
	var exp_pill := PanelContainer.new()
	exp_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(0.93, 0.98, 0.92, 1.0), CartoonUITheme.INK_DARK, 10, 4))
	profile_row.add_child(exp_pill)

	var exp_in := HBoxContainer.new()
	exp_in.add_theme_constant_override("separation", 6)
	exp_pill.add_child(exp_in)

	var star_ico := _make_icon_rect("star", 17)
	if star_ico != null:
		exp_in.add_child(star_ico)

	_profile_level_label = Label.new()
	_profile_level_label.add_theme_font_size_override("font_size", 13)
	_profile_level_label.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	exp_in.add_child(_profile_level_label)

	_profile_exp_holder = Control.new()
	_profile_exp_holder.custom_minimum_size = Vector2(76, 18)
	_profile_exp_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_in.add_child(_profile_exp_holder)

	# Vàng
	var gold_pill := PanelContainer.new()
	gold_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(1.0, 0.95, 0.76, 1.0), CartoonUITheme.INK_DARK, 10, 4))
	profile_row.add_child(gold_pill)

	var gold_in := HBoxContainer.new()
	gold_in.add_theme_constant_override("separation", 5)
	gold_pill.add_child(gold_in)

	var coin_ico := _make_icon_rect("coin", 18)
	if coin_ico != null:
		gold_in.add_child(coin_ico)

	_profile_gold_label = Label.new()
	_profile_gold_label.add_theme_font_size_override("font_size", 14)
	_profile_gold_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	gold_in.add_child(_profile_gold_label)

	# Badge Trực tuyến / Offline
	_status_pill = PanelContainer.new()
	h_row.add_child(_status_pill)

	_status_badge = Label.new()
	_status_badge.add_theme_font_size_override("font_size", 12)
	_status_pill.add_child(_status_badge)

	# Hàng 2: Các nút thao tác nhanh (tách hàng riêng để không làm tràn chiều ngang 1280px)
	var action_row := HBoxContainer.new()
	action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.alignment = BoxContainer.ALIGNMENT_END
	action_row.add_theme_constant_override("separation", 8)
	header_vbox.add_child(action_row)

	var training_btn := Button.new()
	training_btn.text = "Phòng Tập 3D"
	training_btn.tooltip_text = "Thử mô hình 3D trên sân — thả bất kì lá bài nào không cần hi sinh"
	training_btn.custom_minimum_size = Vector2(132, 32)
	CartoonUITheme.style_small_button(training_btn, "green", "play", 14)
	training_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/training_room/training_room.tscn"))
	action_row.add_child(training_btn)

	var dict_btn := Button.new()
	dict_btn.text = "Từ Điển"
	dict_btn.custom_minimum_size = Vector2(108, 32)
	CartoonUITheme.style_small_button(dict_btn, "paper", "search", 14)
	dict_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/card_dictionary/card_dictionary.tscn"))
	action_row.add_child(dict_btn)

	var vfx_btn := Button.new()
	vfx_btn.text = "Hiệu Ứng"
	vfx_btn.custom_minimum_size = Vector2(110, 32)
	CartoonUITheme.style_small_button(vfx_btn, "paper", "star", 14)
	vfx_btn.pressed.connect(func(): StatusVfxPreviewModalScript.open_in(self))
	action_row.add_child(vfx_btn)

	_creator_btn = Button.new()
	_creator_btn.text = "Tạo Thẻ"
	_creator_btn.custom_minimum_size = Vector2(106, 32)
	_creator_btn.visible = _session.is_admin()
	CartoonUITheme.style_small_button(_creator_btn, "sun", "plus", 14)
	_creator_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/card_creator/card_creator.tscn"))
	action_row.add_child(_creator_btn)

	_map_creator_btn = Button.new()
	_map_creator_btn.text = "Tạo Bản Đồ"
	_map_creator_btn.custom_minimum_size = Vector2(122, 32)
	_map_creator_btn.visible = _session.is_admin()
	CartoonUITheme.style_small_button(_map_creator_btn, "wood", "folder", 14)
	_map_creator_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map_creator/map_creator.tscn"))
	action_row.add_child(_map_creator_btn)

	var sync_btn := Button.new()
	sync_btn.text = "Đồng Bộ"
	sync_btn.custom_minimum_size = Vector2(104, 32)
	CartoonUITheme.style_small_button(sync_btn, "blue", "restart", 14)
	sync_btn.pressed.connect(_on_sync_pressed)
	action_row.add_child(sync_btn)

	# ── KHU VỰC CÁC TAB CHÍNH ───────────────────────────────────────────────
	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.tab_alignment = TabBar.ALIGNMENT_LEFT
	root.add_child(_tab_container)

	_tab_container.add_child(_build_stages_tab())
	_tab_container.add_child(_build_pvp_tab())
	_tab_container.add_child(_build_dictionary_tab())
	_tab_container.add_child(_build_deck_builder_tab())
	_tab_container.add_child(_build_collection_tab())
	_tab_container.add_child(_build_history_tab())

	# Gắn icon cartoon cho từng tab
	var tab_icons := ["play", "trophy", "search", "backpack", "star", "list"]
	for i in range(tab_icons.size()):
		var ico := CartoonUITheme.load_icon(tab_icons[i], 18)
		if ico != null:
			_tab_container.set_tab_icon(i, ico)


func _build_dictionary_tab() -> Control:
	_dictionary_tab = CardDictionaryScene.new()
	_dictionary_tab.name = "Từ Điển Thẻ"
	_dictionary_tab.embedded_in_tab = true
	return _dictionary_tab


func _build_stages_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Chiến Đấu"
	page.add_theme_constant_override("separation", 14)

	# Thanh hướng dẫn nổi bật
	var intro_pill := PanelContainer.new()
	intro_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 14, 8))
	page.add_child(intro_pill)

	var intro_row := HBoxContainer.new()
	intro_row.add_theme_constant_override("separation", 10)
	intro_pill.add_child(intro_row)

	var info_ico := _make_icon_rect("info", 20)
	if info_ico != null:
		intro_row.add_child(info_ico)

	var intro := Label.new()
	intro.text = "Chọn ải PvE để bước vào chiến trường 5 Land (Không Energy — Mỗi quái vật đánh 1 lần/lượt):"
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 14)
	intro.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	intro_row.add_child(intro)

	var map_lbl := Label.new()
	map_lbl.text = "Bản đồ:"
	map_lbl.add_theme_font_size_override("font_size", 13)
	map_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	intro_row.add_child(map_lbl)

	_map_selector_opt = OptionButton.new()
	_map_selector_opt.custom_minimum_size = Vector2(210, 32)
	_map_selector_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < _session.catalog.maps.size():
			_session.catalog.active_map_code = _session.catalog.maps[idx].code
	)
	intro_row.add_child(_map_selector_opt)
	_refresh_map_selector()

	var stage_training_btn := Button.new()
	stage_training_btn.text = "Phòng Tập 3D"
	stage_training_btn.tooltip_text = "Vào sân tập test mô hình 3D — thả mọi lá bài không cần hi sinh"
	stage_training_btn.custom_minimum_size = Vector2(136, 32)
	CartoonUITheme.style_small_button(stage_training_btn, "green", "play", 13)
	stage_training_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/training_room/training_room.tscn"))
	intro_row.add_child(stage_training_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)

	var tape_tex := CartoonUITheme.load_raw_texture("%s/ui/decor/tape.png" % CartoonUITheme.MP_ROOT)

	for i in range(_session.catalog.stages.size()):
		var stage: StageDef = _session.catalog.stages[i]
		var diff_col := _difficulty_color(stage.difficulty)

		var card_col := VBoxContainer.new()
		card_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_col.add_theme_constant_override("separation", -10)
		row.add_child(card_col)

		# Băng keo trang trí trên đỉnh thẻ ải
		if tape_tex != null:
			var tape := TextureRect.new()
			tape.texture = tape_tex
			tape.custom_minimum_size = Vector2(116, 26)
			tape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tape.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			tape.z_index = 2
			card_col.add_child(tape)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(20, 18, _difficulty_card_tint(stage.difficulty)))
		card_col.add_child(card)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		card.add_child(vbox)

		# Pill độ khó
		var diff_pill := PanelContainer.new()
		diff_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		diff_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(diff_col.r, diff_col.g, diff_col.b, 0.16), diff_col, 10, 3))
		vbox.add_child(diff_pill)

		var diff_row := HBoxContainer.new()
		diff_row.add_theme_constant_override("separation", 6)
		diff_pill.add_child(diff_row)

		var diff_ico := _make_icon_rect("trophy" if stage.difficulty in ["TRÙM CUỐI", "BOSS"] else "star", 16)
		if diff_ico != null:
			diff_row.add_child(diff_ico)

		var diff := Label.new()
		diff.text = stage.difficulty
		diff.add_theme_font_size_override("font_size", 13)
		diff.add_theme_color_override("font_color", diff_col)
		diff_row.add_child(diff)

		var s_name := Label.new()
		s_name.text = stage.display_name
		s_name.add_theme_font_size_override("font_size", 21)
		s_name.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		vbox.add_child(s_name)

		var sub := Label.new()
		sub.text = stage.subtitle
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		vbox.add_child(sub)

		# Khung danh sách quái chủ lực của địch
		var enemy_box := PanelContainer.new()
		enemy_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		enemy_box.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(1.0, 0.96, 0.92, 0.9), Color(0.84, 0.76, 0.66, 1.0), 12, 10))
		vbox.add_child(enemy_box)

		var enemies_names: PackedStringArray = PackedStringArray()
		for code in stage.enemy_creatures:
			var def := _session.catalog.get_creature(code)
			enemies_names.append(def.display_name if def != null else code)

		var enemies_lbl := Label.new()
		enemies_lbl.text = "Quái chủ lực của địch:\n• " + "\n• ".join(enemies_names)
		enemies_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		enemies_lbl.add_theme_font_size_override("font_size", 13)
		enemies_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_WARM)
		enemy_box.add_child(enemies_lbl)

		# Phần thưởng chiến thắng với icon
		var reward_pill := PanelContainer.new()
		reward_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(1.0, 0.96, 0.80, 1.0), CartoonUITheme.ACCENT_AMBER, 10, 6))
		vbox.add_child(reward_pill)

		var reward_row := HBoxContainer.new()
		reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
		reward_row.add_theme_constant_override("separation", 10)
		reward_pill.add_child(reward_row)

		var r_star := _make_icon_rect("star", 17)
		if r_star != null:
			reward_row.add_child(r_star)
		var exp_lbl := Label.new()
		exp_lbl.text = "+%d EXP" % stage.reward_exp
		exp_lbl.add_theme_font_size_override("font_size", 14)
		exp_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		reward_row.add_child(exp_lbl)

		var r_coin := _make_icon_rect("coin", 17)
		if r_coin != null:
			reward_row.add_child(r_coin)
		var gold_lbl := Label.new()
		gold_lbl.text = "+%d Vàng" % stage.reward_gold
		gold_lbl.add_theme_font_size_override("font_size", 14)
		gold_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
		reward_row.add_child(gold_lbl)

		var play_btn := Button.new()
		play_btn.text = "VÀO TRẬN NGAY"
		play_btn.custom_minimum_size = Vector2(0, 48)
		CartoonUITheme.style_button(play_btn, "sun", "play", 20)
		var stage_idx := i
		play_btn.pressed.connect(func(): _launch_battle(stage_idx))
		vbox.add_child(play_btn)

	return page


func _build_deck_builder_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Xây Bộ Bài"
	page.add_theme_constant_override("separation", 10)

	var top_card := PanelContainer.new()
	top_card.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 14, 10))
	page.add_child(top_card)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_card.add_child(top_bar)

	var name_lbl := Label.new()
	name_lbl.text = "Tên Bộ Bài:"
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	top_bar.add_child(name_lbl)

	_deck_name_edit = LineEdit.new()
	_deck_name_edit.text = str(_session.get_active_deck().get("name", "Đội Hình Khởi Đầu"))
	_deck_name_edit.custom_minimum_size = Vector2(250, 38)
	top_bar.add_child(_deck_name_edit)

	_deck_count_label = Label.new()
	_deck_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_count_label.add_theme_font_size_override("font_size", 14)
	top_bar.add_child(_deck_count_label)

	var save_btn := Button.new()
	save_btn.text = "Lưu Bộ Bài"
	save_btn.custom_minimum_size = Vector2(150, 40)
	CartoonUITheme.style_button(save_btn, "green", "save", 18)
	save_btn.pressed.connect(_on_save_deck_pressed)
	top_bar.add_child(save_btn)

	_deck_status_label = Label.new()
	_deck_status_label.add_theme_font_size_override("font_size", 13)
	_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	page.add_child(_deck_status_label)

	var filter_panel := PanelContainer.new()
	filter_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 10, 7))
	page.add_child(filter_panel)

	var filter_outer := HBoxContainer.new()
	filter_outer.add_theme_constant_override("separation", 8)
	filter_panel.add_child(filter_outer)

	var filter_lbl := Label.new()
	filter_lbl.text = "Hệ:"
	filter_lbl.add_theme_font_size_override("font_size", 13)
	filter_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	filter_outer.add_child(filter_lbl)

	var filter_flow := HFlowContainer.new()
	filter_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_flow.add_theme_constant_override("h_separation", 6)
	filter_flow.add_theme_constant_override("v_separation", 6)
	filter_outer.add_child(filter_flow)

	_deck_filter_buttons.clear()
	for f_item in DECK_FACTION_FILTERS:
		var f_code := str(f_item["code"])
		var btn := Button.new()
		btn.text = str(f_item["label"])
		btn.custom_minimum_size = Vector2(72, 30)
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func(): _set_deck_faction_filter(f_code))
		filter_flow.add_child(btn)
		_deck_filter_buttons[f_code] = btn
	_refresh_deck_filter_buttons()

	_deck_filter_count_label = Label.new()
	_deck_filter_count_label.add_theme_font_size_override("font_size", 12)
	_deck_filter_count_label.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
	filter_outer.add_child(_deck_filter_count_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)

	_deck_cards_grid = HFlowContainer.new()
	_deck_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_cards_grid.add_theme_constant_override("h_separation", 10)
	_deck_cards_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_deck_cards_grid)

	return page


func _build_collection_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Bộ Sưu Tập"
	_collection_box = VBoxContainer.new()
	_collection_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collection_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_collection_box)
	return scroll


func _build_history_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Lịch Sử Đấu"
	page.add_theme_constant_override("separation", 10)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	page.add_child(top_bar)

	var refresh_btn := Button.new()
	refresh_btn.text = "Tải Lại Lịch Sử"
	refresh_btn.custom_minimum_size = Vector2(172, 38)
	refresh_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	CartoonUITheme.style_button(refresh_btn, "blue", "restart", 17)
	refresh_btn.pressed.connect(_load_history)
	top_bar.add_child(refresh_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)

	_history_box = VBoxContainer.new()
	_history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_history_box)

	return page


func _refresh_profile_bar() -> void:
	var exp_needed := 100 * _session.level
	var role_tag := " [ADMIN]" if _session.is_admin() else ""
	_profile_name_label.text = "%s%s" % [_session.display_name, role_tag]
	_profile_level_label.text = "Cấp %d (%d/%d)" % [_session.level, _session.exp, exp_needed]
	_profile_gold_label.text = "%d" % _session.gold

	if _profile_exp_holder != null:
		for ch in _profile_exp_holder.get_children():
			ch.queue_free()
		_profile_exp_holder.add_child(CartoonUITheme.create_exp_meter(float(_session.exp), float(exp_needed), Vector2(76, 18)))

	if _creator_btn != null:
		_creator_btn.visible = _session.is_admin()
	if _map_creator_btn != null:
		_map_creator_btn.visible = _session.is_admin()
	if _session.online_mode:
		_status_badge.text = "TRỰC TUYẾN"
		_status_badge.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
		_status_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(0.86, 0.98, 0.89, 1.0), CartoonUITheme.ACCENT_GREEN, 10, 4))
	else:
		_status_badge.text = "OFFLINE"
		_status_badge.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
		_status_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(Color(1.0, 0.94, 0.80, 1.0), CartoonUITheme.ACCENT_AMBER, 10, 4))


func _set_deck_faction_filter(faction_code: String) -> void:
	_deck_faction_filter = faction_code
	_refresh_deck_filter_buttons()
	_rebuild_deck_builder()


func _refresh_deck_filter_buttons() -> void:
	for f_code in _deck_filter_buttons.keys():
		var btn: Button = _deck_filter_buttons[f_code]
		if btn == null:
			continue
		var active := str(f_code) == _deck_faction_filter
		CartoonUITheme.style_button(btn, "sun" if active else "paper")


func _matches_deck_faction_filter(card: CardDef, cdef: CreatureDef) -> bool:
	if _deck_faction_filter == "ALL":
		return true
	if _deck_faction_filter == "SPELL":
		return not card.is_creature_card()
	if not card.is_creature_card() or cdef == null:
		return false
	return cdef.faction.strip_edges().to_upper() == _deck_faction_filter


func _rebuild_deck_builder() -> void:
	for ch in _deck_cards_grid.get_children():
		ch.queue_free()

	if _session.online_mode:
		var filtered_draft: Array[String] = []
		for c in _draft_cards:
			if _session.catalog.is_server_synced_card(c):
				filtered_draft.append(c)
		_draft_cards = filtered_draft

	var deck := _session.get_active_deck()
	_deck_count_label.text = "Số lá trong bộ bài: %d (Tối thiểu 15)  •  v%d" % [
		_draft_cards.size(), int(deck.get("version", 0))
	]
	if _draft_cards.size() >= 15:
		_deck_count_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
	else:
		_deck_count_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_RED)

	var total_available := 0
	var shown_count := 0

	for code in _session.catalog.get_all_card_codes():
		if _session.online_mode and not _session.catalog.is_server_synced_card(str(code)):
			continue
		var card: CardDef = _session.catalog.get_card(code)
		if card == null:
			continue
		total_available += 1

		var is_creature := card.is_creature_card()
		var cdef: CreatureDef = _session.catalog.get_creature(card.creature_code) if is_creature else null
		if not _matches_deck_faction_filter(card, cdef):
			continue
		shown_count += 1

		var owned_qty := int(_session.owned_cards.get(code, 3))
		var in_deck := _count_in_draft(code)
		var stars := CardUI.rarity_to_stars(card.rarity)

		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(264, 0)
		var tile_bg := Color(0.92, 0.99, 0.90, 1.0) if in_deck > 0 else CartoonUITheme.PAPER_CREAM
		var tile_border := CartoonUITheme.ACCENT_GREEN if in_deck > 0 else Color(0.76, 0.72, 0.64, 1.0)
		tile.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(tile_bg, tile_border, 10, 8))
		tile.tooltip_text = CardUI._build_tooltip_text(card, cdef, cdef.faction if cdef != null else "PHÉP")
		_deck_cards_grid.add_child(tile)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		tile.add_child(row)

		var thumb := CardUI.create_art_thumbnail(card, cdef, Vector2(64, 64))
		row.add_child(thumb)

		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", 5)
		row.add_child(vbox)

		# Hàng 1: Loại bài (Quái Vật / Bài Phép) + Số sao
		var meta_row := HBoxContainer.new()
		meta_row.add_theme_constant_override("separation", 6)
		vbox.add_child(meta_row)

		var badge_pill := PanelContainer.new()
		var badge_bg := Color(1.0, 0.92, 0.76, 1.0) if is_creature else Color(0.86, 0.94, 1.0, 1.0)
		var badge_col := CartoonUITheme.ACCENT_AMBER if is_creature else CartoonUITheme.ACCENT_BLUE
		badge_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(badge_bg, badge_col, 7, 2))
		meta_row.add_child(badge_pill)

		var badge_lbl := Label.new()
		badge_lbl.text = "QUÁI VẬT" if is_creature else "PHÉP"
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 10)
		badge_lbl.add_theme_color_override("font_color", badge_col)
		badge_pill.add_child(badge_lbl)

		var meta_spacer := Control.new()
		meta_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_row.add_child(meta_spacer)

		var stars_lbl := Label.new()
		stars_lbl.text = "★".repeat(stars)
		stars_lbl.add_theme_font_size_override("font_size", 12)
		stars_lbl.add_theme_color_override("font_color", Color(0.88, 0.56, 0.04, 1.0))
		meta_row.add_child(stars_lbl)

		# Hàng 2: Tên thẻ
		var name_lbl := Label.new()
		name_lbl.text = card.display_name
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		vbox.add_child(name_lbl)

		# Hàng 3: Nút - / số lượng / +
		var ctrl_row := HBoxContainer.new()
		ctrl_row.add_theme_constant_override("separation", 6)
		vbox.add_child(ctrl_row)

		var minus_btn := Button.new()
		minus_btn.custom_minimum_size = Vector2(34, 28)
		CartoonUITheme.style_button(minus_btn, "red", "minus", 13)
		minus_btn.disabled = in_deck <= 0
		var cc := str(code)
		minus_btn.pressed.connect(func(): _change_draft_card(cc, -1))
		ctrl_row.add_child(minus_btn)

		var qty_lbl := Label.new()
		qty_lbl.text = "%d / %d" % [in_deck, mini(3, owned_qty)]
		qty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qty_lbl.add_theme_font_size_override("font_size", 13)
		qty_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN if in_deck > 0 else CartoonUITheme.INK_MUTED)
		ctrl_row.add_child(qty_lbl)

		var plus_btn := Button.new()
		plus_btn.custom_minimum_size = Vector2(34, 28)
		CartoonUITheme.style_button(plus_btn, "green", "plus", 13)
		plus_btn.disabled = in_deck >= mini(3, owned_qty) or _draft_cards.size() >= 60
		plus_btn.pressed.connect(func(): _change_draft_card(cc, 1))
		ctrl_row.add_child(plus_btn)

	if _deck_filter_count_label != null:
		_deck_filter_count_label.text = "%d / %d lá" % [shown_count, total_available]

	if shown_count == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "Không có lá bài nào thuộc hệ này."
		empty_lbl.add_theme_font_size_override("font_size", 14)
		empty_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		_deck_cards_grid.add_child(empty_lbl)


func _toggle_draft_creature(code: String) -> void:
	if _draft_creatures.has(code):
		_draft_creatures.erase(code)
	elif _draft_creatures.size() < 3:
		_draft_creatures.append(code)
	_rebuild_deck_builder()


func _change_draft_card(code: String, delta: int) -> void:
	if delta > 0 and _draft_cards.size() < 60:
		_draft_cards.append(code)
	elif delta < 0:
		var idx := _draft_cards.find(code)
		if idx >= 0:
			_draft_cards.remove_at(idx)
	_rebuild_deck_builder()


func _count_in_draft(code: String) -> int:
	var count := 0
	for c in _draft_cards:
		if c == code:
			count += 1
	return count


func _ensure_valid_background_creatures() -> void:
	if _session.online_mode:
		var valid_draft: Array[String] = []
		for code in _draft_creatures:
			if _session.catalog.is_server_synced_creature(code) and not valid_draft.has(code):
				valid_draft.append(code)
		_draft_creatures = valid_draft
	if _draft_creatures.size() == 3:
		return
	for code in _session.owned_creatures:
		if _session.online_mode and not _session.catalog.is_server_synced_creature(code):
			continue
		if not _draft_creatures.has(code):
			_draft_creatures.append(code)
		if _draft_creatures.size() == 3:
			break
	for fallback in ["corn_knight", "flame_imp", "plains_pup"]:
		if _draft_creatures.size() >= 3:
			break
		if not _draft_creatures.has(fallback):
			_draft_creatures.append(fallback)


func _on_save_deck_pressed() -> void:
	if _session.online_mode:
		var synced_draft: Array[String] = []
		for c in _draft_cards:
			if _session.catalog.is_server_synced_card(c):
				synced_draft.append(c)
		_draft_cards = synced_draft
	if _draft_cards.size() < 15:
		_deck_status_label.text = "Bộ bài cần có tối thiểu 15 lá bài (hiện có %d/15)!" % _draft_cards.size()
		_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_RED)
		return
	_ensure_valid_background_creatures()

	var active := _session.get_active_deck()
	var deck_id := str(active.get("id", ""))
	var version := int(active.get("version", 0))
	var new_name := _deck_name_edit.text.strip_edges()
	if new_name.is_empty():
		new_name = "Đội Hình Của Tôi"

	if not _session.online_mode:
		active["name"] = new_name
		active["creatureCodes"] = _draft_creatures.duplicate()
		active["cardCodes"] = _draft_cards.duplicate()
		active["version"] = version + 1
		_session.save_local_custom_deck(active)
		_deck_status_label.text = "Đã lưu bộ bài cục bộ (chế độ Offline) — sẵn sàng chiến đấu!"
		_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
		_rebuild_deck_builder()
		return

	await _ensure_fresh_token()
	_deck_status_label.text = "Đang lưu bộ bài lên máy chủ (v%d)..." % version
	_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	var res := await _api.update_deck(deck_id, new_name, _draft_creatures, _draft_cards, version)
	if res["ok"] and res["data"] is Dictionary:
		_session.replace_deck(res["data"])
		_session.clear_local_custom_deck()
		_load_deck_draft_from_session()
		_deck_status_label.text = "Lưu thành công lên máy chủ! Phiên bản mới: v%d" % int(res["data"].get("version", version + 1))
		_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
		_rebuild_deck_builder()
	elif int(res["status"]) == 409:
		_deck_status_label.text = "Xung đột phiên bản (409)! Đang tải lại bộ bài mới nhất..."
		_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
		await _on_sync_pressed()
	else:
		_deck_status_label.text = "Lưu thất bại: %s" % str(res["error"])
		_deck_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_RED)


func _rebuild_collection() -> void:
	for ch in _collection_box.get_children():
		ch.queue_free()

	var h1_row := HBoxContainer.new()
	h1_row.add_theme_constant_override("separation", 8)
	_collection_box.add_child(h1_row)
	var h1_ico := _make_icon_rect("star", 20)
	if h1_ico != null:
		h1_row.add_child(h1_ico)
	var h1 := Label.new()
	h1.text = "QUÁI VẬT (%d / %d Đã Mở Khóa)" % [_session.owned_creatures.size(), _session.catalog.creatures.size()]
	h1.add_theme_font_size_override("font_size", 17)
	h1.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	h1_row.add_child(h1)

	var creature_flow := HFlowContainer.new()
	creature_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creature_flow.add_theme_constant_override("h_separation", 12)
	creature_flow.add_theme_constant_override("v_separation", 12)
	_collection_box.add_child(creature_flow)

	for code in _session.catalog.creatures.keys():
		var c: CreatureDef = _session.catalog.get_creature(code)
		var owned := _session.owned_creatures.has(code)

		var c_panel := PanelContainer.new()
		c_panel.custom_minimum_size = Vector2(360, 0)
		var bg := CartoonUITheme.PAPER_WARM if owned else Color(0.92, 0.91, 0.88, 0.85)
		var bd := CartoonUITheme.INK_DARK if owned else Color(0.62, 0.64, 0.70, 1.0)
		c_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(bg, bd, 14, 10))
		c_panel.tooltip_text = "%s [%s]\nHP: %d  |  ATK: %d  |  DEF: %d\n• Nội tại (%s): %s\n• Kĩ năng (%s): %s" % [
			c.display_name, c.faction, c.base_hp, c.base_atk, c.base_def,
			c.passive_name, c.passive_description, c.skill_name, c.skill_description
		]
		creature_flow.add_child(c_panel)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		c_panel.add_child(cv)

		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		cv.add_child(head)

		var c_name := Label.new()
		c_name.text = "%s [%s]" % [c.display_name, c.faction]
		c_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c_name.add_theme_font_size_override("font_size", 15)
		c_name.add_theme_color_override("font_color", CartoonUITheme.INK_DARK if owned else CartoonUITheme.INK_MUTED)
		head.add_child(c_name)

		var own_lbl := Label.new()
		own_lbl.text = "ĐÃ SỞ HỮU" if owned else "CHƯA MỞ"
		own_lbl.add_theme_font_size_override("font_size", 11)
		own_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN if owned else CartoonUITheme.INK_MUTED)
		head.add_child(own_lbl)

		var stats := Label.new()
		stats.text = "HP %d  •  ATK %d  •  DEF %d" % [c.base_hp, c.base_atk, c.base_def]
		stats.add_theme_font_size_override("font_size", 13)
		stats.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER if owned else CartoonUITheme.INK_MUTED)
		cv.add_child(stats)

		var detail := Label.new()
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.text = "• Nội tại (%s): %s\n• Kĩ năng (%s): %s" % [
			c.passive_name, c.passive_description, c.skill_name, c.skill_description
		]
		detail.add_theme_font_size_override("font_size", 12)
		detail.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		cv.add_child(detail)

	var h2_row := HBoxContainer.new()
	h2_row.add_theme_constant_override("separation", 8)
	_collection_box.add_child(h2_row)
	var h2_ico := _make_icon_rect("backpack", 20)
	if h2_ico != null:
		h2_row.add_child(h2_ico)
	var h2 := Label.new()
	h2.text = "KHO THẺ BÀI ĐANG SỞ HỮU (%d Loại Bài — bấm vào thẻ để chỉnh sửa)" % _session.catalog.cards.size()
	h2.add_theme_font_size_override("font_size", 17)
	h2.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	h2_row.add_child(h2)

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	_collection_box.add_child(flow)

	const COLL_SCALE := 1.12
	var sw := CardUI.CARD_W * COLL_SCALE
	var sh := CardUI.CARD_H * COLL_SCALE

	var all_codes := _session.catalog.get_all_card_codes()
	for idx in range(all_codes.size()):
		var code := all_codes[idx]
		var card: CardDef = _session.catalog.get_card(code)
		if card == null:
			continue
		var qty := int(_session.owned_cards.get(code, 3))

		var slot := Control.new()
		slot.custom_minimum_size = Vector2(sw + 4, sh + 24)
		flow.add_child(slot)

		var card_ui := CardUI.new()
		card_ui.position = Vector2(2, 0)
		slot.add_child(card_ui)
		card_ui.setup(idx, card, qty > 0, false, _session.catalog)
		card_ui.set_display_scale(COLL_SCALE, true, false)
		var edit_code := code
		card_ui.card_inspected.connect(func(_c):
			_session.pending_edit_card_code = edit_code
			get_tree().change_scene_to_file("res://scenes/card_creator/card_creator.tscn")
		)

		var qty_lbl := Label.new()
		qty_lbl.position = Vector2(0, sh + 3)
		qty_lbl.size = Vector2(sw + 4, 19)
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qty_lbl.text = "Sở hữu: x%d" % qty
		qty_lbl.add_theme_font_size_override("font_size", 12)
		qty_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		slot.add_child(qty_lbl)


func _load_history() -> void:
	for ch in _history_box.get_children():
		ch.queue_free()

	if not _session.online_mode:
		var offline_card := PanelContainer.new()
		offline_card.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.ACCENT_AMBER, 14, 10))
		_history_box.add_child(offline_card)
		var lbl := Label.new()
		lbl.text = "Chế độ Offline: hãy bật Card War Backend (:8081) với profile 'dev' để lưu Lịch Sử Đấu."
		lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
		offline_card.add_child(lbl)
		return

	var res := await _api.fetch_match_history("", 20)
	if not res["ok"] or not (res["data"] is Dictionary):
		var err_lbl := Label.new()
		err_lbl.text = "Không tải được lịch sử: %s" % str(res["error"])
		err_lbl.add_theme_color_override("font_color", CartoonUITheme.ACCENT_RED)
		_history_box.add_child(err_lbl)
		return

	var items: Array = res["data"].get("items", [])
	if items.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_MUTED, 14, 10))
		_history_box.add_child(empty_card)
		var empty_lbl := Label.new()
		empty_lbl.text = "Chưa có trận đấu nào. Hãy chọn màn ở tab Chiến Đấu để bắt đầu!"
		empty_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
		empty_card.add_child(empty_lbl)
		return

	for item in items:
		if not (item is Dictionary):
			continue
		var res_str := str(item.get("result", ""))
		var is_win := (res_str == "WIN")
		var res_vi := "CHIẾN THẮNG" if is_win else "THẤT BẠI"

		var row_card := PanelContainer.new()
		var bg := Color(0.90, 0.98, 0.92, 1.0) if is_win else Color(1.0, 0.93, 0.93, 1.0)
		var bd := CartoonUITheme.ACCENT_GREEN if is_win else CartoonUITheme.ACCENT_RED
		row_card.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(bg, bd, 14, 9))
		_history_box.add_child(row_card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row_card.add_child(row)

		var ico := _make_icon_rect("trophy" if is_win else "close", 20)
		if ico != null:
			row.add_child(ico)

		var badge := Label.new()
		badge.text = "[%s]" % res_vi
		badge.custom_minimum_size = Vector2(118, 0)
		badge.add_theme_font_size_override("font_size", 14)
		badge.add_theme_color_override("font_color", bd)
		row.add_child(badge)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "Ải: %s   •   Điểm: %d   •   +%d EXP   +%d Vàng   •   %d giây" % [
			str(item.get("stageCode", "")),
			int(item.get("score", 0)),
			int(item.get("expGained", 0)),
			int(item.get("goldGained", 0)),
			int(item.get("durationSeconds", 0)),
		]
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		row.add_child(lbl)


func _ensure_fresh_token() -> void:
	if not _session.online_mode or not _session.needs_token_refresh():
		return
	var r := await _api.refresh_session()
	if r["ok"] and r["data"] is Dictionary:
		_session.apply_refreshed_session(r["data"])
		_api.access_token = _session.access_token


func _flush_pending_pve_matches() -> void:
	if not _session.online_mode:
		return
	var pending := _session.load_pending_matches()
	for item in pending:
		if not (item is Dictionary):
			continue
		var idem := str(item.get("idempotencyKey", ""))
		if idem.is_empty():
			continue
		var res := await _api.complete_match(
			idem,
			str(item.get("stageCode", "stage_novice")),
			str(item.get("deckId", "")),
			str(item.get("result", "LOSS")),
			int(item.get("durationSeconds", 1)),
			str(item.get("matchSessionId", ""))
		)
		var status := int(res.get("status", 0))
		if res["ok"] or status == 400 or status == 409 or status == 410:
			_session.remove_pending_match(idem)


func _on_sync_pressed() -> void:
	if not _session.online_mode:
		return
	await _ensure_fresh_token()
	await _flush_pending_pve_matches()
	var cat_res := await _api.fetch_catalog()
	if cat_res["ok"] and cat_res["data"] is Dictionary:
		_session.catalog.apply_remote_catalog(cat_res["data"])
		await _api.prefetch_catalog_media(_session.catalog)
	var res := await _api.fetch_player_state()
	if res["ok"] and res["data"] is Dictionary:
		_session.apply_player_state(res["data"])
		_load_deck_draft_from_session()
		_deck_name_edit.text = str(_session.get_active_deck().get("name", "Đội Hình Khởi Đầu"))
		_refresh_profile_bar()
		_refresh_map_selector()
		_rebuild_deck_builder()
		_rebuild_collection()
		if _dictionary_tab != null:
			_dictionary_tab.refresh_dictionary()
		_load_history()


func _launch_battle(stage_idx: int) -> void:
	_session.battle_mode = "PVE"
	_session.selected_stage_index = stage_idx
	get_tree().change_scene_to_file("res://scenes/battle/battle_scene.tscn")


func _refresh_map_selector() -> void:
	if _map_selector_opt == null:
		return
	_map_selector_opt.clear()
	var active_code := _session.catalog.get_active_map().code
	var sel_idx := 0
	for i in range(_session.catalog.maps.size()):
		var m := _session.catalog.maps[i]
		_map_selector_opt.add_item(m.name + (" ★" if m.is_default else ""))
		if m.code == active_code:
			sel_idx = i
	if _map_selector_opt.item_count > 0:
		_map_selector_opt.select(sel_idx)


func _build_pvp_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Đấu PvP"
	page.add_theme_constant_override("separation", 14)

	var intro_pill := PanelContainer.new()
	intro_pill.add_theme_stylebox_override("panel", CartoonUITheme.make_pill_style(CartoonUITheme.PAPER_WARM, CartoonUITheme.INK_DARK, 14, 8))
	page.add_child(intro_pill)

	var intro_row := HBoxContainer.new()
	intro_row.add_theme_constant_override("separation", 10)
	intro_pill.add_child(intro_row)

	var chat_ico := _make_icon_rect("chat", 20)
	if chat_ico != null:
		intro_row.add_child(chat_ico)

	var intro := Label.new()
	intro.text = "Tạo phòng đấu trực tuyến với bạn bè hoặc nhập Mã phòng / bấm Link mời để tham gia (Server-Authoritative):"
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 14)
	intro.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	intro_row.add_child(intro)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	page.add_child(top_row)

	# Panel Tạo Phòng
	var create_panel := PanelContainer.new()
	create_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(18, 16, Color(1.0, 0.99, 0.94, 1.0)))
	top_row.add_child(create_panel)

	var create_box := VBoxContainer.new()
	create_box.add_theme_constant_override("separation", 10)
	create_panel.add_child(create_box)

	var create_title := Label.new()
	create_title.text = "TẠO PHÒNG ĐẤU MỚI"
	create_title.add_theme_font_size_override("font_size", 16)
	create_title.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	create_box.add_child(create_title)

	var create_btn := Button.new()
	create_btn.text = "Tạo Phòng Ngay"
	create_btn.custom_minimum_size = Vector2(0, 44)
	CartoonUITheme.style_button(create_btn, "sun", "plus", 18)
	create_btn.pressed.connect(_on_pvp_create_pressed)
	create_box.add_child(create_btn)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	create_box.add_child(code_row)

	_pvp_code_label = Label.new()
	_pvp_code_label.text = "Mã phòng: ---"
	_pvp_code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_code_label.add_theme_font_size_override("font_size", 16)
	_pvp_code_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_GREEN)
	code_row.add_child(_pvp_code_label)

	_pvp_copy_code_btn = Button.new()
	_pvp_copy_code_btn.text = "Copy Mã"
	_pvp_copy_code_btn.disabled = true
	CartoonUITheme.style_button(_pvp_copy_code_btn, "blue")
	_pvp_copy_code_btn.pressed.connect(_on_copy_room_code)
	code_row.add_child(_pvp_copy_code_btn)

	var link_row := HBoxContainer.new()
	link_row.add_theme_constant_override("separation", 8)
	create_box.add_child(link_row)

	_pvp_link_label = Label.new()
	_pvp_link_label.text = "Link mời: ---"
	_pvp_link_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_link_label.clip_text = true
	_pvp_link_label.add_theme_font_size_override("font_size", 12)
	_pvp_link_label.add_theme_color_override("font_color", CartoonUITheme.INK_MUTED)
	link_row.add_child(_pvp_link_label)

	_pvp_copy_link_btn = Button.new()
	_pvp_copy_link_btn.text = "Copy Link"
	_pvp_copy_link_btn.disabled = true
	CartoonUITheme.style_button(_pvp_copy_link_btn, "blue")
	_pvp_copy_link_btn.pressed.connect(_on_copy_room_link)
	link_row.add_child(_pvp_copy_link_btn)

	# Panel Tham Gia Phòng
	var join_panel := PanelContainer.new()
	join_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_panel.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(18, 16, Color(0.95, 0.98, 1.0, 1.0)))
	top_row.add_child(join_panel)

	var join_box := VBoxContainer.new()
	join_box.add_theme_constant_override("separation", 10)
	join_panel.add_child(join_box)

	var join_title := Label.new()
	join_title.text = "THAM GIA BẰNG MÃ PHÒNG"
	join_title.add_theme_font_size_override("font_size", 16)
	join_title.add_theme_color_override("font_color", CartoonUITheme.ACCENT_BLUE)
	join_box.add_child(join_title)

	var code_input_row := HBoxContainer.new()
	code_input_row.add_theme_constant_override("separation", 8)
	join_box.add_child(code_input_row)

	_pvp_room_code_input = LineEdit.new()
	_pvp_room_code_input.placeholder_text = "Nhập mã phòng (VD: K7P9M2)"
	_pvp_room_code_input.max_length = 8
	_pvp_room_code_input.custom_minimum_size = Vector2(0, 40)
	_pvp_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_input_row.add_child(_pvp_room_code_input)

	var paste_btn := Button.new()
	paste_btn.text = "Dán"
	paste_btn.custom_minimum_size = Vector2(74, 40)
	CartoonUITheme.style_button(paste_btn, "paper")
	paste_btn.pressed.connect(_on_paste_room_code)
	code_input_row.add_child(paste_btn)

	_mount_web_paste_listener()

	var join_btn := Button.new()
	join_btn.text = "Vào Phòng"
	join_btn.custom_minimum_size = Vector2(0, 44)
	CartoonUITheme.style_button(join_btn, "green", "play", 18)
	join_btn.pressed.connect(_on_pvp_join_pressed)
	join_box.add_child(join_btn)

	_pvp_status_label = Label.new()
	_pvp_status_label.text = "Sẵn sàng đấu PvP."
	_pvp_status_label.add_theme_font_size_override("font_size", 13)
	_pvp_status_label.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	page.add_child(_pvp_status_label)

	# Panel Phòng Chờ (Lobby) kiểu sổ tay notebook.png
	_pvp_lobby_box = PanelContainer.new()
	_pvp_lobby_box.visible = false
	_pvp_lobby_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pvp_lobby_box.add_theme_stylebox_override("panel", CartoonUITheme.make_notebook_panel_style(36, 18, 16))
	page.add_child(_pvp_lobby_box)

	var lobby_v := VBoxContainer.new()
	lobby_v.add_theme_constant_override("separation", 12)
	_pvp_lobby_box.add_child(lobby_v)

	var lobby_title := Label.new()
	lobby_title.text = "PHÒNG CHỜ ĐẤU TRỰC TUYẾN"
	lobby_title.add_theme_font_size_override("font_size", 17)
	lobby_title.add_theme_color_override("font_color", CartoonUITheme.ACCENT_AMBER)
	lobby_v.add_child(lobby_title)

	_pvp_host_label = Label.new()
	_pvp_host_label.add_theme_font_size_override("font_size", 15)
	_pvp_host_label.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	lobby_v.add_child(_pvp_host_label)

	_pvp_guest_label = Label.new()
	_pvp_guest_label.add_theme_font_size_override("font_size", 15)
	_pvp_guest_label.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	lobby_v.add_child(_pvp_guest_label)

	var lobby_actions := HBoxContainer.new()
	lobby_actions.add_theme_constant_override("separation", 12)
	lobby_v.add_child(lobby_actions)

	_pvp_ready_btn = Button.new()
	_pvp_ready_btn.text = "Sẵn Sàng Chiến Đấu"
	_pvp_ready_btn.custom_minimum_size = Vector2(220, 46)
	CartoonUITheme.style_button(_pvp_ready_btn, "green", "check", 18)
	_pvp_ready_btn.pressed.connect(_on_pvp_ready_pressed)
	lobby_actions.add_child(_pvp_ready_btn)

	_pvp_cancel_btn = Button.new()
	_pvp_cancel_btn.text = "Rời / Hủy Phòng"
	_pvp_cancel_btn.custom_minimum_size = Vector2(170, 46)
	CartoonUITheme.style_button(_pvp_cancel_btn, "red", "close", 18)
	_pvp_cancel_btn.pressed.connect(_on_pvp_cancel_pressed)
	lobby_actions.add_child(_pvp_cancel_btn)

	return page


func _ensure_pvp_client() -> void:
	if _pvp_client != null and is_instance_valid(_pvp_client):
		return
	_pvp_client = PvpClientScript.new()
	_pvp_client.token_refresh_callback = func() -> String:
		return _session.access_token if _session != null else ""
	add_child(_pvp_client)
	_pvp_client.auth_ok.connect(_on_pvp_auth_ok)
	_pvp_client.room_state_updated.connect(_on_pvp_room_state)
	_pvp_client.match_started.connect(_on_pvp_match_started)
	_pvp_client.ws_error.connect(_on_pvp_ws_error)
	_pvp_client.connection_closed.connect(func():
		_pvp_status_label.text = "Mất kết nối WebSocket phòng đấu."
	)


func _on_pvp_create_pressed() -> void:
	if _session.access_token.is_empty():
		_pvp_status_label.text = "Cần kết nối Backend (Online Mode) để tạo phòng."
		return
	_pvp_status_label.text = "Đang đồng bộ danh mục & tạo phòng..."
	await _ensure_fresh_token()
	var cat_res := await _api.fetch_catalog()
	if cat_res["ok"] and cat_res["data"] is Dictionary:
		_session.catalog.apply_remote_catalog(cat_res["data"])
	var deck_id := str(_session.get_active_deck().get("id", ""))
	var res := await _api.create_pvp_room(deck_id)
	if not res["ok"] or not (res["data"] is Dictionary):
		_pvp_status_label.text = "Tạo phòng thất bại (%d): %s" % [int(res.get("status", 0)), str(res.get("error", ""))]
		return
	_enter_pvp_lobby(res["data"])


func _on_pvp_join_pressed() -> void:
	if _session.access_token.is_empty():
		_pvp_status_label.text = "Cần kết nối Backend (Online Mode) để vào phòng."
		return
	var code := _pvp_room_code_input.text.strip_edges().to_upper()
	if code.is_empty():
		_pvp_status_label.text = "Vui lòng nhập Mã phòng."
		return
	_pvp_status_label.text = "Đang đồng bộ danh mục & vào phòng %s..." % code
	await _ensure_fresh_token()
	var cat_res := await _api.fetch_catalog()
	if cat_res["ok"] and cat_res["data"] is Dictionary:
		_session.catalog.apply_remote_catalog(cat_res["data"])
	var deck_id := str(_session.get_active_deck().get("id", ""))
	var res := await _api.join_pvp_room(code, deck_id)
	if not res["ok"] or not (res["data"] is Dictionary):
		_pvp_status_label.text = "Không vào được phòng (%d): %s" % [int(res.get("status", 0)), str(res.get("error", ""))]
		return
	_enter_pvp_lobby(res["data"])


func _enter_pvp_lobby(room: Dictionary) -> void:
	_pvp_current_room = room
	_pvp_is_ready = false
	var code := str(room.get("roomCode", ""))
	_pvp_code_label.text = "Mã phòng: %s" % code
	_pvp_link_label.text = _build_invite_link(code)
	_pvp_copy_code_btn.disabled = false
	_pvp_copy_link_btn.disabled = false
	_pvp_lobby_box.visible = true
	_update_pvp_lobby_labels(room)
	_ensure_pvp_client()
	_pvp_client.connect_to_room(_session.base_url, _session.access_token, code)


func _on_pvp_auth_ok(my_team: String, room_code: String) -> void:
	_session.pvp_my_team = my_team
	_session.pvp_room_code = room_code
	_pvp_status_label.text = "Đã kết nối phòng %s (Phe: %s)." % [room_code, my_team]


func _on_pvp_room_state(room: Dictionary) -> void:
	_pvp_current_room = room
	_update_pvp_lobby_labels(room)


func _update_pvp_lobby_labels(room: Dictionary) -> void:
	var host_name := str(room.get("hostDisplayName", "Chủ phòng"))
	var host_ready := bool(room.get("hostReady", false))
	_pvp_host_label.text = "Chủ phòng (HOST): %s  —  %s" % [
		host_name,
		"[ĐÃ SẴN SÀNG]" if host_ready else "[Chưa sẵn sàng]"
	]
	var guest_name = room.get("guestDisplayName", null)
	if guest_name == null or str(guest_name).is_empty():
		_pvp_guest_label.text = "Khách (GUEST): Đang chờ người chơi khác nhập mã hoặc bấm link..."
		_pvp_ready_btn.disabled = true
	else:
		var guest_ready := bool(room.get("guestReady", false))
		_pvp_guest_label.text = "Khách (GUEST): %s  —  %s" % [
			str(guest_name),
			"[ĐÃ SẴN SÀNG]" if guest_ready else "[Chưa sẵn sàng]"
		]
		_pvp_ready_btn.disabled = false
	_pvp_ready_btn.text = "Hủy Sẵn Sàng" if _pvp_is_ready else "Sẵn Sàng Chiến Đấu"


func _on_pvp_ready_pressed() -> void:
	if _pvp_client == null:
		return
	_pvp_is_ready = not _pvp_is_ready
	_pvp_client.send_set_ready(_pvp_is_ready)
	_pvp_ready_btn.text = "Hủy Sẵn Sàng" if _pvp_is_ready else "Sẵn Sàng Chiến Đấu"


func _on_pvp_cancel_pressed() -> void:
	var code := str(_pvp_current_room.get("roomCode", ""))
	if not code.is_empty():
		await _api.cancel_pvp_room(code)
	if _pvp_client != null:
		_pvp_client.close_connection()
	_pvp_lobby_box.visible = false
	_pvp_code_label.text = "Mã phòng: ---"
	_pvp_link_label.text = "Link mời: ---"
	_pvp_copy_code_btn.disabled = true
	_pvp_copy_link_btn.disabled = true
	_pvp_status_label.text = "Đã rời phòng."


func _on_pvp_match_started(data: Dictionary) -> void:
	_session.battle_mode = "PVP"
	_session.pvp_initial_match_data = data
	if _pvp_client != null:
		_pvp_client.pause_dispatch()
		if _pvp_client.get_parent() == self:
			remove_child(_pvp_client)
			get_tree().root.add_child(_pvp_client)
	_session.pvp_client = _pvp_client
	get_tree().change_scene_to_file("res://scenes/battle/battle_scene.tscn")


func _on_pvp_ws_error(code: String, message: String) -> void:
	_pvp_status_label.text = "Lỗi [%s]: %s" % [code, message]


func _build_invite_link(room_code: String) -> String:
	if OS.has_feature("web"):
		var ref_origin := str(JavaScriptBridge.eval("document.referrer ? new URL(document.referrer).origin : window.location.origin"))
		if ref_origin.is_empty() or ref_origin == "null":
			ref_origin = "http://localhost:3000"
		if ref_origin.ends_with(":3001"):
			return "%s/?room=%s" % [ref_origin, room_code]
		return "%s/play/card-war?room=%s" % [ref_origin, room_code]
	return "http://localhost:3000/play/card-war?room=%s" % room_code


func _on_copy_room_code() -> void:
	var code := str(_pvp_current_room.get("roomCode", ""))
	if not code.is_empty():
		DisplayServer.clipboard_set(code)
		_pvp_status_label.text = "Đã copy mã phòng: %s" % code


func _on_copy_room_link() -> void:
	var code := str(_pvp_current_room.get("roomCode", ""))
	if not code.is_empty():
		var link := _build_invite_link(code)
		DisplayServer.clipboard_set(link)
		_pvp_status_label.text = "Đã copy link mời: %s" % link


func _on_paste_room_code() -> void:
	if OS.has_feature("web"):
		_pvp_paste_js_cb = JavaScriptBridge.create_callback(_on_web_clipboard_text)
		var win := JavaScriptBridge.get_interface("window")
		win._cardWarOnPasteText = _pvp_paste_js_cb
		JavaScriptBridge.eval("""
			(function() {
				if (navigator.clipboard && navigator.clipboard.readText) {
					navigator.clipboard.readText().then(function(txt) {
						if (window._cardWarOnPasteText) window._cardWarOnPasteText(String(txt || ''));
					}).catch(function() {
						var manual = window.prompt('Dán mã phòng vào đây:');
						if (manual !== null && window._cardWarOnPasteText) window._cardWarOnPasteText(String(manual));
					});
				} else {
					var manual = window.prompt('Dán mã phòng vào đây:');
					if (manual !== null && window._cardWarOnPasteText) window._cardWarOnPasteText(String(manual));
				}
			})();
		""")
		return
	_apply_pasted_room_code(DisplayServer.clipboard_get())


func _mount_web_paste_listener() -> void:
	if not OS.has_feature("web"):
		return
	_pvp_paste_js_cb = JavaScriptBridge.create_callback(_on_web_clipboard_text)
	var win := JavaScriptBridge.get_interface("window")
	win._cardWarOnPasteText = _pvp_paste_js_cb
	JavaScriptBridge.eval("""
		(function() {
			if (window._cardWarPasteMounted) return;
			window._cardWarPasteMounted = true;
			window.addEventListener('paste', function(e) {
				var txt = (e.clipboardData || window.clipboardData)?.getData('text') || '';
				if (txt && window._cardWarOnPasteText) {
					window._cardWarOnPasteText(String(txt));
				}
			});
		})();
	""")


func _on_web_clipboard_text(args: Array) -> void:
	if args.is_empty():
		return
	_apply_pasted_room_code(str(args[0]))


func _apply_pasted_room_code(raw_text: String) -> void:
	if _pvp_room_code_input == null:
		return
	var cleaned := raw_text.strip_edges().to_upper()
	var room_pos := cleaned.find("ROOM=")
	if room_pos >= 0:
		cleaned = cleaned.substr(room_pos + 5)
		var amp := cleaned.find("&")
		if amp >= 0:
			cleaned = cleaned.substr(0, amp)
	if cleaned.length() > 8:
		cleaned = cleaned.substr(0, 8)
	if not cleaned.is_empty():
		_pvp_room_code_input.text = cleaned
		_pvp_room_code_input.grab_focus()
		_pvp_room_code_input.caret_column = cleaned.length()


static func _make_icon_rect(icon_name: String, px: int = 18) -> TextureRect:
	var tex := CartoonUITheme.load_icon(icon_name, px)
	if tex == null:
		return null
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(px, px)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


static func _difficulty_color(diff: String) -> Color:
	match diff:
		"TRÙM CUỐI", "BOSS":
			return CartoonUITheme.ACCENT_RED
		"THÁCH ĐẤU", "CHALLENGER":
			return CartoonUITheme.ACCENT_AMBER
		_:
			return CartoonUITheme.ACCENT_GREEN


static func _difficulty_card_tint(diff: String) -> Color:
	match diff:
		"TRÙM CUỐI", "BOSS":
			return Color(1.0, 0.96, 0.96, 1.0)
		"THÁCH ĐẤU", "CHALLENGER":
			return Color(1.0, 0.985, 0.93, 1.0)
		_:
			return Color(0.96, 1.0, 0.96, 1.0)
