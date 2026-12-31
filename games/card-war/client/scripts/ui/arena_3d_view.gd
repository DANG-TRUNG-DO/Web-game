class_name Arena3DView
extends ArenaView

## Cài đặt ArenaView cho Battle Map 3D.
## Vẽ thế giới 3D trong SubViewport phía sau, chiếu 10 LandAnchor 3D sang tọa độ 2D màn hình
## (căn chân Foot-Pivot khớp tâm bệ 3D), tính đa giác hitbox hình thang cho LandSlot,
## quản lý Camera Bounded Orbit (chuột phải kéo xoay & tự trượt về mặc định, cuộn chuột giữ Zoom + nút Reset).

## Chỉ bật các mẫu 3D chưa phát hành trên sân thử nghiệm.
var enable_pilot_creatures := false
## Cho phép camera bay/di chuyển tự do trên toàn bộ bản đồ (Phòng Tập 3D).
var free_camera_enabled := false

var _vp_container: SubViewportContainer = null
var _vp_display: TextureRect = null
var _viewport: SubViewport = null
var _arena_scene: Arena3DSceneBase = null
var _pack_loader: Arena3DPackLoader = null
var _loading_lbl: Label = null
var _back_layer: Control = null
var _front_layer: Control = null

var _cam_hud: PanelContainer = null
var _zoom_lbl: Label = null
var _quality_btn: Button = null
var _reset_btn: Button = null

var _is_rmb_dragging: bool = false
var _is_mmb_dragging: bool = false
var _last_vp_size: Vector2 = Vector2.ZERO
var _last_render_size: Vector2i = Vector2i.ZERO
var _low_fps_accum: float = 0.0
var _cached_rects: Dictionary = {}
var _cached_polys: Dictionary = {}
var _cached_scales: Dictionary = {}
var _cached_z: Dictionary = {}
var _needs_reproject: bool = true


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Tách SubViewport khỏi giới hạn logical size (1280x720) của canvas_items để render đúng độ phân giải vật lý (tới 4K 3840x2160)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 720)
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	_viewport.texture_mipmap_bias = -0.65
	_viewport.scaling_3d_scale = 1.0
	add_child(_viewport)

	_vp_display = TextureRect.new()
	_vp_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vp_display.stretch_mode = TextureRect.STRETCH_SCALE
	_vp_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vp_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp_display.texture = _viewport.get_texture()
	add_child(_vp_display)

	_back_layer = Control.new()
	_back_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back_layer)

	_front_layer = Control.new()
	_front_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_front_layer)

	_build_camera_hud()


func _build_camera_hud() -> void:
	_cam_hud = PanelContainer.new()
	_cam_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_cam_hud.offset_left = -352
	_cam_hud.offset_right = -12
	_cam_hud.offset_top = -42
	_cam_hud.offset_bottom = -10
	_cam_hud.z_index = 40
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.08, 0.16, 0.74)
	st.border_color = Color(1.0, 0.86, 0.56, 0.70)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 10
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	_cam_hud.add_theme_stylebox_override("panel", st)
	_front_layer.add_child(_cam_hud)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_cam_hud.add_child(row)

	_zoom_lbl = Label.new()
	_zoom_lbl.text = "Zoom: 100% (mặc định)"
	_zoom_lbl.add_theme_font_size_override("font_size", 11)
	_zoom_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_zoom_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_zoom_lbl)

	_quality_btn = Button.new()
	_quality_btn.text = "3D: Cao (4K)"
	_quality_btn.tooltip_text = "Đổi chất lượng đồ họa 3D (Cao 4K / Vừa 2K / Thấp 720p)"
	_quality_btn.custom_minimum_size = Vector2(88, 22)
	_quality_btn.add_theme_font_size_override("font_size", 10)
	_quality_btn.pressed.connect(_cycle_quality_tier)
	row.add_child(_quality_btn)

	_reset_btn = Button.new()
	_reset_btn.text = "Reset (R)"
	_reset_btn.tooltip_text = "Chuột phải kéo để xoay | Cuộn chuột để Zoom | Phím R để đưa về 100%"
	_reset_btn.custom_minimum_size = Vector2(64, 22)
	_reset_btn.add_theme_font_size_override("font_size", 10)
	_reset_btn.pressed.connect(reset_camera)
	row.add_child(_reset_btn)


