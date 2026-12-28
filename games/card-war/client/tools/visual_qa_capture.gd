extends SceneTree

## Công cụ chụp ảnh Visual QA (OpenGL3 / Compatibility) & thu số liệu hiệu năng cho Arena 3D và BattleScene.
## Ví dụ:
##   Godot_v4.8-stable_win64_console.exe --path games/card-war/client --rendering-driver opengl3 --windowed --resolution 1280x720 \
##     --script res://tools/visual_qa_capture.gd -- --scene=res://scenes/battle/battle_scene.tscn --map-code=map_candy_3d --out-dir=C:/tmp/qa --preset=battle

var _scene_path: String = ""
var _map_code: String = ""
var _out_dir: String = ""
var _preset: String = "default"
var _warmup: int = 20
var _metrics: Dictionary = {}


func _init() -> void:
	_parse_args()
	call_deferred("_run")


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene_path = arg.substr("--scene=".length())
		elif arg.begins_with("--map-code="):
			_map_code = arg.substr("--map-code=".length())
		elif arg.begins_with("--out-dir="):
			_out_dir = arg.substr("--out-dir=".length())
		elif arg.begins_with("--preset="):
			_preset = arg.substr("--preset=".length())
		elif arg.begins_with("--warmup="):
			_warmup = maxi(2, int(arg.substr("--warmup=".length())))


func _run() -> void:
	if _scene_path.is_empty() or _out_dir.is_empty():
		printerr("[VisualQA] Thiếu --scene hoặc --out-dir")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(_out_dir)

	if not _map_code.is_empty():
		var sess := GameSession.get_or_create()
		if sess != null and sess.catalog != null:
			sess.catalog.active_map_code = _map_code

	var packed := load(_scene_path) as PackedScene
	if packed == null:
		printerr("[VisualQA] Không tải được scene: %s" % _scene_path)
		quit(1)
		return

	var inst := packed.instantiate()
	root.add_child(inst)

	# Warmup frames
	for _i in range(_warmup):
		await process_frame

	_metrics = {
		"scene": _scene_path,
		"map_code": _map_code,
		"preset": _preset,
		"viewport": [root.size.x, root.size.y],
		"shots": [],
	}

	if _preset == "pilot3d":
		await _setup_pilot_3d_creatures(inst)
		await _capture_shot("pilot3d_idle_a", inst)
		await _wait_frames(18)
		await _capture_shot("pilot3d_idle_b", inst)
		var view3d_p := _find_arena3d_view(inst)
		if view3d_p != null and view3d_p.has_method("set_orbit_angles_immediate"):
			view3d_p.set_orbit_angles_immediate(-30.0, 26.0, 0.82)
			await _wait_frames(8)
			await _capture_shot("pilot3d_orbit_left", inst)
			view3d_p.set_orbit_angles_immediate(30.0, 26.0, 0.82)
			await _wait_frames(8)
			await _capture_shot("pilot3d_orbit_right", inst)
			view3d_p.set_orbit_angles_immediate(0.0, 23.0, 1.0)
			await _wait_frames(4)
	elif _preset == "battle":
		await _setup_mock_battle_creatures(inst)
		await _capture_shot("battle_default", inst)
		var view3d := _find_arena3d_view(inst)
		if view3d != null and view3d.has_method("set_orbit_angles_immediate"):
			view3d.set_orbit_angles_immediate(-28.0, 40.0, 1.0)
			await _wait_frames(6)
			await _capture_shot("battle_yaw_left", inst)
			view3d.set_orbit_angles_immediate(28.0, 40.0, 1.0)
			await _wait_frames(6)
			await _capture_shot("battle_yaw_right", inst)
			view3d.set_orbit_angles_immediate(0.0, 42.0, 0.78)
			await _wait_frames(6)
			await _capture_shot("battle_zoom_in", inst)
			view3d.set_orbit_angles_immediate(0.0, 42.0, 1.0)
			await _wait_frames(4)
	elif _preset == "all":
		await _capture_shot("default", inst)
		var target := _find_orbit_controller(inst)
		if target != null and target.has_method("set_orbit_angles_immediate"):
			var angles := [
				{"name": "yaw_left", "yaw": -32.0, "pitch": 42.0, "zoom": 1.0},
				{"name": "yaw_right", "yaw": 32.0, "pitch": 42.0, "zoom": 1.0},
				{"name": "pitch_low", "yaw": 0.0, "pitch": 30.0, "zoom": 1.0},
				{"name": "pitch_high", "yaw": 0.0, "pitch": 58.0, "zoom": 1.0},
				{"name": "zoom_in", "yaw": 0.0, "pitch": 42.0, "zoom": 0.75},
				{"name": "zoom_out", "yaw": 0.0, "pitch": 42.0, "zoom": 1.30},
			]
			for a in angles:
				target.set_orbit_angles_immediate(float(a["yaw"]), float(a["pitch"]), float(a["zoom"]))
				await _wait_frames(6)
				await _capture_shot(str(a["name"]), inst)
	else:
		await _capture_shot("default", inst)

	var json_path := _out_dir.path_join("metrics.json")
	var f := FileAccess.open(json_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_metrics, "\t"))
		f.close()

	print("[VisualQA] Hoàn tất %d ảnh -> %s" % [_metrics["shots"].size(), _out_dir])
	inst.queue_free()
	await process_frame
	quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _find_arena3d_view(node: Node) -> Node:
	if node == null:
		return null
	if node.has_method("set_orbit_angles_immediate"):
		return node
	for ch in node.get_children():
		var found := _find_arena3d_view(ch)
		if found != null:
			return found
	return null


