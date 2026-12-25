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
var _flash_tween: Tween = null
var _facing_dir: float = 1.0

signal _anim_state_changed


class _SignalGate extends RefCounted:
	signal done
	var fired: bool = false

	func trigger() -> void:
		if not fired:
			fired = true
			done.emit()

	func trigger_arg(_ignored: Variant) -> void:
		trigger()
var anim_idle_variant: int = 1
var anim_attack_variant: int = 1
var anim_hit_variant: int = 1
var anim_death_variant: int = 1
var anim_skill_ready_variant: int = 1
var anim_skill_cast_variant: int = 1
var anim_summon_variant: int = 1
var anim_buff_variant: int = 1


func set_anim_variants(
	idle_v: int = 1,
	attack_v: int = 1,
	hit_v: int = 1,
	death_v: int = 1,
	skill_ready_v: int = 1,
	skill_cast_v: int = 1,
	summon_v: int = 1,
	buff_v: int = 1
) -> void:
	anim_idle_variant = clampi(idle_v, 1, CreatureDef.ANIM_VARIANT_COUNT)
	anim_attack_variant = clampi(attack_v, 1, CreatureDef.ANIM_VARIANT_COUNT)
	anim_hit_variant = clampi(hit_v, 1, CreatureDef.ANIM_VARIANT_COUNT)
	anim_death_variant = clampi(death_v, 1, CreatureDef.ANIM_VARIANT_COUNT)
	anim_skill_ready_variant = clampi(skill_ready_v, 1, CreatureDef.SKILL_ANIM_VARIANT_COUNT)
	anim_skill_cast_variant = clampi(skill_cast_v, 1, CreatureDef.SKILL_ANIM_VARIANT_COUNT)
	anim_summon_variant = clampi(summon_v, 1, CreatureDef.SUMMON_ANIM_VARIANT_COUNT)
	anim_buff_variant = clampi(buff_v, 1, CreatureDef.BUFF_ANIM_VARIANT_COUNT)
	if _fallback_sprite != null:
		_fallback_sprite.idle_variant = anim_idle_variant


func setup(
	sprite_key: String,
	faction: String,
	facing_dir: float,
	artwork_path: String = "",
	anim_variants: Dictionary = {}
) -> void:
	_facing_dir = facing_dir
	if not anim_variants.is_empty():
		set_anim_variants(
			int(anim_variants.get("idle", 1)),
			int(anim_variants.get("attack", 1)),
			int(anim_variants.get("hit", 1)),
			int(anim_variants.get("death", 1)),
			int(anim_variants.get("skill_ready", 1)),
			int(anim_variants.get("skill_cast", 1)),
			int(anim_variants.get("summon", 1)),
			int(anim_variants.get("buff", 1))
		)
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
			if _anim_player != null and _custom_instance.has_node("Visual"):
				_register_variant_animations(_anim_player)
			set_anim_state("Idle")
			return

	if not artwork_path.is_empty():
		var tex := CardUI._load_custom_texture(artwork_path)
		if tex != null:
			_build_model_from_texture(tex)
			return

	_fallback_sprite = CartoonCreatureSprite.new()
	add_child(_fallback_sprite)
	_fallback_sprite.idle_variant = anim_idle_variant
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
	_register_variant_animations(_anim_player)
	set_anim_state("Idle")


static func _register_variant_animations(player: AnimationPlayer) -> void:
	if player == null:
		return
	var lib: AnimationLibrary = player.get_animation_library("") if player.has_animation_library("") else null
	if lib == null:
		lib = AnimationLibrary.new()
		player.add_animation_library("", lib)
	var extras := {
		"Idle_2": _make_idle_anim_2(),
		"Idle_3": _make_idle_anim_3(),
		"Idle_4": _make_idle_anim_4(),
		"Idle_5": _make_idle_anim_5(),
		"Idle_6": _make_idle_anim_6(),
		"Idle_7": _make_idle_anim_7(),
		"Idle_8": _make_idle_anim_8(),
		"Idle_9": _make_idle_anim_9(),
		"Attack_2": _make_attack_anim_2(),
		"Attack_3": _make_attack_anim_3(),
		"Attack_4": _make_attack_anim_4(),
		"Attack_5": _make_attack_anim_5(),
		"Attack_6": _make_attack_anim_6(),
		"Attack_7": _make_attack_anim_7(),
		"Attack_8": _make_attack_anim_8(),
		"Attack_9": _make_attack_anim_9(),
		"Hit_2": _make_hit_anim_2(),
		"Hit_3": _make_hit_anim_3(),
		"Hit_4": _make_hit_anim_4(),
		"Hit_5": _make_hit_anim_5(),
		"Hit_6": _make_hit_anim_6(),
		"Hit_7": _make_hit_anim_7(),
		"Hit_8": _make_hit_anim_8(),
		"Hit_9": _make_hit_anim_9(),
		"Death_2": _make_death_anim_2(),
		"Death_3": _make_death_anim_3(),
		"Death_4": _make_death_anim_4(),
		"Death_5": _make_death_anim_5(),
		"Death_6": _make_death_anim_6(),
		"Death_7": _make_death_anim_7(),
		"Death_8": _make_death_anim_8(),
		"Death_9": _make_death_anim_9(),
		"SkillReady": _make_skill_ready_anim_1(),
		"SkillReady_2": _make_skill_ready_anim_2(),
		"SkillReady_3": _make_skill_ready_anim_3(),
		"SkillCast": _make_skill_cast_anim_1(),
		"SkillCast_2": _make_skill_cast_anim_2(),
		"SkillCast_3": _make_skill_cast_anim_3(),
		"Summon": _make_summon_anim_1(),
		"Summon_2": _make_summon_anim_2(),
		"Summon_3": _make_summon_anim_3(),
		"Summon_4": _make_summon_anim_4(),
		"Summon_5": _make_summon_anim_5(),
		"Summon_6": _make_summon_anim_6(),
		"Buff": _make_buff_anim_1(),
		"Buff_2": _make_buff_anim_2(),
		"Buff_3": _make_buff_anim_3(),
		"Buff_4": _make_buff_anim_4(),
		"Buff_5": _make_buff_anim_5(),
		"Buff_6": _make_buff_anim_6(),
	}
	for anim_name in extras.keys():
		if not lib.has_animation(anim_name):
			lib.add_animation(anim_name, extras[anim_name])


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