func setup(p_map_def: BattlefieldMapDef) -> void:
	super.setup(p_map_def)
	var scene_path := map_def.get_arena3d_scene_path() if map_def != null else ""
	var pack_url := str(map_def.arena3d.get("packUrl", "")) if (map_def != null and map_def.arena3d is Dictionary) else ""
	if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		_load_arena_scene(scene_path)
		return
	# Nạp trước Greybox để người chơi không bị màn hình đen, đồng thời tải lười gói 3D trên nền
	_load_arena_scene("res://arena3d/greybox/greybox_arena.tscn")
	if not pack_url.is_empty():
		_show_loading_banner(true)
		if _pack_loader == null:
			_pack_loader = Arena3DPackLoader.new()
			_pack_loader.pack_ready.connect(_on_pack_ready)
			add_child(_pack_loader)
		_pack_loader.ensure_scene_available(scene_path, pack_url)


func _on_pack_ready(scene_path: String, ok: bool) -> void:
	_show_loading_banner(false)
	if ok and ResourceLoader.exists(scene_path):
		var previous := _arena_scene
		_load_arena_scene(scene_path)
		if previous != null and _arena_scene != null:
			for team in [GameState.TEAM_PLAYER, GameState.TEAM_ENEMY]:
				for i in range(GameState.LAND_COUNT):
					var pad := _arena_scene.get_pad(team, i)
					if pad != null:
						pad.inherit_creature_3d(previous.get_pad(team, i))
		_last_vp_size = Vector2.ZERO
		refresh_layout()
		slot_layout_changed.emit()


func _show_loading_banner(show_it: bool) -> void:
	if _loading_lbl == null:
		_loading_lbl = Label.new()
		_loading_lbl.text = "Đang tải gói bản đồ 3D..."
		_loading_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_loading_lbl.offset_left = -220
		_loading_lbl.offset_right = -16
		_loading_lbl.offset_top = 66
		_loading_lbl.offset_bottom = 90
		_loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_loading_lbl.add_theme_font_size_override("font_size", 12)
		_loading_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
		_loading_lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.14))
		_loading_lbl.add_theme_constant_override("outline_size", 3)
		_front_layer.add_child(_loading_lbl)
	_loading_lbl.visible = show_it


func _load_arena_scene(target_path: String = "") -> void:
	if _arena_scene != null:
		_arena_scene.queue_free()
		_arena_scene = null
	var scene_path := target_path if not target_path.is_empty() else (map_def.get_arena3d_scene_path() if map_def != null else "")
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		scene_path = "res://arena3d/greybox/greybox_arena.tscn"
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("[Arena3DView] Không nạp được scene 3D: %s" % scene_path)
		return
	var inst := packed.instantiate()
	if inst is Arena3DSceneBase:
		_arena_scene = inst as Arena3DSceneBase
	else:
		push_warning("[Arena3DView] Scene 3D không kế thừa Arena3DSceneBase: %s" % scene_path)
		inst.queue_free()
		return
	_viewport.add_child(_arena_scene)
	_arena_scene.free_camera_enabled = free_camera_enabled
	_arena_scene.camera_changed.connect(_on_camera_changed)
	_arena_scene.apply_quality_tier(quality_tier)
	_needs_reproject = true


func is_3d_mode() -> bool:
	return _arena_scene != null


func get_back_layer() -> Control:
	return _back_layer


func get_front_layer() -> Control:
	return _front_layer


func set_quality(tier: int) -> void:
	super.set_quality(tier)
	if _viewport != null:
		match quality_tier:
			QUALITY_LOW:
				_viewport.msaa_3d = Viewport.MSAA_DISABLED
				_viewport.texture_mipmap_bias = 0.0
			QUALITY_MEDIUM:
				_viewport.msaa_3d = Viewport.MSAA_2X
				_viewport.texture_mipmap_bias = -0.35
			_:
				_viewport.msaa_3d = Viewport.MSAA_4X
				_viewport.texture_mipmap_bias = -0.65
	_sync_viewport_resolution()
	if _arena_scene != null:
		_arena_scene.apply_quality_tier(quality_tier)
	if _quality_btn != null:
		match quality_tier:
			QUALITY_LOW:
				_quality_btn.text = "3D: Thấp"
			QUALITY_MEDIUM:
				_quality_btn.text = "3D: Vừa"
			_:
				_quality_btn.text = "3D: Cao (4K)"
	_needs_reproject = true


