class_name LandSlot
extends Control

## Một ô Land (1..5) trên bản đồ. Hỗ trợ kéo thả Quái vật từ tay lên Land (hoặc thay thế nếu vừa đặt trong lượt).

signal creature_card_dropped(hand_index: int, land_index: int)
signal land_clicked(land_index: int, team: String)
signal recall_pressed(land_index: int)
signal skill_pressed(creature_id: String)
signal attack_pressed(creature_id: String)

var team: String = GameState.TEAM_PLAYER
var land_index: int = 0

const StatusVfxLayerScript = preload("res://scripts/ui/status_vfx_layer.gd")

var _bg_panel: Panel
var _empty_label: Label
var _creature_holder: Control
var _land_vfx: StatusVfxLayerScript
var _land_status_bar: VBoxContainer
var _action_bar: HBoxContainer
var _recall_btn: Button
var _skill_btn: Button
var _skill_btn_fx: _SkillButtonGlow
var _attack_btn: Button

var creature_node: CreatureNode
var is_skill_ready: bool = false
var _drag_hovering: bool = false
var _last_skill_ready_visual: int = -1 # -1 unset, 0 false, 1 true
var _map_slot_style: StyleBox = null
var _is_highlighted: bool = false
var _idle_land_style: StyleBoxFlat = null
var arena_view: ArenaView = null
var is_3d_overlay_mode: bool = false
var hit_polygon_local: PackedVector2Array = PackedVector2Array()

static var _cached_transparent_style: StyleBoxFlat = null
static var _cached_skill_norm: StyleBoxFlat = null
static var _cached_skill_hover: StyleBoxFlat = null
static var _cached_skill_press: StyleBoxFlat = null
static var _cached_border_styles: Dictionary = {}


func setup(p_team: String, p_land_index: int) -> void:
	team = p_team
	land_index = p_land_index
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(120, 140)
	pivot_offset = Vector2(112, 118)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_on_mouse_exited)
	if not resized.is_connected(_update_responsive_layout):
		resized.connect(_update_responsive_layout)
	_build_ui()
	_update_responsive_layout()


func _build_ui() -> void:
	_bg_panel = Panel.new()
	_bg_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_transparent_style()
	add_child(_bg_panel)

	_land_vfx = StatusVfxLayer.new()
	_land_vfx.name = "LandVfxLayer"
	_land_vfx.target_kind = StatusVfxLayer.TARGET_LAND
	_land_vfx.z_index = 2
	_land_vfx.visible = false
	add_child(_land_vfx)

	_empty_label = Label.new()
	_empty_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_empty_label.text = ""
	_empty_label.visible = false
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_empty_label)

	_creature_holder = Control.new()
	_creature_holder.position = Vector2(4, 2)
	_creature_holder.size = Vector2(216, 202)
	_creature_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_creature_holder)

	_land_status_bar = VBoxContainer.new()
	_land_status_bar.alignment = BoxContainer.ALIGNMENT_END
	_land_status_bar.add_theme_constant_override("separation", 2)
	_land_status_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_land_status_bar.z_index = 24
	_land_status_bar.visible = false
	add_child(_land_status_bar)

	if team == GameState.TEAM_PLAYER:
		_action_bar = HBoxContainer.new()
		_action_bar.add_theme_constant_override("separation", 3)
		_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_action_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_action_bar)

		_recall_btn = Button.new()
		_recall_btn.text = "Thu hồi"
		_recall_btn.tooltip_text = "Thu hồi quái vật vừa đặt về tay (chỉ dùng trong bước Đặt Quái)"
		_recall_btn.custom_minimum_size = Vector2(52, 26)
		_recall_btn.add_theme_font_size_override("font_size", 10)
		CartoonUITheme.style_small_button(_recall_btn, "paper")
		_recall_btn.pressed.connect(func(): recall_pressed.emit(land_index))
		_action_bar.add_child(_recall_btn)

		_skill_btn = Button.new()
		_skill_btn.text = "Kĩ năng"
		_skill_btn.custom_minimum_size = Vector2(62, 26)
		_skill_btn.add_theme_font_size_override("font_size", 10)
		CartoonUITheme.style_small_button(_skill_btn, "paper")
		_skill_btn.pressed.connect(func():
			if creature_node != null and creature_node.creature != null:
				skill_pressed.emit(creature_node.creature.id)
		)
		_action_bar.add_child(_skill_btn)

		_skill_btn_fx = _SkillButtonGlow.new()
		_skill_btn_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
		_skill_btn_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_skill_btn_fx.visible = false
		_skill_btn.add_child(_skill_btn_fx)

		_attack_btn = Button.new()
		_attack_btn.text = "Đánh"
		_attack_btn.tooltip_text = "Tấn công quái địch ở ô đối diện (hoặc đánh thẳng vào tướng địch nếu trống)"
		_attack_btn.custom_minimum_size = Vector2(48, 26)
		_attack_btn.add_theme_font_size_override("font_size", 10)
		CartoonUITheme.style_small_button(_attack_btn, "red")
		_attack_btn.pressed.connect(func():
			if creature_node != null and creature_node.creature != null:
				attack_pressed.emit(creature_node.creature.id)
		)
		_action_bar.add_child(_attack_btn)
		_action_bar.visible = false


