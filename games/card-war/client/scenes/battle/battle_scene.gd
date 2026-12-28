extends Control

const PvpPresenterScript = preload("res://scripts/pvp/pvp_battle_presenter.gd")
const SpellCastOverlayScript = preload("res://scripts/ui/spell_cast_overlay.gd")

## BattleScene 5-Land (không Energy, toàn bộ Tiếng Việt).
## Quy trình 1 lượt: Rút bài (tự động) -> Đặt Quái Vật -> Dùng Phép -> Kĩ Năng -> Tấn Công -> Kết Thúc Lượt.

var _session: GameSession
var _api: ApiClient
var _catalog: CatalogData
var _engine: CombatEngine
var _pvp_presenter: PvpPresenterScript
var _current_stage_index: int = 0
var _match_idempotency_key: String = ""
var _match_session_id: String = ""
var _match_start_msec: int = 0
var _pending_match_summary: Dictionary = {}
var _retry_submit_btn: Button

var _player_land_slots: Array[LandSlot] = []
var _enemy_land_slots: Array[LandSlot] = []
var _creature_nodes: Dictionary = {} # creature_id -> CreatureNode

var _selected_hand_index: int = -1
var _pending_skill_caster_id: String = ""
var _pending_spell_targets: PackedStringArray = PackedStringArray()
var _last_attack_land_index: int = 2
var _anim_queue: Array[Dictionary] = []
var _is_animating: bool = false
var _ai_running: bool = false
var _disp_player_hero_hp: int = 100
var _disp_enemy_hero_hp: int = 100

# Smooth Drag Physics state
var _drag_active: bool = false
var _drag_moved: bool = false
var _drag_hand_index: int = -1
var _drag_start_mouse: Vector2 = Vector2.ZERO
var _drag_origin_pos: Vector2 = Vector2.ZERO
var _drag_last_x: float = 0.0
var _drag_floating_card: CardUI = null
var _drag_source_card: CardUI = null

# UI controls
var _stage_selector: OptionButton
var _turn_label: Label
var _step_label: Label
var _player_hero_label: Label
var _enemy_hero_label: Label
var _deck_label: Label
var _banner_label: Label
var _hint_label: Label
var _end_turn_btn: Button
var _attack_all_btn: Button
var _grave_btn: Button
var _grave_modal: ColorRect
var _grave_title_lbl: Label
var _grave_list_box: VBoxContainer
var _pending_revive_hand_index: int = -1
var _pending_revive_grave_id: String = ""
var _pending_tribute_hand_index: int = -1
var _pending_tribute_land_index: int = -1
var _pending_tribute_lands: Array[int] = []
var _recent_player_sacrifice_ids: PackedStringArray = PackedStringArray()

var _hand_container: HBoxContainer
var _hand_card_uis: Array[CardUI] = []
var _hand_dock: Control
var _hand_tray_holder: VBoxContainer
var _hand_peek_btn: Button
var _hand_pin_btn: Button
var _hand_revealed: bool = false
var _hand_pinned: bool = false
var _hand_hide_timer: float = 0.0
var _hand_slide_y: float = 92.0
var _arena_wrapper: Control
var _arena_view: ArenaView
var _active_map: BattlefieldMapDef
var _map_back_layer: Control
var _slots_layer: Control
var _map_front_layer: Control
var _fx_layer: Node2D
var _spell_cutin_overlay: SpellCastOverlay
var _drag_overlay: _DragArrowOverlay
var _result_overlay: Control
var _result_title: Label
var _result_stats: Label


func _ready() -> void:
	_session = GameSession.get_or_create()
	_catalog = _session.catalog
	_api = ApiClient.new(_session.base_url, _session.access_token)
	add_child(_api)
	_build_layout()
	if _is_pvp():
		_init_pvp_match(_session.pvp_initial_match_data)
	else:
		_start_stage(_session.selected_stage_index)


func _is_pvp() -> bool:
	return _session != null and _session.battle_mode == "PVP" and _session.pvp_client != null


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = CartoonUITheme.get_theme()

	_active_map = _catalog.get_active_map() if _catalog != null else BattlefieldMapDef.new()

	_arena_view = _create_arena_view(_active_map)
	_arena_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	# HTTPRequest cần ở trong cây scene trước khi setup tải gói bản đồ 3D.
	add_child(_arena_view)
	_arena_view.setup(_active_map)
	_arena_view.slot_layout_changed.connect(_apply_arena_slot_rects)

	# Giữ tham chiếu _map_back_layer & _map_front_layer để tương thích ngược với 2D và test hiện có
	_map_back_layer = _arena_view.get_back_layer()
	if _map_back_layer == null:
		_map_back_layer = Control.new()
		_map_back_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_map_back_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_map_back_layer)

	# Vùng thả Phép toàn sân (responsive full rect)
	var arena_drop := _ArenaDropZone.new()
	arena_drop.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena_drop.card_dropped_on_arena.connect(_on_card_dropped_on_arena)
	add_child(arena_drop)

	# Lớp chứa 10 Ô Land (5 Địch, 5 Ta) định vị responsive theo ArenaView (2D hoặc 3D)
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
		p_slot.creature_card_dropped.connect(_on_creature_card_dropped_on_land)
		p_slot.land_clicked.connect(_on_land_clicked)
		p_slot.recall_pressed.connect(_on_recall_pressed)
		p_slot.skill_pressed.connect(_on_skill_pressed)
		p_slot.attack_pressed.connect(_on_attack_pressed)
		_slots_layer.add_child(p_slot)
		_player_land_slots.append(p_slot)

	# Lớp vật trang trí phía trước (FRONT — không cản thao tác chuột)
	_map_front_layer = _arena_view.get_front_layer()
	if _map_front_layer != null:
		if _map_front_layer.get_parent() != self:
			_map_front_layer.reparent(self)
	else:
		_map_front_layer = Control.new()
		_map_front_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_map_front_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_map_front_layer)

	# Khung HUD tối giản dạng 2 cụm nổi 2 góc trên (không còn thanh chắn ngang toàn màn hình!)
	var top_bar_container := MarginContainer.new()
	top_bar_container.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar_container.offset_bottom = 44
	top_bar_container.add_theme_constant_override("margin_left", 10)
	top_bar_container.add_theme_constant_override("margin_right", 10)
	top_bar_container.add_theme_constant_override("margin_top", 6)
	top_bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar_container.z_index = 42
	add_child(top_bar_container)

	var top_split := HBoxContainer.new()
	top_split.add_theme_constant_override("separation", 8)
	top_split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar_container.add_child(top_split)

	# Cụm góc trên-trái (bán trong suốt siêu gọn)
	var left_pill := PanelContainer.new()
	left_pill.add_theme_stylebox_override("panel", _make_minimal_glass_style())
	top_split.add_child(left_pill)

	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 6)
	left_pill.add_child(left_row)

	var menu_btn := Button.new()
	menu_btn.text = ""
	menu_btn.tooltip_text = "Về Menu chính"
	menu_btn.custom_minimum_size = Vector2(30, 26)
	CartoonUITheme.style_small_button(menu_btn, "paper", "home", 12)
	menu_btn.pressed.connect(func():
		if _is_pvp() and _pvp_presenter != null:
			if _engine != null and not _engine.turn_manager.is_game_over() and _pvp_presenter.client != null:
				_pvp_presenter.client.send_surrender()
			_pvp_presenter.cleanup()
		get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	)
	left_row.add_child(menu_btn)

	_stage_selector = OptionButton.new()
	_stage_selector.custom_minimum_size = Vector2(126, 26)
	_stage_selector.clip_text = true
	_stage_selector.add_theme_font_size_override("font_size", 11)
	for s in _catalog.stages:
		_stage_selector.add_item("%s [%s]" % [s.display_name, s.difficulty])
	_stage_selector.item_selected.connect(func(idx: int): _start_stage(idx))
	left_row.add_child(_stage_selector)

	_player_hero_label = _make_hud_label("Ta: 100", Color(0.68, 1.0, 0.72), 11)
	left_row.add_child(_player_hero_label)

	_enemy_hero_label = _make_hud_label("Địch: 100", Color(1.0, 0.74, 0.72), 11)
	left_row.add_child(_enemy_hero_label)

	_turn_label = _make_hud_label("LƯỢT 1", Color(1.0, 0.92, 0.50), 11)
	left_row.add_child(_turn_label)

	_step_label = _make_hud_label("1. Đặt Quái", Color(0.95, 0.96, 1.0), 11)
	left_row.add_child(_step_label)

	# Khoảng trống trung tâm hoàn toàn trong suốt để lộ trọn Nhà Bánh Gừng & cầu vồng
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_split.add_child(top_spacer)

	# Cụm góc trên-phải (bán trong suốt siêu gọn)
	var right_pill := PanelContainer.new()
	right_pill.add_theme_stylebox_override("panel", _make_minimal_glass_style())
	top_split.add_child(right_pill)

	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 6)
	right_pill.add_child(right_row)

	_deck_label = _make_hud_label("Kho: 10 | Bỏ: 0", Color(0.96, 0.94, 0.88), 11)
	right_row.add_child(_deck_label)

	_grave_btn = Button.new()
	_grave_btn.text = "Mộ 0/0"
	_grave_btn.tooltip_text = "Xem nghĩa địa quái vật đã bị phá hủy của cả 2 bên"
	_grave_btn.custom_minimum_size = Vector2(58, 26)
	CartoonUITheme.style_small_button(_grave_btn, "paper", "", 11)
	_grave_btn.pressed.connect(func(): _open_graveyard_modal(false, "ANY"))
	right_row.add_child(_grave_btn)

	_attack_all_btn = Button.new()
	_attack_all_btn.text = "⚔ Đánh Hết"
	_attack_all_btn.custom_minimum_size = Vector2(88, 26)
	CartoonUITheme.style_small_button(_attack_all_btn, "sun", "", 11)
	_attack_all_btn.pressed.connect(_on_attack_all_pressed)
	right_row.add_child(_attack_all_btn)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = "➡ Hết Lượt"
	_end_turn_btn.custom_minimum_size = Vector2(88, 26)
	CartoonUITheme.style_small_button(_end_turn_btn, "red", "", 11)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	right_row.add_child(_end_turn_btn)

	# Vùng phủ toàn màn hình cho thông báo & hướng dẫn (xuyên chuột 100%)
	_arena_wrapper = Control.new()
	_arena_wrapper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arena_wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arena_wrapper)

	if not resized.is_connected(_layout_battlefield_map):
		resized.connect(_layout_battlefield_map)
	call_deferred("_layout_battlefield_map")

	# Thông báo hành động gọn nhẹ dưới mép trên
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
	_arena_wrapper.add_child(_banner_label)

	# Dòng hướng dẫn nhỏ gọn neo góc dưới-trái để không chắn sân hay khay bài
	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_label.offset_left = 14
	_hint_label.offset_right = 420
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -12
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.clip_text = true
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.92))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_wrapper.add_child(_hint_label)

	# Khay bài trên tay kiểu Auto-Hide Taskbar (giống Windows): tự ẩn xuống mép dưới khi rời chuột, trượt lên mượt khi đưa chuột xuống đáy
	_hand_dock = Control.new()
	_hand_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hand_dock.offset_top = -142
	_hand_dock.offset_bottom = 0
	_hand_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_dock.z_index = 45
	add_child(_hand_dock)

	_hand_tray_holder = VBoxContainer.new()
	_hand_tray_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hand_tray_holder.alignment = BoxContainer.ALIGNMENT_END
	_hand_tray_holder.add_theme_constant_override("separation", 3)
	_hand_tray_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_dock.add_child(_hand_tray_holder)

	# Thanh nắm nhỏ ở giữa để người chơi luôn thấy số lá bài & có thể ghim (Pin) nếu muốn
	var handle_row := HBoxContainer.new()
	handle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	handle_row.add_theme_constant_override("separation", 4)
	handle_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_tray_holder.add_child(handle_row)

	_hand_peek_btn = Button.new()
	_hand_peek_btn.text = "▲ Bài trên tay"
	_hand_peek_btn.tooltip_text = "Di chuột xuống mép dưới hoặc bấm để mở/ẩn khay bài"
	_hand_peek_btn.custom_minimum_size = Vector2(112, 22)
	_hand_peek_btn.add_theme_font_size_override("font_size", 11)
	_hand_peek_btn.add_theme_stylebox_override("normal", _make_minimal_glass_style(10, 8, 2))
	_hand_peek_btn.add_theme_stylebox_override("hover", _make_minimal_glass_style(10, 8, 2, 0.78))
	_hand_peek_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_hand_peek_btn.pressed.connect(func():
		_hand_revealed = not _hand_revealed
		_hand_hide_timer = 0.0
	)
	handle_row.add_child(_hand_peek_btn)

	_hand_pin_btn = Button.new()
	_hand_pin_btn.text = "📌"
	_hand_pin_btn.toggle_mode = true
	_hand_pin_btn.tooltip_text = "Ghim khay bài luôn mở (tắt auto-hide)"
	_hand_pin_btn.custom_minimum_size = Vector2(26, 22)
	_hand_pin_btn.add_theme_font_size_override("font_size", 11)
	_hand_pin_btn.add_theme_stylebox_override("normal", _make_minimal_glass_style(10, 4, 2))
	_hand_pin_btn.add_theme_stylebox_override("pressed", _make_minimal_glass_style(10, 4, 2, 0.88))
	_hand_pin_btn.toggled.connect(func(on: bool):
		_hand_pinned = on
		if on:
			_hand_revealed = true
	)
	handle_row.add_child(_hand_pin_btn)

	# Khung bài nổi gọn vừa khít số lá bài (KHÔNG còn thanh gỗ dài chắn hết màn hình!)
	var hand_center := CenterContainer.new()
	hand_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_tray_holder.add_child(hand_center)

	var hand_bg := PanelContainer.new()
	hand_bg.custom_minimum_size = Vector2(120, 108)
	hand_bg.add_theme_stylebox_override("panel", _make_minimal_glass_style(14, 12, 6, 0.56))
	hand_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_center.add_child(hand_bg)

	_hand_container = HBoxContainer.new()
	_hand_container.add_theme_constant_override("separation", 8)
	_hand_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_bg.add_child(_hand_container)

	_fx_layer = Node2D.new()
	_fx_layer.z_index = 150
	add_child(_fx_layer)

	_spell_cutin_overlay = SpellCastOverlayScript.new()
	add_child(_spell_cutin_overlay)

	_drag_overlay = _DragArrowOverlay.new()
	_drag_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drag_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_overlay.z_index = 180
	add_child(_drag_overlay)

	_build_result_overlay()
	_build_graveyard_modal()


func _make_minimal_glass_style(radius: int = 12, pad_x: int = 8, pad_y: int = 4, alpha: float = 0.62) -> StyleBoxFlat:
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


func _update_hand_auto_hide(delta: float) -> void:
	if _hand_tray_holder == null or size.y <= 10.0:
		return
	var mp := get_local_mouse_position()
	var in_bottom_zone := mp.y >= size.y - (142.0 if _hand_revealed else 56.0)
	var must_show := _hand_pinned or _drag_active or _selected_hand_index >= 0 or in_bottom_zone
	if must_show:
		_hand_revealed = true
		_hand_hide_timer = 0.0
	else:
		_hand_hide_timer += delta
		if _hand_hide_timer >= 0.22:
			_hand_revealed = false

	var target_slide := 0.0 if _hand_revealed else 108.0
	if absf(_hand_slide_y - target_slide) > 0.25:
		_hand_slide_y = lerpf(_hand_slide_y, target_slide, clampf(delta * 14.0, 0.0, 1.0))
		_hand_tray_holder.position.y = _hand_slide_y
	elif not is_equal_approx(_hand_tray_holder.position.y, target_slide):
		_hand_slide_y = target_slide
		_hand_tray_holder.position.y = target_slide

	if _hand_peek_btn != null:
		var cnt := _hand_card_uis.size()
		_hand_peek_btn.text = ("▼ Ẩn bài (%d)" if _hand_revealed else "▲ Bài (%d)") % cnt