func _compute_target_render_size() -> Vector2i:
	if size.x <= 4.0 or size.y <= 4.0:
		return Vector2i(1280, 720)
	var physical := Vector2(size.x, size.y)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var win_px := DisplayServer.window_get_size()
		if win_px.x > 16 and win_px.y > 16:
			physical = Vector2(float(win_px.x), float(win_px.y))
	var max_w := 3840.0
	var scale_mult := 1.0
	match quality_tier:
		QUALITY_LOW:
			max_w = 1280.0
			scale_mult = 0.65
		QUALITY_MEDIUM:
			max_w = 2560.0
			scale_mult = 1.0
		_:
			# 3D: Cao -> giữ trọn độ phân giải vật lý lên tới 4K (3840x2160); nếu cửa sổ nhỏ hơn 2K thì supersample 1.5x cho cực nét
			max_w = 3840.0
			scale_mult = 1.5 if physical.x < 2200.0 else 1.0
	var tw := physical.x * scale_mult
	var th := physical.y * scale_mult
	if tw > max_w:
		var ratio := max_w / tw
		tw = max_w
		th *= ratio
	return Vector2i(maxi(64, int(round(tw))), maxi(64, int(round(th))))


func _sync_viewport_resolution() -> bool:
	if _viewport == null or size.x <= 4.0 or size.y <= 4.0:
		return false
	var target := _compute_target_render_size()
	if target != _last_render_size:
		_last_render_size = target
		_viewport.size = target
		_viewport.scaling_3d_scale = 1.0
		return true
	return false


func _cycle_quality_tier() -> void:
	var next_tier := (quality_tier + 2) % 3 # Cao -> Vừa -> Thấp -> Cao
	set_quality(next_tier)


func refresh_layout() -> void:
	if _arena_scene == null or size.x <= 4.0 or size.y <= 4.0:
		return
	var res_changed := _sync_viewport_resolution()
	if res_changed or not _last_vp_size.is_equal_approx(size):
		_last_vp_size = size
		var vp_sz := Vector2(float(_viewport.size.x), float(_viewport.size.y))
		var scale_y := vp_sz.y / maxf(1.0, size.y)
		_arena_scene.auto_frame_for_viewport(vp_sz, safe_top_px * scale_y, (safe_bottom_px + 28.0) * scale_y)
	_reproject_all_slots()


func _on_camera_changed() -> void:
	_needs_reproject = true
	_update_zoom_hud()


func _is_text_input_focused() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var owner := vp.gui_get_focus_owner()
	return owner is LineEdit or owner is TextEdit