func _update_responsive_layout() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	pivot_offset = size * 0.5
	if _land_vfx != null:
		_land_vfx.position = size * 0.5
		_land_vfx.set_area(size)
	# Chừa khoảng action_h giống hệt nhau cho cả Địch và Ta để kích thước model 2 bên bằng nhau tuyệt đối
	const ACTION_H := 30.0
	var holder_h := maxf(40.0, size.y - ACTION_H - 4.0)
	if _creature_holder != null:
		var holder_y := 2.0 if team == GameState.TEAM_PLAYER else (ACTION_H * 0.5 + 2.0)
		_creature_holder.position = Vector2(4.0, holder_y)
		_creature_holder.size = Vector2(maxf(40.0, size.x - 8.0), holder_h)
	if _land_status_bar != null:
		_land_status_bar.position = Vector2(maxf(0.0, size.x - 28.0), 4.0)
		_land_status_bar.size = Vector2(26.0, maxf(24.0, size.y - ACTION_H - 8.0))
	_center_action_bar()


func _center_action_bar() -> void:
	if _action_bar == null or size.x <= 1.0 or size.y <= 1.0:
		return
	const ACTION_H := 30.0
	var bar_min := _action_bar.get_combined_minimum_size()
	var bar_w := maxf(bar_min.x, 1.0)
	var bar_h := maxf(bar_min.y, 26.0)
	_action_bar.size = Vector2(bar_w, bar_h)
	# Luôn căn giữa tuyệt đối theo tâm X của ô đặt thẻ (và tâm model), kể cả khi ô ở kích thước nhỏ nhất
	_action_bar.position = Vector2((size.x - bar_w) * 0.5, maxf(0.0, size.y - ACTION_H + (ACTION_H - bar_h) * 0.5))


func bind_creature(inst: CreatureInstance, display_snapshot: Dictionary = {}) -> CreatureNode:
	if inst == null or (display_snapshot.is_empty() and not inst.is_alive()):
		clear_creature()
		return null
	if is_instance_valid(creature_node) and creature_node.creature != null and creature_node.creature.id == inst.id:
		creature_node.creature = inst
		_empty_label.visible = false
		var has_3d := arena_view != null and arena_view.bind_creature_3d(team, land_index, inst)
		creature_node.set_3d_model_active(has_3d, arena_view)
		if display_snapshot.is_empty():
			creature_node.refresh_from_instance()
		else:
			creature_node.apply_display_snapshot(display_snapshot)
		if team == GameState.TEAM_PLAYER and _action_bar != null:
			_action_bar.visible = true
			_center_action_bar()
		return creature_node

	clear_creature()
	_empty_label.visible = false
	creature_node = CreatureNode.new()
	creature_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_creature_holder.add_child(creature_node)
	creature_node.setup(inst, display_snapshot)
	var mounted_3d := arena_view != null and arena_view.bind_creature_3d(team, land_index, inst)
	creature_node.set_3d_model_active(mounted_3d, arena_view)
	if team == GameState.TEAM_PLAYER and _action_bar != null:
		_action_bar.visible = true
		_center_action_bar()
	if arena_view != null:
		arena_view.set_land_occupied(team, land_index, true)
	return creature_node


