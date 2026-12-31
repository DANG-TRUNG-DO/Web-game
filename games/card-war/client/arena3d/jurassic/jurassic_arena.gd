extends Arena3DSceneBase

const Land := preload("res://scripts/arena3d/connected_land_pad.gd")
const SPACING := Land.SPACING
const SCENERY := preload("res://arena3d/jurassic/jurassic.gdshader")

const YOSHI := preload("res://arena3d/jurassic/companion.gdshader")
const SKIN := preload("res://arena3d/jurassic/yoshi.png")

var _paint := ShaderMaterial.new()
var _swimmer: MeshInstance3D
var _flock: MeshInstance3D
var _time := 0.0


func _ready() -> void:
	Land.build(self, 1.0)
	_arrange_props()
	var companion := $Props/Foreground/Companion/Yoshi as MeshInstance3D
	var skin := ShaderMaterial.new()
	skin.shader = YOSHI
	skin.set_shader_parameter("atlas", SKIN)
	companion.material_override = skin
	companion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	super._ready()


func apply_quality_tier(tier: int) -> void:
	super.apply_quality_tier(tier)
	$Court.mesh.material.set_shader_parameter("quality", _quality_tier)
	$River.mesh.material.set_shader_parameter("quality", _quality_tier)
	_paint.set_shader_parameter("quality", _quality_tier)


# Reserve the expanded hand and the action buttons at 100% zoom.
func auto_frame_for_viewport(vp_size: Vector2, safe_top: float, safe_bottom: float) -> void:
	if not battle_camera or vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	super.auto_frame_for_viewport(vp_size, safe_top, maxf(safe_bottom, vp_size.y * 0.197))
	# Leave a strip of sky above the volcano at the default zoom.
	base_camera_distance *= 1.079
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
	battle_camera.v_offset = minf(0.50, feet.y + below * (distance - feet.z))


func _arrange_props() -> void:
	_paint.shader = SCENERY
	_paint.set_shader_parameter("visibility_map", $Court.mesh.material.get_shader_parameter("visibility_map"))
	for part: MeshInstance3D in $Props/Landscape.get_children():
		part.material_override = _paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 1.3
		match part.name:
			&"Summit", &"Vapor", &"Clouds", &"Horizon", &"Backwoods", &"Flock", &"Canopy":
				part.reparent($Props/Background)
			&"Nest", &"Gems", &"Tokens", &"Ferns", &"Fence", &"Petals":
				part.reparent($Props/Foreground)
			_:
				part.reparent($Props/Midground)
		match part.name:
			&"Flock", &"Cycads", &"Trike", &"Stego", &"Reefs", &"Clouds", &"Spans":
				part.add_to_group("quality_medium")
			&"Canopy", &"Nursery", &"Ferns", &"Petals", &"Backwoods", &"Gems", &"Grove", &"Nests", &"Crests", &"Lilies":
				part.add_to_group("quality_high")
	_swimmer = $Props/Midground/Lagoon
	_flock = $Props/Background/Flock
	$Props/Landscape.queue_free()


func _process(delta: float) -> void:
	super._process(delta)
	_time += delta
	_swimmer.position.y = 0.084 * sin(_time * 2.07)
	if _flock.visible:
		_flock.position.x = 1.12 * sin(0.56 * _time)
		_flock.position.y = 0.18 * sin(2.42 * _time)