func _create_arena_view(map_def: BattlefieldMapDef) -> ArenaView:
	if map_def != null and map_def.is_3d():
		return Arena3DView.new()
	return Arena2DView.new()


func _layout_battlefield_map() -> void:
	if _active_map == null or _arena_view == null:
		return
	var a_size := size
	if a_size.x <= 4.0 or a_size.y <= 4.0:
		return
	_active_map.ensure_valid_slots()
	_arena_view.set_safe_area(46.0, 64.0)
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


func _build_graveyard_modal() -> void:
	_grave_modal = ColorRect.new()
	_grave_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grave_modal.color = Color(0.04, 0.05, 0.10, 0.78)
	_grave_modal.visible = false
	_grave_modal.z_index = 240
	add_child(_grave_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grave_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 380)
	card.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(22, 18))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	_grave_title_lbl = Label.new()
	_grave_title_lbl.text = "NGHĨA ĐỊA"
	_grave_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grave_title_lbl.add_theme_font_size_override("font_size", 20)
	_grave_title_lbl.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	vbox.add_child(_grave_title_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 265)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grave_list_box = VBoxContainer.new()
	_grave_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grave_list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_grave_list_box)

	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.custom_minimum_size = Vector2(120, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	CartoonUITheme.style_small_button(close_btn, "paper", "", 14)
	close_btn.pressed.connect(func():
		_grave_modal.visible = false
		_pending_revive_hand_index = -1
		_pending_revive_grave_id = ""
		_selected_hand_index = -1
		_refresh_highlights()
	)
	vbox.add_child(close_btn)


func _get_revive_pool_for_card(card: CardDef) -> String:
	if card == null or not card.is_spell_card():
		return ""
	var spec := card.get_spell_spec()
	var raw_steps: Variant = spec.get("steps", [])
	if raw_steps is Array:
		for item in raw_steps as Array:
			if item is Dictionary and str((item as Dictionary).get("effectType", "")).to_upper() == "REVIVE":
				var p := str((item as Dictionary).get("revivePool", "SELF")).to_upper()
				return "SELF" if p.is_empty() else p
	return ""


func _open_graveyard_modal(pick_mode: bool, pool: String) -> void:
	if _grave_modal == null or _engine == null or _engine.state == null:
		return
	for ch in _grave_list_box.get_children():
		ch.queue_free()
	var p_grave: Array[Dictionary] = _engine.state.player_deck.graveyard if _engine.state.player_deck != null else []
	var e_grave: Array[Dictionary] = _engine.state.enemy_deck.graveyard if _engine.state.enemy_deck != null else []
	_grave_title_lbl.text = "CHỌN QUÁI VẬT ĐỂ HỒI SINH" if pick_mode else "NGHĨA ĐỊA (TA: %d  |  ĐỊCH: %d)" % [p_grave.size(), e_grave.size()]

	if not pick_mode or pool == "SELF" or pool == "ANY":
		_append_grave_section("Mộ Của Bạn", p_grave, pick_mode)
	if not pick_mode or pool == "ENEMY" or pool == "ANY":
		_append_grave_section("Mộ Đối Thủ", e_grave, pick_mode)
	_grave_modal.visible = true


func _append_grave_section(title: String, entries: Array[Dictionary], pick_mode: bool) -> void:
	var hdr := Label.new()
	hdr.text = "%s (%d)" % [title, entries.size()]
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color(0.28, 0.22, 0.16))
	_grave_list_box.add_child(hdr)
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "  (Trống)"
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.45, 0.48))
		_grave_list_box.add_child(empty_lbl)
		return
	for e in entries:
		var gid := str(e.get("graveId", ""))
		var cr_code := str(e.get("creatureCode", ""))
		var cdef := _catalog.get_creature(cr_code) if _catalog != null else null
		var d_name := cdef.display_name if cdef != null else cr_code
		var stats := "HP %d | ATK %d | DEF %d" % [cdef.base_hp, cdef.base_atk, cdef.base_def] if cdef != null else cr_code
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := Label.new()
		info.text = "• %s  (%s) — Lượt mất: %d" % [d_name, stats, int(e.get("diedTurn", 0))]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 13)
		info.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
		row.add_child(info)
		if pick_mode:
			var pick_btn := Button.new()
			pick_btn.text = "Chọn"
			pick_btn.custom_minimum_size = Vector2(72, 28)
			CartoonUITheme.style_small_button(pick_btn, "green", "", 12)
			pick_btn.pressed.connect(func():
				_pending_revive_grave_id = gid
				_grave_modal.visible = false
				_banner_label.text = "Đã chọn [%s] — Bấm vào 1 Ô Đất trống (không bị Phong Ấn) phe ta để hồi sinh!" % d_name
				_refresh_highlights()
			)
			row.add_child(pick_btn)
		_grave_list_box.add_child(row)


func _build_result_overlay() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.04, 0.05, 0.09, 0.80)
	_result_overlay.visible = false
	_result_overlay.z_index = 250
	add_child(_result_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(500, 290)
	card.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(30, 26))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 36)
	_result_title.add_theme_color_override("font_outline_color", CartoonUITheme.INK_DARK)
	_result_title.add_theme_constant_override("outline_size", 6)
	vbox.add_child(_result_title)

	_result_stats = Label.new()
	_result_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_stats.add_theme_font_size_override("font_size", 16)
	_result_stats.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)
	vbox.add_child(_result_stats)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var menu_btn := Button.new()
	menu_btn.text = "Menu Chính"
	menu_btn.custom_minimum_size = Vector2(142, 46)
	CartoonUITheme.style_button(menu_btn, "paper", "home", 17)
	menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
	btn_row.add_child(menu_btn)

	var replay_btn := Button.new()
	replay_btn.text = "Chơi Lại"
	replay_btn.custom_minimum_size = Vector2(138, 46)
	CartoonUITheme.style_button(replay_btn, "sun", "restart", 17)
	replay_btn.pressed.connect(func(): _start_stage(_current_stage_index))
	btn_row.add_child(replay_btn)

	var next_btn := Button.new()
	next_btn.text = "Màn Tiếp"
	next_btn.custom_minimum_size = Vector2(142, 46)
	CartoonUITheme.style_button(next_btn, "green", "forward", 17)
	next_btn.pressed.connect(func(): _start_stage((_current_stage_index + 1) % _catalog.stages.size()))
	btn_row.add_child(next_btn)

	_retry_submit_btn = Button.new()
	_retry_submit_btn.text = "Thử Gửi Lại"
	_retry_submit_btn.custom_minimum_size = Vector2(150, 46)
	_retry_submit_btn.visible = false
	CartoonUITheme.style_button(_retry_submit_btn, "blue", "restart", 16)
	_retry_submit_btn.pressed.connect(func():
		if not _pending_match_summary.is_empty():
			_retry_submit_btn.disabled = true
			_submit_match_result_async(_pending_match_summary)
	)
	btn_row.add_child(_retry_submit_btn)


func _start_stage(stage_index: int) -> void:
	_current_stage_index = clampi(stage_index, 0, _catalog.stages.size() - 1)
	_session.selected_stage_index = _current_stage_index
	_match_idempotency_key = GameSession.generate_uuid_v4()
	_match_session_id = ""
	_pending_match_summary = {}
	if _retry_submit_btn != null:
		_retry_submit_btn.visible = false
		_retry_submit_btn.disabled = false
	_match_start_msec = Time.get_ticks_msec()
	if _session.online_mode and not _is_pvp():
		_start_pve_session_async(_catalog.stages[_current_stage_index].code, str(_session.get_active_deck().get("id", "")))
	if _stage_selector != null:
		_stage_selector.select(_current_stage_index)

	_anim_queue.clear()
	_is_animating = false
	_ai_running = false
	_selected_hand_index = -1
	_pending_spell_targets = PackedStringArray()
	_result_overlay.visible = false

	_engine = CombatEngine.new()
	_engine.match_started.connect(func(_s): _sync_board_slots())
	_engine.board_updated.connect(_on_board_updated)
	_engine.turn_changed.connect(_on_turn_changed)
	_engine.step_changed.connect(func(_step):
		if not _is_animating and not _ai_running:
			_sync_board_slots()
		_refresh_hud()
		_rebuild_hand()
		_refresh_highlights()
	)
	_engine.hand_updated.connect(_on_hand_updated)
	_engine.creature_summoned.connect(_on_creature_summoned)
	_engine.creature_sacrificed.connect(_on_creature_sacrificed)
	_engine.creature_recalled.connect(_on_creature_recalled)
	_engine.spell_cast.connect(_on_spell_cast)
	_engine.skill_activated.connect(_on_skill_activated)
	_engine.attack_executed.connect(_on_attack_executed)
	_engine.creature_damaged.connect(_on_creature_damaged)
	_engine.hero_damaged.connect(_on_hero_damaged)
	_engine.hero_healed.connect(_on_hero_healed)
	_engine.creature_healed.connect(_on_creature_healed)
	_engine.creature_shielded.connect(_on_creature_shielded)
	_engine.creature_buffed.connect(_on_creature_buffed)
	_engine.creature_status_applied.connect(_on_creature_status_applied)
	_engine.creature_status_removed.connect(_on_creature_status_removed)
	_engine.creature_bounced.connect(_on_creature_bounced)
	_engine.creature_cooldown_changed.connect(_on_creature_cooldown_changed)
	_engine.creature_immune.connect(_on_creature_immune)
	_engine.creature_died.connect(_on_creature_died)
	_engine.land_status_changed.connect(_on_land_status_changed)
	_engine.lands_swapped.connect(_on_lands_swapped)
	_engine.creature_revived.connect(_on_creature_revived)
	_engine.match_ended.connect(_on_match_ended)

	var stage := _catalog.stages[_current_stage_index]
	_engine.start_match(
		stage,
		_session.get_active_deck_card_defs(),
		_catalog.build_card_list(stage.enemy_deck)
	)
	_sync_board_slots()
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()


func _on_board_updated() -> void:
	if _is_animating or _ai_running:
		return
	_sync_board_slots()


func _capture_creature_post_state(creature_id: String) -> Dictionary:
	if _engine == null or _engine.state == null:
		return {}
	var c := _engine.state.get_creature_by_id(creature_id)
	if c == null:
		return {}
	return CreatureNode.capture_snapshot(c)


func _sync_board_slots() -> void:
	if _engine == null or _engine.state == null:
		return
	_creature_nodes.clear()

	for i in range(GameState.LAND_COUNT):
		var p_inst := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
		var p_slot := _player_land_slots[i]
		p_slot.bind_land_state(_engine.state.get_land_state(GameState.TEAM_PLAYER, i))
		if p_inst != null and p_inst.is_alive():
			var p_node := p_slot.bind_creature(p_inst)
			if not p_node.creature_clicked.is_connected(_on_creature_clicked):
				p_node.creature_clicked.connect(_on_creature_clicked)
			if not p_node.card_dropped_on_creature.is_connected(_on_card_dropped_on_creature):
				p_node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
			_creature_nodes[p_inst.id] = p_node
			var interactive := _engine.turn_manager.is_player_active() and not _ai_running
			var skill_chk := _engine.can_activate_skill(GameState.TEAM_PLAYER, p_inst.id)
			var atk_chk := _engine.can_attack_with_creature(GameState.TEAM_PLAYER, p_inst.id)
			p_slot.update_action_buttons(
				interactive and _engine.can_recall_creature(GameState.TEAM_PLAYER, i),
				interactive and bool(skill_chk["ok"]),
				str(skill_chk["reason"]),
				interactive and bool(atk_chk["ok"])
			)
		else:
			p_slot.clear_creature()

		var e_inst := _engine.state.get_creature_at(GameState.TEAM_ENEMY, i)
		var e_slot := _enemy_land_slots[i]
		e_slot.bind_land_state(_engine.state.get_land_state(GameState.TEAM_ENEMY, i))
		if e_inst != null and e_inst.is_alive():
			var e_node := e_slot.bind_creature(e_inst)
			if not e_node.creature_clicked.is_connected(_on_creature_clicked):
				e_node.creature_clicked.connect(_on_creature_clicked)
			if not e_node.card_dropped_on_creature.is_connected(_on_card_dropped_on_creature):
				e_node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
			_creature_nodes[e_inst.id] = e_node
		else:
			e_slot.clear_creature()

	_refresh_hud()


func _on_turn_changed(team: String, turn_num: int) -> void:
	_selected_hand_index = -1
	_pending_skill_caster_id = ""
	_pending_spell_targets = PackedStringArray()
	_pending_tribute_hand_index = -1
	_pending_tribute_land_index = -1
	_pending_tribute_lands.clear()
	_banner_label.text = "LƯỢT CỦA BẠN (Lượt %d) — Tự động rút 1 lá!" % turn_num if team == GameState.TEAM_PLAYER else "LƯỢT ĐỐI THỦ (Lượt %d)" % turn_num
	if _arena_view != null:
		_arena_view.on_battle_event({"type": "turn_changed", "team": team, "turn": turn_num})
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()


func _on_hand_updated(team: String) -> void:
	if team == GameState.TEAM_PLAYER and not _is_animating and not _ai_running:
		_rebuild_hand()
		_refresh_hud()


func _on_creature_sacrificed(team: String, land_idx: int, creature_id: String, stars: int) -> void:
	if team == GameState.TEAM_ENEMY:
		_enqueue_anim({
			"type": "sacrifice",
			"team": team,
			"land_index": land_idx,
			"creature_id": creature_id,
			"stars": stars,
		})
	else:
		_recent_player_sacrifice_ids.append(creature_id)
		if land_idx >= 0 and land_idx < _player_land_slots.size():
			var slot := _player_land_slots[land_idx]
			var center := slot.get_global_rect().get_center()
			FloatingText.spawn(_fx_layer, center + Vector2(0, -18), "HI SINH! (-%d★)" % stars, Color(1.0, 0.56, 0.16))


func _on_creature_summoned(team: String, land_idx: int, inst: CreatureInstance) -> void:
	if _arena_view != null:
		_arena_view.on_battle_event({"type": "summon", "team": team, "land_index": land_idx})
	var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
	var banner_txt := "%s đặt %s lên Ô Đất %d (Nội tại: %s)" % [who, inst.def.display_name, land_idx + 1, inst.def.passive_name]
	if team == GameState.TEAM_ENEMY:
		_enqueue_anim({
			"type": "summon_enemy",
			"land_index": land_idx,
			"creature": inst,
			"snapshot": CreatureNode.capture_snapshot(inst),
			"banner": banner_txt,
		})
		_enqueue_anim({"type": "pause", "sec": 0.16})
	else:
		_banner_label.text = banner_txt


func _on_creature_recalled(_team: String, land_idx: int, card: CardDef) -> void:
	_banner_label.text = "Đã thu hồi %s từ Ô Đất %d về tay." % [card.display_name if card != null else "Quái vật", land_idx + 1]


func _on_spell_cast(team: String, card: CardDef, target_ids: PackedStringArray) -> void:
	var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
	var t_arr: Array = []
	for tid in target_ids:
		t_arr.append(tid)
	_enqueue_anim({
		"type": "banner",
		"text": "%s dùng phép: %s!" % [who, card.display_name],
		"spell_vfx": SpellSpec.get_vfx_style(card),
		"target_ids": t_arr,
	})


func _on_skill_activated(team: String, creature_id: String, skill_name: String) -> void:
	var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
	_enqueue_anim({
		"type": "skill_cast",
		"team": team,
		"creature_id": creature_id,
		"skill_name": skill_name,
		"banner": "%s kích hoạt kĩ năng đặc biệt: %s!" % [who, skill_name],
	})


func _on_attack_executed(attacker_id: String, target_id: String, target_land: int, hit_hero: bool) -> void:
	_last_attack_land_index = target_land
	_enqueue_anim({
		"type": "attack",
		"attacker_id": attacker_id,
		"target_id": target_id,
		"target_land": target_land,
		"hit_hero": hit_hero,
	})