func clear_creature() -> void:
	is_skill_ready = false
	if _skill_btn_fx != null:
		_skill_btn_fx.set_active(false)
	if creature_node != null:
		creature_node.queue_free()
		creature_node = null
	_empty_label.visible = false
	if _action_bar != null:
		_action_bar.visible = false
	if arena_view != null:
		arena_view.clear_creature_3d(team, land_index)
		arena_view.set_land_occupied(team, land_index, false)


func bind_land_state(land_state: LandState) -> void:
	if land_state == null:
		bind_land_statuses_raw([])
		return
	bind_land_statuses_raw(land_state.statuses)


func bind_land_statuses_raw(raw_statuses: Array) -> void:
	if arena_view != null:
		arena_view.set_land_statuses(team, land_index, raw_statuses)
	if _land_status_bar == null:
		return
	for ch in _land_status_bar.get_children():
		ch.queue_free()
	_idle_land_style = null
	if raw_statuses.is_empty():
		_land_status_bar.visible = false
		if _land_vfx != null:
			_land_vfx.set_statuses([])
		if not _is_highlighted:
			_apply_idle_or_transparent_style()
		return

	var primary_col := Color(0, 0, 0, 0)
	var has_any := false
	var vfx_codes: Array[String] = []
	for item in raw_statuses:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var st_type := str(d.get("type", "")).to_upper()
		if not LandState.is_valid_status(st_type):
			continue
		has_any = true
		vfx_codes.append(st_type)
		var turns := int(d.get("turns", 1))
		var val := int(d.get("value", 0))
		var stat_name := str(d.get("stat", "ATK")).to_upper()
		var col := LandState.get_color(st_type)
		if primary_col.a <= 0.01 or st_type == LandState.LAND_SEAL:
			primary_col = col
		var tip := ""
		match st_type:
			LandState.LAND_SEAL:
				tip = "PHONG ẤN (%d lượt)" % turns
			LandState.LAND_HAZARD:
				tip = "ĐỘC %d/lượt (%d lượt)" % [val, turns]
			LandState.LAND_BLESSING:
				tip = "+%d %s (%d lượt)" % [val, "THỦ" if stat_name == "DEF" else "CÔNG", turns]
			_:
				if StatusRegistry.is_elemental(st_type):
					if st_type == StatusRegistry.CHILL:
						tip = "%s -%d ATK (%d lượt)" % [StatusRegistry.get_label(st_type), val, turns]
					elif val > 0:
						tip = "%s %d/lượt (%d lượt)" % [StatusRegistry.get_label(st_type), val, turns]
					else:
						tip = "%s (%d lượt)" % [StatusRegistry.get_label(st_type), turns]
				else:
					tip = "%s (%d lượt)" % [st_type, turns]
		var count_txt := "%d" % turns if turns > 0 else ""
		_land_status_bar.add_child(_make_land_badge_pill(st_type, count_txt, col, tip))

	_land_status_bar.visible = has_any
	if _land_vfx != null:
		_land_vfx.set_statuses(vfx_codes)
	if has_any:
		_idle_land_style = _get_or_build_border_style(primary_col, 2, Color(primary_col.r, primary_col.g, primary_col.b, 0.13))
	if not _is_highlighted:
		_apply_idle_or_transparent_style()


func _make_land_badge_pill(st_type: String, txt: String, col: Color, tip: String = "") -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not tip.is_empty():
		pill.tooltip_text = tip
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.16, 0.88)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(col.r, col.g, col.b, 0.92)
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.content_margin_left = 2
	sb.content_margin_right = 3
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pill.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 2)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(hb)

	var tex := StatusVfxLayerScript.get_icon_texture(st_type)
	if tex != null:
		var ico := TextureRect.new()
		ico.texture = tex
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.custom_minimum_size = Vector2(8, 8)
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ico)

	if not txt.is_empty() or tex == null:
		var lbl := Label.new()
		lbl.text = txt if tex != null else ("%s %s" % [LandState.get_label(st_type), txt]).strip_edges()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", Color(col.r, col.g, col.b).lightened(0.22))
		hb.add_child(lbl)
	return pill


