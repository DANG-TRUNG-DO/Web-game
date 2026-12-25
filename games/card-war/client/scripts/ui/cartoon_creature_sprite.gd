class_name CartoonCreatureSprite
extends Node2D

## Procedural 2D Cartoon Creature renderer with bold outlines and 4 states:
## Idle, Attack, Hit, Death.

const OUTLINE := Color(0.10, 0.08, 0.14, 1.0)

var sprite_key: String = "corn_knight"
var faction: String = "CORN"
var facing_dir: float = 1.0 # 1.0 = facing right (player), -1.0 = facing left (enemy)
var state: String = "Idle" # Idle, Attack, Hit, Death
var idle_variant: int = 1 # 1..4

var _time: float = 0.0
var _flash_alpha: float = 0.0
var _dead_progress: float = 0.0


func setup(p_sprite_key: String, p_faction: String, p_facing_dir: float) -> void:
	sprite_key = p_sprite_key
	faction = p_faction
	facing_dir = p_facing_dir
	state = "Idle"
	_dead_progress = 0.0
	_flash_alpha = 0.0
	modulate = Color.WHITE
	rotation = 0.0
	scale = Vector2.ONE
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 3.5)
		queue_redraw()
	if state == "Idle":
		var phase := _time * 3.4 + (0.0 if facing_dir > 0.0 else 1.7)
		match idle_variant:
			2: # Lơ lửng bay bổng
				var f := sin(phase * 0.85)
				position = Vector2(cos(phase * 0.45) * 3.0, -5.0 + f * 6.5)
				rotation = sin(phase * 0.65) * 0.06
				scale = Vector2(1.0 + f * 0.02, 1.0 - f * 0.02)
			3: # Nhảy nhót năng động
				var hop := absf(sin(phase * 1.15))
				position = Vector2(0.0, -hop * 10.0)
				rotation = sin(phase * 1.15) * 0.05
				scale = Vector2(1.0 + (1.0 - hop) * 0.08, 1.0 - (1.0 - hop) * 0.08 + hop * 0.05)
			4: # Lắc lư đe dọa
				var sw := sin(phase * 0.95)
				position = Vector2(sw * 4.5, absf(sw) * 2.0)
				rotation = sw * 0.11
				scale = Vector2(1.04 - absf(sw) * 0.04, 0.97 + absf(sw) * 0.06)
			5: # Đập cánh bay lượn (Quái bay)
				var flap := sin(phase * 1.9)
				position = Vector2(sin(phase * 0.6) * 5.0, -10.0 + flap * 7.5)
				rotation = cos(phase * 0.6) * 0.08
				scale = Vector2(1.0 + flap * 0.07, 1.0 - flap * 0.05)
			6: # Bơi lượn dưới nước (Thủy quái)
				var w1 := sin(phase * 0.9)
				var w2 := cos(phase * 0.9)
				position = Vector2(w1 * 8.0, -2.0 + sin(phase * 1.8) * 3.5)
				rotation = w2 * 0.12
				scale = Vector2(1.04 + w1 * 0.04, 0.96 - w1 * 0.04)
			7: # Gồng uy lực nặng (Khổng lồ / Sức mạnh)
				var heavy := sin(phase * 0.55)
				position = Vector2(0.0, maxf(0.0, heavy) * 3.5)
				rotation = sin(phase * 0.28) * 0.03
				scale = Vector2(1.06 + heavy * 0.05, 0.96 - heavy * 0.05)
			8: # Tụ linh lực lơ lửng (Phép thuật)
				var mag := sin(phase * 1.1)
				var pulse := 0.5 + 0.5 * sin(phase * 2.4)
				position = Vector2(0.0, -9.0 + mag * 4.5)
				rotation = sin(phase * 0.5) * 0.04
				scale = Vector2(1.0 + pulse * 0.05, 1.0 + pulse * 0.05)
			9: # Rung tốc độ cao (Tốc độ nhanh)
				var dart := sin(phase * 3.2)
				position = Vector2(dart * 5.5, -absf(sin(phase * 2.6)) * 5.0)
				rotation = dart * 0.09
				scale = Vector2(1.0 + absf(dart) * 0.06, 1.0 - absf(dart) * 0.05)
			_: # 1: Hít thở nhẹ (mặc định)
				var bob := sin(phase)
				position = Vector2(0.0, bob * 2.5)
				rotation = 0.0
				scale = Vector2(1.0 + bob * 0.025, 1.0 - bob * 0.03)


func trigger_hit_flash() -> void:
	_flash_alpha = 1.0
	queue_redraw()


