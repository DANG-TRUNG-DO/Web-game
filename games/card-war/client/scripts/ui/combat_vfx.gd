class_name CombatVfx
extends Node2D

## Hiệu ứng chiến đấu 2D Cartoon vẽ thủ tục (không cần asset ngoài):
## - MODE_HIT_ATTACK: Vệt chém lưỡi liềm + tia sao va chạm + vòng chấn động + tia lửa văng.
## - MODE_HIT_BLOCKED: Khiên năng lượng xanh lục giác bật nảy chặn đòn.
## - MODE_HIT_MAGIC: Nổ ma thuật / kĩ năng đa vòng.
## - MODE_HIT_STATUS: Lửa bùng cháy (BURN) hoặc bọt độc nổ (POISON).
## - MODE_KO: Vụ nổ bại trận hoành tráng với tia sao, vòng xung kích đôi, khói hoạt hình & mảnh vỡ bay ra.

enum Mode {
	HIT_ATTACK,
	HIT_BLOCKED,
	HIT_MAGIC,
	HIT_BURN,
	HIT_POISON,
	KO_EXPLOSION,
	SKILL_CAST,
}

var _mode: int = Mode.HIT_ATTACK
var _elapsed: float = 0.0
var _duration: float = 0.30
var _slash_angle: float = -0.62
var _particles: Array[Dictionary] = []
var _smoke_puffs: Array[Dictionary] = []