func update_action_buttons(
	can_recall: bool,
	can_skill: bool,
	skill_reason: String,
	can_attack: bool
) -> void:
	if team != GameState.TEAM_PLAYER or _action_bar == null:
		return
	var has_alive := creature_node != null and creature_node.creature != null and creature_node.creature.is_alive()
	_action_bar.visible = has_alive
	if not has_alive:
		is_skill_ready = false
		if _skill_btn_fx != null:
			_skill_btn_fx.set_active(false)
		return

	is_skill_ready = can_skill
	creature_node.set_skill_ready(can_skill)

	_recall_btn.visible = can_recall
	_skill_btn.disabled = not can_skill
	_skill_btn.tooltip_text = "%s: %s" % [
		creature_node.creature.def.skill_name,
		creature_node.creature.def.skill_description if can_skill else skill_reason,
	]
	_apply_skill_button_visual(can_skill, creature_node.creature)
	_attack_btn.disabled = not can_attack
	_center_action_bar()


func _apply_skill_button_visual(ready: bool, inst: CreatureInstance) -> void:
	if _skill_btn == null:
		return
	if _skill_btn_fx != null:
		_skill_btn_fx.set_active(ready)

	if ready:
		_skill_btn.text = "✦ Kĩ năng"
		if _last_skill_ready_visual != 1:
			_last_skill_ready_visual = 1
			CartoonUITheme.style_small_button(_skill_btn, "sun")
			_skill_btn.add_theme_color_override("font_outline_color", Color(1.0, 0.96, 0.80, 0.7))
			_skill_btn.add_theme_constant_override("outline_size", 1)
	else:
		if inst != null and inst.skill_cooldown_left > 0:
			_skill_btn.text = "Hồi (%dL)" % inst.skill_cooldown_left
		elif inst != null and inst.skill_used_this_turn:
			_skill_btn.text = "Đã dùng"
		else:
			_skill_btn.text = "Kĩ năng"
		if _last_skill_ready_visual != 0:
			_last_skill_ready_visual = 0
			CartoonUITheme.style_small_button(_skill_btn, "paper")
			_skill_btn.remove_theme_color_override("font_outline_color")
			_skill_btn.remove_theme_constant_override("outline_size")


static func _ensure_skill_styles() -> void:
	if _cached_skill_norm != null:
		return
	var st_norm := StyleBoxFlat.new()
	st_norm.bg_color = Color(0.76, 0.46, 0.08, 0.98)
	st_norm.border_width_left = 2
	st_norm.border_width_top = 2
	st_norm.border_width_right = 2
	st_norm.border_width_bottom = 2
	st_norm.border_color = Color(1.0, 0.92, 0.36)
	st_norm.corner_radius_top_left = 6
	st_norm.corner_radius_top_right = 6
	st_norm.corner_radius_bottom_left = 6
	st_norm.corner_radius_bottom_right = 6

	var st_hover := st_norm.duplicate() as StyleBoxFlat
	st_hover.bg_color = Color(0.90, 0.58, 0.12, 1.0)
	st_hover.border_color = Color(1.0, 0.98, 0.68)

	var st_press := st_norm.duplicate() as StyleBoxFlat
	st_press.bg_color = Color(0.62, 0.36, 0.06, 1.0)

	_cached_skill_norm = st_norm
	_cached_skill_hover = st_hover
	_cached_skill_press = st_press


func set_map_slot_style(style_code: String) -> void:
	if style_code.is_empty() or style_code == "none":
		_map_slot_style = null
	else:
		_map_slot_style = BattlefieldMapRenderer.build_slot_style(style_code, team == GameState.TEAM_PLAYER)
	if _bg_panel != null and not _is_highlighted:
		_apply_idle_or_transparent_style()


func set_land_highlight(active: bool, color: Color = Color(0.32, 0.92, 0.50)) -> void:
	_is_highlighted = active
	if arena_view != null:
		arena_view.set_land_highlight(team, land_index, active, color)
	if is_3d_overlay_mode:
		_set_transparent_style()
		return
	if active:
		# Chỉ hiển thị khung ô đặt thẻ khi người chơi đang chọn / kéo thả thẻ bài xuống sân
		if _map_slot_style != null:
			_bg_panel.add_theme_stylebox_override("panel", _map_slot_style)
		else:
			_set_border_style(color, 2, Color(color.r, color.g, color.b, 0.16))
	else:
		_apply_idle_or_transparent_style()