# ── 3 ANIMATION MỚI CHO IDLE (ĐỨNG YÊN) ─────────────────────────────────────

static func _make_idle_anim_2() -> Animation:
	# Lơ lửng bay bổng
	var anim := Animation.new()
	anim.length = 1.8
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, -2))
	anim.track_insert_key(t_pos, 0.45, Vector2(3, -10))
	anim.track_insert_key(t_pos, 0.9, Vector2(0, -14))
	anim.track_insert_key(t_pos, 1.35, Vector2(-3, -8))
	anim.track_insert_key(t_pos, 1.8, Vector2(0, -2))
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, -0.05)
	anim.track_insert_key(t_rot, 0.9, 0.06)
	anim.track_insert_key(t_rot, 1.8, -0.05)
	return anim


static func _make_idle_anim_3() -> Animation:
	# Nhảy nhót năng động
	var anim := Animation.new()
	anim.length = 0.95
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.16, Vector2(0, 3))
	anim.track_insert_key(t_pos, 0.48, Vector2(0, -14))
	anim.track_insert_key(t_pos, 0.80, Vector2(0, 2))
	anim.track_insert_key(t_pos, 0.95, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.16, Vector2(1.10, 0.88))
	anim.track_insert_key(t_scale, 0.48, Vector2(0.94, 1.09))
	anim.track_insert_key(t_scale, 0.80, Vector2(1.08, 0.91))
	anim.track_insert_key(t_scale, 0.95, Vector2.ONE)
	return anim


static func _make_idle_anim_4() -> Animation:
	# Lắc lư đe dọa
	var anim := Animation.new()
	anim.length = 1.5
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.38, -0.13)
	anim.track_insert_key(t_rot, 0.75, 0.0)
	anim.track_insert_key(t_rot, 1.12, 0.13)
	anim.track_insert_key(t_rot, 1.5, 0.0)
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.38, Vector2(-5, 2))
	anim.track_insert_key(t_pos, 0.75, Vector2(0, -2))
	anim.track_insert_key(t_pos, 1.12, Vector2(5, 2))
	anim.track_insert_key(t_pos, 1.5, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.75, Vector2(1.08, 0.94))
	anim.track_insert_key(t_scale, 1.5, Vector2.ONE)
	return anim


# ── 3 ANIMATION MỚI CHO ATTACK (TẤN CÔNG) ───────────────────────────────────

static func _make_attack_anim_2() -> Animation:
	# Nhảy bổ đập xuống
	var anim := Animation.new()
	anim.length = 0.44
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.16, Vector2(8, -34))
	anim.track_insert_key(t_pos, 0.28, Vector2(26, 6))
	anim.track_insert_key(t_pos, 0.44, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.16, Vector2(0.86, 1.18))
	anim.track_insert_key(t_scale, 0.28, Vector2(1.24, 0.78))
	anim.track_insert_key(t_scale, 0.44, Vector2.ONE)
	return anim


static func _make_attack_anim_3() -> Animation:
	# Xoay lốc 360 độ
	var anim := Animation.new()
	anim.length = 0.42
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.26, TAU)
	anim.track_insert_key(t_rot, 0.42, TAU)
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.22, Vector2(28, -8))
	anim.track_insert_key(t_pos, 0.42, Vector2.ZERO)
	return anim


static func _make_attack_anim_4() -> Animation:
	# Liên hoàn 2 nhịp
	var anim := Animation.new()
	anim.length = 0.46
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.11, Vector2(24, -10))
	anim.track_insert_key(t_pos, 0.21, Vector2(4, -2))
	anim.track_insert_key(t_pos, 0.32, Vector2(30, 4))
	anim.track_insert_key(t_pos, 0.46, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.11, 0.18)
	anim.track_insert_key(t_rot, 0.21, -0.10)
	anim.track_insert_key(t_rot, 0.32, 0.24)
	anim.track_insert_key(t_rot, 0.46, 0.0)
	return anim


