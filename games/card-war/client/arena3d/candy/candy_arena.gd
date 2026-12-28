extends Arena3DSceneBase

## Bản đồ Chiến Trường 3D: Vương Quốc Kẹo (Candy 3D) — Phong cách Diorama PBR Super Mario 3D World
## • Đảo tròn rộng lớn (radius 12.6m) nổi trên biển xanh ngọc lấp lánh, có lan can gỗ kem cong bao quanh.
## • 10 Ô Land hình chữ nhật diện tích lớn (2.56m x 3.18m) xếp khít kiểu Card Wars: Adventure Time.
## • Vật liệu PBR có Albedo + Normal Map + Rim Light mềm (nhung/nỉ, bánh waffle, gỗ kem, men kẹo bóng)
##   cùng ánh nắng vàng ấm + bóng đổ xanh trời mát mắt chuẩn Nintendo Super Mario 3D World.

const SLOT_SPACING_X := 2.76
const ROW_OFFSET_Z := 1.88
const ISLAND_RADIUS := 12.6

const SHADER_OCEAN := preload("res://arena3d/candy/shaders/mario_ocean.gdshader")

const TEX_TURF_A := preload("res://arena3d/candy/textures/tex_candy_turf_albedo.png")
const TEX_TURF_N := preload("res://arena3d/candy/textures/tex_candy_turf_normal.png")
const TEX_TILE_P_A := preload("res://arena3d/candy/textures/tex_tile_player_albedo.png")
const TEX_TILE_P_N := preload("res://arena3d/candy/textures/tex_tile_player_normal.png")
const TEX_TILE_E_A := preload("res://arena3d/candy/textures/tex_tile_enemy_albedo.png")
const TEX_TILE_E_N := preload("res://arena3d/candy/textures/tex_tile_enemy_normal.png")
const TEX_WAFFLE_A := preload("res://arena3d/candy/textures/tex_waffle_albedo.png")
const TEX_WAFFLE_N := preload("res://arena3d/candy/textures/tex_waffle_normal.png")
const TEX_WOOD_A := preload("res://arena3d/candy/textures/tex_wood_cream_albedo.png")
const TEX_WOOD_N := preload("res://arena3d/candy/textures/tex_wood_cream_normal.png")
const TEX_FELT_N := preload("res://arena3d/candy/textures/tex_felt_normal.png")
const TEX_STRIPE_A := preload("res://arena3d/candy/textures/tex_candy_stripe.png")

var _ambient_time: float = 0.0
var _sway_nodes: Array[Dictionary] = []
var _spin_nodes: Array[Node3D] = []
var _cloud_nodes: Array[Dictionary] = []
var _sun_light: DirectionalLight3D = null


func _ready() -> void:
	board_center = Vector3(0.0, 0.95, -0.25)
	base_camera_distance = 19.5
	_build_mario_environment_and_camera()
	_build_circular_diorama_island()
	_build_rectangular_cardwars_lands()
	_build_mario_candy_props()
	_optimize_shadow_casters(self)
	super._ready()


func _process(delta: float) -> void:
	super._process(delta)
	_ambient_time += delta
	for entry in _sway_nodes:
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			n.rotation.z = sin(_ambient_time * 1.5 + float(entry["phase"])) * float(entry["amp"])
	for sn in _spin_nodes:
		if is_instance_valid(sn):
			sn.rotation.y += delta * 0.42
	for ce in _cloud_nodes:
		var cn: Node3D = ce["node"]
		if is_instance_valid(cn):
			cn.position.x = float(ce["base_x"]) + sin(_ambient_time * float(ce["speed"])) * 2.4


