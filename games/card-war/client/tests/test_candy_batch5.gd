extends SceneTree

## Kiểm thử tự động (Headless) cho 5 lá bài & mô hình 3D Kẹo mới:
## Rowlet, Bé Mây Kẹo (cloudy), Chim Bạc Hà (mintbird), Chim Nắng Vàng (sunbird), Swablu Nữ (swablu_female).
## Chạy bằng: godot --headless --path games/card-war/client --script res://tests/test_candy_batch5.gd

const CASES := [
	{"slug": "rowlet", "name": "Rowlet", "hp": 34, "atk": 18, "def": 3, "move_bone": "Wing.L"},
	{"slug": "cloudy", "name": "Bé Mây Kẹo", "hp": 32, "atk": 20, "def": 2, "move_bone": "Arm.R.1"},
	{"slug": "mintbird", "name": "Chim Bạc Hà", "hp": 30, "atk": 18, "def": 4, "move_bone": "Wing.L.0"},
	{"slug": "sunbird", "name": "Chim Nắng Vàng", "hp": 28, "atk": 20, "def": 3, "move_bone": "Wing.L.0"},
	{"slug": "swablu_female", "name": "Swablu Nữ", "hp": 31, "atk": 19, "def": 3, "move_bone": "Wing.L.0"},
]
const REQUIRED_CLIPS := ["Idle", "Summon", "Attack", "Skill", "Buff", "Hit", "Death"]

var failures := 0
var checks := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[Batch5] ", msg)


func _check_rowlet_idle(player: AnimationPlayer, skel: Skeleton3D) -> void:
	var head := skel.find_bone("Head")
	var eye := skel.find_bone("Eye.L")
	var left := skel.find_bone("Foot.L")
	var right := skel.find_bone("Foot.R")
	var has_rig := head >= 0 and eye >= 0 and left >= 0 and right >= 0
	_check(has_rig, "Rowlet thiếu xương đầu, mắt hoặc chân")
	if not has_rig or not player.has_animation("Idle"):
		return
	player.seek(0.0, true)
	var facing := skel.get_bone_pose_rotation(head)
	var feet := [skel.get_bone_global_pose(left), skel.get_bone_global_pose(right)]
	var turned := false
	var blinked := false
	var planted := true
	var idle := player.get_animation("Idle")
	for frame in range(1, ceili(idle.length * 30)):
		player.seek(frame / 30.0, true)
		turned = turned or facing.angle_to(skel.get_bone_pose_rotation(head)) > deg_to_rad(10.0)
		# Trục dọc cục bộ của mắt vẫn là Z sau khi nhập từ Blender.
		blinked = blinked or skel.get_bone_pose_scale(eye).z < 0.2
		planted = planted and feet[0].is_equal_approx(skel.get_bone_global_pose(left))
		planted = planted and feet[1].is_equal_approx(skel.get_bone_global_pose(right))
	_check(turned, "Rowlet phải quay đầu trong Idle")
	_check(blinked, "Rowlet phải chớp mắt trong Idle")
	_check(planted, "Rowlet trượt chân trong Idle")