func _on_creature_damaged(creature_id: String, hp_dmg: int, shield_abs: int, source_type: String) -> void:
	_enqueue_anim({
		"type": "hit",
		"creature_id": creature_id,
		"hp_dmg": hp_dmg,
		"shield_abs": shield_abs,
		"source_type": source_type,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_hero_damaged(team: String, damage: int, remaining: int) -> void:
	_enqueue_anim({
		"type": "hero_hit",
		"team": team,
		"damage": damage,
		"remaining_hp": remaining,
		"land_index": _last_attack_land_index,
	})


func _on_hero_healed(team: String, amount: int, remaining: int) -> void:
	_enqueue_anim({
		"type": "hero_heal",
		"team": team,
		"amount": amount,
		"remaining_hp": remaining,
	})


func _on_creature_healed(creature_id: String, amount: int) -> void:
	if not _ai_running and not _is_animating and _engine.turn_manager.can_summon():
		if _creature_nodes.has(creature_id) and is_instance_valid(_creature_nodes[creature_id]):
			var node: CreatureNode = _creature_nodes[creature_id]
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -24), "+%d HP" % amount, Color(0.32, 0.96, 0.48))
			node.refresh_from_instance()
		return
	_enqueue_anim({
		"type": "heal",
		"creature_id": creature_id,
		"amount": amount,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_creature_shielded(creature_id: String, amount: int) -> void:
	if not _ai_running and not _is_animating and _engine.turn_manager.can_summon():
		if _creature_nodes.has(creature_id) and is_instance_valid(_creature_nodes[creature_id]):
			var node: CreatureNode = _creature_nodes[creature_id]
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -24), "+%d GIÁP" % amount, Color(0.42, 0.80, 1.0))
			node.refresh_from_instance()
		return
	_enqueue_anim({
		"type": "shield",
		"creature_id": creature_id,
		"amount": amount,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_creature_buffed(creature_id: String, stat_name: String, amount: int) -> void:
	if not _ai_running and not _is_animating and _engine.turn_manager.can_summon():
		if _creature_nodes.has(creature_id) and is_instance_valid(_creature_nodes[creature_id]):
			var node: CreatureNode = _creature_nodes[creature_id]
			var stat_lbl := "HP TỐI ĐA" if stat_name == "MAX_HP" else stat_name
			var sign_txt := "+%d %s" % [amount, stat_lbl] if amount >= 0 else "%d %s" % [amount, stat_lbl]
			var txt_col := Color(1.0, 0.86, 0.24) if amount >= 0 else Color(1.0, 0.40, 0.32)
			FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -24), sign_txt, txt_col)
			node.refresh_from_instance()
		return
	_enqueue_anim({
		"type": "buff",
		"creature_id": creature_id,
		"stat_name": stat_name,
		"amount": amount,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_creature_status_applied(creature_id: String, status_type: String, turns: int, value: int) -> void:
	_enqueue_anim({
		"type": "status",
		"creature_id": creature_id,
		"status_type": status_type,
		"turns": turns,
		"value": value,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_creature_status_removed(creature_id: String, statuses: PackedStringArray, kind: String) -> void:
	var rm_arr: Array = []
	for s in statuses:
		rm_arr.append(s)
	_enqueue_anim({
		"type": "status_removed",
		"creature_id": creature_id,
		"statuses": rm_arr,
		"kind": kind,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_creature_bounced(team: String, land_index: int, creature_id: String, _card_code: String, to_discard: bool) -> void:
	_enqueue_anim({
		"type": "bounce",
		"team": team,
		"land_index": land_index,
		"creature_id": creature_id,
		"to_discard": to_discard,
	})


func _on_creature_cooldown_changed(creature_id: String, cooldown_left: int, delta: int) -> void:
	_enqueue_anim({
		"type": "cooldown_changed",
		"creature_id": creature_id,
		"cooldown_left": cooldown_left,
		"delta": delta,
		"post_state": _capture_creature_post_state(creature_id),
	})


func _on_creature_immune(creature_id: String, status_type: String) -> void:
	_enqueue_anim({"type": "immune", "creature_id": creature_id, "status_type": status_type})


func _on_creature_died(_team: String, _land_idx: int, creature_id: String) -> void:
	var rec_idx := _recent_player_sacrifice_ids.find(creature_id)
	if rec_idx >= 0:
		_recent_player_sacrifice_ids.remove_at(rec_idx)
		return
	_enqueue_anim({"type": "death", "creature_id": creature_id})


func _on_land_status_changed(team: String, land_idx: int, statuses: Array) -> void:
	_enqueue_anim({
		"type": "land_status_changed",
		"team": team,
		"land_index": land_idx,
		"statuses": statuses.duplicate(true),
	})


func _on_lands_swapped(team: String, land_a: int, land_b: int) -> void:
	if _arena_view != null:
		_arena_view.on_battle_event({"type": "lands_swapped", "team": team, "land_a": land_a, "land_b": land_b})
	_enqueue_anim({
		"type": "lands_swapped",
		"team": team,
		"land_a": land_a,
		"land_b": land_b,
	})


func _on_creature_revived(team: String, land_idx: int, grave_id: String, inst: CreatureInstance) -> void:
	_enqueue_anim({
		"type": "revive",
		"team": team,
		"land_index": land_idx,
		"grave_id": grave_id,
		"creature": inst,
	})


func _resolve_land_slot_by_token(tid_str: String) -> LandSlot:
	var norm := tid_str.strip_edges().to_upper()
	if not norm.begins_with("LAND:"):
		return null
	var parts := norm.split(":")
	if parts.size() != 3:
		return null
	var side := parts[1]
	if not parts[2].is_valid_int():
		return null
	var idx := int(parts[2])
	if idx < 0 or idx >= GameState.LAND_COUNT:
		return null
	var is_player_side := false
	if side == "ALLY" or side == GameState.TEAM_PLAYER:
		is_player_side = true
	elif side == "ENEMY" or side == GameState.TEAM_ENEMY:
		is_player_side = false
	elif _session != null and side == _session.pvp_my_team:
		is_player_side = true
	var slot_list := _player_land_slots if is_player_side else _enemy_land_slots
	if idx < slot_list.size() and is_instance_valid(slot_list[idx]):
		return slot_list[idx]
	return null


func _on_match_ended(winner: String, summary: Dictionary) -> void:
	_enqueue_anim({"type": "match_end", "winner": winner, "summary": summary})


func _enqueue_anim(event: Dictionary) -> void:
	_anim_queue.append(event)
	if not _is_animating:
		_process_anim_queue()


func _process_anim_queue() -> void:
	_is_animating = true
	_update_controls_enabled()

	while not _anim_queue.is_empty():
		var ev: Dictionary = _anim_queue.pop_front()
		match str(ev.get("type", "")):
			"sync_board":
				_sync_board_slots()
			"summon_enemy":
				var land_idx := int(ev.get("land_index", 0))
				var inst: CreatureInstance = ev.get("creature", null)
				var snap: Dictionary = ev.get("snapshot", {})
				if inst != null and land_idx >= 0 and land_idx < _enemy_land_slots.size():
					var e_slot := _enemy_land_slots[land_idx]
					var e_node := e_slot.bind_creature(inst, snap)
					if e_node != null:
						if not e_node.creature_clicked.is_connected(_on_creature_clicked):
							e_node.creature_clicked.connect(_on_creature_clicked)
						if not e_node.card_dropped_on_creature.is_connected(_on_card_dropped_on_creature):
							e_node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
						_creature_nodes[inst.id] = e_node
						FloatingText.spawn(_fx_layer, e_node.get_fx_center() + Vector2(0, -16), "TRIỆU HỒI!", Color(1.0, 0.90, 0.30))
						await e_slot.play_summon_drop_anim()
				var banner_txt := str(ev.get("banner", ""))
				if not banner_txt.is_empty():
					_banner_label.text = banner_txt
			"pause":
				await get_tree().create_timer(float(ev.get("sec", 0.14))).timeout
			"spell_cutin":
				_banner_label.text = str(ev.get("text", ""))
				var sc_team := str(ev.get("team", GameState.TEAM_PLAYER))
				var sc_card: CardDef = ev.get("card", null) as CardDef
				var sc_name := str(ev.get("card_name", "Phép"))
				var sc_vfx := str(ev.get("spell_vfx", "ARCANE"))
				var sc_target_pos: Array[Vector2] = []
				var raw_sc_ids: Variant = ev.get("target_ids", [])
				if raw_sc_ids is Array:
					for raw_tid in raw_sc_ids as Array:
						var tid_str := str(raw_tid)
						if _creature_nodes.has(tid_str) and is_instance_valid(_creature_nodes[tid_str]):
							sc_target_pos.append((_creature_nodes[tid_str] as CreatureNode).get_fx_center())
						else:
							var l_slot := _resolve_land_slot_by_token(tid_str)
							if l_slot != null:
								sc_target_pos.append(l_slot.get_global_rect().get_center())
				if _spell_cutin_overlay != null and is_instance_valid(_spell_cutin_overlay):
					await _spell_cutin_overlay.play_cutin(sc_team, sc_card, sc_name, sc_vfx, sc_target_pos, _catalog)
				if not sc_vfx.is_empty():
					if not sc_target_pos.is_empty():
						for p in sc_target_pos:
							CombatVfx.spawn_spell_vfx(_fx_layer, p, sc_vfx)
					elif _arena_wrapper != null:
						CombatVfx.spawn_spell_vfx(_fx_layer, _arena_wrapper.get_global_rect().get_center(), sc_vfx)
				await get_tree().create_timer(0.10).timeout
			"banner":
				_banner_label.text = str(ev["text"])
				var vfx_style := str(ev.get("spell_vfx", ""))
				if not vfx_style.is_empty():
					var raw_t_ids: Variant = ev.get("target_ids", [])
					if raw_t_ids is Array and not (raw_t_ids as Array).is_empty():
						for raw_tid in raw_t_ids as Array:
							var tid_str := str(raw_tid)
							if _creature_nodes.has(tid_str) and is_instance_valid(_creature_nodes[tid_str]):
								CombatVfx.spawn_spell_vfx(_fx_layer, (_creature_nodes[tid_str] as CreatureNode).get_fx_center(), vfx_style)
							else:
								var l_slot := _resolve_land_slot_by_token(tid_str)
								if l_slot != null:
									CombatVfx.spawn_spell_vfx(_fx_layer, l_slot.get_global_rect().get_center(), vfx_style)
					elif _arena_wrapper != null:
						CombatVfx.spawn_spell_vfx(_fx_layer, _arena_wrapper.get_global_rect().get_center(), vfx_style)
				await get_tree().create_timer(0.14).timeout
			"skill_cast":
				_banner_label.text = str(ev.get("banner", ""))
				var sc_id := str(ev.get("creature_id", ""))
				var s_name := str(ev.get("skill_name", "Kĩ năng"))
				if _creature_nodes.has(sc_id) and is_instance_valid(_creature_nodes[sc_id]):
					var sc_node: CreatureNode = _creature_nodes[sc_id]
					if sc_node.is_inside_tree():
						await sc_node.play_skill_cast_anim(s_name, _fx_layer)
				else:
					await get_tree().create_timer(0.14).timeout
			"attack":
				var atk_id := str(ev["attacker_id"])
				var target_id := str(ev["target_id"])
				if _creature_nodes.has(atk_id):
					var atk_node: CreatureNode = _creature_nodes[atk_id]
					if is_instance_valid(atk_node) and atk_node.is_inside_tree():
						var target_pos := atk_node.get_fx_center() + Vector2(0, -180 if atk_node.creature.team == GameState.TEAM_PLAYER else 180)
						if not target_id.is_empty() and _creature_nodes.has(target_id):
							var t_node: CreatureNode = _creature_nodes[target_id]
							if is_instance_valid(t_node) and t_node.is_inside_tree():
								target_pos = t_node.get_fx_center()
						var atk_slot := atk_node.get_parent().get_parent() as LandSlot if (atk_node.get_parent() != null) else null
						var prev_z := atk_slot.z_index if atk_slot != null else 0
						if atk_slot != null:
							atk_slot.z_index = 40
						await atk_node.play_attack_anim(target_pos)
						if atk_slot != null and is_instance_valid(atk_slot):
							atk_slot.z_index = prev_z
						if is_instance_valid(atk_node):
							atk_node.apply_display_snapshot({"has_attacked": true})
			"hit":
				var cid := str(ev["creature_id"])
				if _arena_view != null:
					_arena_view.on_battle_event({"type": "hit", "damage": int(ev.get("hp_dmg", 0))})
				if _creature_nodes.has(cid):
					var h_node: CreatureNode = _creature_nodes[cid]
					if is_instance_valid(h_node) and h_node.is_inside_tree():
						var hit_src := str(ev["source_type"])
						if hit_src == "LAND_HAZARD":
							FloatingText.spawn(_fx_layer, h_node.get_fx_center() + Vector2(0, -38), "ĐẤT ĐỘC!", LandState.get_color(LandState.LAND_HAZARD))
						await h_node.play_hit_anim(
							int(ev["hp_dmg"]), int(ev["shield_abs"]), hit_src, _fx_layer
						)
						if is_instance_valid(h_node):
							var post_state: Dictionary = ev.get("post_state", {})
							if not post_state.is_empty():
								h_node.apply_display_snapshot(post_state)
							elif ev.has("hp_after"):
								var pvp_snap := {"hp": int(ev["hp_after"])}
								if ev.has("shield_after"):
									pvp_snap["shield"] = int(ev["shield_after"])
								if _is_pvp() and h_node.creature != null:
									h_node.creature.hp = int(ev["hp_after"])
									if ev.has("shield_after"):
										h_node.creature.shield = int(ev["shield_after"])
								h_node.apply_display_snapshot(pvp_snap)
							else:
								h_node.apply_display_delta({
									"hp_dmg": int(ev["hp_dmg"]),
									"shield_abs": int(ev["shield_abs"]),
								})
			"hero_hit":
				if _arena_view != null:
					_arena_view.on_battle_event({"type": "hero_hit", "team": str(ev["team"]), "damage": int(ev.get("damage", 0))})
				var target_team := str(ev["team"])
				var land_idx := clampi(int(ev.get("land_index", 2)), 0, GameState.LAND_COUNT - 1)
				var slot_list := _enemy_land_slots if target_team == GameState.TEAM_ENEMY else _player_land_slots
				var arena_rect := _arena_wrapper.get_global_rect() if _arena_wrapper != null else Rect2(Vector2.ZERO, size)
				var pos := Vector2(arena_rect.position.x + arena_rect.size.x * 0.5, arena_rect.position.y + arena_rect.size.y * (0.22 if target_team == GameState.TEAM_ENEMY else 0.78))
				if land_idx < slot_list.size() and is_instance_valid(slot_list[land_idx]):
					pos = slot_list[land_idx].get_global_rect().get_center()
				CombatVfx.spawn_hit_impact(_fx_layer, pos, "ATTACK", false)
				FloatingText.spawn(_fx_layer, pos + Vector2(0, -22), "TRỰC DIỆN -%d HP!" % int(ev["damage"]), Color(1.0, 0.25, 0.25))
				await get_tree().create_timer(0.24).timeout
				if ev.has("remaining_hp") and int(ev["remaining_hp"]) >= 0:
					if target_team == GameState.TEAM_ENEMY:
						_disp_enemy_hero_hp = int(ev["remaining_hp"])
					else:
						_disp_player_hero_hp = int(ev["remaining_hp"])
				else:
					var dmg_val := int(ev.get("damage", 0))
					if target_team == GameState.TEAM_ENEMY:
						_disp_enemy_hero_hp = maxi(0, _disp_enemy_hero_hp - dmg_val)
					else:
						_disp_player_hero_hp = maxi(0, _disp_player_hero_hp - dmg_val)
				_update_hero_hp_labels()
			"heal":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					await node.play_heal_anim(int(ev["amount"]), _fx_layer)
					if is_instance_valid(node):
						var post_state: Dictionary = ev.get("post_state", {})
						if not post_state.is_empty():
							node.apply_display_snapshot(post_state)
						else:
							node.apply_display_delta({"heal": int(ev["amount"])})
			"shield":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					await node.play_shield_anim(int(ev["amount"]), _fx_layer)
					if is_instance_valid(node):
						var post_state: Dictionary = ev.get("post_state", {})
						if not post_state.is_empty():
							node.apply_display_snapshot(post_state)
						else:
							node.apply_display_delta({"shield": int(ev["amount"])})
			"buff":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					await node.play_buff_anim(str(ev["stat_name"]), int(ev["amount"]), _fx_layer)
					if is_instance_valid(node):
						var post_state: Dictionary = ev.get("post_state", {})
						if not post_state.is_empty():
							node.apply_display_snapshot(post_state)
						else:
							node.apply_display_delta({"stat_name": str(ev["stat_name"]), "amount": int(ev["amount"])})
			"status":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					var st_t := str(ev["status_type"])
					var txt := StatusRegistry.get_floating_text(st_t)
					var st_col := StatusRegistry.get_color(st_t)
					FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -34), txt, st_col)
					await get_tree().create_timer(0.16).timeout
					if is_instance_valid(node):
						var post_state: Dictionary = ev.get("post_state", {})
						if not post_state.is_empty():
							node.apply_display_snapshot(post_state)
						else:
							var st_turns := int(ev.get("turns", 0))
							var st_charges := int(ev.get("value", 0)) if st_turns <= 0 else 0
							node.apply_display_delta({
								"add_status": {"type": st_t, "turns": st_turns, "charges": st_charges}
							})
			"immune":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid) and is_instance_valid(_creature_nodes[cid]):
					var node: CreatureNode = _creature_nodes[cid]
					var im_t := str(ev.get("status_type", ""))
					var im_txt := "MIỄN NHIỄM!"
					if im_t == StatusRegistry.DAMAGE_IMMUNE:
						im_txt = "MIỄN SÁT THƯƠNG!"
					elif im_t == StatusRegistry.SPELL_IMMUNE:
						im_txt = "KHÁNG PHÉP!"
					elif StatusRegistry.is_known(im_t):
						im_txt = "MIỄN %s!" % StatusRegistry.get_label(im_t)
					FloatingText.spawn(_fx_layer, node.get_fx_center() + Vector2(0, -34), im_txt, Color(0.50, 0.90, 1.0))
					await get_tree().create_timer(0.12).timeout
			"sacrifice":
				var sac_team := str(ev.get("team", GameState.TEAM_ENEMY))
				var sac_land := int(ev.get("land_index", 0))
				var sac_cid := str(ev.get("creature_id", ""))
				var sac_stars := int(ev.get("stars", 1))
				var sac_pos := Vector2.ZERO
				if _creature_nodes.has(sac_cid) and is_instance_valid(_creature_nodes[sac_cid]):
					sac_pos = (_creature_nodes[sac_cid] as CreatureNode).get_fx_center()
				else:
					var sac_slots := _player_land_slots if sac_team == GameState.TEAM_PLAYER else _enemy_land_slots
					if sac_land >= 0 and sac_land < sac_slots.size():
						sac_pos = sac_slots[sac_land].get_global_rect().get_center()
				if sac_pos != Vector2.ZERO:
					FloatingText.spawn(_fx_layer, sac_pos + Vector2(0, -18), "HI SINH! (-%d★)" % sac_stars, Color(1.0, 0.56, 0.16))
				var sac_who := "Bạn" if sac_team == GameState.TEAM_PLAYER else "Đối thủ"
				_banner_label.text = "%s hi sinh quái vật (%d★) tại Ô Đất %d!" % [sac_who, sac_stars, sac_land + 1]
				await get_tree().create_timer(0.22).timeout
			"death":
				var cid := str(ev["creature_id"])
				if _creature_nodes.has(cid):
					var d_node: CreatureNode = _creature_nodes[cid]
					if is_instance_valid(d_node) and d_node.is_inside_tree():
						await d_node.play_death_anim(_fx_layer)
			"pvp_summon":
				var team := str(ev.get("team", GameState.TEAM_PLAYER))
				var land_idx := int(ev.get("land_index", 0))
				var raw_creature: Variant = ev.get("creature", null)
				var inst := _pvp_presenter.hydrate_creature(raw_creature, team, land_idx) if _pvp_presenter != null else null
				if inst != null and _engine != null and _engine.state != null:
					_engine.state.set_creature_at(team, land_idx, inst)
					var slot_list := _player_land_slots if team == GameState.TEAM_PLAYER else _enemy_land_slots
					if land_idx >= 0 and land_idx < slot_list.size():
						var slot := slot_list[land_idx]
						var s_node := slot.bind_creature(inst)
						if s_node != null:
							if not s_node.creature_clicked.is_connected(_on_creature_clicked):
								s_node.creature_clicked.connect(_on_creature_clicked)
							if not s_node.card_dropped_on_creature.is_connected(_on_card_dropped_on_creature):
								s_node.card_dropped_on_creature.connect(_on_card_dropped_on_creature)
							_creature_nodes[inst.id] = s_node
						if is_instance_valid(slot.creature_node):
							FloatingText.spawn(_fx_layer, slot.creature_node.get_fx_center() + Vector2(0, -16), "TRIỆU HỒI!", Color(1.0, 0.90, 0.30))
						var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
						_banner_label.text = "%s đặt %s lên Ô Đất %d" % [who, inst.def.display_name, land_idx + 1]
						await slot.play_summon_drop_anim()
					else:
						var who := "Bạn" if team == GameState.TEAM_PLAYER else "Đối thủ"
						_banner_label.text = "%s đặt %s lên Ô Đất %d" % [who, inst.def.display_name, land_idx + 1]
						await get_tree().create_timer(0.18).timeout
			"pvp_recall":
				var team := str(ev.get("team", GameState.TEAM_PLAYER))
				var land_idx := int(ev.get("land_index", 0))
				if _engine != null and _engine.state != null:
					_engine.state.set_creature_at(team, land_idx, null)
					_sync_board_slots()
				_banner_label.text = "Đã thu hồi quái vật từ Ô Đất %d." % (land_idx + 1)
				await get_tree().create_timer(0.10).timeout
			"hero_heal":
				var h_team := str(ev.get("team", GameState.TEAM_PLAYER))
				var h_amt := int(ev.get("amount", 0))
				var arena_rect := _arena_wrapper.get_global_rect() if _arena_wrapper != null else Rect2(Vector2.ZERO, size)
				var h_pos := Vector2(arena_rect.position.x + arena_rect.size.x * 0.5, arena_rect.position.y + arena_rect.size.y * (0.22 if h_team == GameState.TEAM_ENEMY else 0.78))
				CombatVfx.spawn_spell_vfx(_fx_layer, h_pos, "HOLY")
				FloatingText.spawn(_fx_layer, h_pos + Vector2(0, -22), "+%d HP TƯỚNG!" % h_amt, Color(0.32, 0.96, 0.54))
				await get_tree().create_timer(0.20).timeout
				if ev.has("remaining_hp") and int(ev["remaining_hp"]) >= 0:
					if h_team == GameState.TEAM_ENEMY:
						_disp_enemy_hero_hp = int(ev["remaining_hp"])
					else:
						_disp_player_hero_hp = int(ev["remaining_hp"])
				else:
					if h_team == GameState.TEAM_ENEMY:
						_disp_enemy_hero_hp = mini(_engine.state.enemy_hero_max_hp, _disp_enemy_hero_hp + h_amt)
					else:
						_disp_player_hero_hp = mini(_engine.state.player_hero_max_hp, _disp_player_hero_hp + h_amt)
				_update_hero_hp_labels()
			"status_removed":
				var rm_cid := str(ev.get("creature_id", ""))
				if _creature_nodes.has(rm_cid) and is_instance_valid(_creature_nodes[rm_cid]):
					var rm_node: CreatureNode = _creature_nodes[rm_cid]
					var rm_kind := str(ev.get("kind", "CLEANSE"))
					var rm_txt := "THANH TẨY!" if rm_kind == "CLEANSE" else "XÓA BUFF!"
					var rm_col := Color(0.45, 0.96, 0.82) if rm_kind == "CLEANSE" else Color(1.0, 0.72, 0.34)
					FloatingText.spawn(_fx_layer, rm_node.get_fx_center() + Vector2(0, -34), rm_txt, rm_col)
					await get_tree().create_timer(0.14).timeout
					if is_instance_valid(rm_node):
						var rm_post: Dictionary = ev.get("post_state", {})
						if not rm_post.is_empty():
							rm_node.apply_display_snapshot(rm_post)
						else:
							rm_node.apply_display_delta({"remove_statuses": ev.get("statuses", [])})
			"bounce":
				var b_cid := str(ev.get("creature_id", ""))
				var b_to_discard := bool(ev.get("to_discard", false))
				if _creature_nodes.has(b_cid) and is_instance_valid(_creature_nodes[b_cid]):
					var b_node: CreatureNode = _creature_nodes[b_cid]
					var b_txt := "VỀ MỘ (ĐẦY TAY)!" if b_to_discard else "ĐẨY VỀ TAY!"
					FloatingText.spawn(_fx_layer, b_node.get_fx_center() + Vector2(0, -24), b_txt, Color(0.62, 0.86, 1.0))
					await get_tree().create_timer(0.18).timeout
				if _is_pvp() and _engine != null and _engine.state != null:
					var b_team := str(ev.get("team", GameState.TEAM_PLAYER))
					var b_land := int(ev.get("land_index", 0))
					_engine.state.set_creature_at(b_team, b_land, null)
				_sync_board_slots()
			"cooldown_changed":
				var cd_cid := str(ev.get("creature_id", ""))
				if _creature_nodes.has(cd_cid) and is_instance_valid(_creature_nodes[cd_cid]):
					var cd_node: CreatureNode = _creature_nodes[cd_cid]
					var cd_left := int(ev.get("cooldown_left", 0))
					var cd_delta := int(ev.get("delta", 0))
					var cd_txt := "HỒI CHIÊU XONG!" if cd_left <= 0 else ("+%dL HỒI CHIÊU" % cd_delta if cd_delta > 0 else "%dL HỒI CHIÊU" % cd_delta)
					var cd_col := Color(0.45, 0.96, 0.65) if cd_delta <= 0 else Color(1.0, 0.56, 0.34)
					FloatingText.spawn(_fx_layer, cd_node.get_fx_center() + Vector2(0, -28), cd_txt, cd_col)
					await get_tree().create_timer(0.12).timeout
					if is_instance_valid(cd_node):
						var cd_post: Dictionary = ev.get("post_state", {})
						if not cd_post.is_empty():
							cd_node.apply_display_snapshot(cd_post)
			"land_status_changed":
				var l_team := str(ev.get("team", GameState.TEAM_PLAYER))
				var l_idx := int(ev.get("land_index", 0))
				var raw_sts: Variant = ev.get("statuses", [])
				var sts_arr: Array = raw_sts as Array if raw_sts is Array else []
				if _is_pvp() and _engine != null and _engine.state != null:
					var ls_obj := _engine.state.get_land_state(l_team, l_idx)
					if ls_obj != null:
						ls_obj.hydrate_from_array(sts_arr)
				var l_slots := _player_land_slots if l_team == GameState.TEAM_PLAYER else _enemy_land_slots
				if l_idx >= 0 and l_idx < l_slots.size() and is_instance_valid(l_slots[l_idx]):
					var l_slot := l_slots[l_idx]
					l_slot.bind_land_statuses_raw(sts_arr)
					var l_center := l_slot.get_global_rect().get_center()
					if sts_arr.is_empty():
						FloatingText.spawn(_fx_layer, l_center + Vector2(0, -18), "SẠCH Ô ĐẤT!", Color(0.52, 0.96, 0.84))
					else:
						var last_st: Variant = sts_arr[sts_arr.size() - 1]
						var st_code := str((last_st as Dictionary).get("type", "")).to_upper() if last_st is Dictionary else ""
						var l_txt := "%s!" % LandState.get_label(st_code)
						var l_col := LandState.get_color(st_code)
						var vfx_code := "SHADOW" if st_code == LandState.LAND_SEAL else ("POISON" if st_code == LandState.LAND_HAZARD else "HOLY")
						CombatVfx.spawn_spell_vfx(_fx_layer, l_center, vfx_code)
						FloatingText.spawn(_fx_layer, l_center + Vector2(0, -18), l_txt, l_col)
				_sync_board_slots()
				await get_tree().create_timer(0.14).timeout
			"lands_swapped":
				var sw_team := str(ev.get("team", GameState.TEAM_PLAYER))
				var sw_a := int(ev.get("land_a", 0))
				var sw_b := int(ev.get("land_b", 0))
				if _is_pvp() and _engine != null and _engine.state != null:
					var ca := _engine.state.get_creature_at(sw_team, sw_a)
					var cb := _engine.state.get_creature_at(sw_team, sw_b)
					_engine.state.set_creature_at(sw_team, sw_a, cb)
					_engine.state.set_creature_at(sw_team, sw_b, ca)
				_sync_board_slots()
				var sw_slots := _player_land_slots if sw_team == GameState.TEAM_PLAYER else _enemy_land_slots
				for s_i in [sw_a, sw_b]:
					if s_i >= 0 and s_i < sw_slots.size() and is_instance_valid(sw_slots[s_i]):
						var c_pos := sw_slots[s_i].get_global_rect().get_center()
						CombatVfx.spawn_spell_vfx(_fx_layer, c_pos, "ARCANE")
						FloatingText.spawn(_fx_layer, c_pos + Vector2(0, -18), "ĐỔI VỊ TRÍ!", Color(0.76, 0.66, 1.0))
				await get_tree().create_timer(0.16).timeout
			"revive", "pvp_revive":
				var rv_team := str(ev.get("team", GameState.TEAM_PLAYER))
				var rv_idx := int(ev.get("land_index", 0))
				var rv_inst: CreatureInstance = null
				if str(ev.get("type", "")) == "pvp_revive" and _pvp_presenter != null:
					rv_inst = _pvp_presenter.hydrate_creature(ev.get("creature", null), rv_team, rv_idx)
					if rv_inst != null and _engine != null and _engine.state != null:
						_engine.state.set_creature_at(rv_team, rv_idx, rv_inst)
				else:
					rv_inst = ev.get("creature", null)
				_sync_board_slots()
				var rv_slots := _player_land_slots if rv_team == GameState.TEAM_PLAYER else _enemy_land_slots
				if rv_idx >= 0 and rv_idx < rv_slots.size() and is_instance_valid(rv_slots[rv_idx]):
					var r_pos := rv_slots[rv_idx].get_global_rect().get_center()
					CombatVfx.spawn_spell_vfx(_fx_layer, r_pos, "HOLY")
					FloatingText.spawn(_fx_layer, r_pos + Vector2(0, -20), "HỒI SINH!", Color(0.42, 1.0, 0.64))
					await rv_slots[rv_idx].play_summon_drop_anim()
				else:
					await get_tree().create_timer(0.20).timeout
			"match_end":
				_show_result_overlay(str(ev["winner"]), ev["summary"])
			"pvp_match_end":
				_show_pvp_result_overlay(ev["data"])

	_is_animating = false
	if _is_pvp() and _pvp_presenter != null:
		if not _pvp_presenter.flush_pending_after_anim():
			_sync_board_slots()
			_rebuild_hand()
			_refresh_highlights()
			_update_controls_enabled()
	else:
		_sync_board_slots()
		_rebuild_hand()
		_refresh_highlights()
		_update_controls_enabled()


func is_animating() -> bool:
	return _is_animating


func has_queued_anims() -> bool:
	return not _anim_queue.is_empty()


func _set_banner(text: String) -> void:
	if _banner_label != null:
		_banner_label.text = text


func _set_turn_text(text: String) -> void:
	if _turn_label != null:
		_turn_label.text = text


func _on_pvp_ui_state_changed() -> void:
	_update_controls_enabled()
	_rebuild_hand()
	_refresh_highlights()


func _sync_all_after_snapshot(is_my_turn: bool) -> void:
	_sync_board_slots()
	_refresh_hud()
	_rebuild_hand()
	_refresh_highlights()
	_update_controls_enabled()
	_banner_label.text = "LƯỢT CỦA BẠN (Phòng %s)" % _session.pvp_room_code if is_my_turn else "LƯỢT ĐỐI THỦ — Đang chờ..."


func _can_player_act() -> bool:
	var pending := _pvp_presenter != null and _pvp_presenter.pending_cmd
	return not _is_animating and not _ai_running and not pending and _engine != null and _engine.turn_manager.is_player_active()


func _send_pvp_command(send_fn: Callable) -> void:
	_selected_hand_index = -1
	_pending_spell_targets = PackedStringArray()
	_pvp_presenter.send_command(send_fn)
	_update_controls_enabled()
	_rebuild_hand()
	_refresh_highlights()


func _cast_spell_now(hand_index: int, target_ids: PackedStringArray) -> bool:
	var primary := target_ids[0] if target_ids.size() > 0 else ""
	if _is_pvp():
		var card_iid := _pvp_presenter.hand_instance_id(hand_index)
		var copied := PackedStringArray(target_ids)
		_send_pvp_command(func(): _pvp_presenter.client.send_cast_spell(hand_index, primary, card_iid, copied))
		return true
	var chk := _engine.can_cast_spell(GameState.TEAM_PLAYER, hand_index, primary, target_ids)
	if not bool(chk["ok"]):
		_banner_label.text = str(chk.get("reason", "Không thể dùng phép"))
		return false
	if _engine.cast_spell(GameState.TEAM_PLAYER, hand_index, primary, target_ids):
		_selected_hand_index = -1
		_pending_spell_targets = PackedStringArray()
		_rebuild_hand()
		_refresh_highlights()
		return true
	return false


func _matches_ui_slot_filter(c: CreatureInstance, flt: String) -> bool:
	if c == null or not c.is_alive():
		return false
	match flt.to_upper():
		"ENEMY_CREATURE":
			return c.team == GameState.TEAM_ENEMY
		"ALLY_CREATURE":
			return c.team == GameState.TEAM_PLAYER
		"ANY_CREATURE":
			return true
		_:
			return false


func _matches_ui_land_filter(land_team: String, flt: String) -> bool:
	match flt.to_upper():
		"ENEMY_LAND":
			return land_team == GameState.TEAM_ENEMY
		"ALLY_LAND":
			return land_team == GameState.TEAM_PLAYER
		"ANY_LAND":
			return land_team == GameState.TEAM_PLAYER or land_team == GameState.TEAM_ENEMY
		_:
			return false


func _encode_ui_land_target(land_team: String, land_idx: int) -> String:
	var side := "ALLY" if land_team == GameState.TEAM_PLAYER else "ENEMY"
	return "LAND:%s:%d" % [side, land_idx]


func _card_has_swap_land(card: CardDef) -> bool:
	if card == null or not card.is_spell_card():
		return false
	var spec := card.get_spell_spec()
	var raw_steps: Variant = spec.get("steps", [])
	if raw_steps is Array:
		for item in raw_steps as Array:
			if item is Dictionary and str((item as Dictionary).get("effectType", "")).to_upper() == "SWAP_LAND":
				return true
	return false


func _validate_ui_land_pick(card: CardDef, slot_idx: int, land_team: String, land_idx: int, pending_targets: PackedStringArray) -> Dictionary:
	var slots := card.get_target_slots()
	if slot_idx < 0 or slot_idx >= slots.size():
		return {"ok": false, "reason": "Mục tiêu Ô Đất không hợp lệ"}
	var slot: Dictionary = slots[slot_idx]
	var flt := str(slot.get("filter", ""))
	if not _matches_ui_land_filter(land_team, flt):
		return {"ok": false, "reason": "Ô Đất không khớp yêu cầu: %s" % str(slot.get("label", flt))}
	var tok := _encode_ui_land_target(land_team, land_idx)
	if slot_idx > 0 and bool(slot.get("distinct", false)) and pending_targets.size() > 0 and tok == pending_targets[0]:
		return {"ok": false, "reason": "Ô Đất thứ 2 phải khác Ô Đất thứ 1!"}
	if _card_has_swap_land(card) and slot_idx == 1 and pending_targets.size() > 0:
		var t0_parts := pending_targets[0].split(":")
		if t0_parts.size() == 3 and t0_parts[0] == "LAND" and t0_parts[2].is_valid_int():
			var t0_team := GameState.TEAM_PLAYER if t0_parts[1] == "ALLY" else GameState.TEAM_ENEMY
			var t0_idx := int(t0_parts[2])
			if t0_team != land_team:
				return {"ok": false, "reason": "Đổi vị trí yêu cầu 2 Ô Đất cùng một phe!"}
			if t0_idx == land_idx:
				return {"ok": false, "reason": "Cần chọn 2 Ô Đất khác nhau để đổi vị trí!"}
			var c_a := _engine.state.get_creature_at(land_team, t0_idx)
			var c_b := _engine.state.get_creature_at(land_team, land_idx)
			if (c_a == null or not c_a.is_alive()) and (c_b == null or not c_b.is_alive()):
				return {"ok": false, "reason": "Cần ít nhất 1 Ô Đất có quái vật để đổi vị trí!"}
	return {"ok": true, "token": tok}


func _find_hovered_land_slot(mouse_pos: Vector2) -> LandSlot:
	for slot in _player_land_slots:
		if is_instance_valid(slot) and slot.get_global_rect().has_point(mouse_pos):
			return slot
	for slot in _enemy_land_slots:
		if is_instance_valid(slot) and slot.get_global_rect().has_point(mouse_pos):
			return slot
	return null


func _handle_spell_land_pick(hand_index: int, land_team: String, land_index: int) -> bool:
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return false
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	var slots := card.get_target_slots()
	if slots.is_empty():
		return _cast_spell_now(hand_index, PackedStringArray())
	var slot_idx := _pending_spell_targets.size()
	if slot_idx >= slots.size():
		_pending_spell_targets = PackedStringArray()
		slot_idx = 0
	var v_chk := _validate_ui_land_pick(card, slot_idx, land_team, land_index, _pending_spell_targets)
	if not bool(v_chk["ok"]):
		_banner_label.text = str(v_chk.get("reason", "Ô Đất không hợp lệ"))
		return false
	var land_tok := str(v_chk["token"])
	if _pending_spell_targets.size() + 1 < slots.size():
		_pending_spell_targets.append(land_tok)
		var next_slot: Dictionary = slots[_pending_spell_targets.size()]
		_banner_label.text = "Phép [%s] — Chọn mục tiêu %d/%d (%s)! (Chuột phải/ESC để hủy)" % [
			card.display_name,
			_pending_spell_targets.size() + 1,
			slots.size(),
			str(next_slot.get("label", "mục tiêu tiếp theo")),
		]
		_refresh_highlights()
		return true
	var final_ids := PackedStringArray(_pending_spell_targets)
	final_ids.append(land_tok)
	return _cast_spell_now(hand_index, final_ids)


func _clear_spell_selection() -> void:
	_selected_hand_index = -1
	_pending_spell_targets = PackedStringArray()
	_pending_tribute_hand_index = -1
	_pending_tribute_land_index = -1
	_pending_tribute_lands.clear()
	_rebuild_hand()
	_refresh_highlights()


func _is_pending_tribute_active() -> bool:
	return _engine != null and _engine.state != null and _pending_tribute_hand_index >= 0 and _pending_tribute_hand_index < _engine.state.player_deck.hand.size()


func _get_pending_tribute_stars() -> int:
	if _engine == null or _engine.state == null:
		return 0
	var total := 0
	for l_idx in _pending_tribute_lands:
		var c := _engine.state.get_creature_at(GameState.TEAM_PLAYER, l_idx)
		if c != null and c.is_alive():
			total += c.get_star_level()
	return total


func _start_tribute_mode(hand_index: int, preselected_land: int = -1, preselected_tribute: int = -1) -> bool:
	var afford := _engine.can_afford_tribute(GameState.TEAM_PLAYER, hand_index)
	if not bool(afford["ok"]):
		_banner_label.text = str(afford.get("reason", "Không đủ sao hi sinh để triệu hồi!"))
		return false
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	var req := card.get_required_tribute_stars()
	_selected_hand_index = hand_index
	_pending_spell_targets = PackedStringArray()
	_pending_tribute_hand_index = hand_index
	_pending_tribute_land_index = preselected_land
	_pending_tribute_lands.clear()
	if preselected_tribute >= 0:
		var t_c := _engine.state.get_creature_at(GameState.TEAM_PLAYER, preselected_tribute)
		if t_c != null and t_c.is_alive():
			_pending_tribute_lands.append(preselected_tribute)
	var cur_stars := _get_pending_tribute_stars()
	if _pending_tribute_land_index >= 0 and cur_stars >= req:
		var chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, hand_index, _pending_tribute_land_index, _pending_tribute_lands)
		if bool(chk["ok"]):
			_execute_creature_summon(hand_index, _pending_tribute_land_index, _pending_tribute_lands.duplicate())
			return true
		_banner_label.text = str(chk.get("reason", "Không thể triệu hồi tại Ô Đất này"))
		_clear_spell_selection()
		return false
	if cur_stars >= req:
		_banner_label.text = "Triệu hồi %s (%d★) — Đã đủ %d/%d★ hi sinh! Chọn Ô Đất xanh để đặt (Chuột phải/ESC để hủy)." % [
			card.display_name, card.get_star_level(), cur_stars, req
		]
	elif _pending_tribute_land_index >= 0:
		_banner_label.text = "Triệu hồi %s (%d★) lên Ô %d — Chọn quái phe ta để hi sinh (%d/%d★). Chuột phải/ESC để hủy." % [
			card.display_name, card.get_star_level(), _pending_tribute_land_index + 1, cur_stars, req
		]
	else:
		_banner_label.text = "Triệu hồi %s (%d★) — Chọn quái phe ta để hi sinh (%d/%d★). Chuột phải/ESC để hủy." % [
			card.display_name, card.get_star_level(), cur_stars, req
		]
	_rebuild_hand()
	_refresh_highlights()
	return true


func _handle_tribute_land_or_ally_click(land_index: int) -> void:
	if not _is_pending_tribute_active():
		return
	var card: CardDef = _engine.state.player_deck.hand[_pending_tribute_hand_index]
	var req := card.get_required_tribute_stars()
	var cur_stars := _get_pending_tribute_stars()

	# Nếu đã đủ sao hi sinh và chưa khóa ô đích -> click ô Land hợp lệ sẽ triệu hồi luôn!
	if cur_stars >= req and _pending_tribute_land_index < 0:
		var s_chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, _pending_tribute_hand_index, land_index, _pending_tribute_lands)
		if bool(s_chk["ok"]):
			_execute_creature_summon(_pending_tribute_hand_index, land_index, _pending_tribute_lands.duplicate())
		else:
			_banner_label.text = str(s_chk.get("reason", "Không thể đặt lên Ô Đất này!"))
		return

	# Đang chọn quái vật hi sinh
	var ally := _engine.state.get_creature_at(GameState.TEAM_PLAYER, land_index)
	if ally == null or not ally.is_alive():
		_banner_label.text = "Hãy chọn quái vật phe ta trên sân để hi sinh (%d/%d★)!" % [cur_stars, req]
		return

	if _pending_tribute_lands.has(land_index):
		_pending_tribute_lands.erase(land_index)
		var next_stars := _get_pending_tribute_stars()
		_banner_label.text = "Triệu hồi %s (%d★) — Đã chọn hi sinh %d/%d★. Chuột phải/ESC để hủy." % [
			card.display_name, card.get_star_level(), next_stars, req
		]
		_refresh_highlights()
		return

	var candidate_tributes: Array[int] = []
	for prev_idx in _pending_tribute_lands:
		candidate_tributes.append(prev_idx)
	candidate_tributes.append(land_index)
	var new_stars := cur_stars + ally.get_star_level()
	if new_stars >= req:
		var v_chk := _engine.validate_tribute_selection(GameState.TEAM_PLAYER, req, candidate_tributes)
		if not bool(v_chk["ok"]):
			_banner_label.text = str(v_chk.get("reason", "Chọn thừa sao hi sinh! Hãy bỏ chọn quái cũ trước."))
			return
		_pending_tribute_lands = candidate_tributes
		if _pending_tribute_land_index >= 0:
			var sum_chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, _pending_tribute_hand_index, _pending_tribute_land_index, _pending_tribute_lands)
			if bool(sum_chk["ok"]):
				_execute_creature_summon(_pending_tribute_hand_index, _pending_tribute_land_index, _pending_tribute_lands.duplicate())
				return
			_banner_label.text = str(sum_chk.get("reason", "Không thể đặt lên Ô Đất đã chọn! Hãy chọn Ô Đất xanh lá."))
			_pending_tribute_land_index = -1
		else:
			_banner_label.text = "Đã đủ %d/%d★ hi sinh! Hãy chọn Ô Đất sáng xanh để triệu hồi %s (Chuột phải/ESC để hủy)." % [
				new_stars, req, card.display_name
			]
		_refresh_highlights()
		return

	_pending_tribute_lands = candidate_tributes
	_banner_label.text = "Triệu hồi %s (%d★) — Đã chọn hi sinh %d/%d★. Chọn thêm quái để hi sinh!" % [
		card.display_name, card.get_star_level(), new_stars, req
	]
	_refresh_highlights()


