extends Arena3DSceneBase

## Bản đồ Chiến Trường 3D: Vương Quốc Kẹo (Candy 3D)
## Lấy cảm hứng trực tiếp từ bộ ảnh 2D assets/lane/candy/candy1..7.png theo phong cách Anime / Cartoon Toon Shading.
## Tối ưu hoàn toàn cho WebGL2 Compatibility (1 DirectionalLight, MultiMesh sprinkles, prop Blender low-poly .glb).

const SLOT_SPACING_X := 2.95
const ROW_OFFSET_Z := 2.35

const SHADER_TOON := preload("res://arena3d/candy/shaders/toon_candy.gdshader")
const SHADER_OUTLINE := preload("res://arena3d/candy/shaders/toon_outline.gdshader")
const SHADER_FLOOR := preload("res://arena3d/candy/shaders/candy_floor.gdshader")
const SHADER_RIVER := preload("res://arena3d/candy/shaders/chocolate_river.gdshader")

var _ambient_time: float = 0.0
var _sway_nodes: Array[Dictionary] = []
var _spin_nodes: Array[Node3D] = []
var _cloud_nodes: Array[Dictionary] = []
var _outline_mat: ShaderMaterial = null
var _sun_light: DirectionalLight3D = null


func _ready() -> void:
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = SHADER_OUTLINE
	_outline_mat.set_shader_parameter("outline_color", Color(0.28, 0.14, 0.20))
	_outline_mat.set_shader_parameter("outline_width", 0.026)

	_build_environment_and_camera()
	_build_terrain_and_floor()
	_build_land_anchors_and_pads()
	_build_candy_world_props()
	_optimize_shadow_casters(self)
	super._ready()


func _optimize_shadow_casters(node: Node) -> void:
	# Tắt shadow pass cho các prop trang trí ở hậu cảnh để giảm mạnh draw call trên WebGL2
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.position.z < -7.0 or node.get_parent() != null and node.get_parent().name in ["Background", "Terrain"]:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_optimize_shadow_casters(ch)


func _process(delta: float) -> void:
	super._process(delta)
	_ambient_time += delta
	for entry in _sway_nodes:
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			var phase: float = float(entry["phase"])
			var amp: float = float(entry["amp"])
			n.rotation.z = sin(_ambient_time * 1.4 + phase) * amp
	for sn in _spin_nodes:
		if is_instance_valid(sn):
			sn.rotation.y += delta * 0.45
	for ce in _cloud_nodes:
		var cn: Node3D = ce["node"]
		if is_instance_valid(cn):
			var base_x: float = float(ce["base_x"])
			var speed: float = float(ce["speed"])
			cn.position.x = base_x + sin(_ambient_time * speed) * 2.2


func _make_toon_mat(
	col: Color,
	pattern_mode: int = 0,
	secondary: Color = Color(1.0, 0.98, 0.95),
	pattern_scale: float = 6.0,
	with_outline: bool = false
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_TOON
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("shadow_tint", Color(0.68, 0.48, 0.66))
	mat.set_shader_parameter("rim_color", Color(1.0, 0.97, 0.92))
	mat.set_shader_parameter("rim_strength", 0.24)
	mat.set_shader_parameter("pattern_mode", pattern_mode)
	mat.set_shader_parameter("pattern_scale", pattern_scale)
	if with_outline and _outline_mat != null:
		mat.next_pass = _outline_mat
	return mat


func _build_environment_and_camera() -> void:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	add_child(env_root)

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.72, 0.97)
	sky_mat.sky_horizon_color = Color(0.84, 0.95, 1.0)
	sky_mat.ground_bottom_color = Color(0.95, 0.78, 0.84)
	sky_mat.ground_horizon_color = Color(0.98, 0.88, 0.92)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.80, 0.88)
	env.ambient_light_energy = 0.16
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.78
	env.fog_enabled = false
	we.environment = env
	env_root.add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-42.0, -24.0, 0.0)
	_sun_light.light_energy = 0.76
	_sun_light.light_color = Color(1.0, 0.94, 0.84)
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 32.0
	_sun_light.shadow_bias = 0.05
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
	cam.far = 140.0
	pitch.add_child(cam)


