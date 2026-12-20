class_name CreatureModelHost
extends Node2D

## Bộ nạp mô hình Creature linh hoạt cho Ô Đất:
## 1) Ưu tiên nạp Scene thiết kế riêng tại: res://scenes/creatures/<sprite_key>.tscn
## 2) Nếu có artwork_path (ảnh đã tách nền từ Card Creator) -> tự tạo Sprite2D + AnimationPlayer (Idle, Attack, Hit, Death).
## 3) Fallback sang CartoonCreatureSprite vẽ sẵn.

const CREATURES_DIR := "res://scenes/creatures"

var _custom_instance: Node = null
var _anim_player: AnimationPlayer = null
var _anim_sprite: AnimatedSprite2D = null
var _fallback_sprite: CartoonCreatureSprite = null
var _facing_dir: float = 1.0


func setup(sprite_key: String, faction: String, facing_dir: float, artwork_path: String = "") -> void:
	_facing_dir = facing_dir
	_clear_current()

	var scene_path := "%s/%s.tscn" % [CREATURES_DIR, sprite_key]
	if not sprite_key.is_empty() and ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed != null:
			_custom_instance = packed.instantiate()
			add_child(_custom_instance)
			if _custom_instance is Node2D:
				(_custom_instance as Node2D).scale.x *= _facing_dir
			_anim_player = _find_node_of_type(_custom_instance, "AnimationPlayer") as AnimationPlayer
			_anim_sprite = _find_node_of_type(_custom_instance, "AnimatedSprite2D") as AnimatedSprite2D
			set_anim_state("Idle")
			return

	if not artwork_path.is_empty():
		var tex := CardUI._load_custom_texture(artwork_path)
		if tex != null:
			_build_model_from_texture(tex)
			return

	_fallback_sprite = CartoonCreatureSprite.new()
	add_child(_fallback_sprite)
	_fallback_sprite.setup(sprite_key, faction, facing_dir)


func _build_model_from_texture(tex: Texture2D) -> void:
	var root_model := Node2D.new()
	add_child(root_model)
	_custom_instance = root_model

	var visual := Node2D.new()
	visual.name = "Visual"
	root_model.add_child(visual)

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = tex
	var tex_size := tex.get_size()
	var max_side := maxf(tex_size.x, tex_size.y)
	if max_side > 0.0:
		var s := 108.0 / max_side
		sprite.scale = Vector2(s * _facing_dir, s)
	visual.add_child(sprite)

	_anim_player = AnimationPlayer.new()
	root_model.add_child(_anim_player)

	var lib := AnimationLibrary.new()
	lib.add_animation("Idle", _make_idle_anim())
	lib.add_animation("Attack", _make_attack_anim())
	lib.add_animation("Hit", _make_hit_anim())
	lib.add_animation("Death", _make_death_anim())
	_anim_player.add_animation_library("", lib)
	_anim_player.play("Idle")


static func _make_idle_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 1.4
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.7, Vector2(1.05, 0.95))
	anim.track_insert_key(t_scale, 1.4, Vector2.ONE)
	return anim


static func _make_attack_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.36
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.14, Vector2(22, -12))
	anim.track_insert_key(t_pos, 0.36, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.14, 0.14)
	anim.track_insert_key(t_rot, 0.36, 0.0)
	return anim


static func _make_hit_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.24
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.06, Vector2(-10, 0))
	anim.track_insert_key(t_pos, 0.14, Vector2(8, 0))
	anim.track_insert_key(t_pos, 0.24, Vector2.ZERO)
	return anim


static func _make_death_anim() -> Animation:
	var anim := Animation.new()
	anim.length = 0.36
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.36, 1.3)
	return anim


func set_anim_state(state_name: String) -> void:
	if _fallback_sprite != null:
		_fallback_sprite.set_anim_state(state_name)
		return

	if _anim_player != null:
		var matched := _match_animation_name(_anim_player.get_animation_list(), state_name)
		if not matched.is_empty():
			if state_name != "Idle" or _anim_player.current_animation != matched or not _anim_player.is_playing():
				_anim_player.stop()
				_anim_player.play(matched)

	if _anim_sprite != null and _anim_sprite.sprite_frames != null:
		var matched_sp := _match_animation_name(_anim_sprite.sprite_frames.get_animation_names(), state_name)
		if not matched_sp.is_empty():
			if state_name != "Idle" or _anim_sprite.animation != matched_sp or not _anim_sprite.is_playing():
				_anim_sprite.stop()
				_anim_sprite.play(matched_sp)


func wait_current_anim_finished() -> void:
	if not is_inside_tree():
		return
	if _anim_player != null and is_instance_valid(_anim_player) and _anim_player.is_playing():
		var anim_name := _anim_player.current_animation
		if not anim_name.is_empty() and _anim_player.has_animation(anim_name):
			var anim := _anim_player.get_animation(anim_name)
			if anim != null and anim.loop_mode == Animation.LOOP_NONE:
				await _anim_player.animation_finished
	if _anim_sprite != null and is_instance_valid(_anim_sprite) and _anim_sprite.is_playing() and _anim_sprite.sprite_frames != null:
		var sp_name := _anim_sprite.animation
		if _anim_sprite.sprite_frames.has_animation(sp_name) and not _anim_sprite.sprite_frames.get_animation_loop(sp_name):
			await _anim_sprite.animation_finished


func trigger_hit_flash() -> void:
	if _fallback_sprite != null:
		_fallback_sprite.trigger_hit_flash()
		return
	if _custom_instance is CanvasItem and is_inside_tree():
		var item := _custom_instance as CanvasItem
		item.modulate = Color(2.2, 2.2, 2.2, 1.0)
		var tw := create_tween()
		tw.tween_property(item, "modulate", Color.WHITE, 0.16)


func _clear_current() -> void:
	if is_instance_valid(_custom_instance):
		_custom_instance.queue_free()
	if is_instance_valid(_fallback_sprite):
		_fallback_sprite.queue_free()
	_custom_instance = null
	_fallback_sprite = null
	_anim_player = null
	_anim_sprite = null


static func list_available_custom_models() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(CREATURES_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.ends_with(".tscn") and not file_name.begins_with("_"):
			out.append(file_name.get_basename())
		file_name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


static func _find_node_of_type(root_node: Node, type_name: String) -> Node:
	if root_node.get_class() == type_name:
		return root_node
	for child in root_node.get_children():
		var found := _find_node_of_type(child, type_name)
		if found != null:
			return found
	return null


static func _match_animation_name(names: PackedStringArray, target: String) -> String:
	var lower_target := target.to_lower()
	for n in names:
		if n == target or n.to_lower() == lower_target:
			return n
	return ""
