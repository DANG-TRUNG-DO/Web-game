extends Arena3DSceneBase

const Land := preload("res://scripts/arena3d/connected_land_pad.gd")
const SPACING := Land.SPACING
const SCENERY := preload("res://arena3d/meadow_mill/scenery.gdshader")
const MILL_DIRECTION := Vector3(1.15, 0.0, -14.45)

var _mill: MeshInstance3D


func _ready() -> void:
	Land.build(self)
	_arrange_props()
	super._ready()


func apply_quality_tier(tier: int) -> void:
	super.apply_quality_tier(tier)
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
	# Hide the windmill when it would stand between the camera and the board.
	if _mill:
		var towards := (battle_camera.global_position - board_center).normalized()
		_mill.visible = towards.dot(MILL_DIRECTION.normalized()) < 0.715


func _arrange_props() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = SCENERY
	for prop: MeshInstance3D in $Props/Landscape.get_children():
		prop.material_override = paint
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if prop.name == &"Landmark":
			_mill = prop
		match prop.name:
			&"Horizon", &"Landmark", &"Hills":
				prop.reparent($Props/Background)
			&"Border", &"Petals":
				prop.reparent($Props/Foreground)
			_:
				prop.reparent($Props/Midground)
		# Match the generator's shadow masks.
		match prop.name:
			&"Orchard", &"Fence", &"Border":
				prop.add_to_group("quality_medium")
			&"Petals", &"Flowers":
				prop.add_to_group("quality_high")
	$Props/Landscape.queue_free()