func _build_terrain_and_floor() -> void:
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	add_child(terrain)

	# 1. Thảo nguyên kẹo hồng-kem bao quanh rộng lớn
	var meadow := MeshInstance3D.new()
	meadow.name = "CandyMeadow"
	var m_plane := CylinderMesh.new()
	m_plane.top_radius = 48.0
	m_plane.bottom_radius = 50.0
	m_plane.height = 1.0
	m_plane.radial_segments = 40
	meadow.mesh = m_plane
	meadow.position = Vector3(0.0, -0.68, -4.0)
	meadow.material_override = _make_toon_mat(Color(0.82, 0.62, 0.68))
	terrain.add_child(meadow)

	# 2. Sân đấu oval kem dâu ở chính giữa (hơi nhô lên)
	var arena_disc := MeshInstance3D.new()
	arena_disc.name = "ArenaOvalFloor"
	var disc := CylinderMesh.new()
	disc.top_radius = 8.1
	disc.bottom_radius = 8.6
	disc.height = 0.36
	disc.radial_segments = 48
	arena_disc.mesh = disc
	arena_disc.scale = Vector3(1.36, 1.0, 0.76)
	arena_disc.position = Vector3(0.0, -0.18, 0.0)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = SHADER_FLOOR
	arena_disc.material_override = floor_mat
	terrain.add_child(arena_disc)

	# 3. Viền kem trắng bao quanh sân đấu oval
	var rim := MeshInstance3D.new()
	rim.name = "ArenaFrostingRim"
	var rim_torus := TorusMesh.new()
	rim_torus.inner_radius = 7.85
	rim_torus.outer_radius = 8.45
	rim_torus.rings = 48
	rim_torus.ring_segments = 10
	rim.mesh = rim_torus
	rim.scale = Vector3(1.36, 0.35, 0.76)
	rim.position = Vector3(0.0, -0.02, 0.0)
	rim.material_override = _make_toon_mat(Color(0.96, 0.84, 0.82))
	terrain.add_child(rim)

	# 4. Vạch phân chia 2 phe nhẹ nhàng bằng kem vani ở giữa sân (z = 0)
	var divider := MeshInstance3D.new()
	divider.name = "CenterCreamLine"
	var div_box := BoxMesh.new()
	div_box.size = Vector3(13.2, 0.025, 0.14)
	divider.mesh = div_box
	divider.position = Vector3(0.0, 0.015, 0.0)
	divider.material_override = _make_toon_mat(Color(1.0, 0.92, 0.72))
	terrain.add_child(divider)

	# 5. Dòng sông socola uốn lượn phía sau bên trái (đúng bố cục candy1.png)
	var river := MeshInstance3D.new()
	river.name = "ChocolateRiver"
	var r_plane := PlaneMesh.new()
	r_plane.size = Vector2(2.6, 14.0)
	r_plane.subdivide_depth = 12
	river.mesh = r_plane
	river.position = Vector3(-6.2, -0.14, -10.8)
	river.rotation_degrees = Vector3(0.0, 26.0, 0.0)
	var r_mat := ShaderMaterial.new()
	r_mat.shader = SHADER_RIVER
	river.material_override = r_mat
	terrain.add_child(river)

	# Đường kem vàng dẫn tới Lâu Đài Kẹo phía sau bên phải
	var path_mesh := MeshInstance3D.new()
	path_mesh.name = "CastleCreamPath"
	var p_plane := PlaneMesh.new()
	p_plane.size = Vector2(2.1, 12.5)
	path_mesh.mesh = p_plane
	path_mesh.position = Vector3(2.4, -0.15, -10.6)
	path_mesh.rotation_degrees = Vector3(0.0, -14.0, 0.0)
	path_mesh.material_override = _make_toon_mat(Color(1.0, 0.93, 0.78))
	terrain.add_child(path_mesh)

	# Các đồi hồng pastel nhẹ ở hậu cảnh
	var hills := [
		{"pos": Vector3(-13.5, -1.7, -15.5), "sc": Vector3(8.5, 2.6, 6.0), "col": Color(0.84, 0.58, 0.68)},
		{"pos": Vector3(0.5, -1.9, -19.5), "sc": Vector3(11.0, 3.0, 6.5), "col": Color(0.88, 0.64, 0.72)},
		{"pos": Vector3(14.5, -1.7, -15.8), "sc": Vector3(9.0, 2.8, 6.0), "col": Color(0.84, 0.60, 0.70)},
	]
	for h in hills:
		var hm := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 1.0
		sph.height = 2.0
		sph.radial_segments = 18
		sph.rings = 10
		hm.mesh = sph
		hm.position = h["pos"]
		hm.scale = h["sc"]
		hm.material_override = _make_toon_mat(h["col"])
		terrain.add_child(hm)