func _find_orbit_controller(node: Node) -> Node:
	return _find_arena3d_view(node)


func _setup_pilot_3d_creatures(battle_scene: Node) -> void:
	if not ("_engine" in battle_scene) or battle_scene._engine == null:
		return
	var engine = battle_scene._engine
	var cat: CatalogData = battle_scene._catalog
	if cat == null:
		return
	var pilot_codes: Array[String] = [
		"custom_candy_wall_unit",
		"custom_candy_gau_banh_unit",
		"custom_candy_rua_kem_unit",
		"custom_candy_cuu_unit",
		"custom_candy_phuong_hoang_unit",
	]
	for i in range(5):
		var p_def := cat.get_creature(pilot_codes[i])
		var e_def := cat.get_creature(pilot_codes[4 - i])
		if p_def != null:
			engine.state.set_creature_at(GameState.TEAM_PLAYER, i, CreatureInstance.new("PILOT_P_%d" % i, GameState.TEAM_PLAYER, i, p_def))
		if e_def != null:
			engine.state.set_creature_at(GameState.TEAM_ENEMY, i, CreatureInstance.new("PILOT_E_%d" % i, GameState.TEAM_ENEMY, i, e_def))
	if battle_scene.has_method("_sync_board_slots"):
		battle_scene._sync_board_slots()
	if battle_scene.has_method("_layout_battlefield_map"):
		battle_scene._layout_battlefield_map()
	await _wait_frames(12)


func _setup_mock_battle_creatures(battle_scene: Node) -> void:
	if not ("_engine" in battle_scene) or battle_scene._engine == null:
		return
	var engine = battle_scene._engine
	var cat: CatalogData = battle_scene._catalog
	if cat == null:
		return
	# Triệu hồi một số quái vật lên cả 2 phe để kiểm tra căn chân, Z-order và silhouette
	var sample_codes: Array[String] = []
	for code in cat.cards.keys():
		var c: CardDef = cat.cards[code]
		if c.is_creature_card():
			sample_codes.append(code)
			if sample_codes.size() >= 10:
				break
	if sample_codes.is_empty():
		return
	for i in range(5):
		var p_card := cat.get_card(sample_codes[i % sample_codes.size()])
		var e_card := cat.get_card(sample_codes[(i + 5) % sample_codes.size()])
		var p_def := cat.get_creature(p_card.creature_code)
		var e_def := cat.get_creature(e_card.creature_code)
		if p_def != null and engine.state.get_creature_at(GameState.TEAM_PLAYER, i) == null:
			var p_inst := CreatureInstance.new("QA_P_%d" % i, GameState.TEAM_PLAYER, i, p_def)
			engine.state.set_creature_at(GameState.TEAM_PLAYER, i, p_inst)
		if e_def != null and engine.state.get_creature_at(GameState.TEAM_ENEMY, i) == null:
			var e_inst := CreatureInstance.new("QA_E_%d" % i, GameState.TEAM_ENEMY, i, e_def)
			engine.state.set_creature_at(GameState.TEAM_ENEMY, i, e_inst)
	# Gắn thêm trạng thái mẫu lên 3 ô để kiểm tra hiệu ứng ô Land 3D
	engine.state.get_land_state(GameState.TEAM_PLAYER, 1).statuses.append({"type": LandState.LAND_BLESSING, "turns": 2, "value": 2, "stat": "ATK"})
	engine.state.get_land_state(GameState.TEAM_ENEMY, 2).statuses.append({"type": LandState.LAND_HAZARD, "turns": 2, "value": 4, "stat": ""})
	engine.state.get_land_state(GameState.TEAM_ENEMY, 4).statuses.append({"type": LandState.LAND_SEAL, "turns": 2, "value": 0, "stat": ""})
	if battle_scene.has_method("_sync_board_slots"):
		battle_scene._sync_board_slots()
	if battle_scene.has_method("_layout_battlefield_map"):
		battle_scene._layout_battlefield_map()
	await _wait_frames(12)


func _capture_shot(shot_name: String, _root_node: Node) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var png_path := _out_dir.path_join("%s.png" % shot_name)
	var err := img.save_png(png_path)
	var rid := root.get_viewport_rid()
	var shot_info := {
		"name": shot_name,
		"file": png_path,
		"save_ok": err == OK,
		"fps": Engine.get_frames_per_second(),
		"draw_calls": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"objects": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
	}
	# Nếu có SubViewport 3D bên trong, cộng thêm render info của SubViewport đó
	var sub_vp := _find_subviewport(_root_node)
	if sub_vp != null:
		var srid := sub_vp.get_viewport_rid()
		shot_info["vp3d_draw_calls"] = RenderingServer.viewport_get_render_info(srid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		shot_info["vp3d_primitives"] = RenderingServer.viewport_get_render_info(srid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		shot_info["vp3d_objects"] = RenderingServer.viewport_get_render_info(srid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	_metrics["shots"].append(shot_info)
	print("[VisualQA] %s -> FPS=%s | 3D draws=%s | 3D prims=%s" % [
		shot_name,
		str(shot_info["fps"]),
		str(shot_info.get("vp3d_draw_calls", shot_info["draw_calls"])),
		str(shot_info.get("vp3d_primitives", shot_info["primitives"])),
	])


func _find_subviewport(node: Node) -> SubViewport:
	if node == null:
		return null
	if node is SubViewport:
		return node as SubViewport
	for ch in node.get_children():
		var found := _find_subviewport(ch)
		if found != null:
			return found
	return null