func _process(delta: float) -> void:
	if _arena_scene != null and free_camera_enabled and is_visible_in_tree() and not _is_text_input_focused():
		var move := Vector3.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move.z += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move.z -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move.x += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move.x -= 1.0
		if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE):
			move.y += 1.0
		if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_CTRL):
			move.y -= 1.0
		if move.length_squared() > 0.001:
			var speed := 14.0 * (2.4 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
			_arena_scene.pan_free_camera(move.normalized() * speed * delta)
	if _arena_scene != null and size.x > 4.0 and size.y > 4.0:
		if _sync_viewport_resolution():
			_needs_reproject = true
		if _needs_reproject:
			_reproject_all_slots()
			slot_layout_changed.emit()
	# Tự động hạ 1 mức chất lượng nếu FPS thực tế xuống dưới 22 liên tục trong 4 giây
	if _arena_scene != null and quality_tier > QUALITY_LOW and not DisplayServer.get_name().to_lower().contains("headless"):
		var fps := Engine.get_frames_per_second()
		if fps > 1.0 and fps < 22.0:
			_low_fps_accum += delta
			if _low_fps_accum >= 4.0:
				_low_fps_accum = 0.0
				set_quality(quality_tier - 1)
		else:
			_low_fps_accum = maxf(0.0, _low_fps_accum - delta * 0.5)


func _input(event: InputEvent) -> void:
	if _arena_scene == null or not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_is_rmb_dragging = true
				_arena_scene.begin_orbit_drag()
			else:
				if _is_rmb_dragging:
					_is_rmb_dragging = false
					_arena_scene.end_orbit_drag()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and free_camera_enabled:
			_is_mmb_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_arena_scene.adjust_zoom(-0.06)
			_update_zoom_hud()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_arena_scene.adjust_zoom(0.06)
			_update_zoom_hud()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_mmb_dragging and free_camera_enabled:
			_arena_scene.pan_drag(mm.relative)
		elif _is_rmb_dragging:
			if free_camera_enabled and Input.is_key_pressed(KEY_SHIFT):
				_arena_scene.pan_drag(mm.relative)
			else:
				_arena_scene.orbit_drag(mm.relative)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_R and not _is_text_input_focused():
			reset_camera()


func set_orbit_angles_immediate(yaw_deg: float, pitch_deg: float, zoom_val: float) -> void:
	if _arena_scene != null:
		_arena_scene.set_orbit_angles_immediate(yaw_deg, pitch_deg, zoom_val)
		_reproject_all_slots()
		_update_zoom_hud()
		slot_layout_changed.emit()


func reset_camera() -> void:
	if _arena_scene != null:
		_arena_scene.reset_camera()
		_update_zoom_hud()


func get_camera_zoom_ratio() -> float:
	return _arena_scene.get_zoom_ratio() if _arena_scene != null else 1.0


func _update_zoom_hud() -> void:
	if _zoom_lbl == null:
		return
	var pct := int(round(get_camera_zoom_ratio() * 100.0))
	if abs(pct - 100) <= 2:
		_zoom_lbl.text = "Zoom: 100% (mặc định)"
	else:
		_zoom_lbl.text = "Zoom: %d%% (chuẩn 100%%)" % pct


func _reproject_all_slots() -> void:
	_needs_reproject = false
	_cached_rects.clear()
	_cached_polys.clear()
	_cached_scales.clear()
	_cached_z.clear()
	if _arena_scene == null:
		return
	var cam := _arena_scene.get_camera()
	if cam == null:
		return
	var vp_to_ui := Vector2(
		size.x / maxf(1.0, float(_viewport.size.x)),
		size.y / maxf(1.0, float(_viewport.size.y))
	)

	# Tính khoảng cách tới camera để sort Z-index động (hàng gần luôn vẽ đè hàng xa)
	var depth_entries: Array[Dictionary] = []
	var player_ref_h := 1.0

	for team in [GameState.TEAM_PLAYER, GameState.TEAM_ENEMY]:
		for i in range(GameState.LAND_COUNT):
			var key := "%s_%d" % [team, i]
			var anchor := _arena_scene.get_anchor(team, i)
			if anchor == null:
				continue
			if cam.is_position_behind(anchor.global_position):
				_cached_rects[key] = Rect2(Vector2(-2000.0, -2000.0), Vector2(1.0, 1.0))
				_cached_polys[key] = PackedVector2Array()
				_cached_scales[key] = 0.01
				continue
			var foot_vp := cam.unproject_position(anchor.global_position) * vp_to_ui
			var head_vp := cam.unproject_position(anchor.global_position + Vector3.UP * _arena_scene.creature_ref_height) * vp_to_ui
			var creature_h := clampf(foot_vp.y - head_vp.y, 44.0, size.y * 0.42)
			if team == GameState.TEAM_PLAYER and i == 2:
				player_ref_h = maxf(1.0, creature_h)

			# Căn chân (Foot-Pivot): trong LandSlot + CreatureNode, đáy model nằm ở (slot_h - 86) cho Player và (slot_h - 71) cho Enemy
			var foot_bottom_pad := 86.0 if team == GameState.TEAM_PLAYER else 71.0
			var slot_h := maxf(110.0, creature_h + foot_bottom_pad + 8.0)
			var slot_w := maxf(90.0, creature_h * BattlefieldMapDef.SLOT_ASPECT_W_OVER_H + 28.0)
			var slot_x := foot_vp.x - slot_w * 0.5
			var slot_y := foot_vp.y - (slot_h - foot_bottom_pad)
			var rect := Rect2(Vector2(slot_x, slot_y), Vector2(slot_w, slot_h))
			# Dành chỗ cho các móng phía trước. Giữ nguyên đỉnh slot và đa giác thả bài.
			var pad := _arena_scene.get_pad(team, i)
			var host := pad.get_creature_3d_host() if pad != null else null
			if host != null and host.get_footprint_radius() > 0.0:
				var toward_camera := cam.global_position - host.global_position
				toward_camera.y = 0.0
				var edge := host.global_position + toward_camera.normalized() * host.get_footprint_radius()
				var sole_y := cam.unproject_position(edge).y * vp_to_ui.y
				rect.size.y += maxf(0.0, sole_y - foot_vp.y)
			_cached_rects[key] = rect
			_cached_scales[key] = creature_h

			# Chiếu toàn bộ đường bao, kể cả các cạnh cong giữa hai làn.
			var poly := PackedVector2Array()
			if pad != null:
				for corner in pad.get_world_corners():
					var cp := cam.unproject_position(corner) * vp_to_ui - rect.position
					poly.append(cp)
			_cached_polys[key] = poly

			var dist_sq := cam.global_position.distance_squared_to(anchor.global_position)
			depth_entries.append({"key": key, "dist_sq": dist_sq})

	# Chuẩn hóa depth_scale (1.0 tại hàng Player giữa)
	for key in _cached_scales.keys():
		_cached_scales[key] = float(_cached_scales[key]) / maxf(1.0, player_ref_h)

	# Xa nhất -> z_index thấp (1), gần nhất -> z_index cao (10)
	depth_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist_sq"]) > float(b["dist_sq"])
	)
	for rank in range(depth_entries.size()):
		_cached_z[str(depth_entries[rank]["key"])] = rank + 1