# ── 3 ANIMATION MỚI CHO HIT (CHỊU ĐÒN) ──────────────────────────────────────

static func _make_hit_anim_2() -> Animation:
	# Hất tung lên cao
	var anim := Animation.new()
	anim.length = 0.30
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.10, Vector2(-12, -24))
	anim.track_insert_key(t_pos, 0.22, Vector2(-4, 4))
	anim.track_insert_key(t_pos, 0.30, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.10, -0.32)
	anim.track_insert_key(t_rot, 0.30, 0.0)
	return anim


static func _make_hit_anim_3() -> Animation:
	# Choáng váng lảo đảo
	var anim := Animation.new()
	anim.length = 0.34
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.08, -0.30)
	anim.track_insert_key(t_rot, 0.17, 0.26)
	anim.track_insert_key(t_rot, 0.26, -0.16)
	anim.track_insert_key(t_rot, 0.34, 0.0)
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.08, Vector2(-10, 0))
	anim.track_insert_key(t_pos, 0.17, Vector2(10, 0))
	anim.track_insert_key(t_pos, 0.34, Vector2.ZERO)
	return anim


static func _make_hit_anim_4() -> Animation:
	# Ép bẹp chịu lực
	var anim := Animation.new()
	anim.length = 0.28
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.08, Vector2(1.36, 0.62))
	anim.track_insert_key(t_scale, 0.18, Vector2(0.88, 1.14))
	anim.track_insert_key(t_scale, 0.28, Vector2.ONE)
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.08, Vector2(0, 14))
	anim.track_insert_key(t_pos, 0.28, Vector2.ZERO)
	return anim


# ── 3 ANIMATION MỚI CHO DEATH (BỊ PHÁ HỦY) ──────────────────────────────────

static func _make_death_anim_2() -> Animation:
	# Xoáy lốc hút mất
	var anim := Animation.new()
	anim.length = 0.46
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.46, TAU * 2.0)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.46, Vector2(0.06, 0.06))
	return anim


static func _make_death_anim_3() -> Animation:
	# Nổ tung phồng vỡ
	var anim := Animation.new()
	anim.length = 0.44
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.18, Vector2(1.42, 1.42))
	anim.track_insert_key(t_scale, 0.44, Vector2(0.05, 0.05))
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.18, Color(2.5, 1.3, 0.7, 1.0))
	anim.track_insert_key(t_mod, 0.44, Color(1.0, 1.0, 1.0, 0.0))
	return anim


static func _make_death_anim_4() -> Animation:
	# Đổ sập tan cát
	var anim := Animation.new()
	anim.length = 0.46
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.28, Vector2(1.30, 0.14))
	anim.track_insert_key(t_scale, 0.46, Vector2(1.45, 0.04))
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.46, Vector2(0, 38))
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.46, Color(0.7, 0.65, 0.6, 0.0))
	return anim


# ── 5 ANIMATION MỞ RỘNG CHO IDLE (BAY, BƠI, KHỔNG LỒ, PHÉP, NHANH) ─────────

static func _make_idle_anim_5() -> Animation:
	# Đập cánh bay lượn (Quái bay)
	var anim := Animation.new()
	anim.length = 0.9
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, -8))
	anim.track_insert_key(t_pos, 0.25, Vector2(4, -18))
	anim.track_insert_key(t_pos, 0.55, Vector2(0, -6))
	anim.track_insert_key(t_pos, 0.9, Vector2(0, -8))
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(1.06, 0.95))
	anim.track_insert_key(t_scale, 0.25, Vector2(0.93, 1.08))
	anim.track_insert_key(t_scale, 0.55, Vector2(1.08, 0.93))
	anim.track_insert_key(t_scale, 0.9, Vector2(1.06, 0.95))
	return anim


static func _make_idle_anim_6() -> Animation:
	# Bơi lượn dưới nước (Thủy quái)
	var anim := Animation.new()
	anim.length = 1.6
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(-6, -2))
	anim.track_insert_key(t_pos, 0.4, Vector2(0, -7))
	anim.track_insert_key(t_pos, 0.8, Vector2(6, -1))
	anim.track_insert_key(t_pos, 1.2, Vector2(0, 4))
	anim.track_insert_key(t_pos, 1.6, Vector2(-6, -2))
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.11)
	anim.track_insert_key(t_rot, 0.8, -0.11)
	anim.track_insert_key(t_rot, 1.6, 0.11)
	return anim


static func _make_idle_anim_7() -> Animation:
	# Gồng uy lực nặng (Khổng lồ / Sức mạnh)
	var anim := Animation.new()
	anim.length = 2.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(1.02, 0.98))
	anim.track_insert_key(t_scale, 1.0, Vector2(1.10, 0.92))
	anim.track_insert_key(t_scale, 2.0, Vector2(1.02, 0.98))
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 1.0, Vector2(0, 4))
	anim.track_insert_key(t_pos, 2.0, Vector2.ZERO)
	return anim


