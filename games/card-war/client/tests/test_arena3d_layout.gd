extends SceneTree

## Kiểm thử tự động (Headless) cho Phase 2: Arena3DView, Bounded Orbit Camera (spring-back + zoom persist),
## Auto-Framing đa tỷ lệ màn hình desktop, Z-index độ sâu, hitbox hình thang và độc lập 2D/3D.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[LỖI] %s" % msg)


func _run() -> void:
	print("=== Kiểm thử Arena 3D Layout, Camera & Contract ===")

	# 1. Kiểm tra BattlefieldMapDef có cả map_candy_2d (2D) và map_candy_3d (3D) độc lập, serialize đúng
	var defaults := BattlefieldMapDef.create_default_maps()
	var m_2d: BattlefieldMapDef = null
	var m_3d: BattlefieldMapDef = null
	for m in defaults:
		if m.code == "map_candy_2d":
			m_2d = m
		elif m.code == "map_candy_3d":
			m_3d = m
	_assert_true(m_2d != null and not m_2d.is_3d(), "map_candy_2d tồn tại và ở chế độ 2D độc lập")
	_assert_true(m_3d != null and m_3d.is_3d(), "map_candy_3d tồn tại và ở chế độ 3D độc lập")
	if m_3d != null:
		var roundtrip := BattlefieldMapDef.from_dict(m_3d.to_dict())
		_assert_true(roundtrip.is_3d(), "map_candy_3d giữ nguyên renderMode=3D sau to_dict/from_dict")
		_assert_true(roundtrip.get_arena3d_scene_path() == m_3d.get_arena3d_scene_path(), "arena3d.scenePath được bảo toàn sau to_dict/from_dict")

	# 2. Kiểm tra Arena3DView + Greybox trên các độ phân giải desktop (16:9, 21:9, 16:10)
	var view := Arena3DView.new()
	view.size = Vector2(1280, 720)
	root.add_child(view)
	view.setup(m_3d)
	await process_frame
	await process_frame
	_assert_true(view.is_3d_mode(), "Arena3DView khởi tạo thành công chế độ 3D")

	for vp in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1080), Vector2(1280, 800)]:
		view.size = vp
		view.set_safe_area(64.0, 136.0)
		view.refresh_layout()
		await process_frame
		var all_ok := true
		for i in range(5):
			var er := view.get_slot_screen_rect(GameState.TEAM_ENEMY, i)
			var pr := view.get_slot_screen_rect(GameState.TEAM_PLAYER, i)
			var ez := view.get_slot_z_index(GameState.TEAM_ENEMY, i)
			var pz := view.get_slot_z_index(GameState.TEAM_PLAYER, i)
			var es := view.get_depth_scale(GameState.TEAM_ENEMY, i)
			var ps := view.get_depth_scale(GameState.TEAM_PLAYER, i)
			var epoly := view.get_slot_hit_polygon(GameState.TEAM_ENEMY, i)
			if er.size.x < 40.0 or pr.size.x < 40.0:
				all_ok = false
			if not (er.position.y < pr.position.y):
				all_ok = false
			if not (pz > ez):
				all_ok = false
			if not (es < ps):
				all_ok = false
			if epoly.size() != 4:
				all_ok = false
		_assert_true(all_ok, "10 ô 3D hợp lệ (Enemy trên Player, Z-index Player > Enemy, scale xa < gần, hitbox 4 góc) tại %dx%d" % [int(vp.x), int(vp.y)])

	# 3. Kiểm tra Bounded Orbit Camera: giới hạn góc xoay, tự trượt về mặc định khi thả tay, giữ nguyên Zoom
	var scene: Arena3DSceneBase = view._arena_scene
	_assert_true(scene != null, "Arena3DSceneBase đã nạp")
	if scene != null:
		scene.begin_orbit_drag()
		scene.orbit_drag(Vector2(-9999.0, 9999.0))
		_assert_true(scene._yaw_deg <= Arena3DSceneBase.MAX_YAW_DEG + 0.01 and scene._yaw_deg >= Arena3DSceneBase.MIN_YAW_DEG - 0.01, "Yaw bị kẹp trong giới hạn an toàn ±38°")
		_assert_true(scene._pitch_deg <= Arena3DSceneBase.MAX_PITCH_DEG + 0.01 and scene._pitch_deg >= Arena3DSceneBase.MIN_PITCH_DEG - 0.01, "Pitch bị kẹp trong giới hạn an toàn 28°..62°")
		scene.adjust_zoom(-0.20)
		var target_z := scene._target_zoom
		scene.end_orbit_drag()
		# Mô phỏng ~1.2 giây để spring-back hoàn tất
		for _f in range(72):
			scene._process(1.0 / 60.0)
		_assert_true(absf(scene._yaw_deg - Arena3DSceneBase.DEFAULT_YAW_DEG) < 0.2, "Thả tay xoay -> Yaw tự trượt về mặc định 0°")
		_assert_true(absf(scene._pitch_deg - Arena3DSceneBase.DEFAULT_PITCH_DEG) < 0.2, "Thả tay xoay -> Pitch tự trượt về mặc định 42°")
		_assert_true(absf(scene._zoom - target_z) < 0.02, "Zoom được giữ nguyên sau khi thả tay xoay (không tự zoom về mặc định)")
		scene.reset_camera()
		for _f in range(72):
			scene._process(1.0 / 60.0)
		_assert_true(absf(scene._zoom - Arena3DSceneBase.DEFAULT_ZOOM) < 0.02, "Reset Camera đưa Zoom về lại mặc định 100%")

	view.queue_free()
	await process_frame

	# 4. Kiểm tra BattleScene khởi chạy trọn vẹn với map_candy_3d
	var sess := GameSession.get_or_create()
	sess.catalog.active_map_code = "map_candy_3d"
	var bs_packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	var bs := bs_packed.instantiate()
	root.add_child(bs)
	await process_frame
	await process_frame
	_assert_true(bs._arena_view is Arena3DView and bs._arena_view.is_3d_mode(), "BattleScene tự nạp Arena3DView khi chọn map_candy_3d")
	bs.queue_free()
	await process_frame

	print("=== Kết quả Arena 3D Test: %d đạt, %d lỗi ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
