extends Control

## Sảnh chính (MainMenu) hoàn toàn Tiếng Việt: Chọn Màn, Xây Bộ Bài, Bộ Sưu Tập, Lịch Sử Đấu.

var _session: GameSession
var _api: ApiClient

var _profile_label: Label
var _status_badge: Label
var _creator_btn: Button
var _tab_container: TabContainer

# Bộ bài đang chỉnh sửa
var _deck_name_edit: LineEdit
var _draft_creatures: Array[String] = []
var _draft_cards: Array[String] = []
var _deck_status_label: Label
var _deck_creatures_box: HFlowContainer
var _deck_cards_grid: VBoxContainer
var _deck_count_label: Label

const CardDictionaryScene = preload("res://scenes/card_dictionary/card_dictionary.gd")
const PvpClientScript = preload("res://scripts/platform/pvp_client.gd")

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

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.11, 0.19, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# Thanh tiêu đề
	var header_panel := PanelContainer.new()
	var h_style := StyleBoxFlat.new()
	h_style.bg_color = Color(0.12, 0.16, 0.27, 1.0)
	h_style.border_width_left = 3
	h_style.border_width_top = 3
	h_style.border_width_right = 3
	h_style.border_width_bottom = 3
	h_style.border_color = Color(0.32, 0.42, 0.65)
	h_style.corner_radius_top_left = 12
	h_style.corner_radius_top_right = 12
	h_style.corner_radius_bottom_left = 12
	h_style.corner_radius_bottom_right = 12
	h_style.content_margin_left = 18
	h_style.content_margin_right = 18
	h_style.content_margin_top = 12
	h_style.content_margin_bottom = 12
	header_panel.add_theme_stylebox_override("panel", h_style)
	root.add_child(header_panel)

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 18)
	header_panel.add_child(h_row)

	var title := Label.new()
	title.text = "ARCADIA: ĐẠI CHIẾN THẺ BÀI"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	h_row.add_child(title)

	_profile_label = Label.new()
	_profile_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_label.clip_text = true
	_profile_label.add_theme_font_size_override("font_size", 14)
	_profile_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	h_row.add_child(_profile_label)

	_status_badge = Label.new()
	_status_badge.add_theme_font_size_override("font_size", 13)
	h_row.add_child(_status_badge)

	var dict_btn := Button.new()
	dict_btn.text = "Từ Điển Thẻ"
	dict_btn.custom_minimum_size = Vector2(124, 34)
	dict_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/card_dictionary/card_dictionary.tscn"))
	h_row.add_child(dict_btn)

	_creator_btn = Button.new()
	_creator_btn.text = "+ Tạo & Sửa Thẻ"
	_creator_btn.custom_minimum_size = Vector2(142, 34)
	_creator_btn.visible = _session.is_admin()
	_creator_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/card_creator/card_creator.tscn"))
	h_row.add_child(_creator_btn)

	var sync_btn := Button.new()
	sync_btn.text = "Đồng Bộ"
	sync_btn.custom_minimum_size = Vector2(96, 34)
	sync_btn.pressed.connect(_on_sync_pressed)
	h_row.add_child(sync_btn)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tab_container)

	_tab_container.add_child(_build_stages_tab())
	_tab_container.add_child(_build_pvp_tab())
	_tab_container.add_child(_build_dictionary_tab())
	_tab_container.add_child(_build_deck_builder_tab())
	_tab_container.add_child(_build_collection_tab())
	_tab_container.add_child(_build_history_tab())


func _build_dictionary_tab() -> Control:
	_dictionary_tab = CardDictionaryScene.new()
	_dictionary_tab.name = "Từ Điển Thẻ"
	_dictionary_tab.embedded_in_tab = true
	return _dictionary_tab