static func _make_idle_anim_8() -> Animation:
	# Tụ linh lực lơ lửng (Phép thuật)
	var anim := Animation.new()
	anim.length = 1.6
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, -10))
	anim.track_insert_key(t_pos, 0.8, Vector2(0, -16))
	anim.track_insert_key(t_pos, 1.6, Vector2(0, -10))
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.4, Vector2(1.05, 1.05))
	anim.track_insert_key(t_scale, 0.8, Vector2.ONE)
	anim.track_insert_key(t_scale, 1.2, Vector2(1.05, 1.05))
	anim.track_insert_key(t_scale, 1.6, Vector2.ONE)
	return anim


static func _make_idle_anim_9() -> Animation:
	# Rung tốc độ cao (Tốc độ nhanh)
	var anim := Animation.new()
	anim.length = 0.64
	anim.loop_mode = Animation.LOOP_LINEAR
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(-5, 0))
	anim.track_insert_key(t_pos, 0.16, Vector2(0, -6))
	anim.track_insert_key(t_pos, 0.32, Vector2(5, 0))
	anim.track_insert_key(t_pos, 0.48, Vector2(0, -5))
	anim.track_insert_key(t_pos, 0.64, Vector2(-5, 0))
	return anim


# ── 5 ANIMATION MỞ RỘNG CHO ATTACK ──────────────────────────────────────────

static func _make_attack_anim_5() -> Animation:
	# Bổ nhào từ trên cao (Quái bay)
	var anim := Animation.new()
	anim.length = 0.46
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.14, Vector2(-12, -38))
	anim.track_insert_key(t_pos, 0.28, Vector2(32, 8))
	anim.track_insert_key(t_pos, 0.46, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.14, -0.26)
	anim.track_insert_key(t_rot, 0.28, 0.34)
	anim.track_insert_key(t_rot, 0.46, 0.0)
	return anim


static func _make_attack_anim_6() -> Animation:
	# Sóng cuộn lao tới (Thủy quái)
	var anim := Animation.new()
	anim.length = 0.44
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.10, Vector2(6, 10))
	anim.track_insert_key(t_pos, 0.22, Vector2(28, -12))
	anim.track_insert_key(t_pos, 0.32, Vector2(18, 6))
	anim.track_insert_key(t_pos, 0.44, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.22, Vector2(1.22, 0.84))
	anim.track_insert_key(t_scale, 0.44, Vector2.ONE)
	return anim


static func _make_attack_anim_7() -> Animation:
	# Giáng búa rung chấn (Khổng lồ / Sức mạnh)
	var anim := Animation.new()
	anim.length = 0.50
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.18, Vector2(-10, -24))
	anim.track_insert_key(t_pos, 0.30, Vector2(22, 12))
	anim.track_insert_key(t_pos, 0.50, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.18, Vector2(1.18, 1.22))
	anim.track_insert_key(t_scale, 0.30, Vector2(1.36, 0.72))
	anim.track_insert_key(t_scale, 0.50, Vector2.ONE)
	return anim


static func _make_attack_anim_8() -> Animation:
	# Bắn chưởng tầm xa (Đánh xa / Phép)
	var anim := Animation.new()
	anim.length = 0.42
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.15, Vector2(8, -4))
	anim.track_insert_key(t_pos, 0.24, Vector2(-18, 4))
	anim.track_insert_key(t_pos, 0.42, Vector2.ZERO)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.15, Color(1.5, 1.8, 2.2, 1.0))
	anim.track_insert_key(t_mod, 0.42, Color.WHITE)
	return anim


static func _make_attack_anim_9() -> Animation:
	# Chớp nhoáng tốc biến (Tốc độ nhanh)
	var anim := Animation.new()
	anim.length = 0.34
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.09, Vector2(36, -6))
	anim.track_insert_key(t_pos, 0.20, Vector2(32, -4))
	anim.track_insert_key(t_pos, 0.34, Vector2.ZERO)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.06, Color(1.0, 1.0, 1.0, 0.25))
	anim.track_insert_key(t_mod, 0.12, Color(1.4, 1.5, 1.8, 1.0))
	anim.track_insert_key(t_mod, 0.34, Color.WHITE)
	return anim


# ── 5 ANIMATION MỞ RỘNG CHO HIT ─────────────────────────────────────────────

static func _make_hit_anim_5() -> Animation:
	# Chệch cánh chao đảo (Quái bay)
	var anim := Animation.new()
	anim.length = 0.34
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.10, Vector2(-14, -18))
	anim.track_insert_key(t_pos, 0.22, Vector2(8, -10))
	anim.track_insert_key(t_pos, 0.34, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.10, -0.35)
	anim.track_insert_key(t_rot, 0.22, 0.22)
	anim.track_insert_key(t_rot, 0.34, 0.0)
	return anim


static func _make_hit_anim_6() -> Animation:
	# Dạt sóng lắc mềm (Thủy quái)
	var anim := Animation.new()
	anim.length = 0.34
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.12, Vector2(-18, 6))
	anim.track_insert_key(t_pos, 0.24, Vector2(-6, -4))
	anim.track_insert_key(t_pos, 0.34, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.12, Vector2(0.84, 1.18))
	anim.track_insert_key(t_scale, 0.34, Vector2.ONE)
	return anim


