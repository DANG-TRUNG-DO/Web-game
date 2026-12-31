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

	# 3. Kiểm tra Orbit Camera 360°: xoay tự do 360°, kẹp Pitch an toàn, tự trượt về mặc định khi thả tay, giữ nguyên Zoom
	var scene: Arena3DSceneBase = view._arena_scene
	_assert_true(scene != null, "Arena3DSceneBase đã nạp")
	if scene != null:
		scene.begin_orbit_drag()
		scene.orbit_drag(Vector2(-750.0, 9999.0))
		_assert_true(absf(scene._yaw_deg) > 45.0 and scene._yaw_deg <= 180.0 and scene._yaw_deg >= -180.0, "Yaw hỗ trợ xoay tự do 360° trong [-180°, 180°]")
		_assert_true(scene._pitch_deg <= Arena3DSceneBase.MAX_PITCH_DEG + 0.01 and scene._pitch_deg >= Arena3DSceneBase.MIN_PITCH_DEG - 0.01, "Pitch bị kẹp trong giới hạn an toàn")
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

	# 4. Chọn từng bản đồ qua catalog và kiểm tra BattleScene không rơi về greybox.
	var sess := GameSession.get_or_create()
	var bs_packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	for code in ["map_candy_3d", "map_gpt_candy_world_3d", "map_meadow_mill_3d", "map_non_song_gam_voc_3d", "map_noel_3d", "map_mario_world_3d", "map_moon_base_3d", "map_jurassic_3d"]:
		var entry := sess.catalog.get_map(code)
		_assert_true(entry != null and entry.is_3d(), "%s có trong danh sách bản đồ 3D" % code)
		if entry == null:
			continue
		sess.catalog.active_map_code = code
		var bs := bs_packed.instantiate()
		root.add_child(bs)
		await process_frame
		await process_frame
		var arena := bs._arena_view as Arena3DView
		_assert_true(arena != null and arena.is_3d_mode(), "BattleScene nạp Arena3DView cho %s" % code)
		if arena != null and arena.is_3d_mode():
			var map_scene := arena._arena_scene
			_assert_true(map_scene.scene_file_path == entry.get_arena3d_scene_path(), "Tải đúng scene của %s" % code)
			for team in [GameState.TEAM_ENEMY, GameState.TEAM_PLAYER]:
				for i in range(GameState.LAND_COUNT):
					var pad := map_scene.get_pad(team, i)
					var anchor := map_scene.get_anchor(team, i)
					if pad == null or anchor == null:
						_assert_true(false, "Thiếu ô %s %s %d" % [code, team, i])
						continue
					var center := pad.to_global(Vector3.UP * pad.pad_surface_y)
					_assert_true(anchor.global_position.is_equal_approx(center), "Tâm ô %s %s %d" % [code, team, i])
			if code != "map_candy_3d":
				_check_connected_lands(map_scene)
				_check_framing(arena, entry.name)
			if code == "map_moon_base_3d":
				_check_moon_base(arena, entry)
			if code == "map_jurassic_3d":
				_check_jurassic(arena, entry)
			if code == "map_mario_world_3d":
				_check_mario_world(arena, entry)
			if code == "map_noel_3d":
				_check_noel(arena, entry)
			if code == "map_non_song_gam_voc_3d":
				_check_vietnam(arena, entry)
			if code == "map_meadow_mill_3d":
				_assert_true(entry.is_builtin and not entry.is_default, "Đồi Hoa là bản đồ tùy chọn có sẵn")
				_assert_true(entry.arena3d.get("packUrl") == "/packs/arena3d_meadow_mill_v2.pck", "Gói web riêng của Đồi Hoa")
				var mill := map_scene.get_node_or_null("Props/Background/Landmark") as MeshInstance3D
				_assert_true(mill != null, "Có cối xay gió trong cảnh")
				if mill != null:
					arena.set_orbit_angles_immediate(180, 23, 1)
					_assert_true(not mill.visible, "Cối xay không che bàn khi nhìn từ sau")
					arena.set_orbit_angles_immediate(0, 23, 1)
					_assert_true(mill.visible, "Cối xay xuất hiện khi quay về góc mặc định")
		bs.queue_free()
		await process_frame

	print("=== Kết quả Arena 3D Test: %d đạt, %d lỗi ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_moon_base(arena: Arena3DView, entry: BattlefieldMapDef) -> void:
	var scene := arena._arena_scene
	_assert_true(entry.is_builtin and not entry.is_default, "Căn Cứ Mặt Trăng là sân tùy chọn")
	_assert_true(entry.arena3d.get("packUrl") == "/packs/arena3d_moon_base_v1.pck", "Gói riêng của sân Mặt Trăng")
	var base := scene.get_node_or_null("Props/Background/Observatory") as MeshInstance3D
	var rover := scene.get_node_or_null("Props/Foreground/Rover_Medium") as MeshInstance3D
	var stones := scene.get_node_or_null("Props/Foreground/Stones_High") as MeshInstance3D
	_assert_true(base != null and rover != null and stones != null, "Có đài quan sát, xe thám hiểm và đá")
	if not base or not rover or not stones:
		return
	arena.set_orbit_angles_immediate(180, 14, 1.4)
	arena.set_quality(ArenaView.QUALITY_LOW)
	_assert_true(base.visible and not rover.visible and not stones.visible, "Mức thấp giữ đài quan sát")
	arena.set_quality(ArenaView.QUALITY_MEDIUM)
	_assert_true(rover.visible and not stones.visible, "Mức vừa thêm xe thám hiểm")
	arena.set_quality(ArenaView.QUALITY_HIGH)
	arena.reset_camera()
	for _frame in 72:
		scene._process(1.0 / 60.0)
	_assert_true(stones.visible and is_equal_approx(scene._zoom, 1.0), "Khôi phục đá và zoom mặc định")


func _check_jurassic(arena: Arena3DView, entry: BattlefieldMapDef) -> void:
	_assert_true(entry.is_builtin and not entry.is_default, "Kỷ Jura là sân tùy chọn")
	_assert_true(entry.arena3d.get("packUrl") == "/packs/arena3d_jurassic_v1.pck", "Gói web riêng của Kỷ Jura")
	var scene := arena._arena_scene
	var volcano := scene.get_node_or_null("Props/Background/Summit") as MeshInstance3D
	var flock := scene.get_node_or_null("Props/Background/Flock") as MeshInstance3D
	var lilies := scene.get_node_or_null("Props/Midground/Lilies") as MeshInstance3D
	var companion := scene.get_node_or_null("Props/Foreground/Companion/Yoshi") as MeshInstance3D
	_assert_true(volcano != null and flock != null and lilies != null and companion != null, "Đủ cảnh quan Kỷ Jura")
	if not volcano or not flock or not lilies or not companion:
		return
	arena.set_quality(ArenaView.QUALITY_LOW)
	_assert_true(volcano.visible and companion.visible and not flock.visible and not lilies.visible, "Giữ núi lửa và Yoshi ở mức thấp")
	arena.set_quality(ArenaView.QUALITY_MEDIUM)
	_assert_true(flock.visible and not lilies.visible, "Thằn lằn bay xuất hiện ở mức vừa")
	arena.set_quality(ArenaView.QUALITY_HIGH)
	var start := flock.position
	scene._process(0.25)
	_assert_true(lilies.visible and not flock.position.is_equal_approx(start), "Khôi phục chi tiết và chuyển động Kỷ Jura")


func _check_mario_world(arena: Arena3DView, entry: BattlefieldMapDef) -> void:
	_assert_true(entry.is_builtin and not entry.is_default, "Super Mario 3D World là sân tùy chọn")
	_assert_true(entry.arena3d.get("packUrl") == "/packs/arena3d_mario_world_v1.pck", "Gói riêng của Super Mario 3D World")
	var scene := arena._arena_scene
	var castle := scene.get_node_or_null("Props/Background/Castle") as MeshInstance3D
	var flag := scene.get_node_or_null("Props/Foreground/Goal") as MeshInstance3D
	var flowers := scene.get_node_or_null("Props/Foreground/Blossoms") as MeshInstance3D
	_assert_true(castle != null and flag != null and flowers != null, "Có lâu đài, cờ và hoa")
	if not castle or not flag or not flowers:
		return
	arena.set_orbit_angles_immediate(-90, 14, 1.4)
	_assert_true(not flag.visible, "Cột cờ không chắn hàng quân khi nhìn ngang")
	arena.set_quality(ArenaView.QUALITY_LOW)
	arena.set_orbit_angles_immediate(0, 23, 0.68)
	_assert_true(castle.visible and flag.visible and not flowers.visible, "Giữ lâu đài và cờ ở mức thấp")
	arena.set_quality(ArenaView.QUALITY_HIGH)
	arena.reset_camera()
	for _frame in 72:
		scene._process(1.0 / 60.0)
	_assert_true(flowers.visible and is_equal_approx(scene._zoom, 1.0), "Khôi phục chi tiết và zoom 100%")


func _check_noel(arena: Arena3DView, entry: BattlefieldMapDef) -> void:
	_assert_true(entry.is_builtin and not entry.is_default, "Làng Đêm Noel là bản đồ tùy chọn")
	_assert_true(entry.arena3d.get("packUrl") == "/packs/arena3d_noel_v1.pck", "Gói web riêng của Làng Đêm Noel")
	var scene := arena._arena_scene
	var tree := scene.get_node_or_null("Props/Background/Tree") as MeshInstance3D
	var lights := scene.get_node_or_null("Props/Background/FxTree") as MeshInstance3D
	var trim := scene.get_node_or_null("Props/Background/Tree_High") as MeshInstance3D
	_assert_true(tree != null and lights != null and trim != null, "Có cây thông, đèn và châu Noel")
	if not tree or not lights or not trim:
		return
	arena.set_orbit_angles_immediate(180, 14, 1.4)
	arena.set_quality(ArenaView.QUALITY_LOW)
	_assert_true(not tree.visible and not lights.visible, "Cây thông và đèn không che bàn khi xoay ra sau")
	arena.set_orbit_angles_immediate(0, 23, 0.68)
	_assert_true(tree.visible and lights.visible and not trim.visible, "Giữ cây và đèn ở chất lượng thấp")
	arena.set_quality(ArenaView.QUALITY_HIGH)
	arena.reset_camera()
	for _frame in 72:
		scene._process(1.0 / 60.0)
	_assert_true(trim.visible and is_equal_approx(scene._zoom, 1.0), "Khôi phục trang trí và zoom mặc định")
	scene.play_intro()
	_assert_true(scene._pitch_deg < scene.DEFAULT_PITCH_DEG, "Góc mở đầu cho thấy xe trượt tuyết")
	scene._process(3.2)
	_assert_true(not scene._intro_active and is_equal_approx(scene._pitch_deg, scene.DEFAULT_PITCH_DEG), "Trở về góc đấu sau phần mở đầu Noel")
	scene.play_intro()
	scene.begin_orbit_drag()
	_assert_true(not scene._intro_active, "Điều khiển camera ngắt phần mở đầu Noel")
	scene.end_orbit_drag()


func _check_vietnam(arena: Arena3DView, entry: BattlefieldMapDef) -> void:
	var scene := arena._arena_scene
	_assert_true(entry.is_builtin and not entry.is_default, "Non Sông Gấm Vóc là map tùy chọn")
	_assert_true(entry.arena3d.get("packUrl") == "/packs/arena3d_non_song_gam_voc_v1.pck", "Gói web Non Sông Gấm Vóc")
	for team in [GameState.TEAM_ENEMY, GameState.TEAM_PLAYER]:
		for i in range(5):
			var pad := scene.get_pad(team, i)
			var z := -4.25 if team == GameState.TEAM_ENEMY else 4.25
			_assert_true(pad.position.is_equal_approx(Vector3((i-2)*3.5, 0, z)), "Giữ vị trí Land")
			_assert_true(is_equal_approx(pad.pad_half_width, 1.75) and is_equal_approx(pad.pad_half_depth, 4.25), "Giữ kích thước Land")
	arena.set_orbit_angles_immediate(0, 23, 1)
	var tower := scene.find_child("FlagTowerUnit*", true, false) as MeshInstance3D
	_assert_true(tower != null and tower.visible, "Có cột cờ tại góc mặc định")
	arena.set_orbit_angles_immediate(-122, 14, 1)
	_assert_true(tower != null and not tower.visible, "Ẩn cột cờ khi đứng trước ống kính")
	arena.set_orbit_angles_immediate(0, 23, 1)
	scene.play_intro()
	var start := scene.get_camera().position.z
	scene._process(2.7)
	_assert_true(not scene._intro_active and scene.get_camera().position.z < start, "Chuyển từ toàn cảnh vào sân")
	scene.play_intro()
	scene.begin_orbit_drag()
	_assert_true(not scene._intro_active, "Xoay camera ngắt phần giới thiệu")
	scene.end_orbit_drag()


func _check_connected_lands(scene: Arena3DSceneBase) -> void:
	for i in range(GameState.LAND_COUNT):
		var enemy := scene.get_pad(GameState.TEAM_ENEMY, i).get_world_corners()
		var player := scene.get_pad(GameState.TEAM_PLAYER, i).get_world_corners()
		var half := player.size() >> 1
		_assert_true(half > 2 and enemy.size() == player.size(), "Có đường biên cong")
		_assert_true(enemy[0].is_equal_approx(player[half - 1]) and enemy[-1].is_equal_approx(player[half]), "Khớp hai hàng tại giữa sân")
		if i == GameState.LAND_COUNT - 1:
			continue
		for team in [GameState.TEAM_ENEMY, GameState.TEAM_PLAYER]:
			var current := scene.get_pad(team, i).get_world_corners()
			var adjacent := scene.get_pad(team, i + 1).get_world_corners()
			for j in range(half):
				_assert_true(current[half + j].is_equal_approx(adjacent[half - 1 - j]), "Hai ô dùng chung đường biên")


func _check_framing(arena: Arena3DView, map_name: String) -> void:
	var scene := arena._arena_scene
	var camera := scene.get_camera()
	var height := camera.get_viewport().get_visible_rect().size.y
	for pose in [Vector3(0, 23, 1), Vector3(-28, 40, 1), Vector3(28, 40, 1), Vector3(0, 42, 0.78)]:
		arena.set_orbit_angles_immediate(pose.x, pose.y, pose.z)
		var fits := true
		for team in [GameState.TEAM_ENEMY, GameState.TEAM_PLAYER]:
			for i in range(GameState.LAND_COUNT):
				var feet := scene.get_anchor(team, i).global_position
				var head := feet + Vector3.UP * scene.creature_ref_height
				if camera.unproject_position(feet).y > height * 0.70 or camera.unproject_position(head).y < height * 0.08:
					fits = false
		_assert_true(fits, "%s chừa chỗ cho HUD và nút hành động ở góc %s" % [map_name, pose])
