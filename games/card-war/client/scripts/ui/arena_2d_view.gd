class_name Arena2DView
extends ArenaView

## Cài đặt ArenaView cho bản đồ 2D truyền thống.
## Đóng gói nguyên vẹn hành vi draw_map_backdrop, overlay/decorations và compute_slot_rect của hệ thống 2D.

var _backdrop: _Backdrop2D = null
var _back_layer: Control = null
var _front_layer: Control = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backdrop = _Backdrop2D.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	_back_layer = Control.new()
	_back_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back_layer)

	_front_layer = Control.new()
	_front_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Lớp FRONT có thể được BattleScene chuyển vị trí vẽ lên trên _slots_layer
	add_child(_front_layer)


func setup(p_map_def: BattlefieldMapDef) -> void:
	super.setup(p_map_def)
	if _backdrop != null:
		_backdrop.map_def = map_def
		_backdrop.queue_redraw()


func is_3d_mode() -> bool:
	return false


func get_back_layer() -> Control:
	return _back_layer


func get_front_layer() -> Control:
	return _front_layer


func refresh_layout() -> void:
	if map_def == null:
		return
	var a_size := size
	if a_size.x <= 4.0 or a_size.y <= 4.0:
		return
	map_def.ensure_valid_slots()
	if _backdrop != null:
		_backdrop.map_def = map_def
		_backdrop.queue_redraw()
	BattlefieldMapRenderer.rebuild_overlay_and_decorations(_back_layer, _front_layer, map_def, a_size)


func get_slot_screen_rect(team: String, land_idx: int) -> Rect2:
	if map_def == null:
		return super.get_slot_screen_rect(team, land_idx)
	var slots := map_def.enemy_slots if team == GameState.TEAM_ENEMY else map_def.player_slots
	if land_idx < 0 or land_idx >= slots.size():
		return super.get_slot_screen_rect(team, land_idx)
	return BattlefieldMapRenderer.compute_slot_rect(slots[land_idx], map_def, size)


class _Backdrop2D extends Control:
	var map_def: BattlefieldMapDef = null

	func _draw() -> void:
		BattlefieldMapRenderer.draw_map_backdrop(self, map_def, size.y * 0.5, Rect2(Vector2.ZERO, size), false)