func get_slot_screen_rect(team: String, land_idx: int) -> Rect2:
	var key := "%s_%d" % [team, land_idx]
	if _cached_rects.has(key):
		return _cached_rects[key] as Rect2
	return super.get_slot_screen_rect(team, land_idx)


func get_slot_hit_polygon(team: String, land_idx: int) -> PackedVector2Array:
	var key := "%s_%d" % [team, land_idx]
	if _cached_polys.has(key):
		return _cached_polys[key] as PackedVector2Array
	return PackedVector2Array()


func get_depth_scale(team: String, land_idx: int) -> float:
	var key := "%s_%d" % [team, land_idx]
	return float(_cached_scales.get(key, 1.0))


func get_slot_z_index(team: String, land_idx: int) -> int:
	var key := "%s_%d" % [team, land_idx]
	return int(_cached_z.get(key, 0))


func set_land_highlight(team: String, land_idx: int, active: bool, color: Color = Color.WHITE) -> void:
	if _arena_scene == null:
		return
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad != null:
		pad.set_highlight(active, color)


func set_land_hover(team: String, land_idx: int, active: bool) -> void:
	if _arena_scene == null:
		return
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad != null:
		pad.set_hover(active)


func set_land_statuses(team: String, land_idx: int, statuses: Array) -> void:
	if _arena_scene == null:
		return
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad != null:
		pad.set_land_statuses(statuses)


func set_land_occupied(team: String, land_idx: int, occupied: bool) -> void:
	if _arena_scene == null:
		return
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad != null:
		pad.set_occupied(occupied)


func bind_creature_3d(team: String, land_idx: int, inst: CreatureInstance) -> bool:
	if _arena_scene == null or inst == null or inst.def == null:
		clear_creature_3d(team, land_idx)
		return false
	if not enable_pilot_creatures and inst.def.code not in Creature3DHost.RELEASED_CODES:
		clear_creature_3d(team, land_idx)
		return false
	var model_path := inst.def.resolve_model_3d_path()
	if model_path.is_empty():
		clear_creature_3d(team, land_idx)
		return false
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad == null:
		return false
	var host := pad.get_creature_3d_host()
	if host == null or host.creature_id != inst.id or host.model_path != model_path:
		_needs_reproject = true
	return pad.bind_creature_3d(inst, model_path, quality_tier >= QUALITY_MEDIUM)


func clear_creature_3d(team: String, land_idx: int) -> void:
	if _arena_scene == null:
		return
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad != null:
		var host := pad.get_creature_3d_host()
		if host != null and host.has_model():
			_needs_reproject = true
		pad.clear_creature_3d()


func play_creature_3d_anim(team: String, land_idx: int, anim_name: String, extra: Dictionary = {}) -> void:
	if _arena_scene == null:
		return
	var pad := _arena_scene.get_pad(team, land_idx)
	if pad == null:
		return
	var host := pad.get_creature_3d_host()
	if host == null or not host.has_model():
		return
	match anim_name:
		"Summon":
			host.play_summon_anim()
		"Attack":
			var opp_team := GameState.TEAM_ENEMY if team == GameState.TEAM_PLAYER else GameState.TEAM_PLAYER
			var opp_pad := _arena_scene.get_pad(opp_team, land_idx)
			var offset := (opp_pad.global_position - pad.global_position) if opp_pad != null else Vector3(0.0, 0.0, -4.0 if team == GameState.TEAM_PLAYER else 4.0)
			host.play_attack_anim(offset)
		"Skill":
			host.play_skill_anim()
		"Hit":
			host.play_hit_anim()
		"Death":
			host.play_death_anim()
		"Buff":
			var col: Color = extra.get("color", Color(0.45, 1.0, 0.60))
			host.play_buff_anim(col)


func on_battle_event(ev: Dictionary) -> void:
	if _arena_scene != null:
		_arena_scene.handle_battle_event(ev)