func _build_stages_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Chiến Đấu (Chọn Màn)"
	page.add_theme_constant_override("separation", 16)

	var intro := Label.new()
	intro.text = "Chọn ải PvE để bước vào chiến trường 5 Land (Không Energy — Mỗi quái vật đánh 1 lần/lượt vào ô đối diện):"
	intro.add_theme_font_size_override("font_size", 15)
	intro.add_theme_color_override("font_color", Color(0.86, 0.90, 0.98))
	page.add_child(intro)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)

	for i in range(_session.catalog.stages.size()):
		var stage: StageDef = _session.catalog.stages[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.14, 0.18, 0.29, 1.0)
		st.border_width_left = 3
		st.border_width_top = 3
		st.border_width_right = 3
		st.border_width_bottom = 3
		st.border_color = _difficulty_color(stage.difficulty)
		st.corner_radius_top_left = 14
		st.corner_radius_top_right = 14
		st.corner_radius_bottom_left = 14
		st.corner_radius_bottom_right = 14
		st.content_margin_left = 20
		st.content_margin_right = 20
		st.content_margin_top = 20
		st.content_margin_bottom = 20
		card.add_theme_stylebox_override("panel", st)
		row.add_child(card)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 12)
		card.add_child(vbox)

		var diff := Label.new()
		diff.text = "[ %s ]" % stage.difficulty
		diff.add_theme_font_size_override("font_size", 14)
		diff.add_theme_color_override("font_color", _difficulty_color(stage.difficulty))
		vbox.add_child(diff)

		var s_name := Label.new()
		s_name.text = stage.display_name
		s_name.add_theme_font_size_override("font_size", 22)
		s_name.add_theme_color_override("font_color", Color.WHITE)
		vbox.add_child(s_name)

		var sub := Label.new()
		sub.text = stage.subtitle
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", Color(0.80, 0.85, 0.94))
		vbox.add_child(sub)

		var enemies_names: PackedStringArray = PackedStringArray()
		for code in stage.enemy_creatures:
			var def := _session.catalog.get_creature(code)
			enemies_names.append(def.display_name if def != null else code)

		var enemies_lbl := Label.new()
		enemies_lbl.text = "Quái chủ lực của địch:\n• " + "\n• ".join(enemies_names)
		enemies_lbl.add_theme_font_size_override("font_size", 14)
		enemies_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.72))
		vbox.add_child(enemies_lbl)

		var reward_lbl := Label.new()
		reward_lbl.text = "Thưởng chiến thắng: +%d EXP  |  +%d Vàng" % [stage.reward_exp, stage.reward_gold]
		reward_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		reward_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		reward_lbl.add_theme_font_size_override("font_size", 15)
		reward_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
		vbox.add_child(reward_lbl)

		var play_btn := Button.new()
		play_btn.text = "VÀO TRẬN NGAY"
		play_btn.custom_minimum_size = Vector2(0, 46)
		var stage_idx := i
		play_btn.pressed.connect(func(): _launch_battle(stage_idx))
		vbox.add_child(play_btn)

	return page


func _build_deck_builder_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Xây Bộ Bài"
	page.add_theme_constant_override("separation", 12)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	page.add_child(top_bar)

	var name_lbl := Label.new()
	name_lbl.text = "Tên Bộ Bài:"
	top_bar.add_child(name_lbl)

	_deck_name_edit = LineEdit.new()
	_deck_name_edit.text = str(_session.get_active_deck().get("name", "Đội Hình Khởi Đầu"))
	_deck_name_edit.custom_minimum_size = Vector2(260, 34)
	top_bar.add_child(_deck_name_edit)

	_deck_count_label = Label.new()
	_deck_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_count_label.add_theme_font_size_override("font_size", 15)
	top_bar.add_child(_deck_count_label)

	var save_btn := Button.new()
	save_btn.text = "Lưu Bộ Bài"
	save_btn.custom_minimum_size = Vector2(140, 38)
	save_btn.pressed.connect(_on_save_deck_pressed)
	top_bar.add_child(save_btn)

	_deck_status_label = Label.new()
	_deck_status_label.add_theme_font_size_override("font_size", 13)
	_deck_status_label.add_theme_color_override("font_color", Color(0.70, 0.88, 1.0))
	page.add_child(_deck_status_label)

	var card_title := Label.new()
	card_title.text = "Lắp Bộ Bài (Tối thiểu 15 lá — Quái Vật + Phép, tối đa 3 bản sao mỗi lá):"
	card_title.add_theme_font_size_override("font_size", 15)
	page.add_child(card_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)

	_deck_cards_grid = VBoxContainer.new()
	_deck_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_cards_grid.add_theme_constant_override("separation", 6)
	scroll.add_child(_deck_cards_grid)

	return page


