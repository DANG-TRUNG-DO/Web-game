class_name Arena3DSceneBase
extends Node3D

## Lớp nền chuẩn cho mọi Battle Map 3D của Card War.
## Quản lý CameraRig (Bounded Orbit + tự trượt mượt về góc mặc định khi thả xoay, giữ nguyên Zoom),
## Auto-Framing theo vùng an toàn giữa HUD và khay bài, 10 LandAnchors, 10 LandPads, và các mức chất lượng.

signal camera_changed

const DEFAULT_YAW_DEG := 0.0
const DEFAULT_PITCH_DEG := 23.0
const DEFAULT_ZOOM := 1.0

const MIN_PITCH_DEG := 14.0
const MAX_PITCH_DEG := 52.0
const MIN_ZOOM := 0.68
const MAX_ZOOM := 1.40

const FREE_MIN_PITCH_DEG := -12.0
const FREE_MAX_PITCH_DEG := 85.0
const FREE_MIN_ZOOM := 0.12
const FREE_MAX_ZOOM := 3.20
const FREE_MAX_PAN_RADIUS := 90.0
const FREE_MIN_HEIGHT := -2.0
const FREE_MAX_HEIGHT := 35.0
const PAN_SMOOTH_SPEED := 12.0

const SPRING_SPEED := 8.5
const ZOOM_SMOOTH_SPEED := 12.0

## Bật chế độ camera tự do di chuyển toàn bộ map (dùng trong Phòng Tập 3D)
var free_camera_enabled: bool = false

## Chiều cao chuẩn (đơn vị mét 3D) đại diện cho 1 quái vật đứng trên bệ để tính chiều cao slot trên màn hình
@export var creature_ref_height: float = 2.35
@export var camera_fov: float = 38.0
@export var board_center: Vector3 = Vector3(0.0, 1.15, -0.45)
@export var base_camera_distance: float = 18.0

var camera_rig: Node3D = null
var yaw_pivot: Node3D = null
var pitch_pivot: Node3D = null
var battle_camera: Camera3D = null

var _enemy_anchors: Array[Marker3D] = []
var _player_anchors: Array[Marker3D] = []
var _enemy_pads: Array[Arena3DLandPad] = []
var _player_pads: Array[Arena3DLandPad] = []

var _yaw_deg: float = DEFAULT_YAW_DEG
var _pitch_deg: float = DEFAULT_PITCH_DEG
var _zoom: float = DEFAULT_ZOOM
var _target_zoom: float = DEFAULT_ZOOM
var _free_pan_offset: Vector3 = Vector3.ZERO
var _target_pan_offset: Vector3 = Vector3.ZERO
var _is_orbiting: bool = false
var _spring_returning: bool = false
var _quality_tier: int = ArenaView.QUALITY_HIGH
var _shake_amp: float = 0.0
var _shake_time: float = 0.0
var _intro_active: bool = false
var _sun_base_color: Color = Color(1.0, 0.94, 0.84)


func _ready() -> void:
	_bind_standard_nodes()
	_apply_camera_transform()


func _bind_standard_nodes() -> void:
	camera_rig = get_node_or_null("CameraRig") as Node3D
	if camera_rig != null:
		yaw_pivot = camera_rig.get_node_or_null("YawPivot") as Node3D
		if yaw_pivot != null:
			pitch_pivot = yaw_pivot.get_node_or_null("PitchPivot") as Node3D
			if pitch_pivot != null:
				battle_camera = pitch_pivot.get_node_or_null("BattleCamera") as Camera3D
	if battle_camera == null:
		battle_camera = _find_camera_recursive(self)
	if battle_camera != null:
		battle_camera.fov = camera_fov
		battle_camera.current = true

	_enemy_anchors.clear()
	_player_anchors.clear()
	var anchors_root := get_node_or_null("LandAnchors")
	if anchors_root != null:
		for i in range(5):
			_enemy_anchors.append(anchors_root.get_node_or_null("Enemy%d" % i) as Marker3D)
			_player_anchors.append(anchors_root.get_node_or_null("Player%d" % i) as Marker3D)

	_enemy_pads.clear()
	_player_pads.clear()
	var pads_root := get_node_or_null("LandPads")
	if pads_root != null:
		for i in range(5):
			_enemy_pads.append(pads_root.get_node_or_null("EnemyPad%d" % i) as Arena3DLandPad)
			_player_pads.append(pads_root.get_node_or_null("PlayerPad%d" % i) as Arena3DLandPad)


