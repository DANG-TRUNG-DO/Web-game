class_name ArenaView
extends Control

## Lớp giao diện trừu tượng cho hiển thị chiến trường (2D hoặc 3D).
## BattleScene chỉ gọi các phương thức của ArenaView, không phụ thuộc trực tiếp vào 2D hay 3D.

signal slot_layout_changed

const QUALITY_LOW := 0
const QUALITY_MEDIUM := 1
const QUALITY_HIGH := 2

var map_def: BattlefieldMapDef = null
var safe_top_px: float = 64.0
var safe_bottom_px: float = 136.0
var quality_tier: int = QUALITY_HIGH


func setup(p_map_def: BattlefieldMapDef) -> void:
	map_def = p_map_def


func is_3d_mode() -> bool:
	return false


func set_safe_area(top_px: float, bottom_px: float) -> void:
	safe_top_px = maxf(0.0, top_px)
	safe_bottom_px = maxf(0.0, bottom_px)


func set_quality(tier: int) -> void:
	quality_tier = clampi(tier, QUALITY_LOW, QUALITY_HIGH)


func refresh_layout() -> void:
	pass


func get_slot_screen_rect(_team: String, _land_idx: int) -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(120.0, 128.0))


## Trả về đa giác 4 góc trên màn hình của ô Land 3D (dùng cho hit-test chuột chính xác).
## Trả về rỗng ở chế độ 2D (dùng Rect2 mặc định của Control).
func get_slot_hit_polygon(_team: String, _land_idx: int) -> PackedVector2Array:
	return PackedVector2Array()


func get_depth_scale(_team: String, _land_idx: int) -> float:
	return 1.0


func get_slot_z_index(_team: String, _land_idx: int) -> int:
	return 0


func set_land_highlight(_team: String, _land_idx: int, _active: bool, _color: Color = Color.WHITE) -> void:
	pass


func set_land_hover(_team: String, _land_idx: int, _active: bool) -> void:
	pass


func set_land_statuses(_team: String, _land_idx: int, _statuses: Array) -> void:
	pass


func set_land_occupied(_team: String, _land_idx: int, _occupied: bool) -> void:
	pass


func bind_creature_3d(_team: String, _land_idx: int, _inst: CreatureInstance) -> bool:
	return false


func clear_creature_3d(_team: String, _land_idx: int) -> void:
	pass


func play_creature_3d_anim(_team: String, _land_idx: int, _anim_name: String, _extra: Dictionary = {}) -> void:
	pass


func on_battle_event(_ev: Dictionary) -> void:
	pass


func get_back_layer() -> Control:
	return null


func get_front_layer() -> Control:
	return null


func get_camera_zoom_ratio() -> float:
	return 1.0


func reset_camera() -> void:
	pass
