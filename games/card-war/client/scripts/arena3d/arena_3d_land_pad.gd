class_name Arena3DLandPad
extends Node3D

## Một ô Land 3D nằm phẳng trên sàn đấu (5 ô Địch ở -Z, 5 ô Ta ở +Z).
## Chịu trách nhiệm hiển thị: bệ ô 3D, viền sáng hợp lệ/hover, bóng tiếp xúc (blob shadow) dưới chân quái,
## và hiệu ứng địa hình (LAND_HAZARD, LAND_SEAL, LAND_BLESSING) ngay trên mặt ô.

@export var team: String = "PLAYER"
@export var land_index: int = 0
@export var pad_half_width: float = 1.05
@export var pad_half_depth: float = 1.05
@export var pad_surface_y: float = 0.08
## Khi virtual_mode = true: ô Land hoàn toàn vô hình lúc bình thường (không có cục lồi lên),
## chỉ phát sáng viền + nền mờ phẳng sát sàn khi người chơi chọn/kéo bài, hover hoặc có trạng thái ô đất.
@export var virtual_mode: bool = false

var _base_mesh: MeshInstance3D = null
var _highlight_ring: MeshInstance3D = null
var _highlight_mat: StandardMaterial3D = null
var _highlight_fill: MeshInstance3D = null
var _highlight_fill_mat: StandardMaterial3D = null
var _blob_shadow: MeshInstance3D = null
var _status_ring: MeshInstance3D = null
var _status_mat: StandardMaterial3D = null
var _creature_host_3d: Creature3DHost = null
var _pulse_time: float = 0.0
var _is_highlighted: bool = false
var _is_hovered: bool = false
var _highlight_color: Color = Color(0.35, 0.96, 0.55)
var _active_status_code: String = ""

static var _shared_blob_tex: Texture2D = null


func _ready() -> void:
	_ensure_visual_nodes()


func _ensure_visual_nodes() -> void:
	if not virtual_mode:
		if _base_mesh == null:
			_base_mesh = get_node_or_null("BaseMesh") as MeshInstance3D
		if _base_mesh == null:
			_base_mesh = MeshInstance3D.new()
			_base_mesh.name = "BaseMesh"
			var box := BoxMesh.new()
			box.size = Vector3(pad_half_width * 2.0, pad_surface_y, pad_half_depth * 2.0)
			_base_mesh.mesh = box
			_base_mesh.position = Vector3(0.0, pad_surface_y * 0.5, 0.0)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.55, 0.84, 0.62) if team == "PLAYER" else Color(0.88, 0.58, 0.66)
			mat.roughness = 0.72
			_base_mesh.material_override = mat
			add_child(_base_mesh)

	if _highlight_ring == null:
		_highlight_ring = MeshInstance3D.new()
		_highlight_ring.name = "HighlightRing"
		var ring_mesh := _build_rect_ring_mesh(pad_half_width * 0.99, pad_half_depth * 0.99, 0.14)
		_highlight_ring.mesh = ring_mesh
		_highlight_ring.position = Vector3(0.0, pad_surface_y + 0.025, 0.0)
		_highlight_mat = StandardMaterial3D.new()
		_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight_mat.albedo_color = Color(0.35, 0.96, 0.55, 0.0)
		_highlight_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_highlight_ring.material_override = _highlight_mat
		_highlight_ring.visible = false
		add_child(_highlight_ring)

	if _highlight_fill == null:
		_highlight_fill = MeshInstance3D.new()
		_highlight_fill.name = "HighlightFill"
		var fquad := PlaneMesh.new()
		fquad.size = Vector2(pad_half_width * 1.94, pad_half_depth * 1.94)
		_highlight_fill.mesh = fquad
		_highlight_fill.position = Vector3(0.0, pad_surface_y + 0.018, 0.0)
		_highlight_fill_mat = StandardMaterial3D.new()
		_highlight_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight_fill_mat.albedo_color = Color(0.35, 0.96, 0.55, 0.0)
		_highlight_fill.material_override = _highlight_fill_mat
		_highlight_fill.visible = false
		add_child(_highlight_fill)

	if _status_ring == null:
		_status_ring = MeshInstance3D.new()
		_status_ring.name = "StatusRing"
		var st_mesh := _build_rect_ring_mesh(pad_half_width * 0.96, pad_half_depth * 0.96, 0.18)
		_status_ring.mesh = st_mesh
		_status_ring.position = Vector3(0.0, pad_surface_y + 0.018, 0.0)
		_status_mat = StandardMaterial3D.new()
		_status_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_status_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_status_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
		_status_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_status_ring.material_override = _status_mat
		_status_ring.visible = false
		add_child(_status_ring)

	if _blob_shadow == null:
		_blob_shadow = MeshInstance3D.new()
		_blob_shadow.name = "BlobShadow"
		var quad := PlaneMesh.new()
		quad.size = Vector2(pad_half_width * 1.55, pad_half_depth * 1.20)
		_blob_shadow.mesh = quad
		_blob_shadow.position = Vector3(0.0, pad_surface_y + 0.012, 0.05)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_texture = _get_shared_blob_texture()
		smat.albedo_color = Color(0.14, 0.06, 0.12, 0.58)
		_blob_shadow.material_override = smat
		_blob_shadow.visible = false
		add_child(_blob_shadow)