func _make_pbr_felt_mat(col: Color, roughness_val: float = 0.78, uv_scale: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness_val
	m.metallic = 0.0
	m.normal_enabled = true
	m.normal_texture = TEX_FELT_N
	m.normal_scale = 0.55
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	# Hiệu ứng viền nhung mềm (peach-fuzz rim) đặc trưng của Super Mario 3D World
	m.rim_enabled = true
	m.rim = 0.38
	m.rim_tint = 0.55
	return m


func _make_pbr_gloss_mat(col: Color, roughness_val: float = 0.16, tex: Texture2D = null, uv_scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	m.roughness = roughness_val
	m.metallic = 0.04
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.35
	return m


func _make_pbr_waffle_mat(tint: Color = Color.WHITE, uv_scale: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = TEX_WAFFLE_A
	m.normal_enabled = true
	m.normal_texture = TEX_WAFFLE_N
	m.normal_scale = 0.85
	m.roughness = 0.72
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	m.rim_enabled = true
	m.rim = 0.20
	m.rim_tint = 0.50
	return m


func _make_pbr_wood_mat(tint: Color = Color(1.0, 0.97, 0.93), uv_scale: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = TEX_WOOD_A
	m.normal_enabled = true
	m.normal_texture = TEX_WOOD_N
	m.normal_scale = 0.70
	m.roughness = 0.62
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	m.rim_enabled = true
	m.rim = 0.18
	m.rim_tint = 0.45
	return m


func _build_mario_environment_and_camera() -> void:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	add_child(env_root)

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Bầu trời xanh ngọc rực rỡ kiểu Super Mario 3D World
	sky_mat.sky_top_color = Color(0.11, 0.50, 0.92)
	sky_mat.sky_horizon_color = Color(0.56, 0.87, 1.0)
	sky_mat.ground_bottom_color = Color(0.08, 0.48, 0.86)
	sky_mat.ground_horizon_color = Color(0.45, 0.84, 0.98)
	sky_mat.sun_angle_max = 16.0
	sky.sky_material = sky_mat
	env.sky = sky
	# Ánh sáng môi trường xanh trời dịu -> bóng đổ có sắc xanh mát mắt chuẩn Super Mario 3D World
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.80
	env.ambient_light_color = Color(0.42, 0.72, 0.98)
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.78
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
	env.fog_enabled = false
	we.environment = env
	env_root.add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
	_sun_light.light_energy = 0.76
	_sun_light.light_color = Color(1.0, 0.94, 0.80)
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 38.0
	_sun_light.shadow_bias = 0.04
	env_root.add_child(_sun_light)

	# CameraRig chuẩn Bounded Orbit
	var rig := Node3D.new()
	rig.name = "CameraRig"
	add_child(rig)
	var yaw := Node3D.new()
	yaw.name = "YawPivot"
	rig.add_child(yaw)
	var pitch := Node3D.new()
	pitch.name = "PitchPivot"
	yaw.add_child(pitch)
	var cam := Camera3D.new()
	cam.name = "BattleCamera"
	cam.fov = camera_fov
	cam.near = 0.25
	cam.far = 180.0
	pitch.add_child(cam)


func _build_circular_diorama_island() -> void:
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	add_child(terrain)

	# 1. Biển xanh ngọc lấp lánh bao quanh đảo (chuẩn mario3dworldplay.webp & cttt5.jpg)
	var ocean := MeshInstance3D.new()
	ocean.name = "SparklingOcean"
	var o_plane := PlaneMesh.new()
	o_plane.size = Vector2(180.0, 180.0)
	ocean.mesh = o_plane
	ocean.position = Vector3(0.0, -2.35, -8.0)
	var o_mat := ShaderMaterial.new()
	o_mat.shader = SHADER_OCEAN
	ocean.material_override = o_mat
	terrain.add_child(ocean)

	# 2. Thân vách đảo bánh quy / đá tầng hình TRÒN rộng (radius = 12.6m, KHÔNG elip!)
	var cliff := MeshInstance3D.new()
	cliff.name = "CircularIslandCliff"
	var cliff_cyl := CylinderMesh.new()
	cliff_cyl.top_radius = ISLAND_RADIUS
	cliff_cyl.bottom_radius = ISLAND_RADIUS * 0.94
	cliff_cyl.height = 2.6
	cliff_cyl.radial_segments = 64
	cliff.mesh = cliff_cyl
	cliff.position = Vector3(0.0, -1.35, 0.0)
	cliff.material_override = _make_pbr_waffle_mat(Color(0.96, 0.84, 0.68), 6.0)
	terrain.add_child(cliff)

	# 3. Mặt sân TRÒN rộng phủ thảm kem dâu mịn kiểu nhung Nintendo (Mario 3D World)
	var top_disc := MeshInstance3D.new()
	top_disc.name = "CircularArenaFloor"
	var disc := CylinderMesh.new()
	disc.top_radius = ISLAND_RADIUS + 0.18
	disc.bottom_radius = ISLAND_RADIUS + 0.06
	disc.height = 0.36
	disc.radial_segments = 64
	top_disc.mesh = disc
	top_disc.position = Vector3(0.0, -0.18, 0.0)
	var turf_mat := StandardMaterial3D.new()
	turf_mat.albedo_color = Color(0.78, 0.56, 0.64)
	turf_mat.albedo_texture = TEX_TURF_A
	turf_mat.normal_enabled = true
	turf_mat.normal_texture = TEX_TURF_N
	turf_mat.normal_scale = 0.85
	turf_mat.roughness = 0.86
	turf_mat.uv1_scale = Vector3(4.5, 4.5, 1.0)
	turf_mat.rim_enabled = true
	turf_mat.rim = 0.12
	turf_mat.rim_tint = 0.45
	top_disc.material_override = turf_mat
	terrain.add_child(top_disc)

	# 4. Viền gờ kem vani bo tròn bao quanh mép đảo
	var rim := MeshInstance3D.new()
	rim.name = "IslandCreamEdge"
	var rt := TorusMesh.new()
	rt.inner_radius = ISLAND_RADIUS - 0.12
	rt.outer_radius = ISLAND_RADIUS + 0.34
	rt.rings = 64
	rt.ring_segments = 12
	rim.mesh = rt
	rim.position = Vector3(0.0, 0.02, 0.0)
	rim.scale = Vector3(1.0, 0.48, 1.0)
	rim.material_override = _make_pbr_wood_mat(Color(1.0, 0.96, 0.92), 4.0)
	terrain.add_child(rim)

	# 5. Lan can cong kiểu Super Mario 3D World (mario3dworldplay.webp) chạy vòng quanh đảo tròn
	var railing := Node3D.new()
	railing.name = "MarioBalconyRailing"
	terrain.add_child(railing)
	var wood_mat := _make_pbr_wood_mat(Color(0.98, 0.94, 0.88), 1.5)
	var cap_mat := _make_pbr_gloss_mat(Color(0.98, 0.52, 0.66), 0.22)

	var rail_r := ISLAND_RADIUS - 0.32
	var post_count := 14
	var prev_pos := Vector3.ZERO
	var has_prev := false
	for k in range(post_count + 1):
		# Bỏ trống cung phía trước sát camera (~52°) để không che tầm nhìn người chơi
		var ang_deg := lerpf(-212.0, 32.0, float(k) / float(post_count))
		var ang := deg_to_rad(ang_deg)
		var p := Vector3(cos(ang) * rail_r, 0.0, sin(ang) * rail_r)

		# Trụ lan can gỗ kem dày bo đầu
		var post := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.32, 0.92, 0.32)
		post.mesh = pb
		post.position = p + Vector3(0.0, 0.46, 0.0)
		post.rotation.y = -ang
		post.material_override = wood_mat
		railing.add_child(post)

		# Chóp kẹo dâu bóng trên trụ cách nhịp
		if k % 2 == 0:
			var cap := MeshInstance3D.new()
			var cs := SphereMesh.new()
			cs.radius = 0.20
			cs.height = 0.36
			cs.radial_segments = 12
			cs.rings = 8
			cap.mesh = cs
			cap.position = p + Vector3(0.0, 0.98, 0.0)
			cap.material_override = cap_mat
			railing.add_child(cap)

		# 2 thanh tay vịn ngang nối các trụ (giống mario3dworldplay.webp)
		if has_prev:
			var mid := (prev_pos + p) * 0.5
			var seg_len := prev_pos.distance_to(p) + 0.14
			var seg_ang := atan2(p.x - prev_pos.x, p.z - prev_pos.z)
			for hy in [0.36, 0.78]:
				var bar := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(0.16, 0.14, seg_len)
				bar.mesh = bb
				bar.position = mid + Vector3(0.0, hy, 0.0)
				bar.rotation.y = seg_ang
				bar.material_override = wood_mat
				railing.add_child(bar)
		prev_pos = p
		has_prev = true

	# 6. Các đảo kẹo tầng xa ngoài biển xanh (tạo chiều sâu diorama giống Super Mario 3D World!)
	var distant_islands := [
		{"pos": Vector3(0.0, -2.1, -23.0), "r": 7.4, "h": 3.2, "top": Color(0.76, 0.48, 0.60)}, # Đảo Lâu đài
		{"pos": Vector3(-18.5, -1.6, -21.0), "r": 6.2, "h": 3.0, "top": Color(0.46, 0.76, 0.46)}, # Đảo Núi trái
		{"pos": Vector3(19.0, -1.6, -20.5), "r": 6.5, "h": 3.0, "top": Color(0.48, 0.76, 0.48)}, # Đảo Núi phải
		{"pos": Vector3(-25.0, -1.6, -7.0), "r": 4.8, "h": 2.4, "top": Color(0.84, 0.66, 0.42)},
		{"pos": Vector3(25.5, -1.6, -6.5), "r": 4.8, "h": 2.4, "top": Color(0.80, 0.54, 0.64)},
	]
	for di in distant_islands:
		var isl := Node3D.new()
		isl.position = di["pos"]
		terrain.add_child(isl)
		var base_c := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = float(di["r"])
		bc.bottom_radius = float(di["r"]) * 1.06
		bc.height = float(di["h"])
		bc.radial_segments = 24
		base_c.mesh = bc
		base_c.material_override = _make_pbr_waffle_mat(Color(0.94, 0.80, 0.64), 3.0)
		isl.add_child(base_c)

		var top_c := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = float(di["r"]) + 0.25
		tc.bottom_radius = float(di["r"]) + 0.12
		tc.height = 0.55
		tc.radial_segments = 24
		top_c.mesh = tc
		top_c.position = Vector3(0.0, float(di["h"]) * 0.5 + 0.18, 0.0)
		top_c.material_override = _make_pbr_felt_mat(di["top"], 0.80, 2.5)
		isl.add_child(top_c)


func _build_rectangular_cardwars_lands() -> void:
	var anchors_root := Node3D.new()
	anchors_root.name = "LandAnchors"
	add_child(anchors_root)

	var pads_root := Node3D.new()
	pads_root.name = "LandPads"
	add_child(pads_root)

	# Khung bệ gỗ/bánh quy đỡ toàn bộ bàn cờ 5x2 ở trung tâm đảo tròn
	var board_frame := MeshInstance3D.new()
	board_frame.name = "CardWarsBoardFrame"
	var bf_box := BoxMesh.new()
	bf_box.size = Vector3(SLOT_SPACING_X * 5.0 + 0.55, 0.14, ROW_OFFSET_Z * 2.0 + 3.65)
	board_frame.mesh = bf_box
	board_frame.position = Vector3(0.0, 0.05, 0.0)
	board_frame.material_override = _make_pbr_wood_mat(Color(0.88, 0.72, 0.54), 3.0)
	add_child(board_frame)

	# Vạch vàng chia ranh giới 2 phe ở chính giữa bàn cờ
	var mid_bar := MeshInstance3D.new()
	mid_bar.name = "CenterDividerBar"
	var mb_box := BoxMesh.new()
	mb_box.size = Vector3(SLOT_SPACING_X * 5.0 + 0.18, 0.16, 0.16)
	mid_bar.mesh = mb_box
	mid_bar.position = Vector3(0.0, 0.08, 0.0)
	mid_bar.material_override = _make_pbr_gloss_mat(Color(1.0, 0.84, 0.34), 0.25)
	add_child(mid_bar)

	# Vật liệu PBR cho 10 ô Land HÌNH CHỮ NHẬT lớn (Card Wars: Adventure Time style!)
	var side_mat := _make_pbr_waffle_mat(Color(0.95, 0.80, 0.62), 1.5)

	var mat_player_top := StandardMaterial3D.new()
	mat_player_top.albedo_color = Color(0.62, 0.88, 0.68)
	mat_player_top.albedo_texture = TEX_TILE_P_A
	mat_player_top.normal_enabled = true
	mat_player_top.normal_texture = TEX_TILE_P_N
	mat_player_top.normal_scale = 1.0
	mat_player_top.roughness = 0.74
	mat_player_top.rim_enabled = true
	mat_player_top.rim = 0.10
	mat_player_top.rim_tint = 0.40

	var mat_enemy_top := StandardMaterial3D.new()
	mat_enemy_top.albedo_color = Color(0.92, 0.58, 0.68)
	mat_enemy_top.albedo_texture = TEX_TILE_E_A
	mat_enemy_top.normal_enabled = true
	mat_enemy_top.normal_texture = TEX_TILE_E_N
	mat_enemy_top.normal_scale = 1.0
	mat_enemy_top.roughness = 0.74
	mat_enemy_top.rim_enabled = true
	mat_enemy_top.rim = 0.10
	mat_enemy_top.rim_tint = 0.40

	const TILE_W := 2.54
	const TILE_D := 3.16
	const TILE_H := 0.24

	for i in range(5):
		var x := (float(i) - 2.0) * SLOT_SPACING_X
		for side in [
			{"team": GameState.TEAM_ENEMY, "prefix": "Enemy", "z": -ROW_OFFSET_Z, "top_mat": mat_enemy_top},
			{"team": GameState.TEAM_PLAYER, "prefix": "Player", "z": ROW_OFFSET_Z, "top_mat": mat_player_top},
		]:
			var pad := Arena3DLandPad.new()
			pad.name = "%sPad%d" % [side["prefix"], i]
			pad.team = side["team"]
			pad.land_index = i
			pad.pad_half_width = TILE_W * 0.5
			pad.pad_half_depth = TILE_D * 0.5
			pad.pad_surface_y = TILE_H
			pad.position = Vector3(x, 0.0, float(side["z"]))

			# Thân khối chữ nhật dày (bánh quy waffle)
			var base_mesh := MeshInstance3D.new()
			base_mesh.name = "BaseMesh"
			var block := BoxMesh.new()
			block.size = Vector3(TILE_W, TILE_H - 0.02, TILE_D)
			base_mesh.mesh = block
			base_mesh.position = Vector3(0.0, (TILE_H - 0.02) * 0.5, 0.0)
			base_mesh.material_override = side_mat
			pad.add_child(base_mesh)

			# Mặt trên hình chữ nhật phủ texture Card Wars (viền bánh bo góc + cỏ/kem nhung nổi khối)
			var top_mesh := MeshInstance3D.new()
			top_mesh.name = "TileTopSurface"
			var quad := PlaneMesh.new()
			quad.size = Vector2(TILE_W - 0.04, TILE_D - 0.04)
			top_mesh.mesh = quad
			top_mesh.position = Vector3(0.0, TILE_H, 0.0)
			top_mesh.material_override = side["top_mat"]
			pad.add_child(top_mesh)

			pads_root.add_child(pad)

			var anchor := Marker3D.new()
			anchor.name = "%s%d" % [side["prefix"], i]
			anchor.position = Vector3(x, TILE_H, float(side["z"]))
			anchors_root.add_child(anchor)


func _build_mario_candy_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)

	var bg := Node3D.new()
	bg.name = "Background"
	props.add_child(bg)

	var mg := Node3D.new()
	mg.name = "Midground"
	props.add_child(mg)

	var fg := Node3D.new()
	fg.name = "Foreground"
	props.add_child(fg)

	# --- A. HERO PROPS (PBR Mario 3D World materials: bóng / nhung / waffle có normal map, KHÔNG viền đen!) ---
	# 1. Lâu đài kẹo trên đảo tầng phía sau trung tâm (thấy trọn tháp hồng & cờ dưới thanh HUD)
	_spawn_glb_pbr(bg, "res://arena3d/candy/models/candy_castle.glb", Vector3(0.0, -0.35, -22.2), Vector3(0, 0, 0), 1.38)

	# 2. Núi bánh ốc quế trên 2 đảo xa trái & phải
	_spawn_glb_pbr(bg, "res://arena3d/candy/models/waffle_mountain.glb", Vector3(-18.5, 0.55, -21.2), Vector3(0, 18, 0), 1.80)
	_spawn_glb_pbr(bg, "res://arena3d/candy/models/waffle_mountain.glb", Vector3(19.0, 0.55, -20.5), Vector3(0, -24, 0), 1.85)

	# 3. Kem ốc quế & Cupcake bồng bềnh quanh vành đảo tròn
	_spawn_glb_pbr(mg, "res://arena3d/candy/models/icecream_cone.glb", Vector3(-9.6, 0.0, -5.6), Vector3(0, 26, 0), 1.45)
	_spawn_glb_pbr(mg, "res://arena3d/candy/models/icecream_cone.glb", Vector3(9.6, 0.0, -5.6), Vector3(0, -26, 0), 1.45)
	_spawn_glb_pbr(mg, "res://arena3d/candy/models/cupcake.glb", Vector3(-10.4, 0.0, 0.8), Vector3(0, 30, 0), 1.15)
	_spawn_glb_pbr(mg, "res://arena3d/candy/models/cupcake.glb", Vector3(10.4, 0.0, 0.8), Vector3(0, -30, 0), 1.15)

	# 4. Gấu dẻo bóng mượt (glossy gummy PBR) ở 2 bên mép trước đảo tròn
	var bear_l := _spawn_glb_pbr(fg, "res://arena3d/candy/models/gummy_bear.glb", Vector3(-9.4, 0.0, 5.4), Vector3(0, 38, 0), 0.90, true)
	if bear_l != null:
		bear_l.add_to_group("quality_medium")
	var bear_r := _spawn_glb_pbr(fg, "res://arena3d/candy/models/gummy_bear.glb", Vector3(9.4, 0.0, 5.4), Vector3(0, -38, 0), 0.90, true)
	if bear_r != null:
		bear_r.add_to_group("quality_medium")
		_tint_pbr_material(bear_r, "GummyBody", Color(1.0, 0.52, 0.16))
		_tint_pbr_material(bear_r, "GummySnout", Color(1.0, 0.78, 0.45))

	# --- B. CẦU VỒNG PASTEL, MÂY BỒNG BỀNH KIỂU MARIO 3D WORLD ---
	_build_rainbow_arch(bg, Vector3(0.0, 1.0, -26.5), 9.6)
	_build_mario_clouds(bg)

	# --- C. CÂY CHUÔNG SỌC & CÂY TÁN NHUNG KIỂU SUPER MARIO 3D WORLD (mario3dworldplay.webp & maxresdefault.jpg) ---
	var bell_trees := [
		{"pos": Vector3(-7.6, 0.0, -8.4), "c1": Color(1.0, 0.62, 0.22), "c2": Color(1.0, 0.86, 0.34), "sc": 1.15},
		{"pos": Vector3(7.6, 0.0, -8.4), "c1": Color(1.0, 0.46, 0.64), "c2": Color(1.0, 0.78, 0.86), "sc": 1.15},
		{"pos": Vector3(-4.2, 0.0, -10.2), "c1": Color(0.28, 0.80, 0.48), "c2": Color(0.56, 0.92, 0.68), "sc": 1.00},
		{"pos": Vector3(4.2, 0.0, -10.2), "c1": Color(0.28, 0.80, 0.48), "c2": Color(0.56, 0.92, 0.68), "sc": 1.00},
		{"pos": Vector3(-16.0, 0.6, -18.5), "c1": Color(1.0, 0.68, 0.24), "c2": Color(1.0, 0.88, 0.40), "sc": 1.45},
		{"pos": Vector3(16.0, 0.6, -18.5), "c1": Color(0.32, 0.78, 0.96), "c2": Color(0.68, 0.92, 1.0), "sc": 1.45},
	]
	for idx in range(bell_trees.size()):
		var bt = bell_trees[idx]
		_build_mario_bell_tree(mg, bt["pos"], bt["c1"], bt["c2"], float(bt["sc"]), float(idx))

	# Cây tán tròn phủ nhung xanh/kẹo bông kiểu Mario 3D World
	var round_trees := [
		{"pos": Vector3(-10.4, 0.0, -2.6), "col": Color(0.34, 0.80, 0.38), "sc": 1.05},
		{"pos": Vector3(10.4, 0.0, -2.6), "col": Color(0.34, 0.80, 0.38), "sc": 1.05},
		{"pos": Vector3(-9.8, 0.0, 3.2), "col": Color(0.98, 0.62, 0.78), "sc": 0.92},
		{"pos": Vector3(9.8, 0.0, 3.2), "col": Color(0.56, 0.86, 0.98), "sc": 0.92},
	]
	for idx in range(round_trees.size()):
		var rt = round_trees[idx]
		_build_mario_fluffy_tree(mg, rt["pos"], rt["col"], float(rt["sc"]), float(idx) * 1.4)

	# Kẹo mút bóng & Gậy kẹo sọc đỏ-trắng quanh vành đảo
	var lollies := [
		{"pos": Vector3(-8.8, 0.0, -7.2), "col": Color(0.96, 0.26, 0.38), "r": 0.90, "h": 2.6, "rot": 24.0},
		{"pos": Vector3(8.8, 0.0, -7.2), "col": Color(0.24, 0.76, 0.98), "r": 0.90, "h": 2.6, "rot": -24.0},
		{"pos": Vector3(-10.8, 0.0, 4.2), "col": Color(1.0, 0.78, 0.22), "r": 0.78, "h": 2.1, "rot": 42.0},
		{"pos": Vector3(10.8, 0.0, 4.2), "col": Color(0.46, 0.88, 0.42), "r": 0.78, "h": 2.1, "rot": -42.0},
	]
	for l in lollies:
		_build_glossy_lollipop(mg, l["pos"], l["col"], float(l["r"]), float(l["h"]), float(l["rot"]))

	for cane in [
		{"pos": Vector3(-6.2, 0.0, -9.4), "rot": 18.0, "sc": 1.10},
		{"pos": Vector3(6.2, 0.0, -9.4), "rot": -18.0, "sc": 1.10},
		{"pos": Vector3(-10.6, 0.0, 6.2), "rot": 36.0, "sc": 1.15},
		{"pos": Vector3(10.6, 0.0, 6.2), "rot": -36.0, "sc": 1.15},
	]:
		_build_glossy_candy_cane(mg, cane["pos"], float(cane["rot"]), float(cane["sc"]))

	# Donut bóng mượt ở 2 góc trước
	_build_glossy_donut(fg, Vector3(-7.6, 0.16, 6.6), Color(0.98, 0.46, 0.68), 0.72)
	_build_glossy_donut(fg, Vector3(7.6, 0.16, 6.6), Color(0.98, 0.46, 0.68), 0.72)

	# MultiMesh hoa kẹo + hạt sprinkle kiểu Mario 3D World rải quanh vành đảo tròn (2 draw calls!)
	_build_multimesh_candy_flowers(mg)
	_build_multimesh_sprinkles(mg)


func _spawn_glb_pbr(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3, uniform_scale: float, glossy: bool = false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = Vector3.ONE * uniform_scale
	parent.add_child(inst)
	_apply_mario_pbr_to_glb(inst, glossy)
	return inst


func _apply_mario_pbr_to_glb(node: Node, glossy: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var col := Color(0.96, 0.78, 0.84)
				var rname := ""
				if orig is BaseMaterial3D:
					col = (orig as BaseMaterial3D).albedo_color.darkened(0.14)
					rname = orig.resource_name
				var pbr: StandardMaterial3D
				if glossy:
					pbr = _make_pbr_gloss_mat(col, 0.18)
				elif "Waffle" in rname or "Cone" in rname or "Wall" in rname:
					pbr = _make_pbr_waffle_mat(col.lightened(0.08), 3.0)
				else:
					pbr = _make_pbr_felt_mat(col, 0.56, 2.0)
				if not rname.is_empty():
					pbr.resource_name = rname
				mi.set_surface_override_material(s, pbr)
	for ch in node.get_children():
		_apply_mario_pbr_to_glb(ch, glossy)


func _tint_pbr_material(node: Node, mat_name: String, new_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for s in range(mi.get_surface_override_material_count()):
			var m := mi.get_surface_override_material(s)
			if m is StandardMaterial3D and m.resource_name == mat_name:
				(m as StandardMaterial3D).albedo_color = new_col
	for ch in node.get_children():
		_tint_pbr_material(ch, mat_name, new_col)


func _build_mario_bell_tree(parent: Node3D, pos: Vector3, col_a: Color, col_b: Color, sc: float, phase: float) -> void:
	# Cây chuông sọc ngang biểu tượng của Super Mario 3D World (mario3dworldplay.webp / maxresdefault.jpg)
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * sc
	parent.add_child(t)

	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.24
	tc.bottom_radius = 0.36
	tc.height = 0.95
	tc.radial_segments = 14
	trunk.mesh = tc
	trunk.position = Vector3(0.0, 0.47, 0.0)
	trunk.material_override = _make_pbr_wood_mat(Color(0.95, 0.88, 0.78), 1.5)
	t.add_child(trunk)

	var mat_a := _make_pbr_felt_mat(col_a, 0.72, 2.5)
	var mat_b := _make_pbr_felt_mat(col_b, 0.72, 2.5)
	# 4 tầng chuông bo tròn xen kẽ 2 màu
	var bands := [
		{"y": 1.10, "r": 0.98, "h": 0.48, "m": mat_a},
		{"y": 1.52, "r": 0.88, "h": 0.46, "m": mat_b},
		{"y": 1.92, "r": 0.74, "h": 0.44, "m": mat_a},
		{"y": 2.28, "r": 0.52, "h": 0.40, "m": mat_b},
	]
	for b in bands:
		var m := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = float(b["r"])
		sph.height = float(b["h"]) * 2.0
		sph.radial_segments = 18
		sph.rings = 10
		m.mesh = sph
		m.position = Vector3(0.0, float(b["y"]), 0.0)
		m.material_override = b["m"]
		t.add_child(m)

	_sway_nodes.append({"node": t, "phase": phase, "amp": 0.028})


func _build_mario_fluffy_tree(parent: Node3D, pos: Vector3, col: Color, sc: float, phase: float) -> void:
	# Cây tán tròn phủ nhung kiểu Super Mario 3D World (maxresdefault (1).jpg)
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * sc
	parent.add_child(t)

	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.24
	tc.bottom_radius = 0.40
	tc.height = 1.45
	tc.radial_segments = 12
	trunk.mesh = tc
	trunk.position = Vector3(0.0, 0.72, 0.0)
	trunk.material_override = _make_pbr_wood_mat(Color(0.76, 0.52, 0.28), 1.8)
	t.add_child(trunk)

	var mat := _make_pbr_felt_mat(col, 0.80, 3.0)
	for puff in [
		{"p": Vector3(0.0, 2.05, 0.0), "r": 1.05},
		{"p": Vector3(-0.62, 1.82, 0.28), "r": 0.72},
		{"p": Vector3(0.62, 1.82, 0.24), "r": 0.72},
		{"p": Vector3(0.0, 1.84, -0.58), "r": 0.72},
		{"p": Vector3(0.0, 2.80, 0.0), "r": 0.68},
	]:
		var m := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = float(puff["r"])
		sph.height = float(puff["r"]) * 1.9
		sph.radial_segments = 16
		sph.rings = 10
		m.mesh = sph
		m.position = puff["p"]
		m.material_override = mat
		t.add_child(m)

	_sway_nodes.append({"node": t, "phase": phase, "amp": 0.032})


func _build_glossy_lollipop(parent: Node3D, pos: Vector3, col: Color, radius: float, height: float, rot_y: float) -> void:
	var root_n := Node3D.new()
	root_n.position = pos
	root_n.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	parent.add_child(root_n)

	var stick := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.09
	sc.bottom_radius = 0.10
	sc.height = height
	sc.radial_segments = 12
	stick.mesh = sc
	stick.position = Vector3(0.0, height * 0.5, 0.0)
	stick.material_override = _make_pbr_gloss_mat(Color(1.0, 0.98, 0.96), 0.25)
	root_n.add_child(stick)

	var head := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = radius
	hc.bottom_radius = radius
	hc.height = 0.34
	hc.radial_segments = 24
	head.mesh = hc
	head.position = Vector3(0.0, height + radius * 0.72, 0.0)
	head.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	head.material_override = _make_pbr_gloss_mat(col, 0.14)
	root_n.add_child(head)

	# Vòng xoắn kem trắng nổi khối 3D trên mặt kẹo mút
	var sw := MeshInstance3D.new()
	var st := TorusMesh.new()
	st.inner_radius = radius * 0.42
	st.outer_radius = radius * 0.64
	st.rings = 24
	st.ring_segments = 10
	sw.mesh = st
	sw.position = Vector3(0.0, height + radius * 0.72, 0.0)
	sw.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	sw.scale = Vector3(1.0, 1.85, 1.0)
	sw.material_override = _make_pbr_gloss_mat(Color(1.0, 0.98, 0.95), 0.16)
	root_n.add_child(sw)
	_spin_nodes.append(root_n)


func _build_glossy_candy_cane(parent: Node3D, pos: Vector3, rot_y: float, sc_val: float) -> void:
	var cane := Node3D.new()
	cane.position = pos
	cane.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	cane.scale = Vector3.ONE * sc_val
	parent.add_child(cane)

	var mat := _make_pbr_gloss_mat(Color.WHITE, 0.14, TEX_STRIPE_A, 2.0)
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.16
	cyl.height = 1.9
	cyl.radial_segments = 14
	shaft.mesh = cyl
	shaft.position = Vector3(0.0, 0.95, 0.0)
	shaft.material_override = mat
	cane.add_child(shaft)

	var hook_r := 0.45
	var segs := 8
	for k in range(segs):
		var a0 := float(k) / float(segs) * PI
		var a1 := float(k + 1) / float(segs) * PI
		var p0 := Vector3(hook_r - cos(a0) * hook_r, 1.9 + sin(a0) * hook_r, 0.0)
		var p1 := Vector3(hook_r - cos(a1) * hook_r, 1.9 + sin(a1) * hook_r, 0.0)
		var seg := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.16
		sc.bottom_radius = 0.16
		sc.height = p0.distance_to(p1) + 0.06
		sc.radial_segments = 12
		seg.mesh = sc
		seg.position = (p0 + p1) * 0.5
		var dir := (p1 - p0).normalized()
		seg.rotation.z = atan2(-dir.x, dir.y)
		seg.material_override = mat
		cane.add_child(seg)


func _build_glossy_donut(parent: Node3D, pos: Vector3, icing_col: Color, radius: float) -> void:
	var dn := Node3D.new()
	dn.position = pos
	dn.rotation_degrees = Vector3(12.0, 22.0, 0.0)
	dn.add_to_group("quality_medium")
	parent.add_child(dn)

	var dough := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = radius * 0.40
	t.outer_radius = radius
	t.rings = 24
	t.ring_segments = 12
	dough.mesh = t
	dough.material_override = _make_pbr_felt_mat(Color(0.90, 0.66, 0.36), 0.70, 2.0)
	dn.add_child(dough)

	var glaze := MeshInstance3D.new()
	var gt := TorusMesh.new()
	gt.inner_radius = radius * 0.44
	gt.outer_radius = radius * 0.96
	gt.rings = 24
	gt.ring_segments = 10
	glaze.mesh = gt
	glaze.position = Vector3(0.0, 0.09, 0.0)
	glaze.scale = Vector3(1.0, 0.65, 1.0)
	glaze.material_override = _make_pbr_gloss_mat(icing_col, 0.14)
	dn.add_child(glaze)


func _build_rainbow_arch(parent: Node3D, center: Vector3, radius: float) -> void:
	var arch := Node3D.new()
	arch.name = "RainbowArch"
	arch.position = center
	parent.add_child(arch)
	var colors := [
		Color(1.0, 0.38, 0.46),
		Color(1.0, 0.68, 0.28),
		Color(1.0, 0.92, 0.36),
		Color(0.46, 0.90, 0.56),
		Color(0.36, 0.78, 1.0),
		Color(0.74, 0.52, 0.98),
	]
	for idx in range(colors.size()):
		var band := MeshInstance3D.new()
		var t := TorusMesh.new()
		var r := radius - idx * 0.36
		t.inner_radius = r - 0.19
		t.outer_radius = r + 0.19
		t.rings = 36
		t.ring_segments = 8
		band.mesh = t
		band.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(colors[idx].r, colors[idx].g, colors[idx].b, 0.72)
		band.material_override = mat
		arch.add_child(band)


func _build_mario_clouds(parent: Node3D) -> void:
	var cloud_mat := _make_pbr_felt_mat(Color(1.0, 1.0, 1.0), 0.90, 1.0)
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color(0.92, 0.96, 1.0)
	cloud_mat.emission_energy_multiplier = 0.45
	var positions := [
		Vector3(-22.0, 11.5, -34.0),
		Vector3(-9.5, 13.0, -38.0),
		Vector3(10.5, 12.2, -36.0),
		Vector3(23.0, 10.5, -32.0),
	]
	for idx in range(positions.size()):
		var cl := Node3D.new()
		cl.name = "Cloud_%d" % idx
		cl.position = positions[idx]
		parent.add_child(cl)
		for puff in [
			{"p": Vector3(0.0, 0.0, 0.0), "r": 2.0},
			{"p": Vector3(-1.8, -0.35, 0.15), "r": 1.45},
			{"p": Vector3(1.85, -0.30, -0.1), "r": 1.50},
			{"p": Vector3(0.55, 0.85, 0.0), "r": 1.40},
		]:
			var m := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = float(puff["r"])
			sph.height = float(puff["r"]) * 1.65
			sph.radial_segments = 14
			sph.rings = 8
			m.mesh = sph
			m.position = puff["p"]
			m.material_override = cloud_mat
			cl.add_child(m)
		_cloud_nodes.append({"node": cl, "base_x": positions[idx].x, "speed": 0.12 + idx * 0.03})


func _build_multimesh_candy_flowers(parent: Node3D) -> void:
	# Các cụm hoa / kẹo trắng tròn đặc trưng trên thảm cỏ Super Mario 3D World
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CandyFlowersMultiMesh"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.34
	sph.radial_segments = 10
	sph.rings = 6
	mm.mesh = sph
	var count := 48
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var cols := [Color(1.0, 0.98, 0.96), Color(1.0, 0.86, 0.32), Color(0.84, 0.62, 1.0), Color(1.0, 0.56, 0.72)]
	for i in range(count):
		var ang := float(i) / float(count) * TAU + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(8.6, 11.4)
		var x := cos(ang) * r
		var z := sin(ang) * r
		# Không đặt đè lên vùng bàn cờ chữ nhật 5x2 ở trung tâm
		if absf(x) < 7.6 and absf(z) < 4.4:
			r = 10.6
			x = cos(ang) * r
			z = sin(ang) * r
		var sc := rng.randf_range(0.75, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3(x, 0.14 * sc, z)))
		mm.set_instance_color(i, cols[i % cols.size()])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.28
	mat.rim_enabled = true
	mat.rim = 0.30
	mmi.material_override = mat
	mmi.multimesh = mm
	parent.add_child(mmi)


func _build_multimesh_sprinkles(parent: Node3D) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SprinklesMultiMesh"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cap := CapsuleMesh.new()
	cap.radius = 0.065
	cap.height = 0.30
	cap.radial_segments = 6
	cap.rings = 2
	mm.mesh = cap
	var count := 120
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 99441
	var palette := [
		Color(0.98, 0.32, 0.48),
		Color(1.0, 0.84, 0.22),
		Color(0.24, 0.80, 0.98),
		Color(0.42, 0.90, 0.48),
		Color(0.82, 0.54, 0.98),
	]
	for i in range(count):
		var ang := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(8.2, 11.8)
		var x := cos(ang) * r
		var z := sin(ang) * r
		if absf(x) < 7.6 and absf(z) < 4.4:
			r = 10.8
			x = cos(ang) * r
			z = sin(ang) * r
		var basis := Basis.from_euler(Vector3(PI * 0.5, rng.randf_range(0.0, TAU), 0.0))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, 0.04, z)))
		mm.set_instance_color(i, palette[i % palette.size()])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.22
	mmi.material_override = mat
	mmi.multimesh = mm
	parent.add_child(mmi)


func _optimize_shadow_casters(node: Node) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.position.z < -12.0 or (node.get_parent() != null and node.get_parent().name in ["Background", "SparklingOcean"]):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_optimize_shadow_casters(ch)