func _build_collection_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Bộ Sưu Tập"
	_collection_box = VBoxContainer.new()
	_collection_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collection_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_collection_box)
	return scroll


func _build_history_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Lịch Sử Đấu"
	page.add_theme_constant_override("separation", 10)

	var refresh_btn := Button.new()
	refresh_btn.text = "Tải Lại Lịch Sử"
	refresh_btn.custom_minimum_size = Vector2(160, 34)
	refresh_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	refresh_btn.pressed.connect(_load_history)
	page.add_child(refresh_btn)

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
	_profile_label.text = "%s%s   •   Cấp %d (%d/%d EXP)   •   Vàng: %d" % [
		_session.display_name, role_tag, _session.level, _session.exp, exp_needed, _session.gold
	]
	if _creator_btn != null:
		_creator_btn.visible = _session.is_admin()
	if _session.online_mode:
		_status_badge.text = "TRỰC TUYẾN (Backend :8081)"
		_status_badge.add_theme_color_override("font_color", Color(0.32, 0.94, 0.52))
	else:
		_status_badge.text = "CHẾ ĐỘ OFFLINE"
		_status_badge.add_theme_color_override("font_color", Color(1.0, 0.74, 0.28))


func _rebuild_deck_builder() -> void:
	for ch in _deck_cards_grid.get_children():
		ch.queue_free()

	var deck := _session.get_active_deck()
	_deck_count_label.text = "Số lá trong bộ bài: %d (Tối thiểu 15)   |   Phiên bản: v%d" % [
		_draft_cards.size(), int(deck.get("version", 0))
	]
	if _draft_cards.size() >= 15:
		_deck_count_label.add_theme_color_override("font_color", Color(0.42, 0.96, 0.56))
	else:
		_deck_count_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.28))

	for code in _session.catalog.cards.keys():
		var card: CardDef = _session.catalog.get_card(code)
		var owned_qty := int(_session.owned_cards.get(code, 3))
		var in_deck := _count_in_draft(code)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_deck_cards_grid.add_child(row)

		var type_vi := "QUÁI VẬT" if card.is_creature_card() else "PHÉP"
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text = "[%s] %s — %s   |   Sở hữu: %d" % [
			type_vi, card.display_name, card.description, owned_qty
		]
		row.add_child(lbl)

		var minus_btn := Button.new()
		minus_btn.text = "-"
		minus_btn.custom_minimum_size = Vector2(36, 30)
		minus_btn.disabled = in_deck <= 0
		var cc := str(code)
		minus_btn.pressed.connect(func(): _change_draft_card(cc, -1))
		row.add_child(minus_btn)

		var qty_lbl := Label.new()
		qty_lbl.text = " %d / 3 " % in_deck
		qty_lbl.custom_minimum_size = Vector2(56, 0)
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(qty_lbl)

		var plus_btn := Button.new()
		plus_btn.text = "+"
		plus_btn.custom_minimum_size = Vector2(36, 30)
		plus_btn.disabled = in_deck >= mini(3, owned_qty) or _draft_cards.size() >= 60
		plus_btn.pressed.connect(func(): _change_draft_card(cc, 1))
		row.add_child(plus_btn)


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
	if _draft_creatures.size() == 3:
		return
	_draft_creatures.clear()
	for code in _session.owned_creatures:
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
	if _draft_cards.size() < 15:
		_deck_status_label.text = "Bộ bài cần có tối thiểu 15 lá bài (hiện có %d/15)!" % _draft_cards.size()
		return
	_ensure_valid_background_creatures()

	var active := _session.get_active_deck()
	var deck_id := str(active.get("id", ""))
	var version := int(active.get("version", 0))
	var new_name := _deck_name_edit.text.strip_edges()
	if new_name.is_empty():
		new_name = "Đội Hình Của Tôi"

	if not _session.online_mode or _session.has_custom_content(_draft_creatures, _draft_cards):
		active["name"] = new_name
		active["creatureCodes"] = _draft_creatures.duplicate()
		active["cardCodes"] = _draft_cards.duplicate()
		active["version"] = version + 1
		_session.save_local_custom_deck(active)
		_deck_status_label.text = "Đã lưu bộ bài cục bộ (bao gồm thẻ tự tạo) — sẵn sàng chiến đấu!"
		_rebuild_deck_builder()
		return

	_deck_status_label.text = "Đang lưu bộ bài lên máy chủ (v%d)..." % version
	var res := await _api.update_deck(deck_id, new_name, _draft_creatures, _draft_cards, version)
	if res["ok"] and res["data"] is Dictionary:
		_session.replace_deck(res["data"])
		_load_deck_draft_from_session()
		_deck_status_label.text = "Lưu thành công! Phiên bản mới: v%d" % int(res["data"].get("version", version + 1))
		_rebuild_deck_builder()
	elif int(res["status"]) == 409:
		_deck_status_label.text = "Xung đột phiên bản (409)! Đang tải lại bộ bài mới nhất..."
		await _on_sync_pressed()
	else:
		_deck_status_label.text = "Lưu thất bại: %s" % str(res["error"])