static func spawn_hit_impact(
	parent: Node,
	pos: Vector2,
	source_type: String = "ATTACK",
	blocked: bool = false
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fx := CombatVfx.new()
	fx.z_index = 120
	fx.global_position = pos
	if blocked:
		fx._setup(Mode.HIT_BLOCKED, 0.28)
	elif source_type == "BURN":
		fx._setup(Mode.HIT_BURN, 0.28)
	elif source_type == "POISON":
		fx._setup(Mode.HIT_POISON, 0.28)
	elif source_type == "SHOCK":
		fx._setup(Mode.SKILL_CAST, 0.28)
		fx.modulate = Color(1.0, 0.96, 0.45)
	elif source_type == "SPELL" or source_type == "SKILL":
		fx._setup(Mode.HIT_MAGIC, 0.32)
	else:
		fx._setup(Mode.HIT_ATTACK, 0.30)
	parent.add_child(fx)


static func spawn_ko_explosion(parent: Node, pos: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fx := CombatVfx.new()
	fx.z_index = 130
	fx.global_position = pos
	fx._setup(Mode.KO_EXPLOSION, 0.56)
	parent.add_child(fx)


static func spawn_skill_cast_burst(parent: Node, pos: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fx := CombatVfx.new()
	fx.z_index = 128
	fx.global_position = pos
	fx._setup(Mode.SKILL_CAST, 0.36)
	parent.add_child(fx)


static func spawn_spell_vfx(parent: Node, pos: Vector2, vfx_style: String = "ARCANE") -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var style := vfx_style.strip_edges().to_upper()
	var fx := CombatVfx.new()
	fx.z_index = 126
	fx.global_position = pos
	match style:
		"FIRE":
			fx._setup(Mode.HIT_BURN, 0.34)
		"POISON":
			fx._setup(Mode.HIT_POISON, 0.34)
		"LIGHTNING":
			fx._setup(Mode.SKILL_CAST, 0.30)
			fx.modulate = Color(1.0, 0.96, 0.45)
		"HOLY":
			fx._setup(Mode.SKILL_CAST, 0.36)
			fx.modulate = Color(0.55, 1.0, 0.72)
		"SHADOW":
			fx._setup(Mode.HIT_MAGIC, 0.36)
			fx.modulate = Color(0.68, 0.40, 0.95)
		"ICE":
			fx._setup(Mode.HIT_BLOCKED, 0.34)
			fx.modulate = Color(0.68, 0.95, 1.0)
		_:
			fx._setup(Mode.HIT_MAGIC, 0.34)
	parent.add_child(fx)


func _setup(mode_val: int, dur: float) -> void:
	_mode = mode_val
	_duration = maxf(0.1, dur)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_slash_angle = rng.randf_range(-0.78, -0.42) if rng.randf() < 0.5 else rng.randf_range(-2.65, -2.25)

	_particles.clear()
	_smoke_puffs.clear()

	var spark_count := 12 if _mode == Mode.KO_EXPLOSION else 8
	for i in range(spark_count):
		var base_ang := (TAU * float(i) / float(spark_count)) + rng.randf_range(-0.22, 0.22)
		var speed := rng.randf_range(95.0, 175.0) if _mode == Mode.KO_EXPLOSION else rng.randf_range(75.0, 145.0)
		var sz := rng.randf_range(6.0, 11.0) if _mode == Mode.KO_EXPLOSION else rng.randf_range(4.5, 8.0)
		_particles.append({
			"dir": Vector2(cos(base_ang), sin(base_ang)),
			"speed": speed,
			"size": sz,
			"rot": base_ang,
		})

	if _mode == Mode.KO_EXPLOSION:
		for i in range(10):
			var puff_ang := (TAU * float(i) / 10.0) + rng.randf_range(-0.18, 0.18)
			_smoke_puffs.append({
				"dir": Vector2(cos(puff_ang), sin(puff_ang)),
				"dist": rng.randf_range(44.0, 82.0),
				"radius": rng.randf_range(12.0, 20.0),
			})


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	match _mode:
		Mode.HIT_ATTACK:
			_draw_attack_hit(t)
		Mode.HIT_BLOCKED:
			_draw_blocked_hit(t)
		Mode.HIT_MAGIC:
			_draw_magic_hit(t)
		Mode.HIT_BURN:
			_draw_status_hit(t, Color(1.0, 0.46, 0.10), Color(1.0, 0.88, 0.28), true)
		Mode.HIT_POISON:
			_draw_status_hit(t, Color(0.58, 0.22, 0.88), Color(0.46, 0.96, 0.44), false)
		Mode.KO_EXPLOSION:
			_draw_ko_explosion(t)
		Mode.SKILL_CAST:
			_draw_skill_cast(t)


func _draw_attack_hit(t: float) -> void:
	var fade := 1.0 - ease(t, 1.6)
	var ease_out := 1.0 - pow(1.0 - t, 3.0)

	# 1. Vòng xung kích va chạm mở rộng
	var ring_r := lerpf(14.0, 62.0, ease_out)
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 28, Color(1.0, 0.86, 0.32, fade * 0.85), lerpf(5.0, 1.5, t))

	# 2. Ngôi sao gai va chạm kiểu truyện tranh 2D Cartoon
	if t < 0.72:
		var burst_t := t / 0.72
		var burst_alpha := 1.0 - burst_t
		var outer_r := lerpf(20.0, 52.0, 1.0 - pow(1.0 - burst_t, 2.0))
		_draw_starburst(8, outer_r, outer_r * 0.42, _slash_angle, Color(1.0, 0.30, 0.18, burst_alpha * 0.92))
		_draw_starburst(8, outer_r * 0.72, outer_r * 0.28, _slash_angle + 0.2, Color(1.0, 0.95, 0.42, burst_alpha))

	# 3. Vệt chém lưỡi liềm sắc nét quét ngang mục tiêu
	_draw_comic_slash(t, _slash_angle, 58.0, Color(1.0, 0.52, 0.14, fade), Color(1.0, 1.0, 0.92, fade))

	# 4. Tia lửa văng ra xung quanh
	_draw_sparks(t, Color(1.0, 0.84, 0.24, fade), Color(1.0, 0.38, 0.16, fade))


func _draw_blocked_hit(t: float) -> void:
	var fade := 1.0 - t
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	var hex_r := lerpf(24.0, 54.0, ease_out)

	var pts := PackedVector2Array()
	for i in range(7):
		var a := (TAU * float(i) / 6.0) - PI * 0.5
		pts.append(Vector2(cos(a), sin(a)) * hex_r)
	draw_colored_polygon(pts.slice(0, 6), Color(0.28, 0.84, 1.0, fade * 0.26))
	draw_polyline(pts, Color(0.56, 0.94, 1.0, fade * 0.95), lerpf(5.0, 2.0, t))
	draw_arc(Vector2.ZERO, hex_r * 1.15, 0.0, TAU, 28, Color(0.82, 0.98, 1.0, fade * 0.65), 2.0)
	_draw_sparks(t, Color(0.60, 0.96, 1.0, fade), Color(0.24, 0.74, 1.0, fade))


func _draw_magic_hit(t: float) -> void:
	var fade := 1.0 - t
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	var r1 := lerpf(12.0, 64.0, ease_out)
	var r2 := lerpf(6.0, 44.0, ease_out)

	draw_arc(Vector2.ZERO, r1, 0.0, TAU, 32, Color(0.84, 0.40, 1.0, fade * 0.9), lerpf(5.5, 1.5, t))
	draw_arc(Vector2.ZERO, r2, 0.0, TAU, 28, Color(1.0, 0.90, 0.36, fade * 0.85), lerpf(4.0, 1.2, t))
	if t < 0.75:
		var bt := t / 0.75
		_draw_starburst(10, lerpf(18.0, 48.0, bt), lerpf(8.0, 18.0, bt), t * 2.2, Color(0.94, 0.62, 1.0, (1.0 - bt) * 0.88))
		draw_circle(Vector2.ZERO, lerpf(16.0, 3.0, bt), Color(1.0, 0.98, 0.86, 1.0 - bt))
	_draw_sparks(t, Color(1.0, 0.90, 0.40, fade), Color(0.82, 0.38, 1.0, fade))


func _draw_status_hit(t: float, outer_col: Color, inner_col: Color, rising: bool) -> void:
	var fade := 1.0 - t
	var ease_out := 1.0 - pow(1.0 - t, 2.5)
	draw_arc(Vector2.ZERO, lerpf(14.0, 48.0, ease_out), 0.0, TAU, 24, Color(outer_col.r, outer_col.g, outer_col.b, fade * 0.85), 3.5)
	for i in range(_particles.size()):
		var p: Dictionary = _particles[i]
		var dir: Vector2 = p["dir"]
		var spd: float = float(p["speed"]) * 0.55
		var pos := dir * (spd * ease_out)
		if rising:
			pos.y -= 28.0 * t
		var rad := float(p["size"]) * (1.0 - t * 0.65)
		draw_circle(pos, rad + 1.5, Color(outer_col.r, outer_col.g, outer_col.b, fade * 0.9))
		draw_circle(pos, rad * 0.6, Color(inner_col.r, inner_col.g, inner_col.b, fade))


func _draw_ko_explosion(t: float) -> void:
	var fade := 1.0 - pow(t, 1.4)
	var ease_out := 1.0 - pow(1.0 - t, 3.0)

	# 1. Đám khói hoạt hình 2D Cartoon bung tròn ra xung quanh
	for puff in _smoke_puffs:
		var dir: Vector2 = puff["dir"]
		var dist: float = float(puff["dist"]) * ease_out
		var base_r: float = float(puff["radius"])
		var puff_r := base_r * (0.65 + sin(minf(1.0, t * 1.35) * PI) * 0.75)
		if puff_r > 1.5:
			var pos := dir * dist
			draw_circle(pos, puff_r + 2.5, Color(0.14, 0.12, 0.18, fade * 0.82))
			draw_circle(pos, puff_r, Color(0.92, 0.88, 0.84, fade * 0.88))

	# 2. Hai vòng sóng xung kích đỏ-vàng mở rộng mạnh
	draw_arc(Vector2.ZERO, lerpf(18.0, 92.0, ease_out), 0.0, TAU, 36, Color(1.0, 0.32, 0.20, fade * 0.92), lerpf(7.0, 1.8, t))
	draw_arc(Vector2.ZERO, lerpf(10.0, 66.0, ease_out), 0.0, TAU, 32, Color(1.0, 0.88, 0.30, fade * 0.88), lerpf(5.0, 1.2, t))

	# 3. Ngôi sao nổ KO kiểu comic ở tâm (0 -> 65% thời lượng)
	if t < 0.68:
		var bt := t / 0.68
		var b_alpha := 1.0 - bt
		var spike_r := lerpf(26.0, 76.0, 1.0 - pow(1.0 - bt, 2.5))
		_draw_starburst(12, spike_r, spike_r * 0.44, bt * 0.6, Color(0.98, 0.24, 0.18, b_alpha * 0.95))
		_draw_starburst(12, spike_r * 0.74, spike_r * 0.30, bt * 0.6 + 0.15, Color(1.0, 0.88, 0.26, b_alpha))
		draw_circle(Vector2.ZERO, lerpf(28.0, 4.0, bt), Color(1.0, 0.98, 0.90, b_alpha))

	# 4. Mảnh vỡ ngôi sao văng ra có trọng lực nhẹ
	for p in _particles:
		var dir: Vector2 = p["dir"]
		var spd: float = float(p["speed"])
		var pos := dir * (spd * ease_out) + Vector2(0.0, 36.0 * t * t)
		var sz: float = float(p["size"]) * (1.15 - t * 0.75)
		if sz > 1.0:
			var rot: float = float(p["rot"]) + t * 5.0
			_draw_diamond(pos, sz, rot, Color(1.0, 0.86, 0.26, fade), Color(0.20, 0.10, 0.10, fade * 0.9))


func _draw_comic_slash(t: float, angle: float, half_len: float, rim_col: Color, core_col: Color) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	var normal := Vector2(-dir.y, dir.x)
	var sweep_start := clampf((t - 0.18) * 1.4, 0.0, 0.85)
	var sweep_end := clampf(t * 2.6, 0.15, 1.0)
	var p_start := dir * lerpf(-half_len, half_len, sweep_start)
	var p_end := dir * lerpf(-half_len, half_len, sweep_end)
	var p_mid := (p_start + p_end) * 0.5 + normal * 10.0 * (1.0 - t * 0.5)
	var thickness := lerpf(11.0, 2.0, t)

	var outer_poly := PackedVector2Array([
		p_start,
		p_mid + normal * thickness,
		p_end,
		p_mid - normal * (thickness * 0.55),
	])
	draw_colored_polygon(outer_poly, rim_col)

	var inner_poly := PackedVector2Array([
		p_start.lerp(p_mid, 0.15),
		p_mid + normal * (thickness * 0.52),
		p_end.lerp(p_mid, 0.15),
		p_mid - normal * (thickness * 0.25),
	])
	draw_colored_polygon(inner_poly, core_col)


func _draw_starburst(points_count: int, outer_r: float, inner_r: float, rot_offset: float, col: Color) -> void:
	var poly := PackedVector2Array()
	var total := points_count * 2
	for i in range(total):
		var r := outer_r if (i % 2 == 0) else inner_r
		var a := rot_offset + (TAU * float(i) / float(total))
		poly.append(Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(poly, col)


func _draw_sparks(t: float, inner_col: Color, outer_col: Color) -> void:
	var ease_out := 1.0 - pow(1.0 - t, 2.6)
	for p in _particles:
		var dir: Vector2 = p["dir"]
		var spd: float = float(p["speed"])
		var pos := dir * (spd * ease_out)
		var sz: float = float(p["size"]) * (1.0 - t * 0.72)
		if sz > 0.8:
			_draw_diamond(pos, sz, float(p["rot"]), inner_col, outer_col)


func _draw_diamond(center: Vector2, sz: float, rot: float, fill_col: Color, border_col: Color) -> void:
	var f := Vector2(cos(rot), sin(rot))
	var n := Vector2(-f.y, f.x)
	var outer := PackedVector2Array([
		center + f * (sz * 1.45),
		center + n * (sz * 0.62),
		center - f * (sz * 1.15),
		center - n * (sz * 0.62),
	])
	draw_colored_polygon(outer, border_col)
	var inner := PackedVector2Array([
		center + f * (sz * 1.05),
		center + n * (sz * 0.36),
		center - f * (sz * 0.75),
		center - n * (sz * 0.36),
	])
	draw_colored_polygon(inner, fill_col)


func _draw_skill_cast(t: float) -> void:
	var fade := 1.0 - pow(t, 1.3)
	var ease_out := 1.0 - pow(1.0 - t, 3.0)

	# Vòng ma trận dưới chân bung rộng
	draw_set_transform(Vector2(0, 22), 0.0, Vector2(1.0, 0.36))
	draw_arc(Vector2.ZERO, lerpf(24.0, 84.0, ease_out), 0.0, TAU, 32, Color(1.0, 0.88, 0.24, fade * 0.95), lerpf(6.0, 1.8, t))
	draw_arc(Vector2.ZERO, lerpf(14.0, 58.0, ease_out), 0.0, TAU, 28, Color(0.42, 0.94, 1.0, fade * 0.85), lerpf(4.5, 1.2, t))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Hào quang ngôi sao bùng sáng tại tâm quái vật
	if t < 0.75:
		var bt := t / 0.75
		var ba := 1.0 - bt
		_draw_starburst(10, lerpf(20.0, 62.0, ease_out), lerpf(8.0, 22.0, ease_out), t * 2.6, Color(1.0, 0.86, 0.22, ba * 0.92))
		_draw_starburst(10, lerpf(12.0, 42.0, ease_out), lerpf(5.0, 14.0, ease_out), -t * 2.0, Color(1.0, 0.98, 0.80, ba))

	# Tia năng lượng bay vút lên
	for p in _particles:
		var dir: Vector2 = p["dir"]
		var spd: float = float(p["speed"]) * 0.85
		var pos := dir * (spd * ease_out) + Vector2(0.0, -34.0 * t)
		var sz: float = float(p["size"]) * (1.1 - t * 0.7)
		if sz > 0.8:
			_draw_diamond(pos, sz, float(p["rot"]) + t * 3.0, Color(1.0, 0.94, 0.42, fade), Color(0.96, 0.52, 0.12, fade))
