extends SceneTree
# Godot 4.x Compatibility. Preview opaque vertex colors and flat PBR base colors.
const W := 900
const H := 1000
const VIEWS = [["Chính diện",0,0],["Nghiêng",-90,0],["Mặt sau",180,0],["Góc 3/4",-56,10],["Từ trên",180,90]]
const LIGHT = ["Ban ngày", "Nắng chiều", "Chạng vạng"]
var vp := SubViewport.new()
var rig := Node3D.new()
var cam := Camera3D.new()
var shaders := [Shader.new(),Shader.new()]
var mats := []
var stage := ShaderMaterial.new()
var caption := Label.new()
var span := 0.0
var floor_level := 0.0
var out_dir := ""

func _init():
	call_deferred("run")

func fail(msg):
	printerr(msg)
	quit(1)

func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_absolute_path() or not args[1].is_absolute_path():
		return fail("Expected absolute paths after -- for the input GLB and an output directory.")
	out_dir = args[1]
	if not FileAccess.file_exists(args[0]) or args[0].get_extension().to_lower() != "glb":
		return fail("Input GLB unavailable.")
	if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		return fail("Cannot create output directory.")
	for file in ["views.png","lighting.png"]:
		if FileAccess.file_exists(out_dir.path_join(file)):
			return fail("Select a different output directory to keep earlier renders.")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0],state) != OK:
		return fail("Could not read GLB.")
	var model := doc.generate_scene(state) as Node3D
	if model == null:
		return fail("No 3D scene.")
	var assets: String = get_script().resource_path.get_base_dir().get_base_dir().path_join("assets")
	for entry in [[0,"candy_soft_cel.gdshader"],[1,"candy_ink.gdshader"]]:
		var code := FileAccess.get_file_as_string(assets.path_join(entry[1]))
		if code.is_empty():
			model.free()
			return fail("Missing shader " + entry[1])
		shaders[entry[0]].code = code
	vp.size = Vector2i(W,H)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var display := TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture = vp.get_texture()
	root.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(rig)
	rig.add_child(model)
	var bounds := AABB()
	var count := 0
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for node in meshes:
		if node.mesh == null or not node.is_visible_in_tree():
			continue
		for i in node.mesh.get_surface_count():
			var fmt = node.mesh.surface_get_format(i)
			if (fmt & Mesh.ARRAY_FORMAT_NORMAL) == 0:
				return fail("Missing normals on " + node.name)
			var pigment := Color.WHITE
			var mat := node.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				if mat.albedo_texture != null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					return fail("Textured or transparent materials need a matching shader. See " + mat.resource_name)
				pigment = mat.albedo_color.srgb_to_linear()
			var tint := Vector3(pigment.r,pigment.g,pigment.b)
			var surf := ShaderMaterial.new()
			var ink := ShaderMaterial.new()
			surf.shader = shaders[0]
			ink.shader = shaders[1]
			surf.next_pass = ink
			for pass_mat in [surf,ink]:
				pass_mat.set_shader_parameter("material_rgb",tint)
				pass_mat.set_shader_parameter("use_colors",(fmt & Mesh.ARRAY_FORMAT_COLOR) != 0)
			node.set_surface_override_material(i,surf)
			mats.append(surf)
		var box: AABB = node.global_transform * node.mesh.get_aabb()
		bounds = box if count == 0 else bounds.merge(box)
		count += 1
	if count == 0 or bounds.size.length() < 0.00001:
		return fail("Missing mesh geometry.")
	model.position -= bounds.get_center()
	span = bounds.size.length() * 1.2
	floor_level = -bounds.size.y / 2.0
	for mat in mats:
		mat.next_pass.set_shader_parameter("outline_width",bounds.size[bounds.size.max_axis_index()] * 0.002)
	var anim := model.find_child("*AnimationPlayer*",true,false) as AnimationPlayer
	if anim and anim.has_animation("Idle"):
		anim.play("Idle")
		anim.seek(0.0,true)
		anim.advance(0.0)
		anim.pause()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = span * 0.01
	cam.far = span * 10.0
	vp.add_child(cam)
	cam.current = true
	await process_frame
	# Use projected geometry instead of the rig's bounding box for equal scale.
	var occupied := 0.0
	var centers := []
	for view in VIEWS:
		set_view(view,span,Vector2.ZERO)
		await refresh()
		var rect := vp.get_texture().get_image().get_used_rect()
		if rect.size.x < 2 or rect.size.y < 2:
			return fail("Empty viewport. Check GLB transforms and the OpenGL renderer.")
		occupied = maxf(occupied,maxf(rect.size.x/float(W),rect.size.y/float(H)))
		centers.append((Vector2(rect.get_center())-Vector2(W,H)*0.5)*span/H)
	decorate()
	for mode in [0,1]:
		var total := 5 if mode == 0 else 3
		var sheet := Image.create(W * total,H,false,Image.FORMAT_RGB8)
		for i in total:
			var idx := i if mode == 0 else 3
			var size := span * occupied / 0.81
			set_view(VIEWS[idx],size,centers[idx]+Vector2(0,0.035*size))
			caption.text = VIEWS[idx][0] if mode == 0 else LIGHT[i]
			set_light(0 if mode == 0 else i)
			var floor_uv := cam.unproject_position(Vector3(0,floor_level,0))/Vector2(W,H)
			stage.set_shader_parameter("ground",floor_uv)
			stage.set_shader_parameter("shadow",0.0 if idx == 4 else 0.235)
			await refresh()
			var frame := vp.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(frame,Rect2i(0,0,W,H),Vector2i(W*i,0))
			if i:
				sheet.fill_rect(Rect2i(i*W-1,0,2,H),Color("fcf7f2"))
		var file := "views.png" if mode == 0 else "lighting.png"
		if sheet.save_png(out_dir.path_join(file)) != OK:
			return fail("Write failed for " + file)
		print("Saved ", file, " ", sheet.get_size())
	quit()