func _find_camera_recursive(node: Node) -> Camera3D:
	if node is Camera3D:
		return node as Camera3D
	for ch in node.get_children():
		var c := _find_camera_recursive(ch)
		if c != null:
			return c
	return null


func _process(delta: float) -> void:
	var dirty := false
	if _spring_returning and not _is_orbiting:
		var t := clampf(delta * SPRING_SPEED, 0.0, 1.0)
		var prev_y := _yaw_deg
		var prev_p := _pitch_deg
		_yaw_deg = rad_to_deg(lerp_angle(deg_to_rad(_yaw_deg), deg_to_rad(DEFAULT_YAW_DEG), t))
		_pitch_deg = lerpf(_pitch_deg, DEFAULT_PITCH_DEG, t)
		if absf(wrapf(_yaw_deg - DEFAULT_YAW_DEG, -180.0, 180.0)) < 0.08 and absf(_pitch_deg - DEFAULT_PITCH_DEG) < 0.05:
			_yaw_deg = DEFAULT_YAW_DEG
			_pitch_deg = DEFAULT_PITCH_DEG
			_spring_returning = false
		if not is_equal_approx(prev_y, _yaw_deg) or not is_equal_approx(prev_p, _pitch_deg):
			dirty = true

	if absf(_zoom - _target_zoom) > 0.0005:
		_zoom = lerpf(_zoom, _target_zoom, clampf(delta * ZOOM_SMOOTH_SPEED, 0.0, 1.0))
		if absf(_zoom - _target_zoom) <= 0.001:
			_zoom = _target_zoom
		dirty = true

	if _free_pan_offset.distance_squared_to(_target_pan_offset) > 0.0001:
		_free_pan_offset = _free_pan_offset.lerp(_target_pan_offset, clampf(delta * PAN_SMOOTH_SPEED, 0.0, 1.0))
		if _free_pan_offset.distance_squared_to(_target_pan_offset) <= 0.0004:
			_free_pan_offset = _target_pan_offset
		dirty = true

	if _shake_amp > 0.001:
		_shake_time += delta * 36.0
		_shake_amp = maxf(0.0, _shake_amp - delta * 2.4)
		dirty = true

	if dirty:
		_apply_camera_transform()
		camera_changed.emit()


func play_intro() -> void:
	_intro_active = true
	_is_orbiting = false
	_yaw_deg = -14.0
	_pitch_deg = clampf(DEFAULT_PITCH_DEG + 8.0, MIN_PITCH_DEG, MAX_PITCH_DEG)
	_zoom = clampf(DEFAULT_ZOOM + 0.16, MIN_ZOOM, MAX_ZOOM)
	_target_zoom = DEFAULT_ZOOM
	_spring_returning = true
	_apply_camera_transform()
	camera_changed.emit()


func cancel_intro() -> void:
	if _intro_active:
		_intro_active = false
		_spring_returning = true
		_target_zoom = DEFAULT_ZOOM


func _apply_camera_transform() -> void:
	if camera_rig == null or yaw_pivot == null or pitch_pivot == null or battle_camera == null:
		return
	var shake_off := Vector3.ZERO
	if _shake_amp > 0.001:
		shake_off = Vector3(sin(_shake_time * 1.3) * _shake_amp, cos(_shake_time * 1.7) * _shake_amp * 0.6, 0.0)
	camera_rig.position = board_center + _free_pan_offset + shake_off
	yaw_pivot.rotation_degrees = Vector3(0.0, _yaw_deg, 0.0)
	pitch_pivot.rotation_degrees = Vector3(-_pitch_deg, 0.0, 0.0)
	battle_camera.position = Vector3(0.0, 0.0, base_camera_distance * _zoom)
	battle_camera.rotation = Vector3.ZERO


func begin_orbit_drag() -> void:
	_is_orbiting = true
	_spring_returning = false


func orbit_drag(delta_px: Vector2) -> void:
	_is_orbiting = true
	_spring_returning = false
	# Cho phép xoay tự do 360 độ quanh bản đồ
	_yaw_deg = wrapf(_yaw_deg - delta_px.x * 0.24, -180.0, 180.0)
	var min_p := FREE_MIN_PITCH_DEG if free_camera_enabled else MIN_PITCH_DEG
	var max_p := FREE_MAX_PITCH_DEG if free_camera_enabled else MAX_PITCH_DEG
	_pitch_deg = clampf(_pitch_deg + delta_px.y * 0.14, min_p, max_p)
	_apply_camera_transform()
	camera_changed.emit()


