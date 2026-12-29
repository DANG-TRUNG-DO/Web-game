extends SceneTree

## Chạy bằng godot --headless --script res://tests/test_candy_pegasus.gd
const CODE := "custom_candy_pegasus_unit"
const LANE := 2
const PLAYER := GameState.TEAM_PLAYER
const ENEMY := GameState.TEAM_ENEMY
var failures := 0
var checks := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Thiên Mã Kẹo — ", message)


func _check_clips(host: Creature3DHost, node: CreatureNode) -> void:
	var player := host._anim_player
	var skeletons := host.find_children("*", "Skeleton3D", true, false)
	var skeleton := skeletons.front() as Skeleton3D if not skeletons.is_empty() else null
	_check(skeleton != null and player != null, "Thiếu khung xương hoặc AnimationPlayer")
	if skeleton == null or player == null:
		return
	_check(player.current_animation == "Idle", "Không bắt đầu bằng Idle")
	_check(player.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR, "Idle phải lặp")
	var wing := skeleton.find_bone("Wing.Near")
	var body := skeleton.find_bone("Biscuit")
	_check(wing >= 0 and body >= 0, "Không tìm thấy xương cánh và thân bánh")
	if wing < 0 or body < 0:
		return
	for clip in ["Idle", "Summon", "Attack", "Hit", "Buff", "Skill", "Death"]:
		_check(player.has_animation(clip), "Thiếu clip " + clip)
		if not player.has_animation(clip):
			continue
		if clip != "Idle":
			node._trigger_3d_anim(clip)
		_check(player.current_animation == clip, "Sự kiện không kích hoạt " + clip)
		# Sample without a transition to measure motion in the clip itself.
		player.stop()
		player.play(clip, 0.0)
		player.advance(0.0)
		var initial_body := skeleton.get_bone_pose(body)
		var initial_wing := skeleton.get_bone_pose(wing)
		var length := player.get_animation(clip).length
		player.seek(length * 0.32, true)
		_check(not initial_body.is_equal_approx(skeleton.get_bone_pose(body)), "Thân bất động " + clip)
		_check(not initial_wing.is_equal_approx(skeleton.get_bone_pose(wing)), "Cánh bất động " + clip)
		player.advance(length + 0.1)
		if clip == "Death":
			_check(not player.is_playing(), "Tự chạy lại Idle sau khi bị hạ")
		else:
			_check(player.current_animation == "Idle", "Không trở về Idle sau " + clip)


func _check_hooves(view: Arena3DView, host: Creature3DHost, node: CreatureNode) -> void:
	var skeleton := host.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	var radius := host.get_footprint_radius()
	_check(radius > 0.0, "Thiếu khoảng chừa cho bốn móng")
	if skeleton == null:
		return
	# Each hoof is centered under a Jelly joint. Project the forward rim of
	# the flat sole rather than checking against the middle of the land pad.
	for angle in [Vector3(0, 23, 1), Vector3(0, 18, 0.68), Vector3(37, 35, 0.91)]:
		view.set_orbit_angles_immediate(angle.x, angle.y, angle.z)
		await process_frame
		var cam := view._arena_scene.get_camera()
		var towards := cam.global_position - host.global_position
		towards.y = 0.0
		var hp_y := node._hp_bar_bg.global_position.y - view.global_position.y
		for i in range(4):
			var bone := skeleton.find_bone("Jelly.%d" % i)
			_check(bone >= 0, "Thiếu móng %d" % i)
			if bone < 0:
				continue
			var sole := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
			sole.y = host.global_position.y
			sole += towards.normalized() * (radius * 16.1 / 77.0)
			var projected := cam.unproject_position(sole).y * view.size.y / view._viewport.size.y
			_check(projected < hp_y, "Móng %d chạm thanh HP tại góc %s" % [i, angle])


func _run() -> void:
	var cat := GameSession.get_or_create().catalog
	var card := cat.get_creature(CODE)
	_check(card != null and card.resolve_model_3d_path().ends_with("/pegasus.glb"), "Sai lá bài hoặc model")
	if card == null:
		quit(1)
		return
	var battle_scene := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	for map_code in ["map_gpt_candy_world_3d", "map_meadow_mill_3d", "map_candy_3d", "map_candy_2d"]:
		cat.active_map_code = map_code
		var battle := battle_scene.instantiate()
		root.add_child(battle)
		await process_frame
		await process_frame
		var is_3d: bool = map_code.ends_with("_3d")
		for team in [PLAYER, ENEMY]:
			var inst := CreatureInstance.new("Test_" + team, team, LANE, card)
			battle._engine.state.set_creature_at(team, LANE, inst)
		var other := CreatureInstance.new("Other", PLAYER, 1, cat.get_creature("flame_imp"))
		battle._engine.state.set_creature_at(PLAYER, 1, other)
		var pilot := CreatureInstance.new("Pilot", PLAYER, 3, cat.get_creature("custom_candy_wall_unit"))
		battle._engine.state.set_creature_at(PLAYER, 3, pilot)
		battle._sync_board_slots()
		await process_frame
		for slot in [battle._player_land_slots[LANE], battle._enemy_land_slots[LANE]]:
			var node: CreatureNode = slot.creature_node
			_check(node.has_3d_model_active == is_3d, map_code + " sai chế độ hiển thị")
			_check(node._sprite_anchor.visible != is_3d, map_code + " hiển thị trùng hoặc mất hình")
		_check(battle._player_land_slots[1].creature_node._sprite_anchor.visible, "Lá thường mất sprite")
		var pilot_node: CreatureNode = battle._player_land_slots[3].creature_node
		_check(not pilot_node.has_3d_model_active and pilot_node._sprite_anchor.visible, "Lá thử nghiệm tự bật 3D")
		if is_3d:
			var view: Arena3DView = battle._arena_view
			var host := view._arena_scene.get_pad(PLAYER, LANE).get_creature_3d_host()
			_check(host != null and host.has_model(), map_code + " thiếu model trên bệ")
			if host != null and host.has_model():
				var enemy := view._arena_scene.get_pad(ENEMY, LANE).get_creature_3d_host()
				_check(enemy != null and enemy != host and enemy._anim_player != host._anim_player,
					"Hai phe dùng chung hoạt ảnh")
				# Simulate late completion of the Web arena pack.
				view._on_pack_ready(view._arena_scene.scene_file_path, true)
				await process_frame
				var restored := view._arena_scene.get_pad(PLAYER, LANE).get_creature_3d_host()
				_check(is_instance_valid(host) and host == restored, "Mất model khi đổi sân chờ")
				if is_instance_valid(host):
					await _check_hooves(view, host, battle._player_land_slots[LANE].creature_node)
					_check_clips(host, battle._player_land_slots[LANE].creature_node)
					battle._player_land_slots[LANE].clear_creature()
					_check(not host.has_model() and is_instance_valid(enemy) and enemy.has_model(), "Xóa sai model trên bệ")
		battle.queue_free()
		await process_frame
	print("Thiên Mã Kẹo — %d kiểm tra, %d lỗi" % [checks, failures])
	quit(0 if failures == 0 else 1)
