extends Arena3DSceneBase

const Land := preload("res://scripts/arena3d/connected_land_pad.gd")
const SPACING := Land.SPACING
const SCENERY := preload("res://arena3d/moon_base/scenery.gdshader")
const GLOW := preload("res://arena3d/moon_base/glow.gdshader")


func _ready() -> void:
	Land.build(self, 1.0)
	_arrange_props()
	super._ready()


func apply_quality_tier(tier: int) -> void:
	super.apply_quality_tier(tier)
	$Court.mesh.material.set_shader_parameter("quality", _quality_tier)


# Reserve the expanded hand and the action buttons at 100% zoom.
func auto_frame_for_viewport(vp_size: Vector2, safe_top: float, safe_bottom: float) -> void:
	if not battle_camera or vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	super.auto_frame_for_viewport(vp_size, safe_top, maxf(safe_bottom, vp_size.y * 0.197))
	# Include the landing pad and both front beacons at the default pitch.
	base_camera_distance *= 1.086
	_apply_camera_transform()
	camera_changed.emit()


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
	battle_camera.v_offset = minf(0.82, feet.y + below * (distance - feet.z))


func _arrange_props() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = SCENERY
	var glow := ShaderMaterial.new()
	glow.shader = GLOW
	for part: MeshInstance3D in $Props/Landscape.get_children():
		var is_glow := part.name == &"Glow_High"
		part.material_override = glow if is_glow else paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 2.0 if is_glow else 0.3
		var label := str(part.name)
		if label.ends_with("_High"):
			part.add_to_group("quality_high")
		elif label.ends_with("_Medium"):
			part.add_to_group("quality_medium")
		match label.get_slice("_", 0):
			"Horizon", "Observatory", "Terraces", "Garden", "Relay", "Hangar":
				part.reparent($Props/Background)
			"GuardRails", "Stones", "Launch", "Rover", "Treads":
				part.reparent($Props/Foreground)
			_:
				part.reparent($Props/Midground)
	$Props/Landscape.queue_free()