func _build_land_anchors_and_pads() -> void:
	var anchors_root := Node3D.new()
	anchors_root.name = "LandAnchors"
	add_child(anchors_root)

	var pads_root := Node3D.new()
	pads_root.name = "LandPads"
	add_child(pads_root)

	var mat_biscuit := _make_toon_mat(Color(0.82, 0.54, 0.28))
	var mat_player_icing := _make_toon_mat(Color(0.32, 0.78, 0.54))
	var mat_enemy_icing := _make_toon_mat(Color(0.90, 0.36, 0.56))

	for i in range(5):
		var x := (float(i) - 2.0) * SLOT_SPACING_X
		for side in [
			{"team": GameState.TEAM_ENEMY, "prefix": "Enemy", "z": -ROW_OFFSET_Z, "icing": mat_enemy_icing},
			{"team": GameState.TEAM_PLAYER, "prefix": "Player", "z": ROW_OFFSET_Z, "icing": mat_player_icing},
		]:
			var pad := Arena3DLandPad.new()
			pad.name = "%sPad%d" % [side["prefix"], i]
			pad.team = side["team"]
			pad.land_index = i
			pad.pad_half_width = 1.02
			pad.pad_half_depth = 1.02
			pad.pad_surface_y = 0.14
			pad.position = Vector3(x, 0.0, float(side["z"]))

			# Đế bánh quy tròn bo góc + lớp kem pastel theo phe
			var base_mesh := MeshInstance3D.new()
			base_mesh.name = "BaseMesh"
			var biscuit := CylinderMesh.new()
			biscuit.top_radius = 1.06
			biscuit.bottom_radius = 1.12
			biscuit.height = 0.09
			biscuit.radial_segments = 20
			base_mesh.mesh = biscuit
			base_mesh.position = Vector3(0.0, 0.045, 0.0)
			base_mesh.material_override = mat_biscuit
			pad.add_child(base_mesh)

			var icing_top := MeshInstance3D.new()
			icing_top.name = "IcingTop"
			var ic_cyl := CylinderMesh.new()
			ic_cyl.top_radius = 0.94
			ic_cyl.bottom_radius = 0.98
			ic_cyl.height = 0.06
			ic_cyl.radial_segments = 20
			icing_top.mesh = ic_cyl
			icing_top.position = Vector3(0.0, 0.11, 0.0)
			icing_top.material_override = side["icing"]
			pad.add_child(icing_top)

			pads_root.add_child(pad)

			var anchor := Marker3D.new()
			anchor.name = "%s%d" % [side["prefix"], i]
			anchor.position = Vector3(x, pad.pad_surface_y, float(side["z"]))
			anchors_root.add_child(anchor)