func end_orbit_drag() -> void:
	_is_orbiting = false
	if not free_camera_enabled:
		_spring_returning = true


func pan_free_camera(local_move: Vector3) -> void:
	if not free_camera_enabled:
		return
	var yaw_rad := deg_to_rad(_yaw_deg)
	var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var delta_world := right * local_move.x + Vector3.UP * local_move.y + forward * local_move.z
	_target_pan_offset += delta_world
	var horiz := Vector2(_target_pan_offset.x, _target_pan_offset.z)
	if horiz.length() > FREE_MAX_PAN_RADIUS:
		horiz = horiz.normalized() * FREE_MAX_PAN_RADIUS
		_target_pan_offset.x = horiz.x
		_target_pan_offset.z = horiz.y
	_target_pan_offset.y = clampf(_target_pan_offset.y, FREE_MIN_HEIGHT, FREE_MAX_HEIGHT)


func pan_drag(delta_px: Vector2) -> void:
	if not free_camera_enabled:
		return
	var pan_scale := maxf(0.012, 0.022 * _zoom)
	pan_free_camera(Vector3(-delta_px.x * pan_scale, 0.0, delta_px.y * pan_scale))


func adjust_zoom(step: float) -> void:
	if free_camera_enabled:
		var scaled_step := step * maxf(0.45, _target_zoom)
		_target_zoom = clampf(_target_zoom + scaled_step, FREE_MIN_ZOOM, FREE_MAX_ZOOM)
	else:
		_target_zoom = clampf(_target_zoom + step, MIN_ZOOM, MAX_ZOOM)


func reset_camera() -> void:
	_is_orbiting = false
	_spring_returning = true
	_target_zoom = DEFAULT_ZOOM
	_target_pan_offset = Vector3.ZERO


func set_orbit_angles_immediate(yaw_deg: float, pitch_deg: float, zoom_val: float) -> void:
	_is_orbiting = false
	_spring_returning = false
	_yaw_deg = wrapf(yaw_deg, -180.0, 180.0)
	_pitch_deg = clampf(pitch_deg, MIN_PITCH_DEG, MAX_PITCH_DEG)
	_zoom = clampf(zoom_val, MIN_ZOOM, MAX_ZOOM)
	_target_zoom = _zoom
	_apply_camera_transform()
	camera_changed.emit()


func get_zoom_ratio() -> float:
	# Hiển thị trực quan cho người chơi: 1.0 = 100%, zoom gần hơn (distance nhỏ hơn) = >100%
	return 1.0 / maxf(0.1, _target_zoom)


func get_camera() -> Camera3D:
	return battle_camera


func get_anchor(team: String, land_idx: int) -> Marker3D:
	var arr := _enemy_anchors if team == GameState.TEAM_ENEMY else _player_anchors
	if land_idx < 0 or land_idx >= arr.size():
		return null
	return arr[land_idx]


func get_pad(team: String, land_idx: int) -> Arena3DLandPad:
	var arr := _enemy_pads if team == GameState.TEAM_ENEMY else _player_pads
	if land_idx < 0 or land_idx >= arr.size():
		return null
	return arr[land_idx]


func trigger_camera_shake(strength: float = 0.25) -> void:
	_shake_amp = maxf(_shake_amp, clampf(strength, 0.05, 0.55))


## Tự tính base_camera_distance tối ưu cho tỷ lệ màn hình hiện tại sao cho cả 10 ô Land
## (bao gồm chiều cao quái vật và thanh nút) nằm gọn giữa HUD trên và khay bài dưới.
func auto_frame_for_viewport(vp_size: Vector2, safe_top: float, safe_bottom: float) -> void:
	if battle_camera == null or vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	var saved_yaw := _yaw_deg
	var saved_pitch := _pitch_deg
	var saved_zoom := _zoom
	_yaw_deg = DEFAULT_YAW_DEG
	_pitch_deg = DEFAULT_PITCH_DEG
	_zoom = DEFAULT_ZOOM

	var lo := 11.0
	var hi := 26.0
	for _iter in range(18):
		var mid := (lo + hi) * 0.5
		base_camera_distance = mid
		_apply_camera_transform()
		if _all_anchors_fit_safe_area(vp_size, safe_top, safe_bottom):
			hi = mid
		else:
			lo = mid
	base_camera_distance = hi
	_yaw_deg = saved_yaw
	_pitch_deg = saved_pitch
	_zoom = saved_zoom
	_apply_camera_transform()
	camera_changed.emit()