static func _make_hit_anim_7() -> Animation:
	# Đứng vững rung nhẹ (Khổng lồ / Sức mạnh)
	var anim := Animation.new()
	anim.length = 0.26
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.06, Vector2(-4, 2))
	anim.track_insert_key(t_pos, 0.13, Vector2(4, 2))
	anim.track_insert_key(t_pos, 0.20, Vector2(-2, 0))
	anim.track_insert_key(t_pos, 0.26, Vector2.ZERO)
	return anim


static func _make_hit_anim_8() -> Animation:
	# Lệch pha chớp nhòe (Phép / Tốc độ)
	var anim := Animation.new()
	anim.length = 0.30
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.07, Vector2(-14, 0))
	anim.track_insert_key(t_pos, 0.15, Vector2(14, 0))
	anim.track_insert_key(t_pos, 0.23, Vector2(-6, 0))
	anim.track_insert_key(t_pos, 0.30, Vector2.ZERO)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.07, Color(0.7, 1.4, 2.0, 0.35))
	anim.track_insert_key(t_mod, 0.15, Color(1.5, 0.8, 2.0, 0.85))
	anim.track_insert_key(t_mod, 0.30, Color.WHITE)
	return anim


static func _make_hit_anim_9() -> Animation:
	# Lộn ngược bật dậy (Cận chiến / Nhanh)
	var anim := Animation.new()
	anim.length = 0.34
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.16, -0.55)
	anim.track_insert_key(t_rot, 0.26, 0.12)
	anim.track_insert_key(t_rot, 0.34, 0.0)
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.14, Vector2(-18, -12))
	anim.track_insert_key(t_pos, 0.34, Vector2.ZERO)
	return anim


# ── 5 ANIMATION MỞ RỘNG CHO DEATH ───────────────────────────────────────────

static func _make_death_anim_5() -> Animation:
	# Rơi xoắn từ trên cao (Quái bay)
	var anim := Animation.new()
	anim.length = 0.48
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, -10))
	anim.track_insert_key(t_pos, 0.20, Vector2(14, 10))
	anim.track_insert_key(t_pos, 0.48, Vector2(-8, 46))
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.48, TAU * 1.2)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.48, Color(0.6, 0.6, 0.7, 0.0))
	return anim


static func _make_death_anim_6() -> Animation:
	# Chìm sâu tan bọt (Thủy quái)
	var anim := Animation.new()
	anim.length = 0.50
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.25, Vector2(10, 18))
	anim.track_insert_key(t_pos, 0.50, Vector2(-10, 44))
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.25, Color(0.55, 0.85, 1.2, 0.7))
	anim.track_insert_key(t_mod, 0.50, Color(0.4, 0.75, 1.0, 0.0))
	return anim


static func _make_death_anim_7() -> Animation:
	# Đổ rầm rung chuyển (Khổng lồ / Sức mạnh)
	var anim := Animation.new()
	anim.length = 0.54
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.34, 1.55)
	anim.track_insert_key(t_rot, 0.42, 1.40)
	anim.track_insert_key(t_rot, 0.54, 1.57)
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.34, Vector2(24, 34))
	anim.track_insert_key(t_pos, 0.54, Vector2(26, 38))
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.54, Color(0.5, 0.45, 0.45, 0.0))
	return anim


static func _make_death_anim_8() -> Animation:
	# Tan thành linh quang (Phép thuật)
	var anim := Animation.new()
	anim.length = 0.48
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.24, Vector2(0.55, 1.55))
	anim.track_insert_key(t_scale, 0.48, Vector2(0.08, 2.0))
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.48, Vector2(0, -34))
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.22, Color(0.8, 1.8, 2.5, 1.0))
	anim.track_insert_key(t_mod, 0.48, Color(1.0, 2.0, 2.5, 0.0))
	return anim


static func _make_death_anim_9() -> Animation:
	# Biến mất tia chớp (Tốc độ nhanh)
	var anim := Animation.new()
	anim.length = 0.34
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.16, Vector2(2.1, 0.22))
	anim.track_insert_key(t_scale, 0.34, Vector2(2.6, 0.02))
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.34, Color(1.5, 1.8, 2.2, 0.0))
	return anim


# ── 3 ANIMATION CHO SKILL READY (RELOAD / SẴN SÀNG KĨ NĂNG) ────────────────

static func _make_skill_ready_anim_1() -> Animation:
	# Bừng sáng tụ năng
	var anim := Animation.new()
	anim.length = 0.36
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.14, Vector2(0, -14))
	anim.track_insert_key(t_pos, 0.36, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.14, Vector2(1.16, 1.16))
	anim.track_insert_key(t_scale, 0.36, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.14, Color(1.8, 1.65, 0.9, 1.0))
	anim.track_insert_key(t_mod, 0.36, Color.WHITE)
	return anim


static func _make_skill_ready_anim_2() -> Animation:
	# Xoay năng lượng bùng nổ
	var anim := Animation.new()
	anim.length = 0.40
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.32, TAU)
	anim.track_insert_key(t_rot, 0.40, TAU)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.18, Color(0.85, 1.8, 2.2, 1.0))
	anim.track_insert_key(t_mod, 0.40, Color.WHITE)
	return anim