func _build_candy_world_props() -> void:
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

	# --- A. HERO PROPS TỪ BLENDER (.glb) ---
	# 1. Lâu đài kẹo ở hậu cảnh trung tâm-phải (nổi bật ngay trên đường chân trời như candy1.png)
	_spawn_glb(bg, "res://arena3d/candy/models/candy_castle.glb", Vector3(3.2, -0.2, -15.5), Vector3(0, -14, 0), 1.65, true)

	# 2. Núi bánh ốc quế phủ kem ở xa trái & phải
	_spawn_glb(bg, "res://arena3d/candy/models/waffle_mountain.glb", Vector3(-14.5, -0.4, -17.5), Vector3(0, 18, 0), 1.85, false)
	_spawn_glb(bg, "res://arena3d/candy/models/waffle_mountain.glb", Vector3(-8.2, -0.4, -19.5), Vector3(0, -25, 0), 1.45, false)
	_spawn_glb(bg, "res://arena3d/candy/models/waffle_mountain.glb", Vector3(10.5, -0.4, -18.5), Vector3(0, 32, 0), 1.60, false)
	_spawn_glb(bg, "res://arena3d/candy/models/waffle_mountain.glb", Vector3(16.2, -0.4, -16.2), Vector3(0, -18, 0), 1.90, false)

	# 3. Kem ốc quế khổng lồ & Cupcake (cảm hứng candy2.png / candy4.png)
	_spawn_glb(mg, "res://arena3d/candy/models/icecream_cone.glb", Vector3(-9.4, -0.2, -8.2), Vector3(0, 22, 0), 1.65, false)
	_spawn_glb(mg, "res://arena3d/candy/models/icecream_cone.glb", Vector3(9.8, -0.2, -8.4), Vector3(0, -28, 0), 1.72, false)
	_spawn_glb(mg, "res://arena3d/candy/models/cupcake.glb", Vector3(-10.2, -0.2, -2.4), Vector3(0, 25, 0), 1.20, false)
	_spawn_glb(mg, "res://arena3d/candy/models/cupcake.glb", Vector3(10.2, -0.2, -2.2), Vector3(0, -30, 0), 1.25, false)

	# 4. Gấu dẻo xanh & cam ở 2 góc tiền cảnh ngoài vùng chơi (giống candy1.png)
	var bear_l := _spawn_glb(fg, "res://arena3d/candy/models/gummy_bear.glb", Vector3(-8.2, -0.15, 5.2), Vector3(0, 34, 0), 0.85, false)
	if bear_l != null:
		bear_l.add_to_group("quality_medium")
	var bear_r := _spawn_glb(fg, "res://arena3d/candy/models/gummy_bear.glb", Vector3(8.2, -0.15, 5.2), Vector3(0, -34, 0), 0.85, false)
	if bear_r != null:
		bear_r.add_to_group("quality_medium")
		_tint_glb_material(bear_r, "GummyBody", Color(1.0, 0.56, 0.22))
		_tint_glb_material(bear_r, "GummySnout", Color(1.0, 0.78, 0.48))

	# --- B. CẦU VỒNG 3D, MẶT TRỜI CƯỜI & MÂY BỒNG BỀNH ---
	_build_rainbow_arch(bg, Vector3(3.2, -0.4, -19.5), 7.8)
	_build_cartoon_sun(bg, Vector3(-3.2, 6.2, -22.5))
	_build_clouds(bg)

	# --- C. KẸO MÚT XOẮN, GẬY KẸO CONG, DONUT, MACARON, CÂY THÔNG & KẸO BÔNG ---
	var lollies := [
		{"pos": Vector3(-9.6, -0.15, -3.8), "col": Color(0.98, 0.34, 0.44), "r": 1.05, "h": 2.9, "rot": 24.0},
		{"pos": Vector3(-11.2, -0.15, -0.4), "col": Color(1.0, 0.78, 0.24), "r": 0.92, "h": 2.4, "rot": 35.0},
		{"pos": Vector3(9.8, -0.15, -3.6), "col": Color(0.40, 0.78, 0.98), "r": 1.05, "h": 2.9, "rot": -24.0},
		{"pos": Vector3(11.2, -0.15, -0.2), "col": Color(0.98, 0.54, 0.80), "r": 0.90, "h": 2.3, "rot": -36.0},
		{"pos": Vector3(-9.4, -0.15, 3.6), "col": Color(0.96, 0.36, 0.52), "r": 0.82, "h": 2.1, "rot": 40.0},
		{"pos": Vector3(9.4, -0.15, 3.6), "col": Color(0.56, 0.90, 0.46), "r": 0.82, "h": 2.1, "rot": -40.0},
	]
	for l in lollies:
		_build_lollipop(mg, l["pos"], l["col"], float(l["r"]), float(l["h"]), float(l["rot"]))

	var canes := [
		{"pos": Vector3(-8.4, -0.15, -5.8), "rot": 18.0, "sc": 1.15},
		{"pos": Vector3(8.4, -0.15, -5.8), "rot": -22.0, "sc": 1.15},
		{"pos": Vector3(-10.2, -0.15, 4.8), "rot": 36.0, "sc": 1.25},
		{"pos": Vector3(10.2, -0.15, 4.8), "rot": -36.0, "sc": 1.25},
		{"pos": Vector3(-1.4, -0.15, -13.5), "rot": 8.0, "sc": 1.3},
		{"pos": Vector3(0.4, -0.15, -14.2), "rot": -12.0, "sc": 1.2},
	]
	for c in canes:
		_build_candy_cane(mg, c["pos"], float(c["rot"]), float(c["sc"]))

	# Donuts & Macarons ở viền tiền cảnh ngoài
	_build_donut(fg, Vector3(-7.0, 0.10, 5.7), Color(0.98, 0.56, 0.74), 0.72)
	_build_donut(fg, Vector3(7.0, 0.10, 5.7), Color(0.98, 0.56, 0.74), 0.72)
	_build_macaron_stack(fg, Vector3(-10.6, -0.15, 2.2), [Color(1.0, 0.68, 0.78), Color(1.0, 0.90, 0.55), Color(0.66, 0.92, 0.74)])
	_build_macaron_stack(fg, Vector3(10.6, -0.15, 2.2), [Color(0.76, 0.68, 0.98), Color(1.0, 0.88, 0.54), Color(1.0, 0.66, 0.78)])

	# Rừng cây thông bạc hà & cây kẹo bông ở trung/hậu cảnh
	var pines := [
		Vector3(-7.6, -0.15, -9.2), Vector3(-4.2, -0.15, -11.4), Vector3(-2.6, -0.15, -12.2),
		Vector3(0.2, -0.15, -11.8), Vector3(5.6, -0.15, -11.5), Vector3(7.4, -0.15, -9.6),
		Vector3(-12.2, -0.15, -11.2), Vector3(12.2, -0.15, -11.2),
	]
	for idx in range(pines.size()):
		_build_mint_pine(mg, pines[idx], 0.95 + (idx % 3) * 0.18, float(idx))

	var cottons := [
		{"pos": Vector3(-9.4, -0.15, -1.8), "col": Color(0.54, 0.80, 0.96)},
		{"pos": Vector3(9.5, -0.15, -1.6), "col": Color(0.92, 0.58, 0.74)},
		{"pos": Vector3(-12.8, -0.15, -5.4), "col": Color(0.94, 0.64, 0.78)},
		{"pos": Vector3(12.8, -0.15, -5.2), "col": Color(0.94, 0.82, 0.50)},
	]
	for idx in range(cottons.size()):
		_build_cotton_candy_tree(mg, cottons[idx]["pos"], cottons[idx]["col"], float(idx) * 1.3)

	# Hàng rào socola & bánh quy wafer dọc mép sau sân
	_build_choco_fence(mg, Vector3(-4.4, -0.15, -6.5), 14.0)
	_build_choco_fence(mg, Vector3(4.6, -0.15, -6.5), -14.0)

	# --- D. MULTIMESH SPRINKLES & GUMDROPS QUANH VIỀN SÂN (2 DRAW CALLS CHO 170+ VẬT!) ---
	_build_multimesh_sprinkles(mg)
	_build_multimesh_gumdrops(mg)


