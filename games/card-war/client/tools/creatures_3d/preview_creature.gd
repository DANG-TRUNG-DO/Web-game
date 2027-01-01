extends SceneTree

## Công cụ chụp 5 góc nhìn cho model quái thú hệ Kẹo dùng đúng shader Hướng C + họa tiết bánh kẹo trong game.
## Dùng: godot --path games/card-war/client --rendering-driver opengl3 --windowed --resolution 1280x520 --audio-driver Dummy --script res://tools/creatures_3d/preview_creature.gd -- <glb_abs_path> <out_png_abs_path> [outline_width]

const CELL_W := 440
const CELL_H := 480
const VIEWS := [
	["Chính diện", 0.0, 6.0],
	["Góc 3/4 Trái (ảnh gốc)", 52.0, 8.0],
	["Nghiêng Trái", 90.0, 4.0],
	["Góc 3/4 Phải", -48.0, 10.0],
	["Mặt sau", 180.0, 8.0],
]

const SHADER_CEL := preload("res://arena3d/creatures/shaders/swablu.gdshader")
const SHADER_INK := preload("res://arena3d/creatures/shaders/swablu_ink.gdshader")


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("[preview_creature] " + msg)
	quit(1)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		return _fail("Thiếu tham số: <glb_path> <out_png_path> [outline_width]")
	var glb_path := args[0]
	var out_png := args[1]
	var outline_w := float(args[2]) if args.size() >= 3 else 0.00265

	if not FileAccess.file_exists(glb_path):
		return _fail("Không tìm thấy file GLB: " + glb_path)

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(glb_path, state) != OK:
		return _fail("Không đọc được GLB: " + glb_path)
	var model := doc.generate_scene(state) as Node3D
	if model == null:
		return _fail("Không tạo được scene 3D từ GLB")

	var vp := SubViewport.new()
	vp.size = Vector2i(CELL_W, CELL_H)
	vp.transparent_bg = false
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.95, 0.94, 0.97, 1.0)
	env_node.environment = env
	vp.add_child(env_node)

	var pivot := Node3D.new()
	vp.add_child(pivot)
	pivot.add_child(model)

	# Áp dụng đúng shader Hướng C + texture bánh kẹo giống Creature3DHost
	var bounds := AABB()
	var mesh_count := 0
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var cel := ShaderMaterial.new()
			cel.shader = SHADER_CEL
			cel.set_shader_parameter("use_colors", true)
			cel.set_shader_parameter("material_rgb", Vector3.ONE)
			cel.set_shader_parameter("transition", 0.098)
			cel.set_shader_parameter("sheen", 0.075)
			cel.set_shader_parameter("rim_strength", 0.47)
			var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if base != null and base.albedo_texture != null:
				cel.set_shader_parameter("pattern", base.albedo_texture)
			var ink := ShaderMaterial.new()
			ink.shader = SHADER_INK
			ink.set_shader_parameter("use_colors", true)
			ink.set_shader_parameter("material_rgb", Vector3.ONE)
			ink.set_shader_parameter("outline_width", outline_w)
			cel.next_pass = ink
			mi.set_surface_override_material(s, cel)
		var local_box := mi.mesh.get_aabb()
		var xform := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != model:
			if cur is Node3D:
				xform = (cur as Node3D).transform * xform
			cur = cur.get_parent()
		var box := xform * local_box
		bounds = box if mesh_count == 0 else bounds.merge(box)
		mesh_count += 1

	if mesh_count == 0:
		return _fail("GLB không có MeshInstance3D")

	# Đặt đáy y=0, căn tâm X/Z
	var c := bounds.get_center()
	model.position = Vector3(-c.x, -bounds.position.y, -c.z)
	var center_y := bounds.size.y * 0.5
	var max_dim := maxf(bounds.size.y, maxf(bounds.size.x, bounds.size.z))

	# Đĩa bóng mờ nhẹ dưới sàn để kiểm tra chân chạm đất
	var floor_disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = maxf(bounds.size.x, bounds.size.z) * 0.52
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 0.008
	cyl.radial_segments = 32
	floor_disc.mesh = cyl
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.84, 0.81, 0.88, 1.0)
	floor_disc.material_override = fmat
	floor_disc.position = Vector3(0.0, -0.004, 0.0)
	vp.add_child(floor_disc)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 28.0
	cam.near = 0.05
	cam.far = 30.0
	vp.add_child(cam)
	cam.current = true

	var dist := max_dim * 2.52
	var sheet := Image.create(CELL_W * VIEWS.size(), CELL_H, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.95, 0.94, 0.97, 1.0))

	for idx in range(VIEWS.size()):
		var yaw := deg_to_rad(float(VIEWS[idx][1]))
		var pitch := deg_to_rad(float(VIEWS[idx][2]))
		var target := Vector3(0.0, center_y, 0.0)
		cam.position = target + Vector3(
			sin(yaw) * cos(pitch) * dist,
			sin(pitch) * dist,
			cos(yaw) * cos(pitch) * dist
		)
		cam.look_at(target, Vector3.UP)
		await process_frame
		await process_frame
		var frame_img := vp.get_texture().get_image()
		sheet.blit_rect(frame_img, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(idx * CELL_W, 0))

	var dir_path := out_png.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)
	if sheet.save_png(out_png) != OK:
		return _fail("Không lưu được ảnh PNG: " + out_png)
	print("Saved 5-view preview: %s (bounds=%s)" % [out_png, str(bounds.size)])
	quit(0)