func _process(delta: float) -> void:
	if not _is_highlighted and not _is_hovered and _active_status_code.is_empty():
		return
	_pulse_time += delta * 4.5
	var pulse := 0.5 + 0.5 * sin(_pulse_time)
	if _highlight_ring != null and _highlight_ring.visible and _highlight_mat != null:
		var base_col := Color(1.0, 0.94, 0.42) if _is_hovered else _highlight_color
		base_col.a = (0.82 + pulse * 0.16) if _is_hovered else (0.55 + pulse * 0.30)
		_highlight_mat.albedo_color = base_col
		if _highlight_fill != null and _highlight_fill_mat != null:
			var fcol := base_col
			fcol.a = (0.28 + pulse * 0.08) if _is_hovered else (0.14 + pulse * 0.08)
			_highlight_fill_mat.albedo_color = fcol
		var s := 1.02 if _is_hovered else (1.0 + pulse * 0.012)
		_highlight_ring.scale = Vector3(s, 1.0, s)
	if _status_ring != null and _status_ring.visible and _status_mat != null:
		var scol := _status_color_for(_active_status_code)
		scol.a = 0.42 + pulse * 0.28
		_status_mat.albedo_color = scol


func set_highlight(active: bool, color: Color = Color(0.35, 0.96, 0.55)) -> void:
	_ensure_visual_nodes()
	_is_highlighted = active
	_highlight_color = color
	_update_highlight_visibility()


func set_hover(active: bool) -> void:
	_ensure_visual_nodes()
	_is_hovered = active
	_update_highlight_visibility()


func _update_highlight_visibility() -> void:
	var vis := _is_highlighted or _is_hovered
	if _highlight_ring != null:
		_highlight_ring.visible = vis
		if not vis:
			_highlight_ring.scale = Vector3.ONE
	if _highlight_fill != null:
		_highlight_fill.visible = vis


func set_occupied(occupied: bool) -> void:
	_ensure_visual_nodes()
	if _blob_shadow != null:
		_blob_shadow.visible = occupied


func bind_creature_3d(inst: CreatureInstance, model_path: String, with_outline: bool = true) -> bool:
	_ensure_visual_nodes()
	if _creature_host_3d == null:
		_creature_host_3d = Creature3DHost.new()
		_creature_host_3d.name = "Creature3DHost"
		_creature_host_3d.position = Vector3(0.0, pad_surface_y, 0.0)
		add_child(_creature_host_3d)
	if _creature_host_3d.has_model() and _creature_host_3d.creature_id == inst.id and _creature_host_3d.model_path == model_path:
		return true
	var ok := _creature_host_3d.setup(inst, model_path, with_outline)
	if not ok:
		clear_creature_3d()
	else:
		_place_creature()
	return ok


