extends Arena3DSceneBase

## Cảnh Greybox 3D chuẩn dùng cho Phase 2 (kiểm thử framework, camera orbit, hitbox, auto-framing)
## và làm fallback an toàn nếu gói map 3D chưa tải xong.

const SLOT_SPACING_X := 2.45
const ROW_OFFSET_Z := 2.05


func _ready() -> void:
	_build_greybox_scene()
	super._ready()


func _build_greybox_scene() -> void:
	# 1. Environment & Light (WebGL2 Compatibility-safe)
	var env_root := Node3D.new()
	env_root.name = "Environment"
	add_child(env_root)

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.72, 0.96)
	sky_mat.sky_horizon_color = Color(0.86, 0.92, 0.98)
	sky_mat.ground_bottom_color = Color(0.35, 0.45, 0.38)
	sky_mat.ground_horizon_color = Color(0.75, 0.85, 0.80)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	we.environment = env
	env_root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.shadow_enabled = true
	env_root.add_child(sun)

	# 2. CameraRig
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
	cam.near = 0.2
	cam.far = 160.0
	pitch.add_child(cam)

	# 3. Floor
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "ArenaFloor"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.5
	cyl.bottom_radius = 10.2
	cyl.height = 0.5
	cyl.radial_segments = 32
	floor_mesh.mesh = cyl
	floor_mesh.position = Vector3(0.0, -0.25, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.76, 0.84, 0.76)
	fmat.roughness = 0.85
	floor_mesh.material_override = fmat
	add_child(floor_mesh)

	# 4. 10 LandAnchors & 10 LandPads
	var anchors_root := Node3D.new()
	anchors_root.name = "LandAnchors"
	add_child(anchors_root)

	var pads_root := Node3D.new()
	pads_root.name = "LandPads"
	add_child(pads_root)

	for i in range(5):
		var x := (float(i) - 2.0) * SLOT_SPACING_X
		for side in [{"team": GameState.TEAM_ENEMY, "prefix": "Enemy", "z": -ROW_OFFSET_Z}, {"team": GameState.TEAM_PLAYER, "prefix": "Player", "z": ROW_OFFSET_Z}]:
			var pad := Arena3DLandPad.new()
			pad.name = "%sPad%d" % [side["prefix"], i]
			pad.team = side["team"]
			pad.land_index = i
			pad.position = Vector3(x, 0.0, float(side["z"]))
			pads_root.add_child(pad)

			var anchor := Marker3D.new()
			anchor.name = "%s%d" % [side["prefix"], i]
			anchor.position = Vector3(x, pad.pad_surface_y, float(side["z"]))
			anchors_root.add_child(anchor)

	# 5. Props placeholder
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
