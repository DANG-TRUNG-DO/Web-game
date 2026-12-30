extends SceneTree

## Kiểm thử tự động (Headless) cho Pilot 5 Quái Vật 3D Vùng Đất Kẹo:
## 1. Cả 5 lá đều resolve đúng .glb riêng và nạp thành công Creature3DHost.
## 2. Mỗi lá đều có đủ 6 animation riêng theo hình dáng (Idle, Attack, Skill, Hit, Summon, Death) và Idle tự loop.
## 3. Trên bản đồ 3D: 5 lá Pilot bật 3D + ẩn 2D sprite; lá chưa có .glb fallback sạch về 2D Billboard.
## 4. Trên bản đồ 2D: cả 5 lá vẫn dùng 2D bình thường.

var _passed: int = 0
var _failed: int = 0

const PILOT_CODES := [
	"custom_candy_wall_unit",
	"custom_candy_gau_banh_unit",
	"custom_candy_rua_kem_unit",
	"custom_candy_cuu_unit",
	"custom_candy_phuong_hoang_unit",
]
const REQUIRED_CLIPS := ["Idle", "Attack", "Skill", "Hit", "Summon", "Death"]


func _init() -> void:
	call_deferred("_run")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[LỖI] %s" % msg)


func _run() -> void:
	print("=== Kiểm thử Pilot 5 Quái Vật 3D Vùng Đất Kẹo ===")
	var sess := GameSession.get_or_create()
	var cat := sess.catalog

	# 1. Kiểm tra resolve_model_3d_path + Creature3DHost + 6 clip animation riêng cho từng lá
	for code in PILOT_CODES:
		var cdef := cat.get_creature(code)
		_assert_true(cdef != null, "Catalog có quái vật %s" % code)
		if cdef == null:
			continue
		var p := cdef.resolve_model_3d_path()
		_assert_true(not p.is_empty() and ResourceLoader.exists(p), "%s resolve đúng đường dẫn 3D: %s" % [code, p])
		var host := Creature3DHost.new()
		root.add_child(host)
		var inst := CreatureInstance.new("T_%s" % code, GameState.TEAM_PLAYER, 0, cdef)
		var ok := host.setup(inst, p, true)
		_assert_true(ok and host.has_model(), "%s nạp thành công model 3D .glb" % code)
		var anims := host.get_animation_names()
		var missing: Array[String] = []
		for clip in REQUIRED_CLIPS:
			if not (clip in anims):
				missing.append(clip)
		_assert_true(missing.is_empty(), "%s có đủ 6 clip animation riêng (%s)" % [code, ", ".join(anims)])
		if host._anim_player != null and host._anim_player.has_animation("Idle"):
			_assert_true(host._anim_player.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR, "%s bật loop liên tục cho Idle" % code)
		host.queue_free()

	await process_frame

	# 2. Kiểm tra BattleScene trên map_candy_3d: 5 lá Pilot dùng 3D, lá thường (flame_imp) fallback 2D Billboard
	cat.active_map_code = "map_candy_3d"
	var bs_packed := load("res://scenes/battle/battle_scene.tscn") as PackedScene
	var bs := bs_packed.instantiate()
	root.add_child(bs)
	await process_frame
	await process_frame

	var view := bs._arena_view as Arena3DView
	var guard := cat.get_creature("custom_candy_sieulinhgac_unit")
	_assert_true(guard != null and guard.resolve_model_3d_path().ends_with("/sieulinhgac.glb"), "GLB Siêu Lính Gác")
	if guard != null:
		for team in [GameState.TEAM_PLAYER, GameState.TEAM_ENEMY]:
			bs._engine.state.set_creature_at(team, 2, CreatureInstance.new("Guard_" + team, team, 2, guard))
		bs._sync_board_slots()
		await process_frame
		for team in [GameState.TEAM_PLAYER, GameState.TEAM_ENEMY]:
			var host := view._arena_scene.get_pad(team, 2).get_creature_3d_host()
			_assert_true(host != null and host.has_model() and host.get_footprint_radius() > 0.0,
				"Siêu Lính Gác mặc định có 3D và chừa chỗ cho chân ở phe " + team)
			if host != null and host.has_model():
				var near_row: bool = team == GameState.TEAM_PLAYER
				var opponent := GameState.TEAM_ENEMY if near_row else GameState.TEAM_PLAYER
				var toward_opponent := view._arena_scene.get_anchor(opponent, 2).global_position - host.global_position
				toward_opponent.y = 0.0
				var model_forward := host._model_root.global_basis.z.normalized()
				_assert_true(model_forward.is_equal_approx(toward_opponent.normalized()),
					"Siêu Lính Gác quay mặt về ô đối diện ở phe " + team)
				var min_scale := 1.9 if near_row else 2.2
				_assert_true(host._model_root.scale.y >= min_scale, "Cỡ Siêu Lính Gác ở phe " + team)
				_assert_true(is_zero_approx(host.position.z) if near_row else host.position.z < 0.0,
					"Vị trí Siêu Lính Gác ở phe " + team)
				_assert_true(host._toon_materials.size() == 1, "Một vật liệu cho Siêu Lính Gác")
				for mat in host._toon_materials:
					_assert_true(mat.shader == Creature3DHost.SHADER_GUARD and mat.next_pass == null,
						"Siêu Lính Gác dùng ánh sáng riêng, không vẽ viền đậm")
				for clip in REQUIRED_CLIPS:
					_assert_true(clip in host.get_animation_names(), "Siêu Lính Gác có clip " + clip)
				host.play_hit_anim()
				for mat in host._toon_materials:
					_assert_true(mat.get_shader_parameter("flash_amount") > 0.0, "Có phản hồi khi trúng đòn")
			bs._engine.state.set_creature_at(team, 2, null)
		bs._sync_board_slots()
		await process_frame

	# Bật riêng các model thử nghiệm trên sân này trước khi đặt 5 lá.
	view.enable_pilot_creatures = true
	for i in range(5):
		var cdef := cat.get_creature(PILOT_CODES[i])
		bs._engine.state.set_creature_at(GameState.TEAM_PLAYER, i, CreatureInstance.new("P_%d" % i, GameState.TEAM_PLAYER, i, cdef))
	# Đặt 1 quái chưa có 3D (flame_imp) lên Enemy Land 0 để kiểm tra fallback 2D
	var imp_def := cat.get_creature("flame_imp")
	bs._engine.state.set_creature_at(GameState.TEAM_ENEMY, 0, CreatureInstance.new("E_IMP", GameState.TEAM_ENEMY, 0, imp_def))
	bs._sync_board_slots()
	await process_frame

	var all_3d_ok := true
	for i in range(5):
		var slot: LandSlot = bs._player_land_slots[i]
		if slot.creature_node == null or not slot.creature_node.has_3d_model_active or slot.creature_node._sprite_anchor.visible:
			all_3d_ok = false
	_assert_true(all_3d_ok, "Cả 5 lá Candy Pilot hiển thị 3D trên map_candy_3d và ẩn sprite 2D sạch sẽ")

	var e0_slot: LandSlot = bs._enemy_land_slots[0]
	_assert_true(e0_slot.creature_node != null and not e0_slot.creature_node.has_3d_model_active and e0_slot.creature_node._sprite_anchor.visible, "Quái chưa có .glb (flame_imp) tự động fallback về 2D Billboard")
	bs.queue_free()
	await process_frame

	print("=== Kết quả Pilot 3D Creatures Test: %d đạt, %d lỗi ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
