extends Arena3DSceneBase

const Land := preload("res://scripts/arena3d/connected_land_pad.gd")
const VILLAGE := preload("res://arena3d/non_song_gam_voc/village.gdshader")
const INTRO_SECONDS := 2.6
var _intro_time := 0.0
var _framing := false
# Unit IDs are shared by all batches of a single tree or building.
# Hide the trim with the structure, including when the quality tier changes.
var _tall: Dictionary = {}
var _directions: Dictionary = {}
var _paint_by_unit: Dictionary = {}


func _ready() -> void:
	Land.build(self, 1.0)
	var paint := ShaderMaterial.new()
	paint.shader = VILLAGE
	for part: MeshInstance3D in $Props/Landscape.get_children():
		var group := StringName(str(part.name).get_slice("Unit", 0))
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match group:
			&"Horizon", &"SkyLife", &"Terraces", &"KhueVanCac", &"FlagTower", &"BellTower":
				part.reparent($Props/Background)
			&"Petals", &"Meadow", &"Boundary", &"Banks", &"Buffalo":
				part.reparent($Props/Foreground)
			_:
				part.reparent($Props/Midground)
		if part.name == &"SkyLife":
			part.extra_cull_margin = 36.0
		else:
			part.extra_cull_margin = 1.0
		if "Unit" in str(part.name):
			var id := str(part.name).get_slice("Unit", 1)
			_tall[part] = id
			if not _paint_by_unit.has(id):
				_paint_by_unit[id] = paint.duplicate()
			part.material_override = _paint_by_unit[id]
			if group != &"Filigree" and group != &"Canopy":
				var center := part.get_aabb().get_center()
				center.y = 0.0
				_directions[id] = center.normalized()
		match group:
			&"Hamlet", &"Orchard", &"Banks", &"Bamboo", &"Farmland", &"Wharf":
				part.add_to_group("quality_medium")
			&"Petals", &"Harvest", &"Filigree", &"Meadow", &"Canopy", &"Wildlife", &"Market":
				part.add_to_group("quality_high")
	$Props/Landscape.queue_free()
	super._ready()
	play_intro()


func apply_quality_tier(tier: int) -> void:
	super.apply_quality_tier(tier)
	_apply_camera_transform()
	$Court.mesh.material.set_shader_parameter("quality", _quality_tier)


func play_intro() -> void:
	_intro_active = true
	_intro_time = 0.0
	_apply_camera_transform()
	camera_changed.emit()


func _process(delta: float) -> void:
	super._process(delta)
	if not _intro_active:
		return
	_intro_time += delta
	if _intro_time >= INTRO_SECONDS:
		cancel_intro()
		return
	var flash := smoothstep(0.3, 0.85, _intro_time) * (1.0 - smoothstep(0.85, 1.8, _intro_time))
	$Court.mesh.material.set_shader_parameter("glint", flash)
	_apply_camera_transform()
	camera_changed.emit()


func cancel_intro() -> void:
	if _intro_active:
		_intro_active = false
		$Court.mesh.material.set_shader_parameter("glint", 0.0)
		_apply_camera_transform()
		camera_changed.emit()


func begin_orbit_drag() -> void:
	cancel_intro()
	super.begin_orbit_drag()


func adjust_zoom(step: float) -> void:
	cancel_intro()
	super.adjust_zoom(step)


func reset_camera() -> void:
	cancel_intro()
	super.reset_camera()


func set_orbit_angles_immediate(yaw_deg: float, pitch_deg: float, zoom_val: float) -> void:
	cancel_intro()
	super.set_orbit_angles_immediate(yaw_deg, pitch_deg, zoom_val)


func auto_frame_for_viewport(vp_size: Vector2, safe_top: float, safe_bottom: float) -> void:
	_framing = true
	super.auto_frame_for_viewport(vp_size, safe_top, maxf(safe_bottom, vp_size.y * 0.197))
	_framing = false
	_apply_camera_transform()
	camera_changed.emit()


func _apply_camera_transform() -> void:
	super._apply_camera_transform()
	if not battle_camera:
		return
	# Keep the outermost feet above the hand and the far heads below the HUD.
	var intro := 1.0 - smoothstep(0.32, INTRO_SECONDS, _intro_time) if _intro_active and not _framing else 0.0
	pitch_pivot.rotation_degrees.x += 3.8 * intro
	var axis := yaw_pivot.basis.z
	var reach := absf(axis.x) * Land.SPACING.x * 2.0 + absf(axis.z) * Land.SPACING.y
	var row_center := -board_center.dot(axis)
	var to_camera := pitch_pivot.basis.transposed()
	var feet := to_camera * Vector3(0.0, -board_center.y, row_center + reach)
	var head := to_camera * Vector3(0.0, creature_ref_height - board_center.y, row_center - reach)
	var span := 2.0 * tan(deg_to_rad(camera_fov * 0.5))
	var above := span * 0.41
	var below := span * 0.19
	var fit := (head.y - feet.y + above * head.z + below * feet.z) / (above + below)
	var distance := maxf(battle_camera.position.z, fit)
	battle_camera.position.z = distance * (1.0 + 0.29 * intro)
	battle_camera.v_offset = minf(0.21, feet.y + below * (distance - feet.z)) + intro * 2.0
	if not _framing:
		_update_occlusion(axis)


func _update_occlusion(axis: Vector3) -> void:
	# Blend out only on approach. Keep the whole silhouette, including small
	# attachments, at the same coverage during the transition.
	for id: String in _directions:
		var near := axis.dot(_directions[id])
		var coverage := 1.0 - smoothstep(0.68, 0.852, near)
		_paint_by_unit[id].set_shader_parameter("coverage", coverage)
	for part: MeshInstance3D in _tall:
		var allowed := _quality_tier == ArenaView.QUALITY_HIGH or not part.is_in_group("quality_high")
		if _quality_tier == ArenaView.QUALITY_LOW and part.is_in_group("quality_medium"):
			allowed = false
		part.visible = allowed and axis.dot(_directions[_tall[part]]) < 0.852