static func _make_skill_ready_anim_3() -> Animation:
	# Gầm gừ gồng khí thế
	var anim := Animation.new()
	anim.length = 0.42
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.14, Vector2(1.18, 0.84))
	anim.track_insert_key(t_scale, 0.28, Vector2(1.24, 1.24))
	anim.track_insert_key(t_scale, 0.42, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.24, Color(2.0, 1.2, 0.75, 1.0))
	anim.track_insert_key(t_mod, 0.42, Color.WHITE)
	return anim


# ── 3 ANIMATION CHO SKILL CAST (SỬ DỤNG KĨ NĂNG) ───────────────────────────

static func _make_skill_cast_anim_1() -> Animation:
	# Bùng nổ hào quang
	var anim := Animation.new()
	anim.length = 0.38
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.14, Vector2(0, -22))
	anim.track_insert_key(t_pos, 0.38, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.14, Vector2(1.25, 1.25))
	anim.track_insert_key(t_scale, 0.38, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.14, Color(2.1, 1.85, 0.9, 1.0))
	anim.track_insert_key(t_mod, 0.38, Color.WHITE)
	return anim


static func _make_skill_cast_anim_2() -> Animation:
	# Triệu hồi pháp trận xoay
	var anim := Animation.new()
	anim.length = 0.44
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.16, Vector2(0, -24))
	anim.track_insert_key(t_pos, 0.30, Vector2(0, -18))
	anim.track_insert_key(t_pos, 0.44, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.15, -0.18)
	anim.track_insert_key(t_rot, 0.30, 0.18)
	anim.track_insert_key(t_rot, 0.44, 0.0)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.22, Color(0.95, 1.65, 2.4, 1.0))
	anim.track_insert_key(t_mod, 0.44, Color.WHITE)
	return anim


static func _make_skill_cast_anim_3() -> Animation:
	# Nộ khí xung thiên
	var anim := Animation.new()
	anim.length = 0.46
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.14, Vector2(1.24, 0.78))
	anim.track_insert_key(t_scale, 0.28, Vector2(1.38, 1.38))
	anim.track_insert_key(t_scale, 0.46, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.26, Color(2.4, 0.95, 0.75, 1.0))
	anim.track_insert_key(t_mod, 0.46, Color.WHITE)
	return anim


# ── 6 ANIMATION CHO SUMMON (TRIỆU HỒI XUỐNG SÀN ĐẤU) ───────────────────────

static func _make_summon_anim_1() -> Animation:
	# Rơi đáp nảy nhẹ (Mặc định)
	var anim := Animation.new()
	anim.length = 0.36
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, -38))
	anim.track_insert_key(t_pos, 0.20, Vector2(0, 6))
	anim.track_insert_key(t_pos, 0.36, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(0.82, 1.22))
	anim.track_insert_key(t_scale, 0.20, Vector2(1.22, 0.78))
	anim.track_insert_key(t_scale, 0.36, Vector2.ONE)
	return anim


static func _make_summon_anim_2() -> Animation:
	# Sà cánh đáp xuống (Quái bay)
	var anim := Animation.new()
	anim.length = 0.44
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(-34, -76))
	anim.track_insert_key(t_pos, 0.26, Vector2(6, -6))
	anim.track_insert_key(t_pos, 0.44, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, -0.32)
	anim.track_insert_key(t_rot, 0.28, 0.12)
	anim.track_insert_key(t_rot, 0.44, 0.0)
	return anim


static func _make_summon_anim_3() -> Animation:
	# Trồi lên từ mặt nước (Thủy quái)
	var anim := Animation.new()
	anim.length = 0.44
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, 42))
	anim.track_insert_key(t_pos, 0.26, Vector2(0, -10))
	anim.track_insert_key(t_pos, 0.44, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(0.70, 0.25))
	anim.track_insert_key(t_scale, 0.26, Vector2(0.92, 1.16))
	anim.track_insert_key(t_scale, 0.44, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color(0.55, 0.90, 1.3, 0.25))
	anim.track_insert_key(t_mod, 0.44, Color.WHITE)
	return anim


static func _make_summon_anim_4() -> Animation:
	# Giáng xuống rung đất (Khổng lồ / Sức mạnh)
	var anim := Animation.new()
	anim.length = 0.48
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(0, -86))
	anim.track_insert_key(t_pos, 0.20, Vector2(0, 14))
	anim.track_insert_key(t_pos, 0.30, Vector2(-6, 4))
	anim.track_insert_key(t_pos, 0.38, Vector2(6, 2))
	anim.track_insert_key(t_pos, 0.48, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(0.85, 1.25))
	anim.track_insert_key(t_scale, 0.20, Vector2(1.40, 0.58))
	anim.track_insert_key(t_scale, 0.48, Vector2.ONE)
	return anim


static func _make_summon_anim_5() -> Animation:
	# Dịch chuyển pháp trận (Phép thuật)
	var anim := Animation.new()
	anim.length = 0.44
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(0.14, 1.75))
	anim.track_insert_key(t_scale, 0.24, Vector2(1.16, 0.90))
	anim.track_insert_key(t_scale, 0.44, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color(0.75, 1.85, 2.5, 0.0))
	anim.track_insert_key(t_mod, 0.22, Color(1.2, 1.8, 2.4, 1.0))
	anim.track_insert_key(t_mod, 0.44, Color.WHITE)
	return anim