func set_anim_state(new_state: String) -> void:
	state = new_state
	if state != "Idle":
		position = Vector2.ZERO
		rotation = 0.0
		scale = Vector2.ONE
	if state == "Death":
		_dead_progress = 1.0
	queue_redraw()


func _draw() -> void:
	# Ground shadow
	draw_set_transform(Vector2(0, 44), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 44.0, Color(0.05, 0.06, 0.10, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing_dir, 1.0))

	match sprite_key:
		"corn_knight":
			_draw_corn_knight()
		"flame_imp":
			_draw_flame_imp()
		"swamp_toad":
			_draw_swamp_toad()
		"plains_pup":
			_draw_plains_pup()
		"flame_drake":
			_draw_flame_drake()
		_:
			_draw_plains_pup()

	# Hit white flash overlay
	if _flash_alpha > 0.01:
		draw_circle(Vector2(0, -6), 44.0, Color(1.0, 1.0, 1.0, _flash_alpha * 0.65))


func _draw_outlined_circle(center: Vector2, radius: float, fill: Color, width: float = 3.5) -> void:
	draw_circle(center, radius + width, OUTLINE)
	draw_circle(center, radius, fill)


func _draw_outlined_poly(pts: PackedVector2Array, fill: Color, width: float = 3.5) -> void:
	draw_colored_polygon(pts, fill)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, OUTLINE, width, true)


func _draw_eyes(left_pos: Vector2, right_pos: Vector2, eye_r: float = 6.5) -> void:
	if state == "Death":
		for p in [left_pos, right_pos]:
			draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), OUTLINE, 3.0)
			draw_line(p + Vector2(5, -5), p + Vector2(-5, 5), OUTLINE, 3.0)
		return

	var pupil_offset := Vector2(2.2, 0.0)
	if state == "Hit":
		pupil_offset = Vector2(-1.0, -1.0)
	for p in [left_pos, right_pos]:
		draw_circle(p, eye_r + 2.0, OUTLINE)
		draw_circle(p, eye_r, Color.WHITE)
		draw_circle(p + pupil_offset, eye_r * 0.48, OUTLINE)
		draw_circle(p + pupil_offset + Vector2(-1.6, -1.6), eye_r * 0.18, Color.WHITE)


func _draw_corn_knight() -> void:
	# Green corn husks behind body
	var left_husk := PackedVector2Array([Vector2(-26, 26), Vector2(-42, -10), Vector2(-16, 4)])
	var right_husk := PackedVector2Array([Vector2(26, 26), Vector2(40, -12), Vector2(16, 4)])
	_draw_outlined_poly(left_husk, Color(0.29, 0.72, 0.30))
	_draw_outlined_poly(right_husk, Color(0.24, 0.64, 0.27))

	# Golden corn cob body
	_draw_outlined_circle(Vector2(0, 6), 30.0, Color(0.97, 0.78, 0.22))
	_draw_outlined_circle(Vector2(0, -16), 24.0, Color(0.99, 0.84, 0.28))

	# Knight visor helmet crest
	var plume := PackedVector2Array([Vector2(-8, -36), Vector2(0, -54), Vector2(14, -38)])
	_draw_outlined_poly(plume, Color(0.92, 0.26, 0.26))
	var helm := PackedVector2Array([Vector2(-24, -22), Vector2(-18, -40), Vector2(18, -40), Vector2(24, -22)])
	_draw_outlined_poly(helm, Color(0.75, 0.80, 0.88))

	# Wooden shield on front arm
	var shield := PackedVector2Array([Vector2(18, -2), Vector2(38, 4), Vector2(34, 28), Vector2(18, 32)])
	_draw_outlined_poly(shield, Color(0.32, 0.62, 0.92))
	draw_circle(Vector2(27, 15), 5.0, Color(0.99, 0.86, 0.35))

	_draw_eyes(Vector2(-6, -12), Vector2(10, -12), 6.0)


func _draw_flame_imp() -> void:
	# Flame hair spikes
	var flame := PackedVector2Array([
		Vector2(-24, -18), Vector2(-16, -48), Vector2(-4, -32),
		Vector2(6, -54), Vector2(18, -30), Vector2(28, -42), Vector2(24, -16)
	])
	_draw_outlined_poly(flame, Color(1.0, 0.76, 0.18))

	# Fiery body
	_draw_outlined_circle(Vector2(0, 4), 28.0, Color(0.95, 0.31, 0.20))
	# Belly patch
	draw_circle(Vector2(3, 12), 14.0, Color(1.0, 0.62, 0.28))

	# Little horns
	var horn_l := PackedVector2Array([Vector2(-20, -14), Vector2(-34, -30), Vector2(-12, -24)])
	var horn_r := PackedVector2Array([Vector2(16, -16), Vector2(32, -32), Vector2(22, -10)])
	_draw_outlined_poly(horn_l, Color(0.28, 0.16, 0.22))
	_draw_outlined_poly(horn_r, Color(0.28, 0.16, 0.22))

	_draw_eyes(Vector2(-7, -4), Vector2(11, -4), 6.5)
	# Mischievous grin
	draw_arc(Vector2(2, 8), 10.0, 0.15, PI - 0.15, 12, OUTLINE, 3.0)


