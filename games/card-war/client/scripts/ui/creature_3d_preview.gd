class_name Creature3DPreview
extends PanelContainer

## Khung xem trước Model 3D tương tác cho màn hình Chi Tiết Thẻ Bài (CardDictionary).
## - Tự động nạp GLB thông qua Creature3DHost để giữ nguyên shader Hướng C & hoạt ảnh Idle (nếu có).
## - Tự động căn khung camera theo kích thước thực tế (AABB) của từng quái thú.
## - Hỗ trợ kéo chuột xoay 360°, cuộn chuột phóng to/thu nhỏ và tự quay chậm trưng bày.

const AUTO_SPIN_SPEED := 0.48
const MIN_PITCH_DEG := -22.0
const MAX_PITCH_DEG := 42.0
const MIN_ZOOM := 0.62
const MAX_ZOOM := 1.65

var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _world_root: Node3D
var _pivot: Node3D
var _host: Creature3DHost
var _camera: Camera3D
var _pedestal: MeshInstance3D

var _yaw_deg: float = 42.0
var _pitch_deg: float = 10.0
var _zoom: float = 1.0
var _base_dist: float = 2.4
var _center_y: float = 0.5
var _dragging: bool = false
var _auto_spin: bool = true
var _loaded_path: String = ""


func _init() -> void:
	custom_minimum_size = Vector2(288, 268)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style()
	_build_scene()


func _apply_panel_style() -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14, 0.19, 0.27, 1.0)
	st.border_width_left = 3
	st.border_width_top = 3
	st.border_width_right = 3
	st.border_width_bottom = 3
	st.border_color = Color(0.95, 0.72, 0.28, 1.0)
	st.corner_radius_top_left = 12
	st.corner_radius_top_right = 12
	st.corner_radius_bottom_left = 12
	st.corner_radius_bottom_right = 12
	st.content_margin_left = 3
	st.content_margin_right = 3
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	add_theme_stylebox_override("panel", st)


func _build_scene() -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(overlay)

	_viewport_container = SubViewportContainer.new()
	_viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_viewport_container)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.size = Vector2i(320, 290)
	_viewport_container.add_child(_viewport)

	_world_root = Node3D.new()
	_viewport.add_child(_world_root)

	# Môi trường studio dịu nhẹ làm nổi bật màu kẹo & viền nét Hướng C
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.90, 0.98, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.90, 1.0, 1.0)
	env.ambient_light_energy = 0.85
	world_env.environment = env
	_world_root.add_child(world_env)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	key_light.light_energy = 1.15
	key_light.light_color = Color(1.0, 0.97, 0.92)
	_world_root.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-20.0, -140.0, 0.0)
	fill_light.light_energy = 0.45
	fill_light.light_color = Color(0.84, 0.90, 1.0)
	_world_root.add_child(fill_light)

	# Bệ tròn trưng bày
	_pedestal = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.70
	cyl.height = 0.08
	cyl.radial_segments = 32
	_pedestal.mesh = cyl
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.98, 0.84, 0.90, 1.0)
	ped_mat.roughness = 0.65
	_pedestal.material_override = ped_mat
	_pedestal.position = Vector3(0.0, -0.04, 0.0)
	_world_root.add_child(_pedestal)

	_pivot = Node3D.new()
	_world_root.add_child(_pivot)

	_host = Creature3DHost.new()
	_pivot.add_child(_host)

	_camera = Camera3D.new()
	_camera.fov = 34.0
	_camera.near = 0.05
	_camera.far = 40.0
	_world_root.add_child(_camera)
	_camera.current = true

	# Nhãn hướng dẫn nhỏ ở cạnh dưới
	var hint := Label.new()
	hint.text = "Kéo để xoay 360° • Cuộn để zoom"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -22
	hint.offset_bottom = -3
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.32, 0.24, 0.38, 0.85))
	overlay.add_child(hint)


