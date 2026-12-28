extends Arena3DSceneBase

## Bản đồ Chiến Trường 3D: Vương Quốc Kẹo (Candy 3D) — Phong cách Super Mario 3D World đậm chất Candy World sắc nét
## • Đảo tròn rộng lớn (radius 16.8m) phủ thảm cỏ kẹo hồng dâu vẽ tay sắc nét + sân đấu kem vani hồng dịu,
##   vách bánh gừng, lan can gỗ kem cong nổi trên biển xanh ngọc dịu mắt.
## • Kết hợp tài nguyên AAA sắc nét từ assets/refergraphic (Nhà Bánh Gừng, Bánh Kem 3D, Cây/Bụi KayKit phủ bảng màu Candy hồng-bạc hà-đào)
##   cùng các model Candy World chi tiết cao (Cây Kẹo Bông rễ socola, Kẹo Mút xoắn thắt nơ, Donut phủ men rắc cốm 3D, Tháp Macaron Pháp).
## • 10 Ô Land là Ô ẢO PHẲNG VÔ HÌNH trên mặt sàn (dài gấp đôi: 2.86m x 5.75m), chỉ sáng viền + phủ nhẹ khi đặt/chọn bài hoặc có hiệu ứng ô đất.

const SLOT_SPACING_X := 3.22
const ROW_OFFSET_Z := 4.15
const LAND_WIDTH := 2.86
const LAND_LENGTH := 6.80
const ISLAND_RADIUS := 17.2

const SHADER_OCEAN := preload("res://arena3d/candy/shaders/mario_ocean.gdshader")

const TEX_MEADOW_PINK := preload("res://arena3d/candy/textures/tex_candy_meadow_pink.jpg")
const TEX_COURT_CREAM := preload("res://arena3d/candy/textures/tex_candy_court_cream.jpg")
const TEX_CLIFF_WAFER := preload("res://arena3d/candy/textures/tex_candy_cliff_wafer.jpg")
const TEX_KK_PINK := preload("res://arena3d/candy/textures/tex_kaykit_candy_pink.jpg")
const TEX_KK_MINT := preload("res://arena3d/candy/textures/tex_kaykit_candy_mint.jpg")
const TEX_KK_PEACH := preload("res://arena3d/candy/textures/tex_kaykit_candy_peach.jpg")
const TEX_WOOD_A := preload("res://arena3d/candy/textures/tex_wood_cream_albedo.png")
const TEX_WOOD_N := preload("res://arena3d/candy/textures/tex_wood_cream_normal.png")
const TEX_STRIPE_A := preload("res://arena3d/candy/textures/tex_candy_stripe.png")

var _ambient_time: float = 0.0
var _sway_nodes: Array[Dictionary] = []
var _spin_nodes: Array[Node3D] = []
var _cloud_nodes: Array[Dictionary] = []
var _sun_light: DirectionalLight3D = null


func _ready() -> void:
	board_center = Vector3(0.0, 1.05, 0.20)
	base_camera_distance = 22.5
	creature_ref_height = 2.65
	_build_crisp_candy_environment()
	_build_wide_circular_candy_island()
	_build_virtual_long_rectangular_lands()
	_build_candy_world_landmarks()
	_optimize_shadow_casters(self)
	super._ready()


func _process(delta: float) -> void:
	super._process(delta)
	_ambient_time += delta
	for entry in _sway_nodes:
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			n.rotation.z = sin(_ambient_time * 1.35 + float(entry["phase"])) * float(entry["amp"])
	for sn in _spin_nodes:
		if is_instance_valid(sn):
			sn.rotation.y += delta * 0.35
	for ce in _cloud_nodes:
		var cn: Node3D = ce["node"]
		if is_instance_valid(cn):
			cn.position.x = float(ce["base_x"]) + sin(_ambient_time * float(ce["speed"])) * 2.2