static func _make_summon_anim_6() -> Animation:
	# Lao tới tia chớp (Tốc độ nhanh)
	var anim := Animation.new()
	anim.length = 0.32
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2(-68, 0))
	anim.track_insert_key(t_pos, 0.14, Vector2(10, 0))
	anim.track_insert_key(t_pos, 0.32, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2(1.65, 0.58))
	anim.track_insert_key(t_scale, 0.14, Vector2(0.86, 1.16))
	anim.track_insert_key(t_scale, 0.32, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color(1.3, 1.6, 2.2, 0.25))
	anim.track_insert_key(t_mod, 0.32, Color.WHITE)
	return anim


# ── 6 ANIMATION CHO BUFF (HỒI MÁU / GIÁP / TĂNG ATK-DEF) ───────────────────

static func _make_buff_anim_1() -> Animation:
	# Tỏa sáng tăng lực (Mặc định)
	var anim := Animation.new()
	anim.length = 0.36
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.15, Vector2(1.18, 1.18))
	anim.track_insert_key(t_scale, 0.36, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.15, Color(1.85, 1.75, 0.90, 1.0))
	anim.track_insert_key(t_mod, 0.36, Color.WHITE)
	return anim


static func _make_buff_anim_2() -> Animation:
	# Vỗ cánh vút cao (Quái bay)
	var anim := Animation.new()
	anim.length = 0.40
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.18, Vector2(0, -24))
	anim.track_insert_key(t_pos, 0.40, Vector2.ZERO)
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.10, Vector2(1.18, 0.90))
	anim.track_insert_key(t_scale, 0.22, Vector2(0.92, 1.18))
	anim.track_insert_key(t_scale, 0.40, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.18, Color(1.5, 1.9, 1.3, 1.0))
	anim.track_insert_key(t_mod, 0.40, Color.WHITE)
	return anim


static func _make_buff_anim_3() -> Animation:
	# Sóng nước bao bọc (Thủy quái)
	var anim := Animation.new()
	anim.length = 0.42
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.12, -0.16)
	anim.track_insert_key(t_rot, 0.26, 0.16)
	anim.track_insert_key(t_rot, 0.42, 0.0)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.20, Color(0.75, 1.75, 2.35, 1.0))
	anim.track_insert_key(t_mod, 0.42, Color.WHITE)
	return anim


static func _make_buff_anim_4() -> Animation:
	# Gồng cơ bắp rung đất (Khổng lồ / Sức mạnh)
	var anim := Animation.new()
	anim.length = 0.44
	var t_scale := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_scale, "Visual:scale")
	anim.track_insert_key(t_scale, 0.0, Vector2.ONE)
	anim.track_insert_key(t_scale, 0.13, Vector2(1.24, 0.78))
	anim.track_insert_key(t_scale, 0.26, Vector2(1.34, 1.34))
	anim.track_insert_key(t_scale, 0.44, Vector2.ONE)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.24, Color(2.1, 1.35, 0.75, 1.0))
	anim.track_insert_key(t_mod, 0.44, Color.WHITE)
	return anim


static func _make_buff_anim_5() -> Animation:
	# Hấp thụ linh quang (Phép thuật)
	var anim := Animation.new()
	anim.length = 0.44
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.22, Vector2(0, -18))
	anim.track_insert_key(t_pos, 0.44, Vector2.ZERO)
	var t_rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_rot, "Visual:rotation")
	anim.track_insert_key(t_rot, 0.0, 0.0)
	anim.track_insert_key(t_rot, 0.34, TAU)
	anim.track_insert_key(t_rot, 0.44, TAU)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.22, Color(1.3, 1.5, 2.4, 1.0))
	anim.track_insert_key(t_mod, 0.44, Color.WHITE)
	return anim


static func _make_buff_anim_6() -> Animation:
	# Chớp điện tăng tốc (Tốc độ nhanh)
	var anim := Animation.new()
	anim.length = 0.34
	var t_pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_pos, "Visual:position")
	anim.track_insert_key(t_pos, 0.0, Vector2.ZERO)
	anim.track_insert_key(t_pos, 0.08, Vector2(-14, -4))
	anim.track_insert_key(t_pos, 0.17, Vector2(14, -6))
	anim.track_insert_key(t_pos, 0.34, Vector2.ZERO)
	var t_mod := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t_mod, "Visual:modulate")
	anim.track_insert_key(t_mod, 0.0, Color.WHITE)
	anim.track_insert_key(t_mod, 0.12, Color(1.6, 2.0, 2.4, 0.65))
	anim.track_insert_key(t_mod, 0.34, Color.WHITE)
	return anim


func _resolve_variant_state(state_name: String) -> String:
	var v := 1
	match state_name.to_lower():
		"idle":
			v = anim_idle_variant
		"attack":
			v = anim_attack_variant
		"hit":
			v = anim_hit_variant
		"death":
			v = anim_death_variant
		"skillready":
			v = anim_skill_ready_variant
		"skillcast":
			v = anim_skill_cast_variant
		"summon":
			v = anim_summon_variant
		"buff":
			v = anim_buff_variant
	return state_name if v <= 1 else ("%s_%d" % [state_name, v])