func _on_card_clicked(hand_index: int) -> void:
	if not _can_player_act():
		return
	var hand := _engine.state.player_deck.hand
	if hand_index < 0 or hand_index >= hand.size():
		return
	_pending_skill_caster_id = ""
	var card: CardDef = hand[hand_index]
	if card.is_spell_card():
		_pending_tribute_hand_index = -1
		_pending_tribute_land_index = -1
		_pending_tribute_lands.clear()
		var rev_pool := _get_revive_pool_for_card(card)
		if not rev_pool.is_empty():
			var rv_chk := _engine.can_start_cast_spell(GameState.TEAM_PLAYER, hand_index)
			if not bool(rv_chk["ok"]):
				_banner_label.text = str(rv_chk.get("reason", "Không thể hồi sinh lúc này"))
				return
			_pending_revive_hand_index = hand_index
			_pending_revive_grave_id = ""
			_selected_hand_index = hand_index
			_open_graveyard_modal(true, rev_pool)
			return
		if not card.requires_target():
			_cast_spell_now(hand_index, PackedStringArray())
			return
		if _selected_hand_index == hand_index:
			_clear_spell_selection()
			return
		var start_chk := _engine.can_start_cast_spell(GameState.TEAM_PLAYER, hand_index)
		if not bool(start_chk["ok"]):
			_banner_label.text = str(start_chk.get("reason", "Không thể dùng phép này lúc này"))
			return
		_selected_hand_index = hand_index
		_pending_spell_targets = PackedStringArray()
		_rebuild_hand()
		_refresh_highlights()
		return

	if _selected_hand_index == hand_index:
		_clear_spell_selection()
		return
	if card.get_required_tribute_stars() > 0:
		_start_tribute_mode(hand_index, -1, -1)
		return

	_pending_spell_targets = PackedStringArray()
	_pending_tribute_hand_index = -1
	_pending_tribute_land_index = -1
	_pending_tribute_lands.clear()
	_selected_hand_index = hand_index
	_rebuild_hand()
	_refresh_highlights()


