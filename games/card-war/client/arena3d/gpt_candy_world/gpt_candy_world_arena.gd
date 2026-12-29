extends Arena3DSceneBase

const Land := preload("res://scripts/arena3d/connected_land_pad.gd")
const SPACING := Land.SPACING
const CONFECTION := preload("res://arena3d/gpt_candy_world/confection.gdshader")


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


func _arrange_props() -> void:
	var sweets := ShaderMaterial.new()
	sweets.shader = CONFECTION
	for prop: MeshInstance3D in $Props/SugarValley.get_children():
		prop.material_override = sweets
		# The static props have soft contact shadows baked into the landscape.
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match prop.name:
			&"Horizon", &"Foothills", &"Palace", &"Prism", &"Sunshine":
				prop.reparent($Props/Background)
			&"Bonbons", &"HundredsAndThousands", &"Pralines":
				prop.reparent($Props/Foreground)
			_:
				prop.reparent($Props/Midground)
		match prop.name:
			&"Orchard", &"Patisserie", &"Sunshine", &"Piping":
				prop.add_to_group("quality_medium")
			&"HundredsAndThousands", &"Pralines", &"Marshmallow":
				prop.add_to_group("quality_high")
	$Props/SugarValley.queue_free()