func _rebuild_collection() -> void:
	for ch in _collection_box.get_children():
		ch.queue_free()

	var h1 := Label.new()
	h1.text = "QUÁI VẬT (%d / %d Đã Mở Khóa)" % [_session.owned_creatures.size(), _session.catalog.creatures.size()]
	h1.add_theme_font_size_override("font_size", 18)
	h1.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	_collection_box.add_child(h1)

	for code in _session.catalog.creatures.keys():
		var c: CreatureDef = _session.catalog.get_creature(code)
		var owned := _session.owned_creatures.has(code)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s  %s [%s] — HP %d | ATK %d | DEF %d\n   • Nội tại (%s): %s\n   • Kĩ năng (%s): %s" % [
			"[ĐÃ SỞ HỮU]" if owned else "[CHƯA MỞ]",
			c.display_name, c.faction, c.base_hp, c.base_atk, c.base_def,
			c.passive_name, c.passive_description,
			c.skill_name, c.skill_description
		]
		lbl.add_theme_color_override("font_color", Color.WHITE if owned else Color(0.55, 0.58, 0.66))
		_collection_box.add_child(lbl)

	var h2 := Label.new()
	h2.text = "\nKHO THẺ BÀI ĐANG SỞ HỮU (%d Loại Bài — bấm vào thẻ để chỉnh sửa)" % _session.catalog.cards.size()
	h2.add_theme_font_size_override("font_size", 18)
	h2.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	_collection_box.add_child(h2)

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
		slot.custom_minimum_size = Vector2(sw + 4, sh + 22)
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
		qty_lbl.position = Vector2(0, sh + 2)
		qty_lbl.size = Vector2(sw + 4, 18)
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qty_lbl.text = "Sở hữu: x%d" % qty
		qty_lbl.add_theme_font_size_override("font_size", 12)
		qty_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
		slot.add_child(qty_lbl)


func _load_history() -> void:
	for ch in _history_box.get_children():
		ch.queue_free()

	if not _session.online_mode:
		var lbl := Label.new()
		lbl.text = "Chế độ Offline: hãy bật Card War Backend (:8081) với profile 'dev' để lưu Lịch Sử Đấu."
		lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.68))
		_history_box.add_child(lbl)
		return

	var res := await _api.fetch_match_history("", 20)
	if not res["ok"] or not (res["data"] is Dictionary):
		var err_lbl := Label.new()
		err_lbl.text = "Không tải được lịch sử: %s" % str(res["error"])
		_history_box.add_child(err_lbl)
		return

	var items: Array = res["data"].get("items", [])
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Chưa có trận đấu nào. Hãy chọn màn ở tab Chiến Đấu để bắt đầu!"
		_history_box.add_child(empty_lbl)
		return

	for item in items:
		if not (item is Dictionary):
			continue
		var lbl := Label.new()
		var res_str := str(item.get("result", ""))
		var res_vi := "THẮNG" if res_str == "WIN" else "THUA"
		lbl.text = "[%s]  Ải: %s  |  Điểm: %d  |  +%d EXP  +%d Vàng  |  %d giây" % [
			res_vi,
			str(item.get("stageCode", "")),
			int(item.get("score", 0)),
			int(item.get("expGained", 0)),
			int(item.get("goldGained", 0)),
			int(item.get("durationSeconds", 0)),
		]
		lbl.add_theme_color_override("font_color", Color(0.36, 0.94, 0.54) if res_str == "WIN" else Color(1.0, 0.48, 0.44))
		_history_box.add_child(lbl)