func _on_card_press_started(hand_index: int, card_global_rect: Rect2) -> void:
	if not _can_player_act():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	_cleanup_drag_visuals()
	_drag_active = true
	_drag_moved = false
	_drag_hand_index = hand_index
	_drag_start_mouse = get_global_mouse_position()
	_drag_origin_pos = card_global_rect.get_center()
	_drag_last_x = _drag_start_mouse.x
	if hand_index < _hand_card_uis.size():
		_drag_source_card = _hand_card_uis[hand_index]


func _process(delta: float) -> void:
	_update_hand_auto_hide(delta)
	if _is_pvp() and _pvp_presenter != null:
		_pvp_presenter.tick()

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


func _input(event: InputEvent) -> void:
	if not _drag_active:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
			if _selected_hand_index >= 0 or not _pending_spell_targets.is_empty() or not _pending_skill_caster_id.is_empty() or _pending_tribute_hand_index >= 0:
				_pending_skill_caster_id = ""
				_clear_spell_selection()
				_banner_label.text = "Đã hủy chọn."
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_pos := get_global_mouse_position()
		var was_moved := _drag_moved
		var hand_idx := _drag_hand_index
		_drag_active = false
		_drag_moved = false
		_clear_all_land_hover()
		if _drag_overlay != null:
			_drag_overlay.stop_drag()

		if not was_moved:
			_cleanup_drag_visuals()
			_on_card_clicked(hand_idx)
		else:
			_finish_floating_card_drag(hand_idx, mouse_pos)


