extends Arena3DLandPad
## One continuous cross-section table for the floor, picking and action overlays.
const SPACING := Vector2(3.5, 4.25)
const SCENERY_SCALE := 1.17
const STEPS := 24 # Per side. See connected_court.gdshaderinc.
var _outline: Array[Vector3] = []


static func build(arena: Node3D, scenery_scale: float = SCENERY_SCALE) -> void:
	var seams := PackedVector4Array()
	for j in range(-STEPS, STEPS + 1):
		var z := SPACING.y * 2.0 * j / STEPS
		var section := Vector4()
		for k in range(4):
			var wave := 0.16 * sin(z * 0.79 + k * 2.2) + 0.055 * sin(z * 1.46 - k)
			section[k] = (k - 1.5) * SPACING.x + wave
		seams.append(section)
	var court := arena.get_node("Court") as MeshInstance3D
	var material := court.mesh.material as ShaderMaterial
	material.set_shader_parameter("extent", Vector2(2.5, 2.0) * SPACING)
	material.set_shader_parameter("seams", seams)
	# Keep the baked shadow lookup in the original landscape coordinates.
	arena.get_node("Props").scale = Vector3.ONE * scenery_scale
	material.set_shader_parameter("scenery_scale", scenery_scale)
	for side in [-1, 1]:
		var prefix := "Enemy" if side < 0 else "Player"
		for i in range(GameState.LAND_COUNT):
			var pad := new()
			pad.name = "%sPad%d" % [prefix, i]
			pad.team = GameState.TEAM_ENEMY if side < 0 else GameState.TEAM_PLAYER
			pad.land_index = i
			pad.virtual_mode = true
			pad.pad_surface_y = 0.0
			pad.pad_half_width = SPACING.x * 0.5
			pad.pad_half_depth = SPACING.y
			pad.position = Vector3((i - 2) * SPACING.x, 0.0, side * SPACING.y)
			pad._make_outline(seams, 0 if side < 0 else STEPS)
			arena.get_node("LandPads").add_child(pad)
			var anchor := Marker3D.new()
			anchor.name = "%s%d" % [prefix, i]
			anchor.position = pad.position
			arena.get_node("LandAnchors").add_child(anchor)


func _make_outline(seams: PackedVector4Array, start: int) -> void:
	for j in range(STEPS + 1):
		var section := seams[start + j]
		var left := -2.5 * SPACING.x if land_index == 0 else section[land_index - 1]
		var right := 2.5 * SPACING.x if land_index == 4 else section[land_index]
		var z := pad_half_depth * (2.0 * j / STEPS - 1.0)
		_outline.push_front(Vector3(left - position.x, 0, z))
		_outline.append(Vector3(right - position.x, 0, z))


func get_world_corners() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for point in _outline:
		points.append(global_transform * point)
	return points


func _ready() -> void:
	super._ready()
	_blob_shadow.scale.z = 0.58
	_highlight_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_highlight_ring.mesh = _overlay(0.09, 0.13)
	_status_ring.mesh = _overlay(0.25, 0.12)
	_highlight_fill.mesh = _overlay(0.09, 0.0)


func _inset(index: int, margin: float) -> Vector3:
	var point := _outline[index]
	point.x += margin if index <= STEPS else -margin
	point.z = clampf(point.z, margin - pad_half_depth, pad_half_depth - margin)
	return point


func _overlay(margin: float, thickness: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	if thickness == 0.0:
		for j in range(STEPS + 1):
			vertices.append(_inset(STEPS - j, margin))
			vertices.append(_inset(STEPS + 1 + j, margin))
	else:
		for j in range(_outline.size() + 1):
			var index := j % _outline.size()
			vertices.append(_inset(index, margin))
			vertices.append(_inset(index, margin + thickness))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return mesh
