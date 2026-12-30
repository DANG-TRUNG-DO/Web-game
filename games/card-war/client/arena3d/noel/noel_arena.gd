extends Arena3DSceneBase

const Land := preload("res://scripts/arena3d/connected_land_pad.gd")
const SPACING := Land.SPACING
const SCENERY := preload("res://arena3d/noel/scenery.gdshader")
const SPARKS := preload("res://arena3d/noel/sparks.gdshader")
const INTRO_SECONDS := 3.15

var _silhouettes: Dictionary = {}
var _sleigh: MeshInstance3D
var _flight_time := 0.0


func _ready() -> void:
	Land.build(self, 1.0)
	_arrange_props()
	super._ready()
	play_intro()


func play_intro() -> void:
	_intro_active = true
	_flight_time = 0.0
	_pitch_deg = 14.5
	_apply_camera_transform()
	camera_changed.emit()


func cancel_intro() -> void:
	if _intro_active:
		_intro_active = false
		_pitch_deg = DEFAULT_PITCH_DEG
		_apply_camera_transform()
		camera_changed.emit()


func begin_orbit_drag() -> void:
	_intro_active = false
	super.begin_orbit_drag()


func adjust_zoom(step: float) -> void:
	cancel_intro()
	super.adjust_zoom(step)


func reset_camera() -> void:
	_intro_active = false
	super.reset_camera()


func set_orbit_angles_immediate(yaw_deg: float, pitch_deg: float, zoom_val: float) -> void:
	_intro_active = false
	super.set_orbit_angles_immediate(yaw_deg, pitch_deg, zoom_val)


func _process(delta: float) -> void:
	super._process(delta)
	_flight_time += delta
	if _sleigh.visible:
		_sleigh.rotation.y = 0.49 - 0.26 * _flight_time
		_sleigh.position.y = 0.24 * sin(_flight_time * 1.87) + 1.5 * smoothstep(1.65, 3.35, _flight_time)
	if _intro_active:
		_pitch_deg = lerpf(14.5, DEFAULT_PITCH_DEG, smoothstep(0.95, INTRO_SECONDS, _flight_time))
		_intro_active = _flight_time < INTRO_SECONDS
		_apply_camera_transform()
		camera_changed.emit()


func apply_quality_tier(tier: int) -> void:
	super.apply_quality_tier(tier)
	_update_occlusion()
	$Court.mesh.material.set_shader_parameter("quality", _quality_tier)


# Reserve the expanded hand and the action buttons at 100% zoom.
func auto_frame_for_viewport(vp_size: Vector2, safe_top: float, safe_bottom: float) -> void:
	super.auto_frame_for_viewport(vp_size, safe_top, maxf(safe_bottom, vp_size.y * 0.197))


# At steep or diagonal angles the nearest lane can move behind the hand.
# Bound the vertical camera offset by the nearest feet and the farthest head.
# Keep the shared orbit, zoom limits, spring and shake from Arena3DSceneBase.
func _apply_camera_transform() -> void:
	super._apply_camera_transform()
	if battle_camera == null:
		return
	var axis := yaw_pivot.basis.z
	var reach := absf(axis.x) * SPACING.x * 2.0 + absf(axis.z) * SPACING.y
	var row_center := -board_center.dot(axis)
	var to_camera := pitch_pivot.basis.transposed()
	var feet := to_camera * Vector3(0.0, -board_center.y, row_center + reach)
	var head := to_camera * Vector3(0.0, creature_ref_height - board_center.y, row_center - reach)
	var span := 2.0 * tan(deg_to_rad(camera_fov * 0.5))
	var above := span * (0.5 - 0.09)
	var below := span * (0.69 - 0.5)
	var fit := (head.y - feet.y + above * head.z + below * feet.z) / (above + below)
	var distance := maxf(battle_camera.position.z, fit)
	battle_camera.position.z = distance
	battle_camera.v_offset = minf(0.0, feet.y + below * (distance - feet.z))
	_update_occlusion()


func _arrange_props() -> void:
	# Part names encode the landmark, quality suffix and optional Fx prefix.
	# Group attachments and flares with the main silhouette in orbit views.
	var materials := {}
	for part: MeshInstance3D in $Props/Village.get_children():
		var label := str(part.name)
		var fx := label.begins_with("Fx")
		var unit := label.trim_prefix("Fx").get_slice("_", 0)
		var tier := ArenaView.QUALITY_LOW
		if label.ends_with("_Medium"):
			tier = ArenaView.QUALITY_MEDIUM
			part.add_to_group("quality_medium")
		elif label.ends_with("_High"):
			tier = ArenaView.QUALITY_HIGH
			part.add_to_group("quality_high")
		var shared := unit in ["Horizon", "Woodland", "Banks", "Snow", "Garland", "Delivery"] \
			or unit.ends_with("Drifts") or unit.ends_with("Parcels") or unit.ends_with("Baubles")
		var key := ("Shared" if shared else unit) + ("Fx" if fx else "")
		if not materials.has(key):
			var paint := ShaderMaterial.new()
			paint.shader = SPARKS if fx else SCENERY
			materials[key] = paint
		part.material_override = materials[key]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if fx:
			part.extra_cull_margin = 3.0
		if unit == "Delivery":
			_sleigh = part
			part.reparent($Props/Background)
		elif unit in ["Tree", "Horizon", "Woodland", "Banks", "ClockHouse", "Bakery", "Inn", "Lodge", "Workshop", "PostOffice"]:
			part.reparent($Props/Background)
		elif shared:
			part.reparent($Props/Foreground)
		else:
			part.reparent($Props/Midground)
		if not shared:
			if not _silhouettes.has(unit):
				var center := part.get_aabb().get_center()
				center.y = 0.0
				_silhouettes[unit] = {"direction": center.normalized(), "parts": {}, "materials": []}
			var group: Dictionary = _silhouettes[unit]
			group.parts[part] = tier
			if not group.materials.has(part.material_override):
				group.materials.append(part.material_override)
	$Props/Village.queue_free()


func _update_occlusion() -> void:
	if not yaw_pivot:
		return
	var axis := yaw_pivot.basis.z
	for group: Dictionary in _silhouettes.values():
		var coverage := 1.0 - smoothstep(0.59, 0.70, axis.dot(group.direction))
		for paint: ShaderMaterial in group.materials:
			paint.set_shader_parameter("coverage", coverage)
		for part: MeshInstance3D in group.parts:
			part.visible = coverage > 0.0 and _quality_tier >= group.parts[part]