func _begin_floating_card_drag() -> void:
	_drag_moved = true
	_selected_hand_index = _drag_hand_index
	_pending_spell_targets = PackedStringArray()
	_pending_tribute_hand_index = -1
	_pending_tribute_land_index = -1
	_pending_tribute_lands.clear()
	if is_instance_valid(_drag_source_card):
		_drag_source_card.set_dragging_hidden(true)

	if _drag_hand_index >= 0 and _drag_hand_index < _engine.state.player_deck.hand.size():
		var card_def: CardDef = _engine.state.player_deck.hand[_drag_hand_index]
		_drag_floating_card = CardUI.new()
		_drag_floating_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drag_floating_card.z_index = 200
		add_child(_drag_floating_card)
		_drag_floating_card.setup(_drag_hand_index, card_def, true, true, _catalog)
		_drag_floating_card.pivot_offset = _drag_floating_card.size * 0.5
		_drag_floating_card.global_position = _drag_origin_pos - _drag_floating_card.size * 0.5
		_drag_floating_card.scale = Vector2(1.06, 1.06)

		if _drag_overlay != null:
			var col := Color(1.0, 0.72, 0.24) if (card_def.is_creature_card() and card_def.get_required_tribute_stars() > 0) else (Color(0.36, 0.96, 0.56) if card_def.is_creature_card() else Color(0.86, 0.56, 1.0))
			_drag_overlay.start_drag(_drag_origin_pos, col)
	_refresh_highlights()


func _update_drag_hover_targets(mouse_pos: Vector2) -> void:
	if _drag_hand_index < 0 or _drag_hand_index >= _engine.state.player_deck.hand.size():
		return
	var card_def: CardDef = _engine.state.player_deck.hand[_drag_hand_index]
	if card_def.is_creature_card():
		var req_stars := card_def.get_required_tribute_stars()
		var can_tribute := req_stars > 0 and bool(_engine.can_afford_tribute(GameState.TEAM_PLAYER, _drag_hand_index)["ok"])
		for i in range(_player_land_slots.size()):
			var slot := _player_land_slots[i]
			var in_rect := slot.get_global_rect().has_point(mouse_pos)
			var hovered := false
			if in_rect:
				if req_stars > 0:
					var ls := _engine.state.get_land_state(GameState.TEAM_PLAYER, i)
					hovered = can_tribute and (ls == null or not ls.is_sealed())
				else:
					hovered = bool(_engine.can_summon_creature(GameState.TEAM_PLAYER, _drag_hand_index, i)["ok"])
			slot.set_drag_hover(hovered)
		for slot in _enemy_land_slots:
			slot.set_drag_hover(false)
	elif card_def.is_spell_card():
		var slots := card_def.get_target_slots()
		var flt0 := str(slots[0].get("filter", "")) if slots.size() > 0 else ""
		var is_land0 := SpellSpec.is_land_slot_filter(flt0)
		var can_start := is_land0 and bool(_engine.can_start_cast_spell(GameState.TEAM_PLAYER, _drag_hand_index)["ok"])
		for i in range(_player_land_slots.size()):
			var p_slot := _player_land_slots[i]
			var p_ok := can_start and p_slot.get_global_rect().has_point(mouse_pos) and _matches_ui_land_filter(GameState.TEAM_PLAYER, flt0)
			p_slot.set_drag_hover(p_ok)
		for i in range(_enemy_land_slots.size()):
			var e_slot := _enemy_land_slots[i]
			var e_ok := can_start and e_slot.get_global_rect().has_point(mouse_pos) and _matches_ui_land_filter(GameState.TEAM_ENEMY, flt0)
			e_slot.set_drag_hover(e_ok)


func _clear_all_land_hover() -> void:
	for slot in _player_land_slots:
		slot.set_drag_hover(false)
	for slot in _enemy_land_slots:
		slot.set_drag_hover(false)


func _finish_floating_card_drag(hand_idx: int, mouse_pos: Vector2) -> void:
	if hand_idx < 0 or hand_idx >= _engine.state.player_deck.hand.size():
		_animate_card_snap_back()
		return
	var card_def: CardDef = _engine.state.player_deck.hand[hand_idx]

	if card_def.is_creature_card():
		var req_stars := card_def.get_required_tribute_stars()
		for i in range(_player_land_slots.size()):
			var slot := _player_land_slots[i]
			if slot.get_global_rect().has_point(mouse_pos):
				if req_stars > 0:
					var ls := _engine.state.get_land_state(GameState.TEAM_PLAYER, i)
					if ls != null and ls.is_sealed():
						_banner_label.text = "Ô Đất này đang bị Phong Ấn, không thể triệu hồi!"
						break
					var afford := _engine.can_afford_tribute(GameState.TEAM_PLAYER, hand_idx)
					if not bool(afford["ok"]):
						_banner_label.text = str(afford.get("reason", "Không đủ sao hi sinh để triệu hồi!"))
						break
					var occ := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
					if occ != null and occ.is_alive() and occ.get_star_level() >= req_stars:
						await _animate_card_drop_to(slot.get_global_rect().get_center())
						_execute_creature_summon(hand_idx, i, [i])
						return
					_cleanup_drag_visuals()
					var pre_trib := i if (occ != null and occ.is_alive()) else -1
					_start_tribute_mode(hand_idx, i, pre_trib)
					return
				var s_chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, hand_idx, i)
				if bool(s_chk["ok"]):
					await _animate_card_drop_to(slot.get_global_rect().get_center())
					_on_creature_card_dropped_on_land(hand_idx, i)
					return
				_banner_label.text = str(s_chk.get("reason", "Không thể đặt lên Ô Đất này"))
				break
	elif card_def.is_spell_card():
		if not card_def.requires_target() and mouse_pos.y < 596.0:
			var arena_rect := _arena_wrapper.get_global_rect() if _arena_wrapper != null else Rect2(Vector2.ZERO, size)
			await _animate_card_drop_to(arena_rect.get_center())
			_cast_spell_now(hand_idx, PackedStringArray())
			return
		var slots := card_def.get_target_slots()
		var flt0 := str(slots[0].get("filter", "ENEMY_CREATURE")) if slots.size() > 0 else ""
		var is_land0 := SpellSpec.is_land_slot_filter(flt0)
		if slots.size() >= 2:
			var start_chk := _engine.can_start_cast_spell(GameState.TEAM_PLAYER, hand_idx)
			if bool(start_chk["ok"]):
				if is_land0:
					var l_slot := _find_hovered_land_slot(mouse_pos)
					if l_slot != null:
						var v_chk := _validate_ui_land_pick(card_def, 0, l_slot.team, l_slot.land_index, PackedStringArray())
						if bool(v_chk["ok"]):
							_cleanup_drag_visuals()
							_selected_hand_index = hand_idx
							_pending_spell_targets = PackedStringArray([str(v_chk["token"])])
							_banner_label.text = "Đã chọn Ô Đất 1! Hãy chọn mục tiêu 2/2 (%s)." % str(slots[1].get("label", "mục tiêu thứ 2"))
							_rebuild_hand()
							_refresh_highlights()
							return
						_banner_label.text = str(v_chk.get("reason", "Ô Đất không hợp lệ"))
				else:
					for cid in _creature_nodes.keys():
						var node: CreatureNode = _creature_nodes[cid]
						if is_instance_valid(node) and node.get_global_rect().has_point(mouse_pos):
							if _matches_ui_slot_filter(node.creature, flt0):
								_cleanup_drag_visuals()
								_selected_hand_index = hand_idx
								_pending_spell_targets = PackedStringArray([cid])
								_banner_label.text = "Đã chọn T0! Hãy chọn mục tiêu 2/2 (%s)." % str(slots[1].get("label", "mục tiêu thứ 2"))
								_rebuild_hand()
								_refresh_highlights()
								return
							_banner_label.text = "Mục tiêu không khớp yêu cầu: %s" % str(slots[0].get("label", "T0"))
							break
			else:
				_banner_label.text = str(start_chk.get("reason", "Không thể dùng phép lúc này"))
		else:
			if is_land0:
				var l_slot1 := _find_hovered_land_slot(mouse_pos)
				if l_slot1 != null:
					var v_chk1 := _validate_ui_land_pick(card_def, 0, l_slot1.team, l_slot1.land_index, PackedStringArray())
					if bool(v_chk1["ok"]):
						var land_tok := str(v_chk1["token"])
						var tids1 := PackedStringArray([land_tok])
						var chk1 := _engine.can_cast_spell(GameState.TEAM_PLAYER, hand_idx, land_tok, tids1)
						if bool(chk1["ok"]):
							await _animate_card_drop_to(l_slot1.get_global_rect().get_center())
							_cast_spell_now(hand_idx, tids1)
							return
						_banner_label.text = str(chk1.get("reason", "Không thể dùng phép lên Ô Đất này"))
					else:
						_banner_label.text = str(v_chk1.get("reason", "Ô Đất không hợp lệ"))
			else:
				for cid in _creature_nodes.keys():
					var node: CreatureNode = _creature_nodes[cid]
					if is_instance_valid(node) and node.get_global_rect().has_point(mouse_pos):
						var chk := _engine.can_cast_spell(GameState.TEAM_PLAYER, hand_idx, cid)
						if bool(chk["ok"]):
							await _animate_card_drop_to(node.get_fx_center())
							_cast_spell_now(hand_idx, PackedStringArray([cid]))
							return
						_banner_label.text = str(chk.get("reason", "Không thể dùng phép lên mục tiêu này"))
						break

	await _animate_card_snap_back()


func _animate_card_drop_to(target_center: Vector2) -> void:
	var card_node := _drag_floating_card
	_drag_floating_card = null
	if is_instance_valid(card_node) and card_node.is_inside_tree():
		var dest := target_center - card_node.size * 0.5
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(card_node, "global_position", dest, 0.11).set_ease(Tween.EASE_IN)
		tw.tween_property(card_node, "scale", Vector2(0.45, 0.45), 0.11)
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
		tw.tween_property(card_node, "global_position", dest, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(card_node, "scale", Vector2.ONE, 0.16)
		tw.tween_property(card_node, "rotation", 0.0, 0.16)
		await tw.finished
		if is_instance_valid(card_node):
			card_node.queue_free()
	_cleanup_drag_visuals()
	_selected_hand_index = -1
	_pending_spell_targets = PackedStringArray()
	_refresh_highlights()


func _cleanup_drag_visuals() -> void:
	if is_instance_valid(_drag_floating_card):
		_drag_floating_card.queue_free()
	_drag_floating_card = null
	if is_instance_valid(_drag_source_card):
		_drag_source_card.set_dragging_hidden(false)
	_drag_source_card = null


func _execute_creature_summon(hand_index: int, land_index: int, tribute_lands: Array = []) -> void:
	if _drag_overlay != null:
		_drag_overlay.stop_drag()
	if not _can_player_act():
		return
	if _is_pvp():
		var card_iid := _pvp_presenter.hand_instance_id(hand_index)
		_selected_hand_index = -1
		_pending_tribute_hand_index = -1
		_pending_tribute_land_index = -1
		_pending_tribute_lands.clear()
		_rebuild_hand()
		_refresh_highlights()
		_send_pvp_command(func(): _pvp_presenter.client.send_summon(hand_index, land_index, card_iid, tribute_lands))
		return
	if _engine.summon_creature(GameState.TEAM_PLAYER, hand_index, land_index, _catalog, tribute_lands):
		_selected_hand_index = -1
		_pending_tribute_hand_index = -1
		_pending_tribute_land_index = -1
		_pending_tribute_lands.clear()
		_rebuild_hand()
		_refresh_highlights()
		if land_index >= 0 and land_index < _player_land_slots.size():
			var slot := _player_land_slots[land_index]
			slot.play_summon_drop_anim()
			if is_instance_valid(slot.creature_node):
				FloatingText.spawn(_fx_layer, slot.creature_node.get_fx_center() + Vector2(0, -16), "TRIỆU HỒI!", Color(1.0, 0.90, 0.30))
	else:
		var chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, hand_index, land_index, tribute_lands)
		_banner_label.text = str(chk.get("reason", "Không thể đặt lên Ô Đất này"))


func _on_creature_card_dropped_on_land(hand_index: int, land_index: int) -> void:
	if _drag_overlay != null:
		_drag_overlay.stop_drag()
	if not _can_player_act():
		return
	if hand_index >= 0 and hand_index < _engine.state.player_deck.hand.size():
		var card: CardDef = _engine.state.player_deck.hand[hand_index]
		if card.is_creature_card() and card.get_required_tribute_stars() > 0:
			var occ := _engine.state.get_creature_at(GameState.TEAM_PLAYER, land_index)
			var pre_trib := land_index if (occ != null and occ.is_alive()) else -1
			_start_tribute_mode(hand_index, land_index, pre_trib)
			return
	_execute_creature_summon(hand_index, land_index, [])


func _on_land_clicked(land_index: int, team: String) -> void:
	if not _can_player_act():
		return
	if _pending_revive_hand_index >= 0 and not _pending_revive_grave_id.is_empty():
		if team != GameState.TEAM_PLAYER:
			_banner_label.text = "Hãy chọn 1 Ô Đất trống phe ta để hồi sinh!"
			return
		var rev_tok := "GRAVE:%s:%d" % [_pending_revive_grave_id, land_index]
		var r_idx := _pending_revive_hand_index
		if _cast_spell_now(r_idx, PackedStringArray([rev_tok])):
			_pending_revive_hand_index = -1
			_pending_revive_grave_id = ""
			_refresh_highlights()
		return
	if _is_pending_tribute_active():
		if team != GameState.TEAM_PLAYER:
			_banner_label.text = "Chỉ có thể chọn quái vật / Ô Đất phe ta để hi sinh triệu hồi!"
			return
		_handle_tribute_land_or_ally_click(land_index)
		return
	if _selected_hand_index < 0 or _selected_hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[_selected_hand_index]
	if card.is_creature_card() and team == GameState.TEAM_PLAYER:
		_on_creature_card_dropped_on_land(_selected_hand_index, land_index)
		return
	if card.is_spell_card():
		var slots := card.get_target_slots()
		if slots.is_empty():
			_cast_spell_now(_selected_hand_index, PackedStringArray())
			return
		var s_idx := mini(_pending_spell_targets.size(), slots.size() - 1)
		var flt := str(slots[s_idx].get("filter", ""))
		if SpellSpec.is_land_slot_filter(flt):
			_handle_spell_land_pick(_selected_hand_index, team, land_index)
			return
		var occ := _engine.state.get_creature_at(team, land_index)
		if occ != null and occ.is_alive():
			_on_creature_clicked(occ.id)