func _reset_visual_node() -> void:
	if _custom_instance != null and _custom_instance.has_node("Visual"):
		var vis := _custom_instance.get_node("Visual") as Node2D
		if vis != null:
			vis.position = Vector2.ZERO
			vis.rotation = 0.0
			vis.scale = Vector2.ONE
			vis.modulate = Color.WHITE


func set_anim_state(state_name: String) -> void:
	if _fallback_sprite != null:
		_fallback_sprite.idle_variant = anim_idle_variant
		_fallback_sprite.set_anim_state(state_name)
		_anim_state_changed.emit()
		return

	var target_name := _resolve_variant_state(state_name)
	var changed_player := false

	if _anim_player != null:
		var anim_list := _anim_player.get_animation_list()
		var matched := _match_animation_name(anim_list, target_name)
		if matched.is_empty():
			matched = _match_animation_name(anim_list, state_name)
		if not matched.is_empty():
			if state_name != "Idle" or _anim_player.current_animation != matched or not _anim_player.is_playing():
				changed_player = true
				_anim_state_changed.emit()
				# Dùng stop(true) để không nhảy về frame t=0 của animation cũ trước khi reset Visual
				_anim_player.stop(true)
				_reset_visual_node()
				_anim_player.play(matched)
				_anim_player.advance(0.0)
		elif state_name == "Idle":
			changed_player = true
			_anim_state_changed.emit()
			_anim_player.stop(true)
			_reset_visual_node()
	elif state_name == "Idle":
		_reset_visual_node()

	if _anim_sprite != null and _anim_sprite.sprite_frames != null:
		var sp_names := _anim_sprite.sprite_frames.get_animation_names()
		var matched_sp := _match_animation_name(sp_names, target_name)
		if matched_sp.is_empty():
			matched_sp = _match_animation_name(sp_names, state_name)
		if not matched_sp.is_empty():
			if state_name != "Idle" or _anim_sprite.animation != matched_sp or not _anim_sprite.is_playing():
				if not changed_player:
					_anim_state_changed.emit()
				_anim_sprite.stop()
				if not changed_player:
					_reset_visual_node()
				_anim_sprite.play(matched_sp)


func wait_current_anim_finished() -> void:
	if not is_inside_tree():
		return
	if _anim_player != null and is_instance_valid(_anim_player) and _anim_player.is_playing():
		var anim_name := _anim_player.current_animation
		if not anim_name.is_empty() and _anim_player.has_animation(anim_name):
			var anim := _anim_player.get_animation(anim_name)
			if anim != null and anim.loop_mode == Animation.LOOP_NONE:
				var gate := _SignalGate.new()
				_anim_player.animation_finished.connect(gate.trigger_arg, CONNECT_ONE_SHOT)
				_anim_state_changed.connect(gate.trigger, CONNECT_ONE_SHOT)
				tree_exiting.connect(gate.trigger, CONNECT_ONE_SHOT)
				await gate.done
				if is_instance_valid(_anim_player) and _anim_player.animation_finished.is_connected(gate.trigger_arg):
					_anim_player.animation_finished.disconnect(gate.trigger_arg)
				if _anim_state_changed.is_connected(gate.trigger):
					_anim_state_changed.disconnect(gate.trigger)
				if tree_exiting.is_connected(gate.trigger):
					tree_exiting.disconnect(gate.trigger)
	if _anim_sprite != null and is_instance_valid(_anim_sprite) and _anim_sprite.is_playing() and _anim_sprite.sprite_frames != null:
		var sp_name := _anim_sprite.animation
		if _anim_sprite.sprite_frames.has_animation(sp_name) and not _anim_sprite.sprite_frames.get_animation_loop(sp_name):
			var gate2 := _SignalGate.new()
			_anim_sprite.animation_finished.connect(gate2.trigger, CONNECT_ONE_SHOT)
			_anim_state_changed.connect(gate2.trigger, CONNECT_ONE_SHOT)
			tree_exiting.connect(gate2.trigger, CONNECT_ONE_SHOT)
			await gate2.done
			if is_instance_valid(_anim_sprite) and _anim_sprite.animation_finished.is_connected(gate2.trigger):
				_anim_sprite.animation_finished.disconnect(gate2.trigger)
			if _anim_state_changed.is_connected(gate2.trigger):
				_anim_state_changed.disconnect(gate2.trigger)
			if tree_exiting.is_connected(gate2.trigger):
				tree_exiting.disconnect(gate2.trigger)


func trigger_hit_flash() -> void:
	if _fallback_sprite != null:
		_fallback_sprite.trigger_hit_flash()
		return
	if _custom_instance is CanvasItem and is_inside_tree():
		if _flash_tween != null and _flash_tween.is_valid():
			_flash_tween.kill()
		var item := _custom_instance as CanvasItem
		item.modulate = Color(2.2, 2.2, 2.2, 1.0)
		_flash_tween = create_tween()
		_flash_tween.tween_property(item, "modulate", Color.WHITE, 0.16)


func _clear_current() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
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