func _all_anchors_fit_safe_area(vp_size: Vector2, safe_top: float, safe_bottom: float) -> bool:
	var ui_scale := maxf(1.0, vp_size.y / 720.0)
	var margin_x := vp_size.x * 0.05
	var min_y := safe_top + 10.0 * ui_scale
	var max_y := vp_size.y - safe_bottom - 14.0 * ui_scale
	for i in range(5):
		for team in [GameState.TEAM_ENEMY, GameState.TEAM_PLAYER]:
			var a := get_anchor(team, i)
			if a == null:
				continue
			var foot := battle_camera.unproject_position(a.global_position)
			var head := battle_camera.unproject_position(a.global_position + Vector3.UP * creature_ref_height)
			var pad := get_pad(team, i)
			var half_w := pad.pad_half_width if pad != null else 1.0
			var left_p := battle_camera.unproject_position(a.global_position + Vector3(-half_w, 0.0, 0.0))
			var right_p := battle_camera.unproject_position(a.global_position + Vector3(half_w, 0.0, 0.0))
			# Chừa thêm 76px (quy đổi theo tỉ lệ HiDPI) bên dưới chân cho thanh HP/tên/nút hành động
			var slot_bottom := foot.y + (76.0 if team == GameState.TEAM_PLAYER else 56.0) * ui_scale
			if head.y < min_y or slot_bottom > max_y or left_p.x < margin_x or right_p.x > vp_size.x - margin_x:
				return false
	return true


func apply_quality_tier(tier: int) -> void:
	_quality_tier = clampi(tier, ArenaView.QUALITY_LOW, ArenaView.QUALITY_HIGH)
	var sun := _find_directional_light(self)
	if sun != null:
		sun.shadow_enabled = (_quality_tier >= ArenaView.QUALITY_HIGH)
	_apply_quality_groups(self)


func _apply_quality_groups(node: Node) -> void:
	if node is Node3D:
		if node.is_in_group("quality_high"):
			(node as Node3D).visible = (_quality_tier >= ArenaView.QUALITY_HIGH)
		elif node.is_in_group("quality_medium"):
			(node as Node3D).visible = (_quality_tier >= ArenaView.QUALITY_MEDIUM)
	for ch in node.get_children():
		_apply_quality_groups(ch)


func _find_directional_light(node: Node) -> DirectionalLight3D:
	if node is DirectionalLight3D:
		return node as DirectionalLight3D
	for ch in node.get_children():
		var found := _find_directional_light(ch)
		if found != null:
			return found
	return null


func handle_battle_event(ev: Dictionary) -> void:
	var ev_type := str(ev.get("type", ""))
	match ev_type:
		"summon":
			var pad := get_pad(str(ev.get("team", "")), int(ev.get("land_index", -1)))
			if pad != null:
				pad.play_summon_pulse()
		"hit":
			var dmg := int(ev.get("damage", 0))
			if dmg >= 10:
				trigger_camera_shake(0.16 if dmg < 20 else 0.28)
		"hero_hit":
			trigger_camera_shake(0.30)
		"death":
			var dpad := get_pad(str(ev.get("team", "")), int(ev.get("land_index", -1)))
			if dpad != null:
				dpad.play_summon_pulse()
		"lands_swapped":
			var t_sw := str(ev.get("team", ""))
			var pa := get_pad(t_sw, int(ev.get("land_a", -1)))
			var pb := get_pad(t_sw, int(ev.get("land_b", -1)))
			if pa != null:
				pa.play_summon_pulse()
			if pb != null:
				pb.play_summon_pulse()
		"turn_changed":
			var sun := _find_directional_light(self)
			if sun != null and is_inside_tree():
				var is_player_turn := str(ev.get("team", "")) == GameState.TEAM_PLAYER
				var target_col := _sun_base_color if is_player_turn else Color(0.92, 0.90, 1.0)
				var tw := create_tween()
				tw.tween_property(sun, "light_color", target_col, 0.35)
		"match_ended":
			reset_camera()