func _make_crisp_tex_mat(tex: Texture2D, tint: Color = Color.WHITE, roughness_val: float = 0.80, uv_scale: float = 1.0, norm: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = roughness_val
	m.metallic = 0.0
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	if norm != null:
		m.normal_enabled = true
		m.normal_texture = norm
		m.normal_scale = 0.55
	return m


func _make_clean_pbr(col: Color, roughness_val: float = 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness_val
	m.metallic = 0.0
	return m


func _build_crisp_candy_environment() -> void:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	add_child(env_root)

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Bầu trời xanh nhạt dịu mắt đồng bộ từ chân trời lên đỉnh (không chói, không dải xanh đậm)
	sky_mat.sky_top_color = Color(0.56, 0.80, 0.94)
	sky_mat.sky_horizon_color = Color(0.66, 0.85, 0.96)
	sky_mat.sky_curve = 0.08
	sky_mat.ground_bottom_color = Color(0.50, 0.76, 0.92)
	sky_mat.ground_horizon_color = Color(0.62, 0.83, 0.95)
	sky_mat.sun_angle_max = 0.0
	sky.sky_material = sky_mat
	env.sky = sky
	# Ánh sáng ban ngày dịu ấm, không chói gắt, giữ trọn chiều sâu màu hồng kẹo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.34
	env.ambient_light_color = Color(0.58, 0.60, 0.76)
	env.ambient_light_energy = 0.20
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.74
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.05
	env.fog_enabled = false
	we.environment = env
	env_root.add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	_sun_light.light_energy = 0.68
	_sun_light.light_color = Color(1.0, 0.94, 0.86)
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 44.0
	_sun_light.shadow_bias = 0.035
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
	cam.far = 200.0
	pitch.add_child(cam)


func _build_wide_circular_candy_island() -> void:
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	add_child(terrain)

	# 1. Mặt biển soda xanh ngọc dịu mắt bao quanh đảo tròn
	var ocean := MeshInstance3D.new()
	ocean.name = "SparklingOcean"
	var o_plane := PlaneMesh.new()
	o_plane.size = Vector2(220.0, 220.0)
	ocean.mesh = o_plane
	ocean.position = Vector3(0.0, -2.55, -10.0)
	var o_mat := ShaderMaterial.new()
	o_mat.shader = SHADER_OCEAN
	o_mat.set_shader_parameter("shallow_color", Color(0.20, 0.68, 0.84))
	o_mat.set_shader_parameter("deep_color", Color(0.10, 0.42, 0.74))
	o_mat.set_shader_parameter("foam_color", Color(0.92, 0.94, 0.98))
	ocean.material_override = o_mat
	terrain.add_child(ocean)

	# 2. Thân vách đảo bánh gừng hình TRÒN rộng (radius = 16.8m)
	var cliff := MeshInstance3D.new()
	cliff.name = "CircularIslandCliff"
	var cliff_cyl := CylinderMesh.new()
	cliff_cyl.top_radius = ISLAND_RADIUS
	cliff_cyl.bottom_radius = ISLAND_RADIUS * 0.93
	cliff_cyl.height = 2.8
	cliff_cyl.radial_segments = 64
	cliff.mesh = cliff_cyl
	cliff.position = Vector3(0.0, -1.45, 0.0)
	cliff.material_override = _make_crisp_tex_mat(TEX_CLIFF_WAFER, Color(0.95, 0.88, 0.82), 0.84, 5.0)
	terrain.add_child(cliff)

	# 3. Mặt sân TRÒN rộng phủ thảm cỏ kẹo HỒNG DÂU vẽ tay sắc nét (không chói!)
	var top_disc := MeshInstance3D.new()
	top_disc.name = "CircularArenaFloor"
	var disc := CylinderMesh.new()
	disc.top_radius = ISLAND_RADIUS + 0.16
	disc.bottom_radius = ISLAND_RADIUS + 0.06
	disc.height = 0.36
	disc.radial_segments = 64
	top_disc.mesh = disc
	top_disc.position = Vector3(0.0, -0.18, 0.0)
	top_disc.material_override = _make_crisp_tex_mat(TEX_MEADOW_PINK, Color(0.97, 0.95, 0.96), 0.90, 5.5)
	terrain.add_child(top_disc)

	# 4. Vùng sân đấu tròn hồng phấn nhạt #F2C6D2 ở trung tâm (phẳng lì sát mặt sàn, không cục lồi!)
	var inner_court := MeshInstance3D.new()
	inner_court.name = "NaturalBattleCourt"
	var court_cyl := CylinderMesh.new()
	court_cyl.top_radius = 12.4
	court_cyl.bottom_radius = 12.6
	court_cyl.height = 0.03
	court_cyl.radial_segments = 64
	inner_court.mesh = court_cyl
	inner_court.position = Vector3(0.0, 0.004, 0.0)
	inner_court.material_override = _make_crisp_tex_mat(TEX_COURT_CREAM, Color(0.97, 0.95, 0.96), 0.90, 4.5)
	terrain.add_child(inner_court)

	# Đường chia ranh giới 2 phe rất mảnh & tinh tế trên mặt sàn
	var mid_line := MeshInstance3D.new()
	mid_line.name = "SubtleMidLine"
	var ml_quad := PlaneMesh.new()
	ml_quad.size = Vector2(15.6, 0.10)
	mid_line.mesh = ml_quad
	mid_line.position = Vector3(0.0, 0.022, 0.0)
	var ml_mat := StandardMaterial3D.new()
	ml_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ml_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ml_mat.albedo_color = Color(1.0, 0.92, 0.78, 0.45)
	mid_line.material_override = ml_mat
	terrain.add_child(mid_line)

	# 5. Lan can gỗ kem cong + chóp kẹo dâu kiểu Super Mario 3D World khép kín 360° quanh mép đảo tròn
	var railing := Node3D.new()
	railing.name = "MarioBalconyRailing"
	terrain.add_child(railing)
	var wood_mat := _make_crisp_tex_mat(TEX_WOOD_A, Color(0.90, 0.85, 0.84), 0.68, 1.5, TEX_WOOD_N)
	var cap_mat := _make_clean_pbr(Color(0.94, 0.72, 0.79), 0.30)

	var rail_r := ISLAND_RADIUS - 0.36
	var post_count := 24
	var prev_pos := Vector3.ZERO
	var has_prev := false
	for k in range(post_count + 1):
		var ang_deg := lerpf(0.0, 360.0, float(k) / float(post_count))
		var ang := deg_to_rad(ang_deg)
		var p := Vector3(cos(ang) * rail_r, 0.0, sin(ang) * rail_r)

		if k < post_count:
			var post := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.36, 0.96, 0.36)
			post.mesh = pb
			post.position = p + Vector3(0.0, 0.48, 0.0)
			post.rotation.y = -ang
			post.material_override = wood_mat
			railing.add_child(post)

			if k % 2 == 0:
				var cap := MeshInstance3D.new()
				var cs := SphereMesh.new()
				cs.radius = 0.20
				cs.height = 0.36
				cs.radial_segments = 10
				cs.rings = 6
				cap.mesh = cs
				cap.position = p + Vector3(0.0, 1.02, 0.0)
				cap.material_override = cap_mat
				railing.add_child(cap)

		if has_prev:
			var mid := (prev_pos + p) * 0.5
			var seg_len := prev_pos.distance_to(p) + 0.16
			var seg_ang := atan2(p.x - prev_pos.x, p.z - prev_pos.z)
			for hy in [0.36, 0.80]:
				var bar := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(0.18, 0.15, seg_len)
				bar.mesh = bb
				bar.position = mid + Vector3(0.0, hy, 0.0)
				bar.rotation.y = seg_ang
				bar.material_override = wood_mat
				railing.add_child(bar)
		prev_pos = p
		has_prev = true

	# 6. Các đảo kẹo tầng xa (vách bánh gừng + mặt cỏ kẹo hồng dâu)
	var distant_islands := [
		{"pos": Vector3(0.0, -4.2, -39.5), "r": 11.2, "h": 3.8}, # Đảo Nhà Socola trung tâm
		{"pos": Vector3(-25.5, -2.5, -29.0), "r": 8.4, "h": 3.4}, # Đảo Bánh Kem trái
		{"pos": Vector3(25.5, -2.5, -29.0), "r": 8.4, "h": 3.4},  # Đảo Bánh Kem phải
	]
	for di in distant_islands:
		var isl := Node3D.new()
		isl.position = di["pos"]
		terrain.add_child(isl)
		var base_c := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = float(di["r"])
		bc.bottom_radius = float(di["r"]) * 1.05
		bc.height = float(di["h"])
		bc.radial_segments = 28
		base_c.mesh = bc
		base_c.material_override = _make_crisp_tex_mat(TEX_CLIFF_WAFER, Color(0.95, 0.88, 0.82), 0.84, 3.0)
		isl.add_child(base_c)

		var top_c := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = float(di["r"]) + 0.25
		tc.bottom_radius = float(di["r"]) + 0.12
		tc.height = 0.55
		tc.radial_segments = 28
		top_c.mesh = tc
		top_c.position = Vector3(0.0, float(di["h"]) * 0.5 + 0.18, 0.0)
		top_c.material_override = _make_crisp_tex_mat(TEX_MEADOW_PINK, Color(0.97, 0.95, 0.96), 0.90, 3.5)
		isl.add_child(top_c)


func _build_virtual_long_rectangular_lands() -> void:
	var anchors_root := Node3D.new()
	anchors_root.name = "LandAnchors"
	add_child(anchors_root)

	var pads_root := Node3D.new()
	pads_root.name = "LandPads"
	add_child(pads_root)

	for i in range(5):
		var x := (float(i) - 2.0) * SLOT_SPACING_X
		for side in [
			{"team": GameState.TEAM_ENEMY, "prefix": "Enemy", "z": -ROW_OFFSET_Z},
			{"team": GameState.TEAM_PLAYER, "prefix": "Player", "z": ROW_OFFSET_Z},
		]:
			var pad := Arena3DLandPad.new()
			pad.name = "%sPad%d" % [side["prefix"], i]
			pad.team = side["team"]
			pad.land_index = i
			pad.virtual_mode = true
			pad.pad_half_width = LAND_WIDTH * 0.5
			pad.pad_half_depth = LAND_LENGTH * 0.5
			pad.pad_surface_y = 0.02
			pad.position = Vector3(x, 0.0, float(side["z"]))
			pads_root.add_child(pad)

			var anchor := Marker3D.new()
			anchor.name = "%s%d" % [side["prefix"], i]
			anchor.position = Vector3(x, 0.02, float(side["z"]))
			anchors_root.add_child(anchor)


func _build_candy_world_landmarks() -> void:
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

	# --- A. CÔNG TRÌNH CHÍNH AAA TỪ refergraphic ---
	# 1. Nhà Bánh Gừng / Socola KHỔNG LỒ to bằng cả đảo hậu cảnh trung tâm (quay 90° theo chiều kim đồng hồ hướng mặt trước về người chơi) + Cầu vồng pastel dịu phía sau
	_spawn_crisp_glb(bg, "res://arena3d/candy/models/gingerbread_house.glb", Vector3(0.0, -2.05, -39.5), Vector3(0, -90, 0), 1.98)
	_build_pastel_rainbow(bg, Vector3(0.0, -1.6, -45.5), 18.5)

	# 2. 2 Ngôi Nhà Bánh Kem 3D KHỔNG LỒ đặt lên 2 hòn đảo 2 bên ở ngoài (góc nhìn thoáng, không bị cây che)
	_spawn_crisp_glb(bg, "res://arena3d/candy/models/hero_cake.glb", Vector3(-25.5, -0.25, -29.0), Vector3(0, 26, 0), 2.75)
	_spawn_crisp_glb(bg, "res://arena3d/candy/models/hero_cake.glb", Vector3(25.5, -0.25, -29.0), Vector3(0, -26, 0), 2.75)

	# --- B. CÂY SAKURA 3D, CÂY KẸO BÔNG & CÂY KAYKIT PHỦ MÀU CANDY SẮC NÉT ---
	# Cây hoa anh đào Sakura 3D từ Nature_Library_1087 bao quanh viền đảo (giữ thoáng tầm nhìn ra 2 đảo bánh kem)
	var sakura_trees := [
		{"m": "sakura_tree_2.glb", "p": Vector3(-13.2, 0.0, -6.2), "r": 18.0, "s": 1.12},
		{"m": "sakura_tree_2.glb", "p": Vector3(13.2, 0.0, -6.2), "r": -22.0, "s": 1.12},
		{"m": "sakura_tree_1.glb", "p": Vector3(-14.4, 0.0, 1.4), "r": 42.0, "s": 1.08},
		{"m": "sakura_tree_1.glb", "p": Vector3(14.4, 0.0, 1.4), "r": -38.0, "s": 1.08},
		{"m": "sakura_tree_1.glb", "p": Vector3(-7.6, 0.0, -13.0), "r": -15.0, "s": 1.04},
		{"m": "sakura_tree_1.glb", "p": Vector3(7.6, 0.0, -13.0), "r": 25.0, "s": 1.04},
		{"m": "sakura_tree_1.glb", "p": Vector3(-31.5, 0.08, -29.5), "r": 35.0, "s": 1.48},
		{"m": "sakura_tree_1.glb", "p": Vector3(31.5, 0.08, -29.5), "r": -35.0, "s": 1.48},
	]
	for idx in range(sakura_trees.size()):
		var st = sakura_trees[idx]
		var pn := bg if float(st["p"].z) < -16.0 else mg
		var sn := _spawn_crisp_glb(pn, "res://arena3d/candy/models/%s" % st["m"], st["p"], Vector3(0, float(st["r"]), 0), float(st["s"]))
		if sn != null:
			_sway_nodes.append({"node": sn, "phase": float(idx) * 0.9 + 0.3, "amp": 0.018})

	var cotton_trees := [
		{"p": Vector3(-13.8, 0.0, -3.2), "r": 20.0, "s": 1.08},
		{"p": Vector3(13.8, 0.0, -3.2), "r": -25.0, "s": 1.08},
		{"p": Vector3(-8.8, 0.0, -12.6), "r": 40.0, "s": 1.02},
		{"p": Vector3(8.8, 0.0, -12.6), "r": -35.0, "s": 1.02},
	]
	# Tint tán cây kẹo bông ấm hồng-dâu dịu (tránh ngả trắng xám)
	for idx in range(cotton_trees.size()):
		var ct = cotton_trees[idx]
		var pn := bg if float(ct["p"].z) < -16.0 else mg
		var node := _spawn_crisp_glb(pn, "res://arena3d/candy/models/candy_cotton_tree.glb", ct["p"], Vector3(0, float(ct["r"]), 0), float(ct["s"]))
		if node != null:
			_tint_cotton_tree_pink(node)
			_sway_nodes.append({"node": node, "phase": float(idx) * 1.1, "amp": 0.020})

	# Cây KayKit sắc nét phủ bảng màu Candy (Hồng dâu, Bạc hà, Đào kem) — giữ khoảng cách thoáng với kẹo mút
	var kk_trees := [
		{"m": "kaykit_tree_1.glb", "t": TEX_KK_PINK, "p": Vector3(-10.4, 0.0, -11.4), "r": 25.0, "s": 0.95},
		{"m": "kaykit_tree_2.glb", "t": TEX_KK_MINT, "p": Vector3(-14.6, 0.0, 3.6), "r": 50.0, "s": 0.95},
		{"m": "kaykit_tree_1.glb", "t": TEX_KK_PINK, "p": Vector3(10.4, 0.0, -11.4), "r": -25.0, "s": 0.95},
		{"m": "kaykit_tree_2.glb", "t": TEX_KK_MINT, "p": Vector3(14.6, 0.0, 3.6), "r": -50.0, "s": 0.95},
	]
	for idx in range(kk_trees.size()):
		var kt = kk_trees[idx]
		var pn := bg if float(kt["p"].z) < -16.0 else mg
		var tn := _spawn_crisp_glb(pn, "res://arena3d/candy/models/%s" % kt["m"], kt["p"], Vector3(0, float(kt["r"]), 0), float(kt["s"]), kt["t"])
		if tn != null:
			_sway_nodes.append({"node": tn, "phase": float(idx) * 0.8 + 0.5, "amp": 0.018})

	# Bụi cây hoa Azalea & bụi KayKit dọc viền lan can
	var bush_pts := [
		{"p": Vector3(-13.2, 0.0, -5.6), "t": TEX_KK_PINK},
		{"p": Vector3(13.2, 0.0, -5.6), "t": TEX_KK_PINK},
		{"p": Vector3(-9.6, 0.0, -12.4), "t": TEX_KK_MINT},
		{"p": Vector3(9.6, 0.0, -12.4), "t": TEX_KK_MINT},
		{"p": Vector3(-13.6, 0.0, 0.4), "t": TEX_KK_PEACH},
		{"p": Vector3(13.6, 0.0, 0.4), "t": TEX_KK_PEACH},
	]
	for b in bush_pts:
		_spawn_crisp_glb(mg, "res://arena3d/candy/models/kaykit_bush_1.glb", b["p"], Vector3(0, float(b["p"].x) * 10.0, 0), 1.02, b["t"])

	for az in [
		{"p": Vector3(-12.2, 0.0, -10.0), "r": 15.0, "s": 1.12},
		{"p": Vector3(12.2, 0.0, -10.0), "r": -20.0, "s": 1.12},
		{"p": Vector3(-14.4, 0.0, -0.8), "r": 45.0, "s": 1.05},
		{"p": Vector3(14.4, 0.0, -0.8), "r": -40.0, "s": 1.05},
	]:
		_spawn_crisp_glb(mg, "res://arena3d/candy/models/azalea_bush_pink.glb", az["p"], Vector3(0, float(az["r"]), 0), float(az["s"]))

	# --- B2. THẢM CỎ 3D MÀU HỒNG NHẠT DÀY ĐẶC (MultiMeshInstance3D — tối ưu chỉ 2 draw call) ---
	_build_pink_grass_meadow(mg)

	# --- B3. LỚP TUYẾT HỒNG NHẠT PHỦ NHẸ QUANH VIỀN ĐẢO & GỐC CÂY ---
	_build_pink_snow_layers(mg)

	# --- C. KẸO MÚT XOẮN THẮT NƠ (ĐẶT TÁCH BIỆT HOÀN TOÀN KHỎI CÂY, KHÔNG OVERLAP!), DONUT, MACARON & GẬY KẸO ---
	var lollies := [
		{"m": "candy_lollipop_pink.glb", "p": Vector3(-3.0, 0.0, -13.6), "r": 12.0, "s": 0.92},
		{"m": "candy_lollipop_mint.glb", "p": Vector3(3.0, 0.0, -13.6), "r": -12.0, "s": 0.92},
		{"m": "candy_lollipop_mint.glb", "p": Vector3(-12.6, 0.0, 6.2), "r": 32.0, "s": 0.84},
		{"m": "candy_lollipop_pink.glb", "p": Vector3(12.6, 0.0, 6.2), "r": -32.0, "s": 0.84},
	]
	for l in lollies:
		var ln := _spawn_crisp_glb(mg, "res://arena3d/candy/models/%s" % l["m"], l["p"], Vector3(0, float(l["r"]), 0), float(l["s"]))
		if ln != null:
			_spin_nodes.append(ln)

	# Donut men dâu rắc cốm 3D & Tháp Macaron Pháp ở 2 bên góc tiền cảnh ngoài vùng chơi
	_spawn_crisp_glb(fg, "res://arena3d/candy/models/candy_donut_hq.glb", Vector3(-11.4, 0.0, 7.6), Vector3(12, 24, 0), 0.95)
	_spawn_crisp_glb(fg, "res://arena3d/candy/models/candy_donut_hq.glb", Vector3(11.4, 0.0, 7.6), Vector3(12, -24, 0), 0.95)
	_spawn_crisp_glb(fg, "res://arena3d/candy/models/candy_macaron_hq.glb", Vector3(-13.4, 0.0, 6.8), Vector3(0, 18, 0), 0.92)
	_spawn_crisp_glb(fg, "res://arena3d/candy/models/candy_macaron_hq.glb", Vector3(13.4, 0.0, 6.8), Vector3(0, -18, 0), 0.92)

	# Gậy kẹo móc sọc đỏ-xanh-trắng sắc nét trích xuất trực tiếp từ model Nhà Bánh Gừng
	for cane in [
		{"pos": Vector3(-5.2, 0.0, -13.8), "rot": 22.0, "sc": 1.15},
		{"pos": Vector3(5.2, 0.0, -13.8), "rot": -22.0, "sc": 1.15},
		{"pos": Vector3(-12.6, 0.0, 8.8), "rot": 38.0, "sc": 1.05},
		{"pos": Vector3(12.6, 0.0, 8.8), "rot": -38.0, "sc": 1.05},
	]:
		_spawn_crisp_glb(mg, "res://arena3d/candy/models/candy_cane_single_hq.glb", cane["pos"], Vector3(0.0, float(cane["rot"]), 0.0), float(cane["sc"]))

	_build_clean_clouds(bg)


func _spawn_crisp_glb(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3, uniform_scale: float, override_albedo_tex: Texture2D = null) -> Node3D:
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
	_apply_crisp_filtering_recursive(inst, override_albedo_tex)
	return inst


func _tint_cotton_tree_pink(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for s in range(mi.get_surface_override_material_count()):
			var m := mi.get_surface_override_material(s)
			if m is BaseMaterial3D:
				var bm := m as BaseMaterial3D
				if "CottonPink" in bm.resource_name:
					bm.albedo_color = Color(0.95, 0.78, 0.83)
				elif "CottonRose" in bm.resource_name:
					bm.albedo_color = Color(0.92, 0.72, 0.79)
				elif "CottonCream" in bm.resource_name:
					bm.albedo_color = Color(0.98, 0.87, 0.91)
	for ch in node.get_children():
		_tint_cotton_tree_pink(ch)


func _apply_crisp_filtering_recursive(node: Node, override_albedo_tex: Texture2D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is BaseMaterial3D:
					var dup := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					if override_albedo_tex != null:
						dup.albedo_texture = override_albedo_tex
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_apply_crisp_filtering_recursive(ch, override_albedo_tex)


func _build_pastel_rainbow(parent: Node3D, center: Vector3, radius: float) -> void:
	var arch := Node3D.new()
	arch.name = "RainbowArch"
	arch.position = center
	parent.add_child(arch)
	var colors := [
		Color(0.92, 0.40, 0.50, 0.62),
		Color(0.95, 0.66, 0.34, 0.62),
		Color(0.96, 0.88, 0.42, 0.62),
		Color(0.46, 0.82, 0.58, 0.62),
		Color(0.38, 0.72, 0.92, 0.62),
		Color(0.72, 0.54, 0.90, 0.62),
	]
	for idx in range(colors.size()):
		var band := MeshInstance3D.new()
		var t := TorusMesh.new()
		var r := radius - idx * 0.38
		t.inner_radius = r - 0.19
		t.outer_radius = r + 0.19
		t.rings = 36
		t.ring_segments = 8
		band.mesh = t
		band.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = colors[idx]
		band.material_override = mat
		arch.add_child(band)


func _build_pink_grass_meadow(parent: Node3D) -> void:
	# Rải dày đặc 136 bụi cỏ 3D màu hồng nhạt xung quanh viền sân đấu bằng MultiMeshInstance3D (chỉ 2 draw call!)
	var grass_paths := [
		"res://arena3d/candy/models/pink_grass_1.glb",
		"res://arena3d/candy/models/pink_grass_2.glb",
	]
	var meshes: Array[Mesh] = []
	for gp in grass_paths:
		meshes.append(_extract_first_mesh_from_glb(gp))

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var transforms_a: Array[Transform3D] = []
	var transforms_b: Array[Transform3D] = []

	# Vòng ngoài đầy đặn quanh toàn bộ mặt cỏ hồng (radius 12.5m .. 16.2m, giữ đúng ngân sách tam giác <= 150k)
	var rings := [
		{"r_min": 12.5, "r_max": 13.6, "count": 28, "s_min": 1.05, "s_max": 1.48},
		{"r_min": 13.7, "r_max": 15.0, "count": 34, "s_min": 1.15, "s_max": 1.62},
		{"r_min": 15.1, "r_max": 16.3, "count": 24, "s_min": 1.00, "s_max": 1.45},
	]
	for ring in rings:
		var cnt: int = int(ring["count"])
		for i in range(cnt):
			var base_ang := (float(i) / float(cnt)) * TAU + rng.randf_range(-0.08, 0.08)
			var rad := rng.randf_range(float(ring["r_min"]), float(ring["r_max"]))
			var px := cos(base_ang) * rad
			var pz := sin(base_ang) * rad
			# Bỏ qua dải sát đáy camera nhất để không che tầm nhìn bài trên tay
			if pz > 13.8 and absf(px) < 6.5:
				continue
			var sc := rng.randf_range(float(ring["s_min"]), float(ring["s_max"]))
			var yaw := rng.randf_range(0.0, TAU)
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.15), sc))
			var xform := Transform3D(b, Vector3(px, 0.0, pz))
			if (i % 3) != 0:
				transforms_a.append(xform)
			else:
				transforms_b.append(xform)

	var batches := [
		{"mesh": meshes[0], "xforms": transforms_a, "name": "PinkGrassMultiMeshA"},
		{"mesh": meshes[1], "xforms": transforms_b, "name": "PinkGrassMultiMeshB"},
	]
	for batch in batches:
		var m: Mesh = batch["mesh"]
		var xfs: Array = batch["xforms"]
		if m == null or xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = xfs.size()
		for k in range(xfs.size()):
			mm.set_instance_transform(k, xfs[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = batch["name"]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


func _extract_first_mesh_from_glb(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var root := packed.instantiate()
	var found := _find_mesh_recursive(root)
	root.free()
	return found


func _find_mesh_recursive(node: Node) -> Mesh:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			return mi.mesh
	for ch in node.get_children():
		var res := _find_mesh_recursive(ch)
		if res != null:
			return res
	return null


func _build_pink_snow_layers(parent: Node3D) -> void:
	# Phủ vài lớp tuyết hồng phấn nhạt #F2C6D2 (từ model snow_bgr trong refergraphic) dọc mép đảo & gốc cây
	var snow_mat := _make_clean_pbr(Color(0.95, 0.81, 0.86), 0.84)
	var layers := [
		{"m": "pink_snow_layer.glb", "p": Vector3(-12.2, -0.06, -10.8), "r": 24.0, "s": Vector3(1.10, 0.45, 0.98)},
		{"m": "pink_snow_layer.glb", "p": Vector3(12.2, -0.06, -10.8), "r": -24.0, "s": Vector3(1.10, 0.45, 0.98)},
		{"m": "pink_snow_layer.glb", "p": Vector3(-14.5, -0.06, -2.0), "r": 72.0, "s": Vector3(1.00, 0.42, 0.90)},
		{"m": "pink_snow_layer.glb", "p": Vector3(14.5, -0.06, -2.0), "r": -72.0, "s": Vector3(1.00, 0.42, 0.90)},
		{"m": "pink_snow_layer.glb", "p": Vector3(0.0, -0.06, -14.8), "r": 5.0, "s": Vector3(1.22, 0.40, 0.88)},
		{"m": "pink_snow_mound.glb", "p": Vector3(-13.6, -0.05, 5.8), "r": 35.0, "s": Vector3(1.00, 0.36, 1.00)},
		{"m": "pink_snow_mound.glb", "p": Vector3(13.6, -0.05, 5.8), "r": -35.0, "s": Vector3(1.00, 0.36, 1.00)},
		{"m": "pink_snow_mound.glb", "p": Vector3(-8.4, -0.05, -13.6), "r": 12.0, "s": Vector3(1.05, 0.38, 0.90)},
		{"m": "pink_snow_mound.glb", "p": Vector3(8.4, -0.05, -13.6), "r": -12.0, "s": Vector3(1.05, 0.38, 0.90)},
	]
	for sl in layers:
		var node := _spawn_crisp_glb(parent, "res://arena3d/candy/models/%s" % sl["m"], sl["p"], Vector3(0, float(sl["r"]), 0), 1.0)
		if node != null:
			node.scale = sl["s"]
			_override_material_recursive(node, snow_mat)


func _override_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(s, mat)
	for ch in node.get_children():
		_override_material_recursive(ch, mat)


func _build_crisp_candy_cane(parent: Node3D, pos: Vector3, rot_y: float, sc_val: float) -> void:
	var cane := Node3D.new()
	cane.position = pos
	cane.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	cane.scale = Vector3.ONE * sc_val
	parent.add_child(cane)

	# Sọc đỏ-trắng bản TO, ít sọc hơn nhiều để nhìn rõ ràng, không rối mắt
	var mat_shaft := _make_crisp_tex_mat(TEX_STRIPE_A, Color(0.96, 0.94, 0.94), 0.24, 0.52)
	var mat_hook := _make_crisp_tex_mat(TEX_STRIPE_A, Color(0.96, 0.94, 0.94), 0.24, 0.22)
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.17
	cyl.bottom_radius = 0.17
	cyl.height = 1.9
	cyl.radial_segments = 16
	shaft.mesh = cyl
	shaft.position = Vector3(0.0, 0.95, 0.0)
	shaft.material_override = mat_shaft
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
		sc.top_radius = 0.17
		sc.bottom_radius = 0.17
		sc.height = p0.distance_to(p1) + 0.06
		sc.radial_segments = 14
		seg.mesh = sc
		seg.position = (p0 + p1) * 0.5
		var dir := (p1 - p0).normalized()
		seg.rotation.z = atan2(-dir.x, dir.y)
		seg.material_override = mat_hook
		cane.add_child(seg)


func _build_clean_clouds(parent: Node3D) -> void:
	# Rải 11 đám mây cumulus 3D KHỔNG LỒ ngoài vùng biển trống (khoảng trống > 18m so với mọi đảo, tuyệt đối không overlap!)
	var cloud_specs := [
		# Dải mây chân trời cực đại phía sau 3 đảo kẹo (z = -58..-72, tách hẳn đảo trung tâm z=-39.5 & 2 đảo bên z=-29)
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(-26.0, -1.8, -62.0), "r": 12.0, "s": 1.95, "sp": 0.06},
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(26.0, -1.8, -62.0), "r": -12.0, "s": 1.95, "sp": 0.06},
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(0.0, -1.0, -72.0), "r": 0.0, "s": 2.40, "sp": 0.05},
		{"m": "candy_cloud_giant_1.glb", "p": Vector3(-52.0, -1.6, -46.0), "r": 26.0, "s": 2.00, "sp": 0.07},
		{"m": "candy_cloud_giant_1.glb", "p": Vector3(52.0, -1.6, -46.0), "r": -26.0, "s": 2.00, "sp": 0.07},
		# Mây lớn trên mặt biển trống 2 bên sườn đảo (x = ±46m, cách mép đảo 16.8m gần 30m — không bao giờ đè lên đảo/cây!)
		{"m": "candy_cloud_giant_1.glb", "p": Vector3(-46.0, -2.0, -6.0), "r": 72.0, "s": 1.75, "sp": 0.09},
		{"m": "candy_cloud_giant_1.glb", "p": Vector3(46.0, -2.0, -6.0), "r": -72.0, "s": 1.75, "sp": 0.09},
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(-42.0, -2.2, 22.0), "r": 115.0, "s": 1.85, "sp": 0.08},
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(42.0, -2.2, 22.0), "r": -115.0, "s": 1.85, "sp": 0.08},
		# Mây phía sau lưng camera cho chế độ quay 360 độ hoàn chỉnh
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(-18.0, -1.8, 46.0), "r": 165.0, "s": 1.95, "sp": 0.07},
		{"m": "candy_cloud_giant_2.glb", "p": Vector3(18.0, -1.8, 46.0), "r": -165.0, "s": 1.95, "sp": 0.07},
	]
	for idx in range(cloud_specs.size()):
		var cs = cloud_specs[idx]
		var cl := _spawn_crisp_glb(
			parent,
			"res://arena3d/candy/models/%s" % cs["m"],
			cs["p"],
			Vector3(0.0, float(cs["r"]), 0.0),
			float(cs["s"])
		)
		if cl != null:
			cl.name = "GiantCloud_%d" % idx
			_cloud_nodes.append({"node": cl, "base_x": cs["p"].x, "speed": float(cs["sp"])})


func _optimize_shadow_casters(node: Node) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.position.z < -18.0 or (node.get_parent() != null and node.get_parent().name in ["Background", "SparklingOcean"]):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_optimize_shadow_casters(ch)