func _place_creature() -> void:
	# Đặt bóng và chân theo cùng mốc, kể cả sau khi nạp lại bản đồ.
	var depth := _creature_host_3d.get_pad_depth_offset()
	_creature_host_3d.position = Vector3(0.0, pad_surface_y, depth)
	_blob_shadow.position.z = depth + 0.05


## Giữ cả pose và animation khi gói bản đồ tải xong giữa trận.
func inherit_creature_3d(previous: Arena3DLandPad) -> void:
	if previous == null or _creature_host_3d != null:
		return
	var host := previous.get_creature_3d_host()
	if host == null or not host.has_model():
		return
	previous._creature_host_3d = null
	_creature_host_3d = host
	host.reparent(self, false)
	_place_creature()
	set_occupied(true)


func clear_creature_3d() -> void:
	if _creature_host_3d != null:
		_creature_host_3d.clear_model()
		_blob_shadow.position.z = 0.05


func get_creature_3d_host() -> Creature3DHost:
	return _creature_host_3d


func set_land_statuses(statuses: Array) -> void:
	_ensure_visual_nodes()
	_active_status_code = ""
	for st in statuses:
		if st is Dictionary:
			var code := str(st.get("type", "")).to_upper()
			if not code.is_empty():
				_active_status_code = code
				break
	if _status_ring != null:
		_status_ring.visible = not _active_status_code.is_empty()
		if _status_ring.visible and _status_mat != null:
			var scol := _status_color_for(_active_status_code)
			scol.a = 0.62
			_status_mat.albedo_color = scol


func play_summon_pulse() -> void:
	_ensure_visual_nodes()
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.09, 1.25, 1.09), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func get_world_corners() -> Array[Vector3]:
	var y := pad_surface_y
	return [
		to_global(Vector3(-pad_half_width, y, -pad_half_depth)),
		to_global(Vector3(pad_half_width, y, -pad_half_depth)),
		to_global(Vector3(pad_half_width, y, pad_half_depth)),
		to_global(Vector3(-pad_half_width, y, pad_half_depth)),
	]


static func _status_color_for(code: String) -> Color:
	match code:
		"LAND_HAZARD":
			return Color(0.45, 0.96, 0.30)
		"LAND_SEAL":
			return Color(0.78, 0.42, 0.98)
		"LAND_BLESSING":
			return Color(1.0, 0.88, 0.32)
		_:
			return Color(0.40, 0.85, 1.0)


static func _get_shared_blob_texture() -> Texture2D:
	if _shared_blob_tex != null:
		return _shared_blob_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var max_r := sz * 0.48
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center) / max_r
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_shared_blob_tex = ImageTexture.create_from_image(img)
	return _shared_blob_tex


static func _build_rect_ring_mesh(hw: float, hd: float, thickness: float) -> ArrayMesh:
	var ihw := maxf(0.05, hw - thickness)
	var ihd := maxf(0.05, hd - thickness)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var outer := [
		Vector3(-hw, 0.0, -hd),
		Vector3(hw, 0.0, -hd),
		Vector3(hw, 0.0, hd),
		Vector3(-hw, 0.0, hd),
	]
	var inner := [
		Vector3(-ihw, 0.0, -ihd),
		Vector3(ihw, 0.0, -ihd),
		Vector3(ihw, 0.0, ihd),
		Vector3(-ihw, 0.0, ihd),
	]
	for i in range(4):
		var j := (i + 1) % 4
		st.add_vertex(outer[i])
		st.add_vertex(outer[j])
		st.add_vertex(inner[j])
		st.add_vertex(outer[i])
		st.add_vertex(inner[j])
		st.add_vertex(inner[i])
	return st.commit()