func _run() -> void:
	var cat := GameSession.get_or_create().catalog
	var battle_packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene

	# 1. Catalog & asset validation for all 5 cards
	for c in CASES:
		var slug: String = c["slug"]
		var card_code := "custom_candy_" + slug
		var unit_code := card_code + "_unit"
		var cdef := cat.get_card(card_code)
		var udef := cat.get_creature(unit_code)
		_check(cdef != null and cdef.display_name == c["name"], slug + " thiếu CardDef hoặc sai tên")
		_check(udef != null and udef.faction == "KẸO" and udef.rarity == "THƯỜNG", slug + " sai hệ hoặc độ hiếm")
		if udef != null:
			_check(udef.base_hp == c["hp"] and udef.base_atk == c["atk"] and udef.base_def == c["def"], slug + " sai chỉ số")
			_check(udef.model_scale_level == 15, slug + " phải Size L (Lv15)")
			_check(udef.passive_code == "NONE" and udef.skill_code == "NONE", slug + " không có kĩ năng/nội tại")
			_check(udef.resolve_model_3d_path().ends_with("/" + slug + ".glb"), slug + " sai GLB path")
			_check(ResourceLoader.exists(udef.artwork_path), slug + " thiếu ảnh 2D dự phòng")
		if cdef != null:
			_check(ResourceLoader.exists(cdef.artwork_path), slug + " thiếu ảnh thẻ")

	# 2. Place all 5 creatures simultaneously across the 5 lanes on 3D & 2D arenas!
	for map_code in ["map_gpt_candy_world_3d", "map_candy_3d", "map_candy_2d"]:
		cat.active_map_code = map_code
		var battle := battle_packed.instantiate()
		root.add_child(battle)
		await process_frame
		await process_frame
		var is_3d: bool = map_code.ends_with("_3d")
		for i in range(CASES.size()):
			var slug: String = CASES[i]["slug"]
			var udef := cat.get_creature("custom_candy_" + slug + "_unit")
			battle._engine.state.set_creature_at(GameState.TEAM_PLAYER, i, CreatureInstance.new("P_" + slug, GameState.TEAM_PLAYER, i, udef))
			battle._engine.state.set_creature_at(GameState.TEAM_ENEMY, i, CreatureInstance.new("E_" + slug, GameState.TEAM_ENEMY, i, udef))
		battle._sync_board_slots()
		await process_frame

		for i in range(CASES.size()):
			var slug: String = CASES[i]["slug"]
			for slot in [battle._player_land_slots[i], battle._enemy_land_slots[i]]:
				var node: CreatureNode = slot.creature_node
				_check(node.has_3d_model_active == is_3d, "%s %s sai 3D/2D" % [map_code, slug])
				_check(node._sprite_anchor.visible != is_3d, "%s %s hiển thị sai sprite" % [map_code, slug])

		if is_3d:
			var view: Arena3DView = battle._arena_view
			for i in range(CASES.size()):
				var slug: String = CASES[i]["slug"]
				var host := view._arena_scene.get_pad(GameState.TEAM_PLAYER, i).get_creature_3d_host()
				_check(host != null and host.has_model(), "%s %s thiếu model trên bệ" % [map_code, slug])
				if host == null or not host.has_model():
					continue
				_check(host._toon_materials.size() == 1, slug + " phải có 1 bề mặt vật liệu")
				for mat in host._toon_materials:
					_check(mat.shader == Creature3DHost.SHADER_SWABLU, slug + " dùng sai shader Hướng C")
					_check(mat.next_pass != null and (mat.next_pass as ShaderMaterial).shader == Creature3DHost.SHADER_SWABLU_INK, slug + " thiếu viền màu Hướng C")
				var player := host._anim_player
				var skel := host.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
				_check(player != null and skel != null, slug + " thiếu Skeleton/AnimationPlayer")
				if player != null and skel != null:
					_check(player.current_animation == "Idle", slug + " không bắt đầu bằng Idle")
					if slug == "rowlet":
						_check_rowlet_idle(player, skel)
					var body_b := skel.find_bone("Body")
					var move_b := skel.find_bone(CASES[i]["move_bone"])
					_check(body_b >= 0 and move_b >= 0, slug + " thiếu xương Body/" + CASES[i]["move_bone"])
					for clip in REQUIRED_CLIPS:
						_check(player.has_animation(clip), "%s thiếu clip %s" % [slug, clip])
						if player.has_animation(clip) and body_b >= 0 and move_b >= 0:
							player.stop()
							player.play(clip, 0.0)
							player.advance(0.0)
							var p0 := skel.get_bone_global_pose(body_b)
							var m0 := skel.get_bone_global_pose(move_b)
							player.seek(player.get_animation(clip).length * 0.34, true)
							_check(not p0.is_equal_approx(skel.get_bone_global_pose(body_b)), "%s Body bất động %s" % [slug, clip])
							_check(not m0.is_equal_approx(skel.get_bone_global_pose(move_b)), "%s %s bất động %s" % [slug, CASES[i]["move_bone"], clip])
				host.play_hit_anim()
				for mat in host._toon_materials:
					_check(mat.get_shader_parameter("flash_amount") > 0.0, slug + " thiếu flash trúng đòn")

		battle.queue_free()
		await process_frame

	print("Batch 5 Kẹo (Rowlet, Bé Mây Kẹo, Chim Bạc Hà, Chim Nắng Vàng, Swablu Nữ) — %d kiểm tra, %d lỗi" % [checks, failures])
	quit(0 if failures == 0 else 1)
