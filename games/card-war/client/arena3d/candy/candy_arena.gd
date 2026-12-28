extends Arena3DSceneBase

## Bản đồ Chiến Trường 3D: Vương Quốc Kẹo (Candy 3D) — Phong cách Super Mario 3D World sắc nét
## • Đảo tròn rộng lớn (radius 16.2m) phủ cỏ xanh vẽ tay sắc nét (từ Stylized Nature Diorama),
##   vách đất tầng, lan can gỗ kem cong nổi trên biển xanh ngọc dịu mắt.
## • Sử dụng trực tiếp các model 3D sắc nét trích xuất từ assets/refergraphic:
##   Gingerbread Candy House, 3D Hero Cake, và bộ cây/bụi/đá KayKit Forest Nature Pack.
## • 10 Ô Land là Ô ẢO PHẲNG VÔ HÌNH trên mặt sàn (chiều dài gấp đôi: 2.65m x 5.80m),
##   quái vật đứng trực tiếp lên thảm cỏ chiến trường; ô chỉ sáng viền + phủ nhẹ khi chọn/kéo thả bài hoặc có hiệu ứng ô đất.

const SLOT_SPACING_X := 3.12
const ROW_OFFSET_Z := 3.05
const LAND_WIDTH := 2.86
const LAND_LENGTH := 5.75
const ISLAND_RADIUS := 16.8

const SHADER_OCEAN := preload("res://arena3d/candy/shaders/mario_ocean.gdshader")

const TEX_GRASS_CRISP := preload("res://arena3d/candy/textures/tex_grass_crisp.jpg")
const TEX_DIRT_CRISP := preload("res://arena3d/candy/textures/tex_dirt_crisp.jpg")
const TEX_WOOD_A := preload("res://arena3d/candy/textures/tex_wood_cream_albedo.png")
const TEX_WOOD_N := preload("res://arena3d/candy/textures/tex_wood_cream_normal.png")
const TEX_STRIPE_A := preload("res://arena3d/candy/textures/tex_candy_stripe.png")

var _ambient_time: float = 0.0
var _sway_nodes: Array[Dictionary] = []
var _cloud_nodes: Array[Dictionary] = []
var _sun_light: DirectionalLight3D = null


func _ready() -> void:
	board_center = Vector3(0.0, 1.05, 0.20)
	base_camera_distance = 22.5
	creature_ref_height = 2.65
	_build_crisp_mario_environment()
	_build_wide_circular_island()
	_build_virtual_long_rectangular_lands()
	_build_crisp_refergraphic_world()
	_optimize_shadow_casters(self)
	super._ready()


func _process(delta: float) -> void:
	super._process(delta)
	_ambient_time += delta
	for entry in _sway_nodes:
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			n.rotation.z = sin(_ambient_time * 1.3 + float(entry["phase"])) * float(entry["amp"])
	for ce in _cloud_nodes:
		var cn: Node3D = ce["node"]
		if is_instance_valid(cn):
			cn.position.x = float(ce["base_x"]) + sin(_ambient_time * float(ce["speed"])) * 2.2


func _make_crisp_tex_mat(tex: Texture2D, tint: Color = Color.WHITE, roughness_val: float = 0.78, uv_scale: float = 1.0, norm: Texture2D = null) -> StandardMaterial3D:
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


func _build_crisp_mario_environment() -> void:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	add_child(env_root)

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Bầu trời xanh tự nhiên, dịu mắt, không chói gắt
	sky_mat.sky_top_color = Color(0.14, 0.46, 0.84)
	sky_mat.sky_horizon_color = Color(0.56, 0.80, 0.96)
	sky_mat.ground_bottom_color = Color(0.08, 0.40, 0.74)
	sky_mat.ground_horizon_color = Color(0.42, 0.72, 0.90)
	sky_mat.sun_angle_max = 12.0
	sky.sky_material = sky_mat
	env.sky = sky
	# Cân bằng ánh sáng chuẩn Nintendo: nắng ấm vừa đủ, bóng xanh dịu, tuyệt đối không cháy trắng
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_color = Color(0.46, 0.66, 0.88)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.90
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.08
	env.fog_enabled = false
	we.environment = env
	env_root.add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	_sun_light.light_energy = 0.92
	_sun_light.light_color = Color(1.0, 0.96, 0.88)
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