func _on_creature_clicked(creature_id: String) -> void:
	if not _can_player_act():
		return
	if not _pending_skill_caster_id.is_empty():
		var caster_id := _pending_skill_caster_id
		var chk := _engine.can_activate_skill(GameState.TEAM_PLAYER, caster_id, creature_id)
		if not chk["ok"]:
			_banner_label.text = str(chk.get("reason", "Mục tiêu không hợp lệ"))
			return
		_pending_skill_caster_id = ""
		_refresh_highlights()
		if _is_pvp():
			_send_pvp_command(func(): _pvp_presenter.client.send_activate_skill(caster_id, creature_id))
			return
		_engine.activate_skill(GameState.TEAM_PLAYER, caster_id, creature_id)
		return
	if _is_pending_tribute_active():
		var c_t := _engine.state.get_creature_by_id(creature_id)
		if c_t != null and c_t.team == GameState.TEAM_PLAYER:
			_handle_tribute_land_or_ally_click(c_t.land_index)
		else:
			_banner_label.text = "Chỉ có thể chọn quái vật phe ta để hi sinh!"
		return
	if _selected_hand_index < 0 or _selected_hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[_selected_hand_index]
	if card.is_creature_card():
		var c := _engine.state.get_creature_by_id(creature_id)
		if c != null and c.team == GameState.TEAM_PLAYER:
			_on_creature_card_dropped_on_land(_selected_hand_index, c.land_index)
		return

	if card.is_spell_card():
		var slots := card.get_target_slots()
		if slots.is_empty():
			_cast_spell_now(_selected_hand_index, PackedStringArray())
			return
		var slot_idx := _pending_spell_targets.size()
		if slot_idx >= slots.size():
			_pending_spell_targets = PackedStringArray()
			slot_idx = 0
		var slot: Dictionary = slots[slot_idx]
		var flt := str(slot.get("filter", "ENEMY_CREATURE"))
		var target := _engine.state.get_creature_by_id(creature_id)
		if SpellSpec.is_land_slot_filter(flt):
			if target != null:
				_handle_spell_land_pick(_selected_hand_index, target.team, target.land_index)
			return
		if not _matches_ui_slot_filter(target, flt):
			_banner_label.text = "Mục tiêu không khớp yêu cầu: %s" % str(slot.get("label", flt))
			return
		if slot_idx > 0 and bool(slot.get("distinct", false)) and creature_id == _pending_spell_targets[0]:
			_banner_label.text = "Mục tiêu thứ 2 phải khác mục tiêu thứ 1!"
			return
		_pending_spell_targets.append(creature_id)
		if _pending_spell_targets.size() < slots.size():
			var next_slot: Dictionary = slots[_pending_spell_targets.size()]
			_banner_label.text = "Phép [%s] — Chọn mục tiêu %d/%d (%s)! (Chuột phải/ESC để hủy)" % [
				card.display_name,
				_pending_spell_targets.size() + 1,
				slots.size(),
				str(next_slot.get("label", "mục tiêu tiếp theo")),
			]
			_refresh_highlights()
			return
		var final_ids := PackedStringArray(_pending_spell_targets)
		_cast_spell_now(_selected_hand_index, final_ids)


func _on_card_dropped_on_creature(hand_index: int, creature_id: String) -> void:
	if not _can_player_act():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	var target := _engine.state.get_creature_by_id(creature_id)
	if card.is_creature_card():
		if target != null and target.team == GameState.TEAM_PLAYER:
			_on_creature_card_dropped_on_land(hand_index, target.land_index)
	elif card.is_spell_card():
		var slots := card.get_target_slots()
		var flt0 := str(slots[0].get("filter", "ENEMY_CREATURE")) if slots.size() > 0 else ""
		if SpellSpec.is_land_slot_filter(flt0):
			if target != null:
				if slots.size() >= 2:
					var start_chk_l := _engine.can_start_cast_spell(GameState.TEAM_PLAYER, hand_index)
					if not bool(start_chk_l["ok"]):
						_banner_label.text = str(start_chk_l.get("reason", "Không thể dùng phép lúc này"))
						return
					var v_chk_l := _validate_ui_land_pick(card, 0, target.team, target.land_index, PackedStringArray())
					if bool(v_chk_l["ok"]):
						_selected_hand_index = hand_index
						_pending_spell_targets = PackedStringArray([str(v_chk_l["token"])])
						_banner_label.text = "Đã chọn Ô Đất 1! Hãy chọn mục tiêu 2/2 (%s)." % str(slots[1].get("label", "mục tiêu thứ 2"))
						_rebuild_hand()
						_refresh_highlights()
					else:
						_banner_label.text = str(v_chk_l.get("reason", "Ô Đất không hợp lệ"))
				else:
					var v_chk1 := _validate_ui_land_pick(card, 0, target.team, target.land_index, PackedStringArray())
					if bool(v_chk1["ok"]):
						_cast_spell_now(hand_index, PackedStringArray([str(v_chk1["token"])]))
					else:
						_banner_label.text = str(v_chk1.get("reason", "Ô Đất không hợp lệ"))
			return
		if slots.size() >= 2:
			var start_chk := _engine.can_start_cast_spell(GameState.TEAM_PLAYER, hand_index)
			if not bool(start_chk["ok"]):
				_banner_label.text = str(start_chk.get("reason", "Không thể dùng phép lúc này"))
				return
			if _matches_ui_slot_filter(target, flt0):
				_selected_hand_index = hand_index
				_pending_spell_targets = PackedStringArray([creature_id])
				_banner_label.text = "Đã chọn T0! Hãy chọn mục tiêu 2/2 (%s)." % str(slots[1].get("label", "mục tiêu thứ 2"))
				_rebuild_hand()
				_refresh_highlights()
			else:
				_banner_label.text = "Mục tiêu không khớp yêu cầu: %s" % str(slots[0].get("label", "T0"))
			return
		_cast_spell_now(hand_index, PackedStringArray([creature_id]))


func _on_card_dropped_on_arena(hand_index: int) -> void:
	if not _can_player_act():
		return
	if hand_index < 0 or hand_index >= _engine.state.player_deck.hand.size():
		return
	var card: CardDef = _engine.state.player_deck.hand[hand_index]
	if card.is_spell_card() and not card.requires_target():
		_cast_spell_now(hand_index, PackedStringArray())


func _on_recall_pressed(land_index: int) -> void:
	if not _can_player_act():
		return
	_pending_spell_targets = PackedStringArray()
	if _is_pvp():
		_send_pvp_command(func(): _pvp_presenter.client.send_recall(land_index))
		return
	_engine.recall_creature(GameState.TEAM_PLAYER, land_index)


func _on_skill_pressed(creature_id: String) -> void:
	if not _can_player_act():
		return
	var caster := _engine.state.get_creature_by_id(creature_id)
	if caster != null and caster.def != null and caster.def.requires_manual_skill_target():
		if _pending_skill_caster_id == creature_id:
			_pending_skill_caster_id = ""
			_banner_label.text = "Đã hủy chọn mục tiêu kĩ năng."
			_refresh_highlights()
			return
		var chk := _engine.can_activate_skill(GameState.TEAM_PLAYER, creature_id)
		if not chk["ok"]:
			_banner_label.text = str(chk.get("reason", "Không thể dùng kĩ năng"))
			return
		_selected_hand_index = -1
		_pending_spell_targets = PackedStringArray()
		_pending_skill_caster_id = creature_id
		var s_name := caster.def.skill_name if not caster.def.skill_name.is_empty() else "Kĩ năng"
		_banner_label.text = "Chọn mục tiêu sáng màu cho kĩ năng [%s]! (Bấm lại nút Kĩ năng để hủy)" % s_name
		_refresh_highlights()
		return
	_pending_skill_caster_id = ""
	_pending_spell_targets = PackedStringArray()
	if _is_pvp():
		_send_pvp_command(func(): _pvp_presenter.client.send_activate_skill(creature_id))
		return
	_engine.activate_skill(GameState.TEAM_PLAYER, creature_id)


func _on_attack_pressed(creature_id: String) -> void:
	if not _can_player_act():
		return
	_pending_spell_targets = PackedStringArray()
	if _is_pvp():
		_send_pvp_command(func(): _pvp_presenter.client.send_attack(creature_id))
		return
	if _engine.attack_opposite_land(GameState.TEAM_PLAYER, creature_id):
		if not _engine.turn_manager.is_game_over() and not _has_any_ready_attacker():
			_auto_end_turn_after_attack()


func _on_attack_all_pressed() -> void:
	if not _can_player_act():
		return
	_pending_spell_targets = PackedStringArray()
	if _engine.is_first_turn_attack_blocked(GameState.TEAM_PLAYER):
		_banner_label.text = "Người chơi đi trước không được tấn công ở Lượt 1!"
		return
	if _is_pvp():
		_send_pvp_command(func(): _pvp_presenter.client.send_attack_all())
		return
	var attacked := false
	for i in range(GameState.LAND_COUNT):
		if _engine.turn_manager.is_game_over():
			break
		var c := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
		if c != null and c.is_alive() and bool(_engine.can_attack_with_creature(GameState.TEAM_PLAYER, c.id)["ok"]):
			if _engine.attack_opposite_land(GameState.TEAM_PLAYER, c.id):
				attacked = true
	if attacked and not _engine.turn_manager.is_game_over():
		_auto_end_turn_after_attack()


func _has_any_ready_attacker() -> bool:
	for i in range(GameState.LAND_COUNT):
		var c := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
		if c != null and c.is_alive() and bool(_engine.can_attack_with_creature(GameState.TEAM_PLAYER, c.id)["ok"]):
			return true
	return false


func _auto_end_turn_after_attack() -> void:
	_ai_running = true
	_selected_hand_index = -1
	_pending_spell_targets = PackedStringArray()
	_update_controls_enabled()
	while _is_animating:
		await get_tree().process_frame
	if _engine.turn_manager.is_game_over() or not _engine.turn_manager.is_player_active():
		_ai_running = false
		_update_controls_enabled()
		return
	_engine.end_player_turn()
	await _run_ai_turn_async()


func _on_end_turn_pressed() -> void:
	if not _can_player_act():
		return
	_selected_hand_index = -1
	_pending_spell_targets = PackedStringArray()
	if _is_pvp():
		_send_pvp_command(func(): _pvp_presenter.client.send_end_turn())
		return
	_engine.end_player_turn()
	_run_ai_turn_async()


func _run_ai_turn_async() -> void:
	_ai_running = true
	_update_controls_enabled()

	while _is_animating:
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout

	_engine.run_full_ai_turn(_catalog)

	while _is_animating:
		await get_tree().process_frame
	_ai_running = false
	_sync_board_slots()
	_rebuild_hand()
	_refresh_highlights()
	_update_controls_enabled()


func _rebuild_hand() -> void:
	if _engine == null or _engine.state == null:
		for child in _hand_container.get_children():
			child.queue_free()
		_hand_card_uis.clear()
		return

	var hand := _engine.state.player_deck.hand
	var active := _can_player_act()

	var can_diff := _hand_card_uis.size() == hand.size()
	if can_diff:
		for i in range(hand.size()):
			var ui := _hand_card_uis[i]
			if not is_instance_valid(ui) or ui.card_def == null or ui.card_def.code != hand[i].code:
				can_diff = false
				break

	if can_diff:
		for i in range(hand.size()):
			var card: CardDef = hand[i]
			var playable := _is_hand_card_playable(card, active)
			_hand_card_uis[i].update_state(i, playable, i == _selected_hand_index)
		return

	for child in _hand_container.get_children():
		child.queue_free()
	_hand_card_uis.clear()

	const HAND_SCALE := 0.50
	var slot_w := CardUI.CARD_W * HAND_SCALE + 4.0
	var slot_h := CardUI.CARD_H * HAND_SCALE

	for i in range(hand.size()):
		var card: CardDef = hand[i]
		var playable := _is_hand_card_playable(card, active)

		var slot := Control.new()
		slot.custom_minimum_size = Vector2(slot_w, slot_h)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hand_container.add_child(slot)

		var card_ui := CardUI.new()
		card_ui.setup(i, card, playable, i == _selected_hand_index, _catalog)
		card_ui.position = Vector2(slot_w * 0.5 - CardUI.CARD_W * 0.5, slot_h - CardUI.CARD_H)
		card_ui.set_display_scale(HAND_SCALE, true, false, 1.55)
		card_ui.pivot_offset = Vector2(CardUI.CARD_W * 0.5, CardUI.CARD_H)
		card_ui.card_clicked.connect(_on_card_clicked)
		card_ui.card_press_started.connect(_on_card_press_started)
		slot.add_child(card_ui)
		_hand_card_uis.append(card_ui)


func _is_hand_card_playable(card: CardDef, active: bool) -> bool:
	if not active or card == null:
		return false
	if card.is_creature_card():
		return _engine.turn_manager.can_summon()
	if card.is_spell_card():
		return _engine.turn_manager.can_cast_spell()
	return false


func _update_hero_hp_labels() -> void:
	if _engine == null or _engine.state == null:
		return
	var s := _engine.state
	_player_hero_label.text = "Ta: %d/%d" % [_disp_player_hero_hp, s.player_hero_max_hp]
	_enemy_hero_label.text = "Địch: %d/%d" % [_disp_enemy_hero_hp, s.enemy_hero_max_hp]


func _refresh_hud() -> void:
	if _engine == null or _engine.state == null:
		return
	var s := _engine.state
	if not _is_animating and not _ai_running:
		_disp_player_hero_hp = s.player_hero_hp
		_disp_enemy_hero_hp = s.enemy_hero_hp
	_update_hero_hp_labels()
	if _is_pvp() and _pvp_presenter != null and _pvp_presenter.get_remaining_seconds() >= 0:
		_turn_label.text = "LƯỢT %d • %ds" % [s.turn_number, _pvp_presenter.get_remaining_seconds()]
	else:
		_turn_label.text = "LƯỢT %d" % s.turn_number
	_step_label.text = "Bước: %s" % TurnManager.step_label(_engine.turn_manager.current_step)
	_deck_label.text = "Kho: %d | Bỏ: %d" % [s.player_deck.draw_pile.size(), s.player_deck.discard_pile.size()]
	if _grave_btn != null:
		var pg_cnt := s.player_deck.graveyard.size() if s.player_deck != null else 0
		var eg_cnt := s.enemy_deck.graveyard.size() if s.enemy_deck != null else 0
		_grave_btn.text = "Mộ: %d/%d" % [pg_cnt, eg_cnt]
	_update_controls_enabled()