func setup_creature(cdef: CreatureDef, model_path: String) -> bool:
	if cdef == null or model_path.is_empty() or not ResourceLoader.exists(model_path):
		return false
	_loaded_path = model_path
	# Dùng TEAM_ENEMY để mặt trước model quay về +Z (hướng về camera)
	var inst := CreatureInstance.new("PREVIEW_" + cdef.code, GameState.TEAM_ENEMY, 0, cdef)
	var ok := _host.setup(inst, model_path, true)
	if not ok or not _host.has_model():
		return false
	_frame_model()
	_yaw_deg = 42.0
	_pitch_deg = 10.0
	_zoom = 1.0
	_auto_spin = true
	_update_camera_transform()
	return true


func has_loaded_model() -> bool:
	return _host != null and _host.has_model()


func get_loaded_model_path() -> String:
	return _loaded_path


func _frame_model() -> void:
	if _host == null or not _host.has_model():
		return
	# Đưa tỉ lệ về 1.0 khi xem chi tiết để căn khung chuẩn xác theo AABB thật
	_host._model_root.scale = Vector3.ONE
	_host._model_root.position = Vector3.ZERO
	var bounds := _compute_local_aabb(_host._model_root)
	if bounds.size.length() < 0.0001:
		_center_y = 0.5
		_base_dist = 2.4
		return
	# Đặt đáy chân model chạm đúng mặt bệ y = 0 và căn giữa theo X/Z
	var center := bounds.get_center()
	_host._model_root.position = Vector3(-center.x, -bounds.position.y, -center.z)
	var h := maxf(bounds.size.y, 0.25)
	var horiz := maxf(bounds.size.x, bounds.size.z)
	var radius := maxf(h * 0.55, horiz * 0.62)
	_center_y = h * 0.48
	var half_fov := deg_to_rad(_camera.fov * 0.5)
	_base_dist = clampf((radius / tan(half_fov)) * 1.32, 0.9, 12.0)

	# Co giãn bệ tròn vừa vặn theo chân đế quái thú
	var ped_r := clampf(horiz * 0.62, 0.42, 2.2)
	var cyl := _pedestal.mesh as CylinderMesh
	if cyl != null:
		cyl.top_radius = ped_r
		cyl.bottom_radius = ped_r * 1.12


func _compute_local_aabb(node: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		var local_box := mi.mesh.get_aabb()
		# Quy đổi AABB về không gian của node gốc
		var xform := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != node:
			if cur is Node3D:
				xform = (cur as Node3D).transform * xform
			cur = cur.get_parent()
		var box := xform * local_box
		result = box if not has_any else result.merge(box)
		has_any = true
	return result


func _process(delta: float) -> void:
	if not visible or _host == null or not _host.has_model():
		return
	if _auto_spin and not _dragging:
		_yaw_deg = wrapf(_yaw_deg + rad_to_deg(AUTO_SPIN_SPEED) * delta, -180.0, 180.0)
		_update_camera_transform()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				_auto_spin = false
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom = clampf(_zoom * 0.90, MIN_ZOOM, MAX_ZOOM)
			_update_camera_transform()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom = clampf(_zoom * 1.11, MIN_ZOOM, MAX_ZOOM)
			_update_camera_transform()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw_deg = wrapf(_yaw_deg - mm.relative.x * 0.65, -180.0, 180.0)
		_pitch_deg = clampf(_pitch_deg + mm.relative.y * 0.45, MIN_PITCH_DEG, MAX_PITCH_DEG)
		_update_camera_transform()
		accept_event()


func _update_camera_transform() -> void:
	if _camera == null:
		return
	var dist := _base_dist * _zoom
	var yaw := deg_to_rad(_yaw_deg)
	var pitch := deg_to_rad(_pitch_deg)
	var target := Vector3(0.0, _center_y, 0.0)
	var offset := Vector3(
		sin(yaw) * cos(pitch) * dist,
		sin(pitch) * dist,
		cos(yaw) * cos(pitch) * dist
	)
	_camera.position = target + offset
	_camera.look_at(target, Vector3.UP)