func _spawn_glb(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3, uniform_scale: float, with_outline: bool) -> Node3D:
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
	_apply_toon_to_glb_meshes(inst, with_outline)
	return inst


func _apply_toon_to_glb_meshes(node: Node, with_outline: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var col := Color(0.86, 0.68, 0.74)
				if orig is BaseMaterial3D:
					col = (orig as BaseMaterial3D).albedo_color.darkened(0.22)
				var tmat := _make_toon_mat(col, 0, Color.WHITE, 6.0, with_outline)
				if orig != null and not orig.resource_name.is_empty():
					tmat.resource_name = orig.resource_name
				mi.set_surface_override_material(s, tmat)
	for ch in node.get_children():
		_apply_toon_to_glb_meshes(ch, with_outline)


func _tint_glb_material(node: Node, mat_name: String, new_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for s in range(mi.get_surface_override_material_count()):
			var m := mi.get_surface_override_material(s)
			if m is ShaderMaterial and m.resource_name == mat_name:
				(m as ShaderMaterial).set_shader_parameter("albedo_color", new_col)
	for ch in node.get_children():
		_tint_glb_material(ch, mat_name, new_col)


func _build_rainbow_arch(parent: Node3D, center: Vector3, radius: float) -> void:
	var arch := Node3D.new()
	arch.name = "RainbowArch"
	arch.position = center
	parent.add_child(arch)
	var colors := [
		Color(0.98, 0.44, 0.52),
		Color(1.0, 0.70, 0.36),
		Color(1.0, 0.92, 0.44),
		Color(0.56, 0.90, 0.62),
		Color(0.46, 0.78, 0.98),
		Color(0.76, 0.58, 0.96),
	]
	for idx in range(colors.size()):
		var band := MeshInstance3D.new()
		var t := TorusMesh.new()
		var r := radius - idx * 0.36
		t.inner_radius = r - 0.19
		t.outer_radius = r + 0.19
		t.rings = 32
		t.ring_segments = 8
		band.mesh = t
		band.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = colors[idx]
		band.material_override = mat
		arch.add_child(band)


func _build_cartoon_sun(parent: Node3D, pos: Vector3) -> void:
	var sun := MeshInstance3D.new()
	sun.name = "CartoonSun"
	var sph := SphereMesh.new()
	sph.radius = 1.65
	sph.height = 3.3
	sph.radial_segments = 18
	sph.rings = 10
	sun.mesh = sph
	sun.position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.94, 0.56)
	sun.material_override = mat
	parent.add_child(sun)

	var halo := MeshInstance3D.new()
	var h_sph := SphereMesh.new()
	h_sph.radius = 2.25
	h_sph.height = 4.5
	halo.mesh = h_sph
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.albedo_color = Color(1.0, 0.95, 0.68, 0.24)
	halo.material_override = hmat
	sun.add_child(halo)


func _build_clouds(parent: Node3D) -> void:
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.albedo_color = Color(1.0, 0.99, 1.0)
	var positions := [
		Vector3(-15.0, 9.5, -24.0),
		Vector3(-6.5, 11.2, -28.0),
		Vector3(10.5, 10.2, -25.0),
		Vector3(17.5, 8.8, -22.0),
	]
	for idx in range(positions.size()):
		var cl := Node3D.new()
		cl.name = "Cloud_%d" % idx
		cl.position = positions[idx]
		parent.add_child(cl)
		for puff in [
			{"p": Vector3(0.0, 0.0, 0.0), "r": 1.35},
			{"p": Vector3(-1.2, -0.25, 0.1), "r": 1.0},
			{"p": Vector3(1.25, -0.20, -0.1), "r": 1.05},
			{"p": Vector3(0.4, 0.55, 0.0), "r": 0.95},
		]:
			var m := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = float(puff["r"])
			sph.height = float(puff["r"]) * 1.65
			sph.radial_segments = 12
			sph.rings = 8
			m.mesh = sph
			m.position = puff["p"]
			m.material_override = cloud_mat
			cl.add_child(m)
		_cloud_nodes.append({"node": cl, "base_x": positions[idx].x, "speed": 0.14 + idx * 0.04})


func _build_lollipop(parent: Node3D, pos: Vector3, col: Color, radius: float, height: float, rot_y: float) -> void:
	var root_n := Node3D.new()
	root_n.position = pos
	root_n.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	parent.add_child(root_n)

	var stick := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.09
	sc.bottom_radius = 0.10
	sc.height = height
	sc.radial_segments = 10
	stick.mesh = sc
	stick.position = Vector3(0.0, height * 0.5, 0.0)
	stick.material_override = _make_toon_mat(Color(1.0, 0.97, 0.94), 1, col, 4.0)
	root_n.add_child(stick)

	var head := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = radius
	hc.bottom_radius = radius
	hc.height = 0.34
	hc.radial_segments = 20
	head.mesh = hc
	head.position = Vector3(0.0, height + radius * 0.72, 0.0)
	head.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	head.material_override = _make_toon_mat(col, 2, Color(1.0, 0.98, 0.95), 4.0, true)
	root_n.add_child(head)
	_spin_nodes.append(root_n)


func _build_candy_cane(parent: Node3D, pos: Vector3, rot_y: float, sc_val: float) -> void:
	var cane := Node3D.new()
	cane.position = pos
	cane.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	cane.scale = Vector3.ONE * sc_val
	parent.add_child(cane)

	var mat := _make_toon_mat(Color(0.96, 0.24, 0.30), 1, Color(1.0, 0.98, 0.98), 7.0, true)

	# Thân thẳng
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.16
	cyl.height = 1.9
	cyl.radial_segments = 12
	shaft.mesh = cyl
	shaft.position = Vector3(0.0, 0.95, 0.0)
	shaft.material_override = mat
	cane.add_child(shaft)

	# Móc cong phía trên bằng chuỗi đoạn cong mượt
	var hook_r := 0.45
	var segs := 6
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
		sc.radial_segments = 10
		seg.mesh = sc
		seg.position = (p0 + p1) * 0.5
		var dir := (p1 - p0).normalized()
		seg.rotation.z = atan2(-dir.x, dir.y)
		seg.material_override = mat
		cane.add_child(seg)


func _build_donut(parent: Node3D, pos: Vector3, icing_col: Color, radius: float) -> void:
	var dn := Node3D.new()
	dn.position = pos
	dn.rotation_degrees = Vector3(14.0, 20.0, 0.0)
	dn.add_to_group("quality_medium")
	parent.add_child(dn)

	var dough := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = radius * 0.40
	t.outer_radius = radius
	t.rings = 20
	t.ring_segments = 10
	dough.mesh = t
	dough.material_override = _make_toon_mat(Color(0.90, 0.68, 0.42), 0, Color.WHITE, 6.0, true)
	dn.add_child(dough)

	var glaze := MeshInstance3D.new()
	var gt := TorusMesh.new()
	gt.inner_radius = radius * 0.44
	gt.outer_radius = radius * 0.96
	gt.rings = 20
	gt.ring_segments = 8
	glaze.mesh = gt
	glaze.position = Vector3(0.0, 0.09, 0.0)
	glaze.scale = Vector3(1.0, 0.65, 1.0)
	glaze.material_override = _make_toon_mat(icing_col)
	dn.add_child(glaze)


func _build_macaron_stack(parent: Node3D, pos: Vector3, colors: Array) -> void:
	var st := Node3D.new()
	st.position = pos
	st.add_to_group("quality_medium")
	parent.add_child(st)
	var cream_mat := _make_toon_mat(Color(1.0, 0.97, 0.92))
	for idx in range(colors.size()):
		var y := 0.24 + idx * 0.44
		var col: Color = colors[idx]
		var shell_mat := _make_toon_mat(col)
		for dy in [-0.11, 0.11]:
			var sh := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.62
			c.bottom_radius = 0.62
			c.height = 0.16
			c.radial_segments = 16
			sh.mesh = c
			sh.position = Vector3(0.0, y + dy, 0.0)
			sh.material_override = shell_mat
			st.add_child(sh)
		var fill := MeshInstance3D.new()
		var fc := CylinderMesh.new()
		fc.top_radius = 0.58
		fc.bottom_radius = 0.58
		fc.height = 0.10
		fc.radial_segments = 16
		fill.mesh = fc
		fill.position = Vector3(0.0, y, 0.0)
		fill.material_override = cream_mat
		st.add_child(fill)


func _build_mint_pine(parent: Node3D, pos: Vector3, sc_val: float, phase: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * sc_val
	parent.add_child(tree)

	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.14
	tc.bottom_radius = 0.18
	tc.height = 0.7
	tc.radial_segments = 8
	trunk.mesh = tc
	trunk.position = Vector3(0.0, 0.35, 0.0)
	trunk.material_override = _make_toon_mat(Color(0.54, 0.32, 0.22))
	tree.add_child(trunk)

	var mint_mat := _make_toon_mat(Color(0.46, 0.84, 0.78))
	for tier in [{"y": 1.15, "r": 0.88, "h": 1.15}, {"y": 1.85, "r": 0.64, "h": 0.95}, {"y": 2.42, "r": 0.38, "h": 0.75}]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = float(tier["r"])
		cm.height = float(tier["h"])
		cm.radial_segments = 12
		cone.mesh = cm
		cone.position = Vector3(0.0, float(tier["y"]), 0.0)
		cone.material_override = mint_mat
		tree.add_child(cone)

	_sway_nodes.append({"node": tree, "phase": phase, "amp": 0.032})


func _build_cotton_candy_tree(parent: Node3D, pos: Vector3, col: Color, phase: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)

	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.16
	tc.bottom_radius = 0.24
	tc.height = 1.65
	tc.radial_segments = 10
	trunk.mesh = tc
	trunk.position = Vector3(0.0, 0.825, 0.0)
	trunk.material_override = _make_toon_mat(Color(0.58, 0.36, 0.26))
	tree.add_child(trunk)

	var fluff_mat := _make_toon_mat(col)
	for puff in [
		{"p": Vector3(0.0, 2.2, 0.0), "r": 0.95},
		{"p": Vector3(-0.62, 1.95, 0.2), "r": 0.65},
		{"p": Vector3(0.62, 1.95, -0.15), "r": 0.68},
		{"p": Vector3(0.0, 2.85, 0.0), "r": 0.62},
	]:
		var m := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = float(puff["r"])
		sph.height = float(puff["r"]) * 2.0
		sph.radial_segments = 12
		sph.rings = 8
		m.mesh = sph
		m.position = puff["p"]
		m.material_override = fluff_mat
		tree.add_child(m)

	_sway_nodes.append({"node": tree, "phase": phase, "amp": 0.04})


func _build_choco_fence(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var fence := Node3D.new()
	fence.position = pos
	fence.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	fence.add_to_group("quality_medium")
	parent.add_child(fence)
	var mat := _make_toon_mat(Color(0.46, 0.25, 0.16))
	for px in [-1.05, -0.35, 0.35, 1.05]:
		var post := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.22, 1.05, 0.14)
		post.mesh = b
		post.position = Vector3(px, 0.52, 0.0)
		post.material_override = mat
		fence.add_child(post)
	for ry in [0.32, 0.74]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(2.45, 0.14, 0.10)
		rail.mesh = rb
		rail.position = Vector3(0.0, ry, 0.0)
		rail.material_override = mat
		fence.add_child(rail)


func _build_multimesh_sprinkles(parent: Node3D) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SprinklesMultiMesh"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cap := CapsuleMesh.new()
	cap.radius = 0.06
	cap.height = 0.28
	cap.radial_segments = 6
	cap.rings = 2
	mm.mesh = cap
	var count := 130
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var palette := [
		Color(0.98, 0.36, 0.52),
		Color(1.0, 0.84, 0.26),
		Color(0.36, 0.82, 0.98),
		Color(0.54, 0.92, 0.56),
		Color(0.84, 0.58, 0.98),
		Color(1.0, 0.62, 0.30),
	]
	for i in range(count):
		var ang := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(7.05, 8.65)
		var x := cos(ang) * r * 1.22
		var z := sin(ang) * r * 0.72
		var basis := Basis.from_euler(Vector3(PI * 0.5, rng.randf_range(0.0, TAU), 0.0))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, 0.04, z)))
		mm.set_instance_color(i, palette[i % palette.size()])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.35
	mmi.material_override = mat
	mmi.multimesh = mm
	parent.add_child(mmi)


func _build_multimesh_gumdrops(parent: Node3D) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GumdropsMultiMesh"
	mmi.add_to_group("quality_medium")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var gd := CylinderMesh.new()
	gd.top_radius = 0.22
	gd.bottom_radius = 0.36
	gd.height = 0.44
	gd.radial_segments = 10
	mm.mesh = gd
	var count := 28
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 88421
	var palette := [
		Color(0.98, 0.42, 0.62),
		Color(1.0, 0.82, 0.28),
		Color(0.42, 0.88, 0.66),
		Color(0.76, 0.50, 0.96),
		Color(1.0, 0.58, 0.26),
	]
	for i in range(count):
		var ang := float(i) / float(count) * TAU + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(7.8, 9.2)
		var x := cos(ang) * r * 1.22
		var z := sin(ang) * r * 0.72
		var sc := rng.randf_range(0.75, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3(x, 0.14 * sc, z)))
		mm.set_instance_color(i, palette[i % palette.size()])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.30
	mmi.material_override = mat
	mmi.multimesh = mm
	parent.add_child(mmi)