func _draw_swamp_toad() -> void:
	# Big round swamp frog body
	_draw_outlined_circle(Vector2(0, 10), 33.0, Color(0.28, 0.74, 0.45))
	# Pale belly
	draw_circle(Vector2(2, 20), 19.0, Color(0.76, 0.92, 0.65))
	# Purple poison spots
	draw_circle(Vector2(-20, 4), 6.0, Color(0.62, 0.34, 0.85))
	draw_circle(Vector2(22, 8), 5.0, Color(0.62, 0.34, 0.85))

	# Top frog eye bumps
	_draw_outlined_circle(Vector2(-12, -20), 13.0, Color(0.32, 0.80, 0.48))
	_draw_outlined_circle(Vector2(14, -20), 13.0, Color(0.32, 0.80, 0.48))
	_draw_eyes(Vector2(-11, -20), Vector2(15, -20), 7.0)

	# Wide frog smile + tiny tongue
	draw_line(Vector2(-14, 4), Vector2(18, 4), OUTLINE, 3.2)
	var tongue := PackedVector2Array([Vector2(6, 4), Vector2(16, 4), Vector2(14, 14), Vector2(8, 14)])
	_draw_outlined_poly(tongue, Color(0.95, 0.42, 0.56), 2.2)


func _draw_plains_pup() -> void:
	# Floppy ears
	var ear_l := PackedVector2Array([Vector2(-22, -16), Vector2(-38, 10), Vector2(-20, 14)])
	var ear_r := PackedVector2Array([Vector2(20, -16), Vector2(36, 8), Vector2(18, 14)])
	_draw_outlined_poly(ear_l, Color(0.78, 0.56, 0.34))
	_draw_outlined_poly(ear_r, Color(0.78, 0.56, 0.34))

	# Round cream puppy body + head
	_draw_outlined_circle(Vector2(0, 12), 26.0, Color(0.95, 0.84, 0.64))
	_draw_outlined_circle(Vector2(2, -12), 24.0, Color(0.98, 0.89, 0.72))

	# Green clover bandana around neck
	var bandana := PackedVector2Array([Vector2(-18, 6), Vector2(20, 6), Vector2(4, 24)])
	_draw_outlined_poly(bandana, Color(0.24, 0.78, 0.44))

	# Snout & nose
	draw_circle(Vector2(8, -2), 8.0, Color(1.0, 0.96, 0.90))
	draw_circle(Vector2(11, -4), 4.2, OUTLINE)

	_draw_eyes(Vector2(-6, -15), Vector2(12, -15), 5.8)


func _draw_flame_drake() -> void:
	# Dragon wings behind
	var wing_l := PackedVector2Array([Vector2(-12, -4), Vector2(-50, -34), Vector2(-42, 8), Vector2(-18, 12)])
	var wing_r := PackedVector2Array([Vector2(10, -6), Vector2(44, -36), Vector2(40, 2), Vector2(18, 10)])
	_draw_outlined_poly(wing_l, Color(0.78, 0.18, 0.24))
	_draw_outlined_poly(wing_r, Color(0.78, 0.18, 0.24))

	# Muscular drake body
	_draw_outlined_circle(Vector2(0, 10), 31.0, Color(0.88, 0.24, 0.20))
	draw_circle(Vector2(4, 16), 16.0, Color(0.99, 0.78, 0.28))

	# Dragon head & golden horns
	var horn1 := PackedVector2Array([Vector2(-16, -24), Vector2(-28, -48), Vector2(-6, -32)])
	var horn2 := PackedVector2Array([Vector2(6, -26), Vector2(18, -50), Vector2(20, -24)])
	_draw_outlined_poly(horn1, Color(0.99, 0.82, 0.26))
	_draw_outlined_poly(horn2, Color(0.99, 0.82, 0.26))

	_draw_outlined_circle(Vector2(4, -18), 22.0, Color(0.92, 0.28, 0.22))
	_draw_eyes(Vector2(-3, -20), Vector2(14, -20), 6.2)
	# Fiery brow
	draw_line(Vector2(-10, -28), Vector2(2, -24), OUTLINE, 3.5)
	draw_line(Vector2(21, -28), Vector2(9, -24), OUTLINE, 3.5)