func set_view(view,size,offset):
	rig.rotation_degrees.y = view[1]
	cam.size = size
	cam.rotation_degrees.x = -view[2]
	cam.position = cam.basis * Vector3(offset.x,-offset.y,span*3)

func refresh():
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func decorate():
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	card.mesh.size = Vector2.ONE * span * 2.0
	cam.add_child(card)
	card.position.z = -span * 5.
	stage.shader = Shader.new()
	stage.shader.code = """shader_type spatial;
	render_mode unshaded,fog_disabled,cull_disabled;
	uniform vec3 sky : source_color;
	uniform vec3 horizon : source_color;
	uniform vec3 floor_color : source_color;
	uniform vec2 ground;
	uniform float shadow;
	void fragment() {
		vec2 p = SCREEN_UV;
		vec3 bg = mix(sky,horizon,smoothstep(-0.1,0.78,p.y));
		bg = mix(bg,floor_color,smoothstep(0.68,1.07,p.y));
		vec2 q = (p-ground)*vec2(3.6,19.0);
		ALBEDO = mix(bg,bg*vec3(0.19,0.09,0.38),shadow*exp(-1.45*dot(q,q)));
	}"""
	card.material_override = stage
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI","Arial","Noto Sans"])
	font.font_weight = 650
	caption.add_theme_font_override("font",font)
	caption.add_theme_font_size_override("font_size",34)
	caption.size = Vector2(W,64)
	caption.position.y = H-86
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vp.add_child(caption)

func set_light(i):
	caption.add_theme_color_override("font_color",Color("342f51" if i < 2 else "f1efff"))
	var palette = [["99d9ff","fff8ea","f5cecd"],["f69b86","ffe4b5","ec9d85"],["322d63","7579b5","433765"]][i]
	for j in 3:
		stage.set_shader_parameter(["sky","horizon","floor_color"][j],Color(palette[j]))
	for surf in mats:
		surf.set_shader_parameter("key_dir",[Vector3(-0.38,0.84,0.54),Vector3(-0.78,0.46,0.36),Vector3(0.54,0.78,0.6)][i])
		surf.set_shader_parameter("light_tint",[Vector3(1.025,1.01,1.0),Vector3(1.14,0.94,0.81),Vector3(0.78,0.80,1.02)][i])
		surf.set_shader_parameter("shadow_tint",[Vector3(0.763,0.742,0.872),Vector3(0.81,0.60,0.68),Vector3(0.52,0.48,0.78)][i])
		surf.set_shader_parameter("rim_tint",[Vector3(1.0,0.976,0.925),Vector3(1.0,0.89,0.58),Vector3(0.75,0.91,1.0)][i])
