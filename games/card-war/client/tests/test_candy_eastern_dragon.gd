extends SceneTree

## godot --headless --script res://tests/test_candy_eastern_dragon.gd
const CODE := "custom_candy_rongphuongdong_unit"
const LANE := 2
var failures := 0
var checks := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Rồng Phương Đông — ", message)


func _check_dragon(host: Creature3DHost, node: CreatureNode) -> void:
	_check(host != null and host.has_model(), "Thiếu rồng trên bệ")
	if host == null or not host.has_model():
		return
	_check(is_equal_approx(host._model_root.scale.y, 1.95), "Chưa đạt kích cỡ tối đa trên sân")
	_check(host._toon_materials.size() == 1, "Cần đúng một bề mặt")
	for mat in host._toon_materials:
		_check(mat.shader == Creature3DHost.SHADER_SWABLU and mat.get_shader_parameter("pattern") != null,
			"Thiếu màu hoặc họa tiết kẹo")
	var player := host._anim_player
	var skeletons := host.find_children("*", "Skeleton3D", true, false)
	_check(skeletons.size() == 1 and player != null, "Thiếu khung xương hoặc hoạt ảnh")
	if skeletons.is_empty() or player == null:
		return
	var rig := skeletons[0] as Skeleton3D
	_check(player.current_animation == "Idle" and player.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR,
		"Không lặp tư thế chờ")
	for joint in ["Head", "Tassel", "Whisker.R", "Paw.L", "Foot.L", "Foot.R"]:
		var index := rig.find_bone(joint)
		_check(index >= 0, "Thiếu xương " + joint)
		if index < 0:
			continue
		player.seek(0.0, true)
		var start := rig.get_bone_global_pose(index)
		player.seek(player.get_animation("Idle").length * 0.15, true)
		var planted: bool = joint in ["Paw.L", "Foot.L", "Foot.R"]
		_check(start.is_equal_approx(rig.get_bone_global_pose(index)) == planted, "Sai chuyển động " + joint)
	for clip in ["Summon", "Attack", "Buff", "Skill", "Hit", "Death"]:
		node._trigger_3d_anim(clip)
		_check(player.current_animation == clip, "Không chạy " + clip)
		if clip == "Hit":
			for mat in host._toon_materials:
				_check(mat.get_shader_parameter("flash_amount") > 0, "Thiếu phản hồi trúng đòn")
		player.advance(2.0)
		if clip == "Death":
			_check(host._is_dead and not player.is_playing(), "Rồng sống lại sau khi bị hạ")
		else:
			_check(player.current_animation == "Idle", "Không về Idle sau " + clip)


func _run() -> void:
	var catalog := GameSession.get_or_create().catalog
	var dragon := catalog.get_creature(CODE)
	_check(dragon != null and dragon.resolve_model_3d_path().ends_with("/rongphuongdong.glb"), "Sai lá hoặc model")
	if dragon == null:
		quit(1)
		return
	_check(dragon.model_scale_level == CreatureDef.MODEL_SCALE_STEPS, "Chưa đạt mức 40")
	var packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	for map_code in ["map_candy_3d", "map_candy_2d"]:
		catalog.active_map_code = map_code
		var battle := packed.instantiate()
		root.add_child(battle)
		await process_frame
		await process_frame
		for team in [GameState.TEAM_PLAYER, GameState.TEAM_ENEMY]:
			battle._engine.state.set_creature_at(team, LANE, CreatureInstance.new("Dragon_" + team, team, LANE, dragon))
		battle._sync_board_slots()
		await process_frame
		var is_3d: bool = map_code.ends_with("_3d")
		for team in [GameState.TEAM_PLAYER, GameState.TEAM_ENEMY]:
			var slots = battle._player_land_slots if team == GameState.TEAM_PLAYER else battle._enemy_land_slots
			var node: CreatureNode = slots[LANE].creature_node
			_check(node.has_3d_model_active == is_3d and node._sprite_anchor.visible != is_3d,
				map_code + " sai chế độ hiển thị " + team)
			if is_3d:
				var view: Arena3DView = battle._arena_view
				_check_dragon(view._arena_scene.get_pad(team, LANE).get_creature_3d_host(), node)
		battle.queue_free()
		await process_frame
	print("Rồng Phương Đông — %d kiểm tra, %d lỗi" % [checks, failures])
	quit(0 if failures == 0 else 1)