func _apply_idle_or_transparent_style() -> void:
	if _bg_panel == null:
		return
	if is_3d_overlay_mode:
		_set_transparent_style()
		return
	if _idle_land_style != null:
		_bg_panel.add_theme_stylebox_override("panel", _idle_land_style)
	else:
		_set_transparent_style()


func _set_transparent_style() -> void:
	if _cached_transparent_style == null:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0)
		st.border_width_left = 0
		st.border_width_top = 0
		st.border_width_right = 0
		st.border_width_bottom = 0
		_cached_transparent_style = st
	_bg_panel.add_theme_stylebox_override("panel", _cached_transparent_style)


func _get_or_build_border_style(col: Color, width: int = 2, fill_col: Color = Color(0.10, 0.14, 0.22, 0.18)) -> StyleBoxFlat:
	var key := "%s|%d|%s" % [col.to_html(), width, fill_col.to_html()]
	if not _cached_border_styles.has(key):
		var st := StyleBoxFlat.new()
		st.bg_color = fill_col
		st.border_width_left = width
		st.border_width_top = width
		st.border_width_right = width
		st.border_width_bottom = width
		st.border_color = Color(col.r, col.g, col.b, 0.72)
		st.corner_radius_top_left = 10
		st.corner_radius_top_right = 10
		st.corner_radius_bottom_left = 10
		st.corner_radius_bottom_right = 10
		_cached_border_styles[key] = st
	return _cached_border_styles[key] as StyleBoxFlat


func _set_border_style(col: Color, width: int = 2, fill_col: Color = Color(0.10, 0.14, 0.22, 0.18)) -> void:
	_bg_panel.add_theme_stylebox_override("panel", _get_or_build_border_style(col, width, fill_col))


func play_summon_drop_anim() -> void:
	if not is_instance_valid(creature_node) or not is_inside_tree():
		return
	await creature_node.play_summon_anim()


func _on_mouse_exited() -> void:
	set_drag_hover(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		set_drag_hover(false)


func set_drag_hover(active: bool) -> void:
	if _drag_hovering == active:
		return
	_drag_hovering = active
	if arena_view != null:
		arena_view.set_land_hover(team, land_index, active)
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.04, 1.04) if active else Vector2.ONE, 0.08).set_ease(Tween.EASE_OUT)


func _has_point(point: Vector2) -> bool:
	if is_3d_overlay_mode and hit_polygon_local.size() >= 3:
		if Geometry2D.is_point_in_polygon(point, hit_polygon_local):
			return true
		if is_instance_valid(creature_node):
			var compact := Rect2(Vector2(size.x * 0.14, size.y * 0.16), Vector2(size.x * 0.72, size.y * 0.84))
			return compact.has_point(point)
		return false
	return Rect2(Vector2.ZERO, size).has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		land_clicked.emit(land_index, team)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if team != GameState.TEAM_PLAYER:
		return false
	var ok: bool = data is Dictionary and data.get("type", "") == "card_play" and str(data.get("card_type", "")) == "CREATURE"
	if ok:
		set_drag_hover(true)
	return ok


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	set_drag_hover(false)
	if data is Dictionary and data.get("type", "") == "card_play":
		creature_card_dropped.emit(int(data.get("hand_index", -1)), land_index)


class _SkillButtonGlow extends Control:
	var _active: bool = false
	var _time: float = 0.0

	func set_active(p_active: bool) -> void:
		_active = p_active
		visible = p_active
		set_process(p_active)
		if p_active:
			queue_redraw()

	func _process(delta: float) -> void:
		if not _active:
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var pulse := 0.5 + 0.5 * sin(_time * 6.0)
		var rect := Rect2(Vector2(-2.0, -2.0), size + Vector2(4.0, 4.0))
		draw_rect(rect, Color(1.0, 0.90, 0.28, 0.30 + pulse * 0.45), false, 2.2)

		# Vệt sáng quét ngang nhẹ qua nút Kĩ năng
		var sweep := fposmod(_time * 0.95, 1.4)
		if sweep <= 1.0:
			var sx := lerpf(4.0, size.x - 12.0, sweep)
			draw_rect(Rect2(sx, 2.0, 10.0, size.y - 4.0), Color(1.0, 1.0, 0.85, 0.24 * sin(sweep * PI)), true)