func _refresh_highlights() -> void:
	if _engine == null or _engine.state == null:
		return
	var selected_card: CardDef = null
	if _selected_hand_index >= 0 and _selected_hand_index < _engine.state.player_deck.hand.size():
		selected_card = _engine.state.player_deck.hand[_selected_hand_index]

	for i in range(GameState.LAND_COUNT):
		var p_slot := _player_land_slots[i]
		var e_slot := _enemy_land_slots[i]
		p_slot.set_land_highlight(false)
		e_slot.set_land_highlight(false)
		if _pending_revive_hand_index >= 0 and not _pending_revive_grave_id.is_empty():
			var rv_occ := _engine.state.get_creature_at(GameState.TEAM_PLAYER, i)
			var rv_ls := _engine.state.get_land_state(GameState.TEAM_PLAYER, i)
			if (rv_occ == null or not rv_occ.is_alive()) and (rv_ls == null or not rv_ls.is_sealed()):
				p_slot.set_land_highlight(true, Color(0.42, 1.0, 0.64))
			continue
		if selected_card != null and selected_card.is_creature_card():
			var req_s := selected_card.get_required_tribute_stars()
			if req_s > 0:
				var cur_t_stars := _get_pending_tribute_stars()
				if _is_pending_tribute_active() and cur_t_stars >= req_s:
					var t_chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, _pending_tribute_hand_index, i, _pending_tribute_lands)
					if bool(t_chk["ok"]):
						p_slot.set_land_highlight(true, Color(0.32, 0.94, 0.50))
				elif _is_pending_tribute_active() and _pending_tribute_land_index == i:
					p_slot.set_land_highlight(true, Color(0.36, 0.88, 1.0))
				elif _drag_active and bool(_engine.can_afford_tribute(GameState.TEAM_PLAYER, _selected_hand_index)["ok"]):
					var ls := _engine.state.get_land_state(GameState.TEAM_PLAYER, i)
					if ls == null or not ls.is_sealed():
						p_slot.set_land_highlight(true, Color(1.0, 0.72, 0.24))
			else:
				var chk := _engine.can_summon_creature(GameState.TEAM_PLAYER, _selected_hand_index, i)
				if chk["ok"]:
					p_slot.set_land_highlight(true, Color(0.32, 0.94, 0.50))
		elif selected_card != null and selected_card.is_spell_card():
			var l_slots := selected_card.get_target_slots()
			if not l_slots.is_empty():
				var ls_idx := mini(_pending_spell_targets.size(), l_slots.size() - 1)
				var l_active: Dictionary = l_slots[ls_idx]
				var l_flt := str(l_active.get("filter", ""))
				if SpellSpec.is_land_slot_filter(l_flt):
					var l_distinct := ls_idx > 0 and bool(l_active.get("distinct", false))
					var p_tok := _encode_ui_land_target(GameState.TEAM_PLAYER, i)
					var e_tok := _encode_ui_land_target(GameState.TEAM_ENEMY, i)
					if _pending_spell_targets.has(p_tok):
						p_slot.set_land_highlight(not l_distinct, Color(1.0, 0.86, 0.24))
					elif bool(_validate_ui_land_pick(selected_card, ls_idx, GameState.TEAM_PLAYER, i, _pending_spell_targets)["ok"]):
						p_slot.set_land_highlight(true, Color(0.32, 0.94, 0.50) if l_flt == "ALLY_LAND" else Color(0.36, 0.88, 1.0))
					if _pending_spell_targets.has(e_tok):
						e_slot.set_land_highlight(not l_distinct, Color(1.0, 0.86, 0.24))
					elif bool(_validate_ui_land_pick(selected_card, ls_idx, GameState.TEAM_ENEMY, i, _pending_spell_targets)["ok"]):
						e_slot.set_land_highlight(true, Color(1.0, 0.38, 0.30) if l_flt == "ENEMY_LAND" else Color(0.36, 0.88, 1.0))
			else:
				var l_mode := selected_card.get_target_mode()
				if l_mode == "ALL_ENEMY_LANDS":
					e_slot.set_land_highlight(true, Color(1.0, 0.58, 0.20))
				elif l_mode == "ALL_ALLY_LANDS":
					p_slot.set_land_highlight(true, Color(0.28, 0.92, 0.48))
				elif l_mode == "ALL_LANDS":
					p_slot.set_land_highlight(true, Color(0.36, 0.88, 1.0))
					e_slot.set_land_highlight(true, Color(0.36, 0.88, 1.0))

	var skill_caster: CreatureInstance = null
	var skill_target_mode := ""
	if not _pending_skill_caster_id.is_empty():
		skill_caster = _engine.state.get_creature_by_id(_pending_skill_caster_id)
		if skill_caster == null or not skill_caster.is_alive():
			_pending_skill_caster_id = ""
			skill_caster = null
		else:
			skill_target_mode = skill_caster.def.get_skill_target_mode()

	for cid in _creature_nodes.keys():
		var node: CreatureNode = _creature_nodes[cid]
		node.set_highlight(false)
		if skill_caster != null and node.creature != null and node.creature.is_alive():
			if skill_target_mode == "MANUAL_ENEMY" and node.creature.team == GameState.TEAM_ENEMY:
				node.set_highlight(true, Color(1.0, 0.34, 0.28))
			elif skill_target_mode == "MANUAL_ALLY" and node.creature.team == GameState.TEAM_PLAYER:
				node.set_highlight(true, Color(0.28, 0.92, 0.48))
			elif skill_target_mode == "MANUAL_ANY":
				node.set_highlight(true, Color(0.36, 0.88, 1.0))
		elif _is_pending_tribute_active() and node.creature != null and node.creature.is_alive() and node.creature.team == GameState.TEAM_PLAYER:
			var t_card: CardDef = _engine.state.player_deck.hand[_pending_tribute_hand_index]
			var t_req := t_card.get_required_tribute_stars()
			var t_cur := _get_pending_tribute_stars()
			if _pending_tribute_lands.has(node.creature.land_index):
				node.set_highlight(true, Color(1.0, 0.30, 0.22))
			elif t_cur < t_req:
				node.set_highlight(true, Color(1.0, 0.78, 0.20))
		elif selected_card != null and selected_card.is_spell_card() and node.creature != null and node.creature.is_alive():
			var slots := selected_card.get_target_slots()
			if not slots.is_empty():
				var s_idx := mini(_pending_spell_targets.size(), slots.size() - 1)
				var active_slot: Dictionary = slots[s_idx]
				var flt := str(active_slot.get("filter", "ENEMY_CREATURE"))
				var is_distinct := s_idx > 0 and bool(active_slot.get("distinct", false))
				if _pending_spell_targets.has(cid):
					if is_distinct:
						node.set_highlight(false)
					else:
						node.set_highlight(true, Color(1.0, 0.86, 0.24))
				elif _matches_ui_slot_filter(node.creature, flt):
					var h_col := Color(1.0, 0.34, 0.28) if flt == "ENEMY_CREATURE" else (Color(0.28, 0.92, 0.48) if flt == "ALLY_CREATURE" else Color(0.36, 0.88, 1.0))
					node.set_highlight(true, h_col)
			else:
				var mode := selected_card.get_target_mode()
				if mode == "ALL_ENEMIES" and node.creature.team == GameState.TEAM_ENEMY:
					node.set_highlight(true, Color(1.0, 0.58, 0.20))
				elif mode == "ALL_ALLIES" and node.creature.team == GameState.TEAM_PLAYER:
					node.set_highlight(true, Color(0.28, 0.92, 0.48))
				elif mode == "ALL_CREATURES":
					node.set_highlight(true, Color(0.36, 0.88, 1.0))

	if skill_caster != null:
		var sn := skill_caster.def.skill_name if not skill_caster.def.skill_name.is_empty() else "Kĩ năng"
		_hint_label.text = "Đang chọn mục tiêu cho kĩ năng [%s] — Bấm vào quái vật đang phát sáng!" % sn
	elif selected_card == null:
		match _engine.turn_manager.current_step:
			TurnManager.Step.SUMMON:
				_hint_label.text = "Bước Đặt Quái: 1★ đặt trực tiếp; 2★–5★ cần hi sinh ít nhất (Sao - 1)★ trên sân. Sang Phép sẽ khóa bước này!"
			TurnManager.Step.SPELL:
				_hint_label.text = "Bước Dùng Phép: Dùng bài Phép trên tay, hoặc bấm Kĩ năng / Đánh trên quái vật để sang bước tiếp!"
			TurnManager.Step.SKILL:
				_hint_label.text = "Bước Kĩ Năng: Kích hoạt Kĩ năng đặc biệt của quái vật trước khi Tấn Công!"
			TurnManager.Step.ATTACK:
				_hint_label.text = "Bước Tấn Công: Bấm 'Đánh' trên từng quái vật (hoặc 'Đánh Tất Cả') để đánh Ô Đất đối diện!"
			_:
				_hint_label.text = "Đang xử lý lượt đối thủ..."
	elif selected_card.is_creature_card():
		var req_hint := selected_card.get_required_tribute_stars()
		if req_hint > 0:
			var cur_hint := _get_pending_tribute_stars()
			if cur_hint >= req_hint:
				_hint_label.text = "Đã đủ %d/%d★ hi sinh cho [%s] — Bấm Ô Đất sáng xanh để triệu hồi! (Chuột phải/ESC hủy)" % [cur_hint, req_hint, selected_card.display_name]
			else:
				_hint_label.text = "Triệu hồi [%s] (%d★) — Chọn quái phe ta sáng vàng để hi sinh (%d/%d★). (Chuột phải/ESC hủy)" % [selected_card.display_name, selected_card.get_star_level(), cur_hint, req_hint]
		else:
			_hint_label.text = "Đang chọn [%s] — Kéo thả hoặc bấm vào Ô Đất sáng màu xanh để đặt!" % selected_card.display_name
	else:
		var slots := selected_card.get_target_slots()
		if not slots.is_empty():
			var s_idx := mini(_pending_spell_targets.size(), slots.size() - 1)
			var active_slot: Dictionary = slots[s_idx]
			_hint_label.text = "Phép [%s] — Chọn mục tiêu %d/%d (%s)! (Chuột phải/ESC để hủy)" % [
				selected_card.display_name,
				s_idx + 1,
				slots.size(),
				str(active_slot.get("label", "mục tiêu")),
			]
		else:
			_hint_label.text = "Đang chọn phép [%s] — Chọn mục tiêu sáng màu hoặc thả lên sân!" % selected_card.display_name


func _update_controls_enabled() -> void:
	if _end_turn_btn == null or _engine == null:
		return
	var active := _can_player_act()
	var blocked_t1 := _engine.is_first_turn_attack_blocked(GameState.TEAM_PLAYER)
	var has_ready := (not blocked_t1) and _has_any_ready_attacker()
	_end_turn_btn.disabled = not active
	_attack_all_btn.disabled = (not active) or blocked_t1 or (not has_ready)
	if blocked_t1:
		_attack_all_btn.tooltip_text = "Người chơi đi trước không được tấn công ở Lượt 1"
	elif not has_ready:
		_attack_all_btn.tooltip_text = "Không có quái vật nào sẵn sàng tấn công"
	else:
		_attack_all_btn.tooltip_text = "Cho tất cả quái vật sẵn sàng đồng loạt tấn công"


func _show_result_overlay(winner: String, summary: Dictionary) -> void:
	var is_win := winner == GameState.TEAM_PLAYER
	_result_title.text = "CHIẾN THẮNG!" if is_win else "THẤT BẠI!"
	_result_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if is_win else Color(1.0, 0.36, 0.32))
	_result_stats.text = "Màn: %s\nSố lượt: %d  •  Số phép đã dùng: %d\n%s" % [
		str(summary.get("stageName", "")),
		int(summary.get("turns", 0)),
		int(summary.get("cardsPlayed", 0)),
		"Đang đồng bộ phần thưởng với máy chủ..." if _session.online_mode else (
			"Chế độ Offline: +%d EXP  |  +%d Vàng" % [int(summary.get("expGained", 0)), int(summary.get("goldGained", 0))]
		),
	]
	_result_overlay.visible = true

	if _session.online_mode and not _is_pvp():
		_submit_match_result_async(summary)


func _init_pvp_match(initial_data: Dictionary) -> void:
	if _stage_selector != null:
		_stage_selector.visible = false
	_engine = CombatEngine.new()
	_engine.state = GameState.new()
	_engine.state.player_deck = DeckManager.new([], null)
	_engine.state.enemy_deck = DeckManager.new([], null)
	_result_overlay.visible = false
	_pvp_presenter = PvpPresenterScript.new(_session, _catalog, _engine, is_animating, has_queued_anims)
	_pvp_presenter.banner_changed.connect(_set_banner)
	_pvp_presenter.turn_text_changed.connect(_set_turn_text)
	_pvp_presenter.ui_state_changed.connect(_on_pvp_ui_state_changed)
	_pvp_presenter.snapshot_applied.connect(_sync_all_after_snapshot)
	_pvp_presenter.anim_enqueued.connect(_enqueue_anim)
	_pvp_presenter.match_result_ready.connect(_show_pvp_result_overlay)
	_pvp_presenter.setup(initial_data)


func _show_pvp_result_overlay(data: Dictionary) -> void:
	var winner_team := str(data.get("winnerTeam", ""))
	var is_win := winner_team == _session.pvp_my_team
	var reward: Dictionary = data.get("reward", {})
	_session.level = int(reward.get("newLevel", _session.level))
	_session.exp = int(reward.get("newExp", _session.exp))
	_session.gold = int(reward.get("newGold", _session.gold))

	_result_title.text = "CHIẾN THẮNG PvP!" if is_win else "THẤT BẠI PvP!"
	_result_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if is_win else Color(1.0, 0.36, 0.32))
	_result_stats.text = "Phòng: %s\nLý do: %s\n+%d EXP  |  +%d Vàng\nHồ sơ: Cấp %d (%d EXP, %d Vàng)" % [
		_session.pvp_room_code,
		str(data.get("reason", "")),
		int(reward.get("expGained", 0)),
		int(reward.get("goldGained", 0)),
		_session.level,
		_session.exp,
		_session.gold,
	]
	_result_overlay.visible = true
	if _pvp_presenter != null:
		_pvp_presenter.cleanup()


func _start_pve_session_async(stage_code: String, deck_id: String) -> void:
	if _session.needs_token_refresh():
		var rf := await _api.refresh_session()
		if rf["ok"] and rf["data"] is Dictionary:
			_session.apply_refreshed_session(rf["data"])
			_api.access_token = _session.access_token
	var res := await _api.start_match(stage_code, deck_id)
	if res["ok"] and res["data"] is Dictionary:
		_match_session_id = str(res["data"].get("matchSessionId", ""))


func _submit_match_result_async(summary: Dictionary) -> void:
	_pending_match_summary = summary.duplicate(true)
	var duration_sec := maxi(1, int((Time.get_ticks_msec() - _match_start_msec) / 1000))
	var stage_code := str(summary.get("stageCode", "stage_novice"))
	var deck_id := str(_session.get_active_deck().get("id", ""))
	var result_str := str(summary.get("result", "LOSS"))

	var record := {
		"idempotencyKey": _match_idempotency_key,
		"matchSessionId": _match_session_id,
		"stageCode": stage_code,
		"deckId": deck_id,
		"result": result_str,
		"durationSeconds": duration_sec,
	}
	_session.enqueue_pending_match(record)

	var res: Dictionary = {}
	for attempt in range(3):
		if _session.needs_token_refresh():
			var rf := await _api.refresh_session()
			if rf["ok"] and rf["data"] is Dictionary:
				_session.apply_refreshed_session(rf["data"])
				_api.access_token = _session.access_token
		res = await _api.complete_match(
			_match_idempotency_key,
			stage_code,
			deck_id,
			result_str,
			duration_sec,
			_match_session_id
		)
		if res.get("ok", false):
			break
		var status := int(res.get("status", 0))
		if status >= 400 and status < 500 and status != 408 and status != 429:
			break
		if attempt < 2 and is_inside_tree():
			await get_tree().create_timer(1.5 * float(attempt + 1)).timeout

	if res.get("ok", false) and res.get("data", null) is Dictionary:
		_session.remove_pending_match(_match_idempotency_key)
		if _retry_submit_btn != null:
			_retry_submit_btn.visible = false
		var d: Dictionary = res["data"]
		_session.level = int(d.get("newLevel", _session.level))
		_session.exp = int(d.get("totalExp", _session.exp))
		_session.gold = int(d.get("totalGold", _session.gold))
		_result_stats.text = "Màn: %s  (Đã lưu!)\nĐiểm: %d  •  +%d EXP  |  +%d Vàng\nHồ sơ: Cấp %d (%d EXP, %d Vàng)" % [
			str(summary.get("stageName", "")),
			int(d.get("score", 0)),
			int(d.get("expGained", 0)),
			int(d.get("goldGained", 0)),
			_session.level,
			_session.exp,
			_session.gold,
		]
	else:
		if _retry_submit_btn != null:
			_retry_submit_btn.visible = true
			_retry_submit_btn.disabled = false
		_result_stats.text += "\n(Lưu tạm cục bộ — sẽ tự gửi lại khi đồng bộ: %s)" % str(res.get("error", ""))


static func _make_hud_label(text: String, color: Color, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.13, 0.06, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	return lbl


class _ArenaDropZone extends Control:
	signal card_dropped_on_arena(hand_index: int)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("type", "") == "card_play" and str(data.get("card_type", "")) == "SPELL"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if data is Dictionary and data.get("type", "") == "card_play":
			card_dropped_on_arena.emit(int(data.get("hand_index", -1)))


class _DragArrowOverlay extends Control:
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
		# Vòng tâm ngắm tại đầu con trỏ
		draw_arc(target, 18.0, 0.0, TAU, 24, _color, 3.0)
		draw_circle(target, 5.0, Color.WHITE)

	static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
		var u := 1.0 - t
		return u * u * a + 2.0 * u * t * b + t * t * c