func _build_wide_circular_island() -> void:
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	add_child(terrain)

	# 1. Mặt biển xanh ngọc dịu mắt bao quanh đảo tròn
	var ocean := MeshInstance3D.new()
	ocean.name = "SparklingOcean"
	var o_plane := PlaneMesh.new()
	o_plane.size = Vector2(220.0, 220.0)
	ocean.mesh = o_plane
	ocean.position = Vector3(0.0, -2.55, -10.0)
	var o_mat := ShaderMaterial.new()
	o_mat.shader = SHADER_OCEAN
	o_mat.set_shader_parameter("shallow_color", Color(0.14, 0.62, 0.82))
	o_mat.set_shader_parameter("deep_color", Color(0.07, 0.36, 0.70))
	o_mat.set_shader_parameter("foam_color", Color(0.84, 0.94, 0.98))
	ocean.material_override = o_mat
	terrain.add_child(ocean)

	# 2. Thân vách đảo đất/đá ấm áp hình TRÒN rộng (radius = 16.2m)
	var cliff := MeshInstance3D.new()
	cliff.name = "CircularIslandCliff"
	var cliff_cyl := CylinderMesh.new()
	cliff_cyl.top_radius = ISLAND_RADIUS
	cliff_cyl.bottom_radius = ISLAND_RADIUS * 0.93
	cliff_cyl.height = 2.8
	cliff_cyl.radial_segments = 64
	cliff.mesh = cliff_cyl
	cliff.position = Vector3(0.0, -1.45, 0.0)
	cliff.material_override = _make_crisp_tex_mat(TEX_DIRT_CRISP, Color(0.96, 0.86, 0.74), 0.85, 5.0)
	terrain.add_child(cliff)

	# 3. Mặt sân TRÒN rộng phủ cỏ xanh vẽ tay sắc nét chuẩn Super Mario 3D World!
	var top_disc := MeshInstance3D.new()
	top_disc.name = "CircularArenaFloor"
	var disc := CylinderMesh.new()
	disc.top_radius = ISLAND_RADIUS + 0.16
	disc.bottom_radius = ISLAND_RADIUS + 0.06
	disc.height = 0.36
	disc.radial_segments = 64
	top_disc.mesh = disc
	top_disc.position = Vector3(0.0, -0.18, 0.0)
	top_disc.material_override = _make_crisp_tex_mat(TEX_GRASS_CRISP, Color(0.84, 0.94, 0.78), 0.88, 6.0)
	terrain.add_child(top_disc)

	# 4. Sân đấu đất mịn tròn ở giữa tạo vùng đứng tự nhiên cho 10 quái vật (phẳng lì sát cỏ, không có cục lồi!)
	var inner_court := MeshInstance3D.new()
	inner_court.name = "NaturalBattleCourt"
	var court_cyl := CylinderMesh.new()
	court_cyl.top_radius = 11.4
	court_cyl.bottom_radius = 11.6
	court_cyl.height = 0.03
	court_cyl.radial_segments = 64
	inner_court.mesh = court_cyl
	inner_court.position = Vector3(0.0, 0.004, 0.0)
	inner_court.material_override = _make_crisp_tex_mat(TEX_DIRT_CRISP, Color(0.96, 0.90, 0.78), 0.90, 4.5)
	terrain.add_child(inner_court)

	# Đường chia ranh giới giữa sân rất mảnh & tinh tế trên mặt đất
	var mid_line := MeshInstance3D.new()
	mid_line.name = "SubtleMidLine"
	var ml_quad := PlaneMesh.new()
	ml_quad.size = Vector2(15.2, 0.10)
	mid_line.mesh = ml_quad
	mid_line.position = Vector3(0.0, 0.022, 0.0)
	var ml_mat := StandardMaterial3D.new()
	ml_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ml_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ml_mat.albedo_color = Color(1.0, 0.95, 0.78, 0.42)
	mid_line.material_override = ml_mat
	terrain.add_child(mid_line)

	# 5. Lan can gỗ kem cong kiểu Super Mario 3D World bao quanh mép đảo tròn
	var railing := Node3D.new()
	railing.name = "MarioBalconyRailing"
	terrain.add_child(railing)
	var wood_mat := _make_crisp_tex_mat(TEX_WOOD_A, Color(0.92, 0.86, 0.78), 0.68, 1.5, TEX_WOOD_N)
	var cap_mat := _make_clean_pbr(Color(0.84, 0.34, 0.42), 0.28)

	var rail_r := ISLAND_RADIUS - 0.36
	var post_count := 16
	var prev_pos := Vector3.ZERO
	var has_prev := false
	for k in range(post_count + 1):
		var ang_deg := lerpf(-210.0, 30.0, float(k) / float(post_count))
		var ang := deg_to_rad(ang_deg)
		var p := Vector3(cos(ang) * rail_r, 0.0, sin(ang) * rail_r)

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
			cs.radial_segments = 12
			cs.rings = 8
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

	# 6. Các đảo tầng xa kiểu Super Mario 3D World (cỏ xanh + vách đất sắc nét)
	var distant_islands := [
		{"pos": Vector3(0.0, -2.5, -28.0), "r": 9.2, "h": 3.4}, # Đảo Nhà Bánh Gừng trung tâm
		{"pos": Vector3(-22.0, -2.0, -24.5), "r": 7.5, "h": 3.4},
		{"pos": Vector3(22.0, -2.0, -24.5), "r": 7.5, "h": 3.4},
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
		base_c.material_override = _make_crisp_tex_mat(TEX_DIRT_CRISP, Color(0.94, 0.84, 0.72), 0.85, 3.0)
		isl.add_child(base_c)

		var top_c := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = float(di["r"]) + 0.25
		tc.bottom_radius = float(di["r"]) + 0.12
		tc.height = 0.55
		tc.radial_segments = 28
		top_c.mesh = tc
		top_c.position = Vector3(0.0, float(di["h"]) * 0.5 + 0.18, 0.0)
		top_c.material_override = _make_crisp_tex_mat(TEX_GRASS_CRISP, Color(0.82, 0.92, 0.76), 0.88, 3.5)
		isl.add_child(top_c)


func _build_virtual_long_rectangular_lands() -> void:
	var anchors_root := Node3D.new()
	anchors_root.name = "LandAnchors"
	add_child(anchors_root)

	var pads_root := Node3D.new()
	pads_root.name = "LandPads"
	add_child(pads_root)

	# 10 Ô Land là Ô ẢO PHẲNG (virtual_mode = true, dài gấp đôi: 2.64m x 5.75m),
	# hoàn toàn vô hình khi bình thường để quái đứng tự nhiên trực tiếp trên sàn đấu!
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


func _build_crisp_refergraphic_world() -> void:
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

	# --- A. CÁC MODEL AAA SẮC NÉT TRÍCH XUẤT TỪ assets/refergraphic ---
	# 1. Nhà Bánh Gừng Kẹo (Gingerbread House AAA từ refergraphic) trên đảo tầng phía sau (thấy trọn mái nhà dưới HUD)
	_spawn_crisp_glb(bg, "res://arena3d/candy/models/gingerbread_house.glb", Vector3(0.0, -0.55, -27.2), Vector3(0, 0, 0), 1.18)

	# 2. Bánh Kem 3D AAA (12-Cake từ refergraphic) đặt hai bên mép sau đảo tròn
	_spawn_crisp_glb(mg, "res://arena3d/candy/models/hero_cake.glb", Vector3(-12.2, 0.0, -7.2), Vector3(0, 28, 0), 1.05)
	_spawn_crisp_glb(mg, "res://arena3d/candy/models/hero_cake.glb", Vector3(12.2, 0.0, -7.2), Vector3(0, -28, 0), 1.05)

	# 3. Bộ Cây, Bụi Hoa & Đá KayKit Forest Nature Pack sắc nét bao quanh đảo tròn & đảo xa
	var trees := [
		{"m": "kaykit_tree_1.glb", "p": Vector3(-13.2, 0.0, -2.5), "r": 15.0, "s": 1.15},
		{"m": "kaykit_tree_2.glb", "p": Vector3(-11.4, 0.0, -10.0), "r": 45.0, "s": 1.05},
		{"m": "kaykit_tree_3.glb", "p": Vector3(-6.2, 0.0, -13.2), "r": -20.0, "s": 1.10},
		{"m": "kaykit_tree_3.glb", "p": Vector3(6.2, 0.0, -13.2), "r": 30.0, "s": 1.10},
		{"m": "kaykit_tree_2.glb", "p": Vector3(11.4, 0.0, -10.0), "r": -40.0, "s": 1.05},
		{"m": "kaykit_tree_1.glb", "p": Vector3(13.2, 0.0, -2.5), "r": -15.0, "s": 1.15},
		{"m": "kaykit_tree_2.glb", "p": Vector3(-13.4, 0.0, 3.6), "r": 60.0, "s": 0.95},
		{"m": "kaykit_tree_2.glb", "p": Vector3(13.4, 0.0, 3.6), "r": -60.0, "s": 0.95},
		# Cây trên 2 đảo xa
		{"m": "kaykit_tree_1.glb", "p": Vector3(-20.0, 0.1, -23.0), "r": 12.0, "s": 1.65},
		{"m": "kaykit_tree_3.glb", "p": Vector3(-24.5, 0.1, -26.0), "r": 70.0, "s": 1.50},
		{"m": "kaykit_tree_1.glb", "p": Vector3(20.0, 0.1, -23.0), "r": -12.0, "s": 1.65},
		{"m": "kaykit_tree_3.glb", "p": Vector3(24.5, 0.1, -26.0), "r": -70.0, "s": 1.50},
	]
	for idx in range(trees.size()):
		var t = trees[idx]
		var parent_n := bg if float(t["p"].z) < -16.0 else mg
		var tn := _spawn_crisp_glb(parent_n, "res://arena3d/candy/models/%s" % t["m"], t["p"], Vector3(0.0, float(t["r"]), 0.0), float(t["s"]))
		if tn != null:
			_sway_nodes.append({"node": tn, "phase": float(idx) * 0.9, "amp": 0.018})

	# Bụi cây & Đá KayKit điểm xuyết sắc nét dọc viền lan can
	for bpos in [
		Vector3(-12.6, 0.0, -5.0), Vector3(12.6, 0.0, -5.0),
		Vector3(-9.2, 0.0, -11.8), Vector3(9.2, 0.0, -11.8),
		Vector3(-13.0, 0.0, 1.0), Vector3(13.0, 0.0, 1.0),
		Vector3(-12.2, 0.0, 6.4), Vector3(12.2, 0.0, 6.4),
	]:
		_spawn_crisp_glb(mg, "res://arena3d/candy/models/kaykit_bush_1.glb", bpos, Vector3(0, bpos.x * 12.0, 0), 1.05)

	for rpos in [
		Vector3(-11.8, 0.0, -8.5), Vector3(11.8, 0.0, -8.5),
		Vector3(-13.8, 0.0, -0.5), Vector3(13.8, 0.0, -0.5),
	]:
		_spawn_crisp_glb(mg, "res://arena3d/candy/models/kaykit_rock_1.glb", rpos, Vector3(0, rpos.z * 15.0, 0), 1.0)

	# --- B. ĐIỂM NHẤN KẸO SẮC NÉT (Gậy kẹo & Donut men bóng vừa phải, không chói) ---
	for cane in [
		{"pos": Vector3(-8.4, 0.0, -12.2), "rot": 18.0, "sc": 1.15},
		{"pos": Vector3(8.4, 0.0, -12.2), "rot": -18.0, "sc": 1.15},
		{"pos": Vector3(-13.0, 0.0, 5.2), "rot": 32.0, "sc": 1.10},
		{"pos": Vector3(13.0, 0.0, 5.2), "rot": -32.0, "sc": 1.10},
	]:
		_build_crisp_candy_cane(mg, cane["pos"], float(cane["rot"]), float(cane["sc"]))

	# Mây trắng dịu ở nền trời xa
	_build_clean_clouds(bg)


func _spawn_crisp_glb(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3, uniform_scale: float) -> Node3D:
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
	# Giữ nguyên vật liệu gốc sắc nét của asset AAA, chỉ bật lọc Anisotropic để không bao giờ bị mờ
	_enable_anisotropic_recursive(inst)
	return inst


func _enable_anisotropic_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is BaseMaterial3D:
					(mat as BaseMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for ch in node.get_children():
		_enable_anisotropic_recursive(ch)


func _build_crisp_candy_cane(parent: Node3D, pos: Vector3, rot_y: float, sc_val: float) -> void:
	var cane := Node3D.new()
	cane.position = pos
	cane.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	cane.scale = Vector3.ONE * sc_val
	parent.add_child(cane)

	var mat := _make_crisp_tex_mat(TEX_STRIPE_A, Color(0.92, 0.90, 0.90), 0.24, 2.0)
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


func _build_clean_clouds(parent: Node3D) -> void:
	var cloud_mat := _make_clean_pbr(Color(0.96, 0.97, 0.99), 0.85)
	var positions := [
		Vector3(-26.0, 12.0, -40.0),
		Vector3(-10.0, 14.0, -44.0),
		Vector3(12.0, 13.0, -42.0),
		Vector3(26.0, 11.5, -38.0),
	]
	for idx in range(positions.size()):
		var cl := Node3D.new()
		cl.name = "Cloud_%d" % idx
		cl.position = positions[idx]
		parent.add_child(cl)
		for puff in [
			{"p": Vector3(0.0, 0.0, 0.0), "r": 2.2},
			{"p": Vector3(-1.9, -0.35, 0.15), "r": 1.6},
			{"p": Vector3(1.95, -0.30, -0.1), "r": 1.65},
		]:
			var m := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = float(puff["r"])
			sph.height = float(puff["r"]) * 1.6
			sph.radial_segments = 14
			sph.rings = 8
			m.mesh = sph
			m.position = puff["p"]
			m.material_override = cloud_mat
			cl.add_child(m)
		_cloud_nodes.append({"node": cl, "base_x": positions[idx].x, "speed": 0.10 + idx * 0.03})


func _optimize_shadow_casters(node: Node) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.position.z < -18.0 or (node.get_parent() != null and node.get_parent().name in ["Background", "SparklingOcean"]):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_optimize_shadow_casters(ch)
