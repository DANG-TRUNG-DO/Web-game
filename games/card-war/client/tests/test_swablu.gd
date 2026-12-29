extends SceneTree

## Kiểm thử tự động (Headless) cho lá bài & mô hình 3D Swablu.
## Chạy bằng: godot --headless --path games/card-war/client --script res://tests/test_swablu.gd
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
		printerr("Swablu — ", message)


func _check_clips(host: Creature3DHost, node: CreatureNode) -> void:
	var player := host._anim_player
	var skeletons := host.find_children("*", "Skeleton3D", true, false)
	var skeleton := skeletons.front() as Skeleton3D if not skeletons.is_empty() else null
	_check(skeleton != null and player != null, "Thiếu khung xương hoặc AnimationPlayer")
	if skeleton == null or player == null:
		return
	_check(player.current_animation == "Idle", "Không bắt đầu bằng Idle")
	_check(player.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR, "Idle phải lặp")
	var wing := skeleton.find_bone("Wing.L.0")
	var body := skeleton.find_bone("Body")
	_check(wing >= 0 and body >= 0, "Không tìm thấy xương Body và Wing.L.0")
	if wing < 0 or body < 0:
		return
	for clip in ["Idle", "Summon", "Attack", "Hit", "Buff", "Skill", "Death"]:
		_check(player.has_animation(clip), "Thiếu clip " + clip)
		if not player.has_animation(clip):
			continue
		if clip != "Idle":
			node._trigger_3d_anim(clip)
		_check(player.current_animation == clip, "Sự kiện không kích hoạt " + clip)
		player.stop()
		player.play(clip, 0.0)
		player.advance(0.0)
		var initial_body := skeleton.get_bone_pose(body)
		var initial_wing := skeleton.get_bone_pose(wing)
		var length := player.get_animation(clip).length
		player.seek(length * 0.34, true)
		_check(not initial_body.is_equal_approx(skeleton.get_bone_pose(body)), "Thân bất động " + clip)
		_check(not initial_wing.is_equal_approx(skeleton.get_bone_pose(wing)), "Cánh bất động " + clip)
		player.advance(length + 0.1)
		if clip == "Death":
			_check(not player.is_playing(), "Tự chạy lại Idle sau khi bị hạ")
		else:
			_check(player.current_animation == "Idle", "Không trở về Idle sau " + clip)


func _check_feet_clear_hp(view: Arena3DView, host: Creature3DHost, node: CreatureNode) -> void:
	var skeleton := host.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	var radius := host.get_footprint_radius()
	_check(radius > 0.0, "Thiếu bán kính chân cho Swablu")
	if skeleton == null:
		return
	for angle in [Vector3(0, 23, 1), Vector3(0, 18, 0.68), Vector3(37, 35, 0.91)]:
		view.set_orbit_angles_immediate(angle.x, angle.y, angle.z)
		await process_frame
		var cam := view._arena_scene.get_camera()
		var towards := cam.global_position - host.global_position
		towards.y = 0.0
		var hp_y := node._hp_bar_bg.global_position.y - view.global_position.y
		for bone_name in ["Foot.L", "Foot.R"]:
			var bone := skeleton.find_bone(bone_name)
			_check(bone >= 0, "Thiếu xương chân " + bone_name)
			if bone < 0:
				continue
			var sole := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
			sole.y = host.global_position.y
			# Chiều dài ngón chân tính từ cổ chân (~24 đơn vị trong mẫu / 45.5 bán kính chân).
			sole += towards.normalized() * (radius * 24.0 / 45.5)
			var projected := cam.unproject_position(sole).y * view.size.y / view._viewport.size.y
			_check(projected < hp_y, "%s chạm thanh HP tại góc %s" % [bone_name, angle])


func _run() -> void:
	await _check_variant("swablu", "Swablu")
	await _check_variant("goldenswablu", "Golden Swablu")
	print("Swablu — %d kiểm tra, %d lỗi" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_variant(stem: String, expected_name: String) -> void:
	var code := "custom_candy_" + stem
	var cat := GameSession.get_or_create().catalog
	var card_def := cat.get_card(code)
	var unit_def := cat.get_creature(code + "_unit")
	_check(card_def != null and card_def.display_name == expected_name, "Thiếu lá bài Swablu trong catalog")
	_check(unit_def != null and unit_def.faction == "KẸO" and unit_def.rarity == "THƯỜNG", "Sai hệ hoặc độ hiếm")
	if unit_def != null:
		_check(unit_def.base_hp == 31 and unit_def.base_atk == 19 and unit_def.base_def == 3, "Sai chỉ số 1★ Striker")
		_check(unit_def.model_scale_level == 15, "Sai dải Size L")
		_check(unit_def.passive_code == "NONE" and unit_def.skill_code == "NONE", "Phải không có nội tại/kĩ năng")
		_check(unit_def.resolve_model_3d_path().ends_with("/" + stem + ".glb"), "Sai đường dẫn GLB Swablu")
		_check(ResourceLoader.exists(unit_def.artwork_path), "Thiếu ảnh 2D dự phòng swablu_x.png")
	if card_def != null:
		_check(ResourceLoader.exists(card_def.artwork_path), "Thiếu ảnh lá bài cho " + expected_name)
	if unit_def == null:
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
			var inst := CreatureInstance.new("Swablu_" + team, team, LANE, unit_def)
			battle._engine.state.set_creature_at(team, LANE, inst)
		battle._sync_board_slots()
		await process_frame
		for slot in [battle._player_land_slots[LANE], battle._enemy_land_slots[LANE]]:
			var node: CreatureNode = slot.creature_node
			_check(node.has_3d_model_active == is_3d, map_code + " sai chế độ hiển thị 3D/2D")
			_check(node._sprite_anchor.visible != is_3d, map_code + " hiển thị trùng hoặc mất hình")
		if is_3d:
			var view: Arena3DView = battle._arena_view
			var host := view._arena_scene.get_pad(PLAYER, LANE).get_creature_3d_host()
			_check(host != null and host.has_model(), map_code + " thiếu model 3D trên bệ")
			if host != null and host.has_model():
				_check(host._toon_materials.size() == 1, "Một bề mặt vật liệu cho Swablu")
				for mat in host._toon_materials:
					_check(mat.shader == Creature3DHost.SHADER_SWABLU, "Swablu không dùng shader Hướng C riêng")
					_check(mat.next_pass != null and (mat.next_pass as ShaderMaterial).shader == Creature3DHost.SHADER_SWABLU_INK,
						"Swablu thiếu viền màu mảnh Hướng C")
				var enemy := view._arena_scene.get_pad(ENEMY, LANE).get_creature_3d_host()
				_check(enemy != null and enemy != host and enemy._anim_player != host._anim_player,
					"Hai phe dùng chung AnimationPlayer")
				view._on_pack_ready(view._arena_scene.scene_file_path, true)
				await process_frame
				var restored := view._arena_scene.get_pad(PLAYER, LANE).get_creature_3d_host()
				_check(is_instance_valid(host) and host == restored, "Mất model khi đổi sân")
				if is_instance_valid(host):
					await _check_feet_clear_hp(view, host, battle._player_land_slots[LANE].creature_node)
					_check_clips(host, battle._player_land_slots[LANE].creature_node)
					host.play_hit_anim()
					for mat in host._toon_materials:
						_check(mat.get_shader_parameter("flash_amount") > 0.0, "Thiếu phản hồi trúng đòn")
					battle._player_land_slots[LANE].clear_creature()
					_check(not host.has_model() and is_instance_valid(enemy) and enemy.has_model(), "Xóa sai model trên bệ")
		battle.queue_free()
		await process_frame