func _on_sync_pressed() -> void:
	if not _session.online_mode:
		return
	var cat_res := await _api.fetch_catalog()
	if cat_res["ok"] and cat_res["data"] is Dictionary:
		_session.catalog.apply_remote_catalog(cat_res["data"])
	var res := await _api.fetch_player_state()
	if res["ok"] and res["data"] is Dictionary:
		_session.apply_player_state(res["data"])
		_load_deck_draft_from_session()
		_deck_name_edit.text = str(_session.get_active_deck().get("name", "Đội Hình Khởi Đầu"))
		_refresh_profile_bar()
		_rebuild_deck_builder()
		_rebuild_collection()
		if _dictionary_tab != null:
			_dictionary_tab.refresh_dictionary()
		_load_history()


func _launch_battle(stage_idx: int) -> void:
	_session.battle_mode = "PVE"
	_session.selected_stage_index = stage_idx
	get_tree().change_scene_to_file("res://scenes/battle/battle_scene.tscn")


func _build_pvp_tab() -> Control:
	var page := VBoxContainer.new()
	page.name = "Đấu Online (PvP)"
	page.add_theme_constant_override("separation", 14)

	var intro := Label.new()
	intro.text = "Tạo phòng đấu trực tuyến với bạn bè hoặc nhập Mã phòng / bấm Link mời để tham gia (Server-Authoritative):"
	intro.add_theme_font_size_override("font_size", 15)
	intro.add_theme_color_override("font_color", Color(0.86, 0.90, 0.98))
	page.add_child(intro)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	page.add_child(top_row)

	# Panel Tạo Phòng
	var create_panel := PanelContainer.new()
	create_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cp_style := StyleBoxFlat.new()
	cp_style.bg_color = Color(0.14, 0.18, 0.29, 1.0)
	cp_style.border_width_left = 2
	cp_style.border_width_top = 2
	cp_style.border_width_right = 2
	cp_style.border_width_bottom = 2
	cp_style.border_color = Color(0.32, 0.65, 0.96)
	cp_style.corner_radius_top_left = 12
	cp_style.corner_radius_top_right = 12
	cp_style.corner_radius_bottom_left = 12
	cp_style.corner_radius_bottom_right = 12
	cp_style.content_margin_left = 16
	cp_style.content_margin_right = 16
	cp_style.content_margin_top = 14
	cp_style.content_margin_bottom = 14
	create_panel.add_theme_stylebox_override("panel", cp_style)
	top_row.add_child(create_panel)

	var create_box := VBoxContainer.new()
	create_box.add_theme_constant_override("separation", 10)
	create_panel.add_child(create_box)

	var create_title := Label.new()
	create_title.text = "TẠO PHÒNG ĐẤU MỚI"
	create_title.add_theme_font_size_override("font_size", 16)
	create_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	create_box.add_child(create_title)

	var create_btn := Button.new()
	create_btn.text = "+ Tạo Phòng Ngay"
	create_btn.custom_minimum_size = Vector2(0, 40)
	create_btn.pressed.connect(_on_pvp_create_pressed)
	create_box.add_child(create_btn)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	create_box.add_child(code_row)

	_pvp_code_label = Label.new()
	_pvp_code_label.text = "Mã phòng: ---"
	_pvp_code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_code_label.add_theme_font_size_override("font_size", 16)
	_pvp_code_label.add_theme_color_override("font_color", Color(0.38, 0.96, 0.58))
	code_row.add_child(_pvp_code_label)

	_pvp_copy_code_btn = Button.new()
	_pvp_copy_code_btn.text = "Copy Mã"
	_pvp_copy_code_btn.disabled = true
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
	_pvp_link_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.98))
	link_row.add_child(_pvp_link_label)

	_pvp_copy_link_btn = Button.new()
	_pvp_copy_link_btn.text = "Copy Link"
	_pvp_copy_link_btn.disabled = true
	_pvp_copy_link_btn.pressed.connect(_on_copy_room_link)
	link_row.add_child(_pvp_copy_link_btn)

	# Panel Tham Gia Phòng
	var join_panel := PanelContainer.new()
	join_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_panel.add_theme_stylebox_override("panel", cp_style)
	top_row.add_child(join_panel)

	var join_box := VBoxContainer.new()
	join_box.add_theme_constant_override("separation", 10)
	join_panel.add_child(join_box)

	var join_title := Label.new()
	join_title.text = "THAM GIA BẰNG MÃ PHÒNG"
	join_title.add_theme_font_size_override("font_size", 16)
	join_title.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	join_box.add_child(join_title)

	var code_input_row := HBoxContainer.new()
	code_input_row.add_theme_constant_override("separation", 8)
	join_box.add_child(code_input_row)

	_pvp_room_code_input = LineEdit.new()
	_pvp_room_code_input.placeholder_text = "Nhập mã phòng (VD: K7P9M2)"
	_pvp_room_code_input.max_length = 8
	_pvp_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_input_row.add_child(_pvp_room_code_input)

	var paste_btn := Button.new()
	paste_btn.text = "Dán"
	paste_btn.custom_minimum_size = Vector2(64, 0)
	paste_btn.pressed.connect(_on_paste_room_code)
	code_input_row.add_child(paste_btn)

	_mount_web_paste_listener()

	var join_btn := Button.new()
	join_btn.text = "Vào Phòng"
	join_btn.custom_minimum_size = Vector2(0, 40)
	join_btn.pressed.connect(_on_pvp_join_pressed)
	join_box.add_child(join_btn)

	_pvp_status_label = Label.new()
	_pvp_status_label.text = "Sẵn sàng đấu PvP."
	_pvp_status_label.add_theme_font_size_override("font_size", 13)
	_pvp_status_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	page.add_child(_pvp_status_label)

	# Panel Phòng Chờ (Lobby)
	_pvp_lobby_box = PanelContainer.new()
	_pvp_lobby_box.visible = false
	_pvp_lobby_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pvp_lobby_box.add_theme_stylebox_override("panel", cp_style)
	page.add_child(_pvp_lobby_box)

	var lobby_v := VBoxContainer.new()
	lobby_v.add_theme_constant_override("separation", 12)
	_pvp_lobby_box.add_child(lobby_v)

	var lobby_title := Label.new()
	lobby_title.text = "PHÒNG CHỜ ĐẤU TRỰC TUYẾN"
	lobby_title.add_theme_font_size_override("font_size", 16)
	lobby_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	lobby_v.add_child(lobby_title)

	_pvp_host_label = Label.new()
	_pvp_host_label.add_theme_font_size_override("font_size", 15)
	lobby_v.add_child(_pvp_host_label)

	_pvp_guest_label = Label.new()
	_pvp_guest_label.add_theme_font_size_override("font_size", 15)
	lobby_v.add_child(_pvp_guest_label)

	var lobby_actions := HBoxContainer.new()
	lobby_actions.add_theme_constant_override("separation", 12)
	lobby_v.add_child(lobby_actions)

	_pvp_ready_btn = Button.new()
	_pvp_ready_btn.text = "Sẵn Sàng Chiến Đấu"
	_pvp_ready_btn.custom_minimum_size = Vector2(200, 44)
	_pvp_ready_btn.pressed.connect(_on_pvp_ready_pressed)
	lobby_actions.add_child(_pvp_ready_btn)

	_pvp_cancel_btn = Button.new()
	_pvp_cancel_btn.text = "Rời / Hủy Phòng"
	_pvp_cancel_btn.custom_minimum_size = Vector2(150, 44)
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
	_pvp_status_label.text = "Đang tạo phòng..."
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
	_pvp_status_label.text = "Đang vào phòng %s..." % code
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


static func _difficulty_color(diff: String) -> Color:
	match diff:
		"TRÙM CUỐI", "BOSS":
			return Color(0.96, 0.30, 0.28)
		"THÁCH ĐẤU", "CHALLENGER":
			return Color(0.98, 0.72, 0.22)
		_:
			return Color(0.30, 0.86, 0.50)
