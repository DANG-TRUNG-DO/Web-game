class_name StatusVfxLayer
extends Node2D

## Hệ thống icon SVG màu (game-icons.net) + Animation VFX 2D Cartoon cho toàn bộ hiệu ứng
## trên cả Quái vật (TARGET_CREATURE) và Ô đất (TARGET_LAND).
## Mỗi hiệu ứng hỗ trợ 3 mẫu animation (variant 1, 2, 3), có thể đổi trực tiếp hoặc qua VFX Preview.

const TARGET_CREATURE := 0
const TARGET_LAND := 1

const StatusRegistryScript = preload("res://scripts/core/status_registry.gd")
const LandStateScript = preload("res://scripts/core/land_state.gd")

const ICON_DIR := "res://assets/art/icons/status/"
const CONFIG_PATH := "user://status_vfx_variants.cfg"

const CREATURE_EFFECTS: Array[String] = [
	"BURN", "POISON", "WET", "CHILL", "SHOCK",
	"REGEN", "STUN", "DISARM", "SKILL_LOCK", "SILENCE",
	"ROOT", "ANTI_HEAL", "VULNERABLE", "FORTIFY",
	"DAMAGE_IMMUNE", "SPELL_IMMUNE",
]

const LAND_EFFECTS: Array[String] = [
	"BURN", "POISON", "WET", "CHILL", "SHOCK",
	"LAND_SEAL", "LAND_HAZARD", "LAND_BLESSING",
]

const VARIANT_NAMES := {
	"BURN": ["Ngọn lửa bùng", "Vòng lửa xoay", "Bão tàn lửa"],
	"POISON": ["Bọt độc nổi", "Sương mù độc", "Giọt axit nhỏ"],
	"WET": ["Giọt nước rơi", "Gợn sóng tròn", "Sương ẩm lấp lánh"],
	"CHILL": ["Tuyết rơi xoay", "Tinh thể băng", "Vòng sương giá"],
	"SHOCK": ["Tia sét giật", "Vòng điện tĩnh", "Xung chớp sao"],
	"REGEN": ["Dấu cộng bay", "Hạt sáng xoắn", "Nhịp sinh lực"],
	"STUN": ["Sao quay đầu", "Xoắn chóng mặt", "Chớp sao va đập"],
	"DISARM": ["Chữ X cấm đánh", "Vòng cấm xoay", "Xích khóa ngang"],
	"SKILL_LOCK": ["Khóa năng lượng", "Xích chéo đỏ", "Lưới phong tỏa"],
	"SILENCE": ["Sóng âm đứt", "Dấu ... im lặng", "Vòng câm lặng"],
	"ROOT": ["Dây leo quấn", "Rễ cây trồi", "Vòng gai trói"],
	"ANTI_HEAL": ["Tim vỡ rơi", "Chữ thập gạch", "Khói huyết tối"],
	"VULNERABLE": ["Hồng tâm khóa", "Vết nứt vỡ giáp", "Mũi tên ép xuống"],
	"FORTIFY": ["Khiên lục giác", "Vòng giáp xoay", "Sóng bảo vệ"],
	"DAMAGE_IMMUNE": ["Cầu pha lê", "Vòng hào quang đôi", "Khiên kim cương"],
	"SPELL_IMMUNE": ["Vòng cổ ngữ", "Lăng kính phản xạ", "Màn sao phép"],
	"LAND_SEAL": ["Vòng ma pháp", "Xích khóa 4 góc", "4 Trụ phong ấn"],
	"LAND_HAZARD": ["Đầm lầy sủi bọt", "Khí độc bốc lên", "Gai độc nhô lên"],
	"LAND_BLESSING": ["Cột nắng thánh", "Hào quang vàng", "Sao phước lành"],
}

static var _icon_cache: Dictionary = {}
static var _variant_overrides: Dictionary = {}
static var _config_loaded: bool = false

var target_kind: int = TARGET_CREATURE
var area_size: Vector2 = Vector2(140.0, 140.0)
var active_statuses: Array[String] = []
var forced_variant: int = 0 # 0 = dùng cấu hình theo từng status; 1..3 = ép mẫu cố định (cho Preview)

var _time: float = 0.0
var _seed_offset: float = 0.0


func _ready() -> void:
	_seed_offset = randf() * 10.0
	set_process(not active_statuses.is_empty())


func _process(delta: float) -> void:
	if active_statuses.is_empty():
		set_process(false)
		return
	_time += delta
	queue_redraw()


func set_statuses(codes: Array[String]) -> void:
	var norm: Array[String] = []
	for c in codes:
		var u := c.strip_edges().to_upper()
		if not u.is_empty() and not (u in norm):
			norm.append(u)
	active_statuses = norm
	visible = not active_statuses.is_empty()
	set_process(visible)
	queue_redraw()


func set_area(p_size: Vector2) -> void:
	area_size = Vector2(maxf(32.0, p_size.x), maxf(32.0, p_size.y))
	queue_redraw()


static func _ensure_config_loaded() -> void:
	if _config_loaded:
		return
	_config_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		for key in cfg.get_section_keys("variants"):
			var v := clampi(int(cfg.get_value("variants", key, 1)), 1, 3)
			_variant_overrides[str(key).to_upper()] = v


static func get_variant(status_code: String) -> int:
	_ensure_config_loaded()
	var u := status_code.strip_edges().to_upper()
	return clampi(int(_variant_overrides.get(u, 1)), 1, 3)


static func set_variant(status_code: String, variant: int) -> void:
	_ensure_config_loaded()
	var u := status_code.strip_edges().to_upper()
	var v := clampi(variant, 1, 3)
	_variant_overrides[u] = v
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("variants", u, v)
	cfg.save(CONFIG_PATH)


static func get_variant_names(status_code: String) -> Array[String]:
	var u := status_code.strip_edges().to_upper()
	if VARIANT_NAMES.has(u):
		var raw: Array = VARIANT_NAMES[u]
		var out: Array[String] = []
		for item in raw:
			out.append(str(item))
		return out
	return ["Mẫu 1", "Mẫu 2", "Mẫu 3"]


static func get_icon_texture(status_code: String) -> Texture2D:
	var u := status_code.strip_edges().to_upper()
	if u.is_empty():
		return null
	if _icon_cache.has(u):
		return _icon_cache[u] as Texture2D
	var path := "%s%s.svg" % [ICON_DIR, u.to_lower()]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_icon_cache[u] = tex
	return tex


static func get_effect_color(status_code: String) -> Color:
	var u := status_code.strip_edges().to_upper()
	if StatusRegistryScript.is_known(u):
		return StatusRegistryScript.get_color(u)
	return LandStateScript.get_color(u)


static func get_effect_label(status_code: String) -> String:
	var u := status_code.strip_edges().to_upper()
	if StatusRegistryScript.is_known(u):
		return StatusRegistryScript.get_label(u)
	return LandStateScript.get_label(u)


func _draw() -> void:
	if active_statuses.is_empty():
		return
	var t := _time + _seed_offset
	var hw := area_size.x * 0.5
	var hh := area_size.y * 0.5
	var r := minf(hw, hh) * (0.86 if target_kind == TARGET_LAND else 0.78)
	for code in active_statuses:
		var v := forced_variant if forced_variant in [1, 2, 3] else get_variant(code)
		_draw_effect(code, v, t, hw, hh, r)


func _draw_effect(code: String, v: int, t: float, hw: float, hh: float, r: float) -> void:
	var col := get_effect_color(code)
	match code:
		"BURN":
			_fx_burn(v, t, hw, hh, r, col)
		"POISON":
			_fx_poison(v, t, hw, hh, r, col)
		"WET":
			_fx_wet(v, t, hw, hh, r, col)
		"CHILL":
			_fx_chill(v, t, hw, hh, r, col)
		"SHOCK":
			_fx_shock(v, t, hw, hh, r, col)
		"REGEN":
			_fx_regen(v, t, hw, hh, r, col)
		"STUN":
			_fx_stun(v, t, hw, hh, r, col)
		"DISARM":
			_fx_disarm(v, t, hw, hh, r, col)
		"SKILL_LOCK":
			_fx_skill_lock(v, t, hw, hh, r, col)
		"SILENCE":
			_fx_silence(v, t, hw, hh, r, col)
		"ROOT":
			_fx_root(v, t, hw, hh, r, col)
		"ANTI_HEAL":
			_fx_anti_heal(v, t, hw, hh, r, col)
		"VULNERABLE":
			_fx_vulnerable(v, t, hw, hh, r, col)
		"FORTIFY":
			_fx_fortify(v, t, hw, hh, r, col)
		"DAMAGE_IMMUNE":
			_fx_damage_immune(v, t, hw, hh, r, col)
		"SPELL_IMMUNE":
			_fx_spell_immune(v, t, hw, hh, r, col)
		"LAND_SEAL":
			_fx_land_seal(v, t, hw, hh, r, col)
		"LAND_HAZARD":
			_fx_land_hazard(v, t, hw, hh, r, col)
		"LAND_BLESSING":
			_fx_land_blessing(v, t, hw, hh, r, col)


# --- 1. BURN ---
func _fx_burn(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var hot := Color(1.0, 0.92, 0.45, 0.85)
	if v == 1: # Ngọn lửa bùng lên
		var cnt := 7 if target_kind == TARGET_LAND else 5
		for i in range(cnt):
			var phase := fmod(t * 1.45 + float(i) * 0.29, 1.0)
			var x := lerpf(-hw * 0.72, hw * 0.72, float(i) / maxf(1.0, float(cnt - 1))) + sin(t * 5.0 + float(i)) * 4.0
			var y := hh * 0.65 - phase * (hh * 1.15)
			var sz := (1.0 - phase) * (r * 0.24) + 2.5
			var a := (1.0 - phase) * 0.85
			_draw_flame_tongue(Vector2(x, y), sz, Color(col.r, col.g, col.b, a), Color(hot.r, hot.g, hot.b, a))
	elif v == 2: # Vòng lửa xoay
		var cy := hh * 0.42 if target_kind == TARGET_CREATURE else 0.0
		var rx := hw * 0.74
		var ry := (hh * 0.28) if target_kind == TARGET_CREATURE else (hh * 0.62)
		_draw_ellipse_outline(Vector2(0, cy), rx, ry, Color(col.r, col.g, col.b, 0.52), 2.5)
		for i in range(6):
			var ang := t * 2.6 + TAU * float(i) / 6.0
			var p := Vector2(cos(ang) * rx, cy + sin(ang) * ry)
			_draw_flame_tongue(p, r * 0.17, Color(col.r, col.g, col.b, 0.88), hot)
	else: # Bão tàn lửa xoáy
		for i in range(10):
			var phase := fmod(t * 1.3 + float(i) * 0.17, 1.0)
			var ang := t * 3.4 + float(i) * 1.25
			var rad := r * (0.28 + 0.62 * (1.0 - phase * 0.4))
			var p := Vector2(cos(ang) * rad, hh * 0.55 - phase * hh * 1.25)
			var a := sin(phase * PI) * 0.92
			draw_circle(p, 3.0 + (1.0 - phase) * 3.0, Color(col.r, col.g, col.b, a))
			draw_circle(p, 1.6, Color(1.0, 0.96, 0.72, a))


# --- 2. POISON ---
func _fx_poison(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var dark := Color(0.32, 0.75, 0.18, 0.75)
	if v == 1: # Bọt độc nổi
		for i in range(7):
			var phase := fmod(t * 0.95 + float(i) * 0.21, 1.0)
			var x := sin(float(i) * 2.3 + 0.5) * hw * 0.66 + sin(t * 3.0 + float(i)) * 4.0
			var y := hh * 0.62 - phase * hh * 1.15
			var rad := (3.0 + fmod(float(i) * 2.1, 4.5)) * (0.7 + phase * 0.55)
			var a := sin(phase * PI) * 0.85
			draw_circle(Vector2(x, y), rad, Color(col.r, col.g, col.b, a * 0.45))
			draw_arc(Vector2(x, y), rad, 0.0, TAU, 14, Color(col.r, col.g, col.b, a), 1.6)
			draw_circle(Vector2(x - rad * 0.3, y - rad * 0.3), rad * 0.26, Color(0.92, 1.0, 0.85, a))
	elif v == 2: # Sương mù độc
		for i in range(6):
			var ang := t * 0.9 + TAU * float(i) / 6.0
			var p := Vector2(cos(ang) * hw * 0.46, sin(ang * 1.3) * hh * 0.34 + hh * 0.15)
			var rad := r * (0.28 + 0.08 * sin(t * 2.5 + float(i)))
			draw_circle(p, rad, Color(dark.r, dark.g, dark.b, 0.22))
			draw_circle(p + Vector2(3, -3), rad * 0.6, Color(col.r, col.g, col.b, 0.24))
	else: # Giọt axit nhỏ xuống
		for i in range(6):
			var phase := fmod(t * 1.35 + float(i) * 0.19, 1.0)
			var x := lerpf(-hw * 0.65, hw * 0.65, float(i) / 5.0)
			var y := -hh * 0.55 + phase * hh * 1.18
			var a := sin(phase * PI) * 0.9
			_draw_droplet(Vector2(x, y), 5.5, Color(col.r, col.g, col.b, a))
			if phase > 0.82:
				var ring := (phase - 0.82) / 0.18
				_draw_ellipse_outline(Vector2(x, hh * 0.58), 5.0 + ring * 10.0, 2.5 + ring * 4.0, Color(col.r, col.g, col.b, (1.0 - ring) * 0.8), 1.5)


# --- 3. WET ---
func _fx_wet(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var shine := Color(0.84, 0.97, 1.0, 0.9)
	if v == 1: # Giọt nước rơi
		for i in range(7):
			var phase := fmod(t * 1.4 + float(i) * 0.18, 1.0)
			var x := sin(float(i) * 2.7) * hw * 0.68
			var y := -hh * 0.65 + phase * hh * 1.3
			var a := sin(phase * PI) * 0.88
			_draw_droplet(Vector2(x, y), 5.0, Color(col.r, col.g, col.b, a))
			draw_circle(Vector2(x - 1.2, y + 1.0), 1.3, Color(shine.r, shine.g, shine.b, a))
	elif v == 2: # Gợn sóng đồng tâm
		var cy := hh * 0.45 if target_kind == TARGET_CREATURE else 0.0
		for i in range(3):
			var phase := fmod(t * 0.85 + float(i) / 3.0, 1.0)
			var rx := hw * (0.22 + phase * 0.66)
			var ry := (hh * 0.10 + phase * hh * 0.25) if target_kind == TARGET_CREATURE else (hh * 0.20 + phase * hh * 0.54)
			var a := (1.0 - phase) * 0.85
			_draw_ellipse_outline(Vector2(0, cy), rx, ry, Color(col.r, col.g, col.b, a), 2.2)
	else: # Sương ẩm lấp lánh
		for i in range(8):
			var ang := t * 1.1 + float(i) * 0.95
			var p := Vector2(cos(ang) * hw * 0.56, sin(ang * 0.8 + float(i)) * hh * 0.48)
			var pulse := 0.4 + 0.6 * absf(sin(t * 3.0 + float(i) * 1.3))
			draw_circle(p, 3.0 + pulse * 3.5, Color(col.r, col.g, col.b, 0.28 * pulse))
			_draw_star4(p, 4.5 * pulse, Color(shine.r, shine.g, shine.b, 0.85 * pulse))


# --- 4. CHILL ---
func _fx_chill(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var ice_w := Color(0.90, 0.99, 1.0, 0.92)
	if v == 1: # Tuyết rơi xoay
		for i in range(6):
			var phase := fmod(t * 0.72 + float(i) * 0.23, 1.0)
			var x := sin(float(i) * 2.1) * hw * 0.68 + sin(t * 2.0 + float(i)) * 7.0
			var y := -hh * 0.65 + phase * hh * 1.32
			var a := sin(phase * PI) * 0.92
			_draw_snowflake(Vector2(x, y), 6.0, t * 1.8 + float(i), Color(col.r, col.g, col.b, a))
	elif v == 2: # Tinh thể băng nhọn
		var base_y := hh * 0.62 if target_kind == TARGET_CREATURE else hh * 0.52
		var pulse := 0.85 + 0.15 * sin(t * 3.2)
		for i in range(5):
			var x := lerpf(-hw * 0.64, hw * 0.64, float(i) / 4.0)
			var h_sp := (14.0 + (6.0 if i % 2 == 1 else 0.0)) * pulse
			var pts := PackedVector2Array([
				Vector2(x - 5.5, base_y),
				Vector2(x, base_y - h_sp),
				Vector2(x + 5.5, base_y),
			])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.55))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), ice_w, 1.6)
	else: # Vòng sương giá lục giác
		_draw_polygon_ring(Vector2.ZERO, r * 0.84, 6, t * 0.7, Color(col.r, col.g, col.b, 0.72), 2.2)
		_draw_polygon_ring(Vector2.ZERO, r * 0.58, 6, -t * 1.0, Color(ice_w.r, ice_w.g, ice_w.b, 0.55), 1.5)


# --- 5. SHOCK ---
func _fx_shock(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var core := Color(1.0, 1.0, 0.88, 0.95)
	var step := int(floor(t * 11.0))
	if v == 1: # Tia sét zig-zag
		for i in range(3):
			var a1 := float((step * 37 + i * 91) % 360) * PI / 180.0
			var a2 := a1 + 1.8 + float((step + i) % 5) * 0.25
			var p1 := Vector2(cos(a1) * r * 0.88, sin(a1) * r * 0.88)
			var p2 := Vector2(cos(a2) * r * 0.88, sin(a2) * r * 0.88)
			_draw_lightning_bolt(p1, p2, step + i * 17, col, core)
	elif v == 2: # Vòng điện tĩnh
		draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.45), 1.8)
		for i in range(4):
			var ang := t * 4.5 + TAU * float(i) / 4.0
			var p1 := Vector2(cos(ang) * r * 0.76, sin(ang) * r * 0.76)
			var p2 := Vector2(cos(ang + 0.65) * r * 0.88, sin(ang + 0.65) * r * 0.88)
			_draw_lightning_bolt(p1, p2, step + i * 11, col, core)
	else: # Xung chớp sao
		for i in range(5):
			var ang := float((step * 53 + i * 71) % 360) * PI / 180.0
			var dist := r * (0.28 + 0.58 * float((step * 13 + i * 29) % 10) / 10.0)
			var p := Vector2(cos(ang) * dist, sin(ang) * dist)
			_draw_star4(p, 7.0, col)
			_draw_star4(p, 3.6, core)


# --- 6. REGEN ---
func _fx_regen(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Dấu cộng bay lên
		for i in range(5):
			var phase := fmod(t * 0.9 + float(i) * 0.23, 1.0)
			var x := lerpf(-hw * 0.58, hw * 0.58, float(i) / 4.0)
			var y := hh * 0.55 - phase * hh * 1.15
			var a := sin(phase * PI) * 0.92
			_draw_plus(Vector2(x, y), 5.5, Color(col.r, col.g, col.b, a), 2.4)
	elif v == 2: # Hạt sáng xoắn ốc
		for i in range(8):
			var phase := fmod(t * 0.85 + float(i) / 8.0, 1.0)
			var ang := phase * TAU * 1.5 + float(i)
			var p := Vector2(cos(ang) * r * 0.62, hh * 0.58 - phase * hh * 1.16)
			var a := sin(phase * PI) * 0.9
			draw_circle(p, 3.5, Color(col.r, col.g, col.b, a))
			draw_circle(p, 1.6, Color(0.92, 1.0, 0.95, a))
	else: # Vòng sinh lực nhịp đập
		for i in range(2):
			var phase := fmod(t * 0.8 + float(i) * 0.5, 1.0)
			var rad := r * (0.25 + phase * 0.72)
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, Color(col.r, col.g, col.b, (1.0 - phase) * 0.82), 2.6)


# --- 7. STUN ---
func _fx_stun(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var head := Vector2(0.0, -hh * 0.56)
	if v == 1: # Sao quay trên đầu
		_draw_ellipse_outline(head, hw * 0.52, hh * 0.14, Color(col.r, col.g, col.b, 0.45), 1.5)
		for i in range(3):
			var ang := t * 3.8 + TAU * float(i) / 3.0
			var p := head + Vector2(cos(ang) * hw * 0.52, sin(ang) * hh * 0.14)
			_draw_star4(p, 7.0, col)
	elif v == 2: # Vòng xoắn chóng mặt
		var pts := PackedVector2Array()
		for i in range(26):
			var frac := float(i) / 25.0
			var ang := t * 4.5 + frac * TAU * 2.0
			pts.append(head + Vector2(cos(ang) * frac * r * 0.45, sin(ang) * frac * r * 0.24))
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.9), 2.2)
	else: # Chớp sao va đập
		for i in range(5):
			var ang := float(i) * TAU / 5.0 + 0.3
			var pulse := 0.35 + 0.65 * absf(sin(t * 5.0 + float(i) * 1.4))
			var p := head + Vector2(cos(ang) * hw * 0.48, sin(ang) * hh * 0.18)
			_draw_star4(p, 7.5 * pulse, Color(col.r, col.g, col.b, pulse))


# --- 8. DISARM ---
func _fx_disarm(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.65 + 0.35 * sin(t * 4.2)
	var c := Color(col.r, col.g, col.b, 0.85 * pulse)
	if v == 1: # Chữ X cấm đánh
		var s := r * 0.46
		draw_line(Vector2(-s, -s), Vector2(s, s), c, 3.6)
		draw_line(Vector2(s, -s), Vector2(-s, s), c, 3.6)
	elif v == 2: # Vòng cấm xoay
		var rad := r * 0.56
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, c, 3.0)
		var ang := t * 1.4
		var d := Vector2(cos(ang), sin(ang)) * rad
		draw_line(-d, d, c, 3.0)
	else: # Xích khóa ngang
		var y_off := sin(t * 8.0) * 1.8
		draw_line(Vector2(-hw * 0.68, y_off - 6.0), Vector2(hw * 0.68, y_off - 6.0), c, 2.8)
		draw_line(Vector2(-hw * 0.68, y_off + 6.0), Vector2(hw * 0.68, y_off + 6.0), c, 2.8)
		for i in range(-2, 3):
			draw_arc(Vector2(float(i) * 13.0, y_off), 5.0, 0.0, TAU, 10, c, 1.8)


# --- 9. SKILL_LOCK ---
func _fx_skill_lock(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.68 + 0.32 * sin(t * 4.8)
	var c := Color(col.r, col.g, col.b, 0.88 * pulse)
	if v == 1: # Vòng khóa năng lượng
		draw_arc(Vector2.ZERO, r * 0.62, 0.0, TAU, 20, c, 2.6)
		draw_rect(Rect2(Vector2(-10, -4), Vector2(20, 16)), c, false, 2.4)
		draw_arc(Vector2(0, -4), 7.0, PI, TAU, 12, c, 2.4)
	elif v == 2: # Xích chéo đỏ
		var dx := hw * 0.65
		var dy := hh * 0.55
		draw_line(Vector2(-dx, -dy), Vector2(dx, dy), c, 2.8)
		draw_line(Vector2(dx, -dy), Vector2(-dx, dy), c, 2.8)
		draw_circle(Vector2.ZERO, 6.5, c)
	else: # Lưới phong tỏa
		for i in range(-2, 3):
			var off := float(i) * (r * 0.34)
			draw_line(Vector2(off, -r * 0.65), Vector2(off, r * 0.65), Color(col.r, col.g, col.b, 0.45 * pulse), 1.8)
			draw_line(Vector2(-r * 0.65, off), Vector2(r * 0.65, off), Color(col.r, col.g, col.b, 0.45 * pulse), 1.8)


# --- 10. SILENCE ---
func _fx_silence(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var head := Vector2(0.0, -hh * 0.38)
	if v == 1: # Sóng âm đứt đoạn
		for i in range(2):
			var phase := fmod(t * 1.1 + float(i) * 0.5, 1.0)
			var rad := 8.0 + phase * 18.0
			draw_arc(head, rad, -0.7, 0.7, 10, Color(col.r, col.g, col.b, (1.0 - phase) * 0.9), 2.2)
		draw_line(head + Vector2(-12, -10), head + Vector2(14, 10), Color(1.0, 0.4, 0.5, 0.9), 2.6)
	elif v == 2: # Dấu ... im lặng
		for i in range(3):
			var bob := sin(t * 4.5 + float(i) * 0.9) * 3.5
			draw_circle(head + Vector2(float(i - 1) * 10.0, bob), 3.4, Color(col.r, col.g, col.b, 0.92))
	else: # Vòng phong ấn thu hẹp
		var phase := fmod(t * 0.9, 1.0)
		var rad := r * (0.78 - phase * 0.48)
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(col.r, col.g, col.b, sin(phase * PI) * 0.85), 2.4)


# --- 11. ROOT ---
func _fx_root(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var base_y := hh * 0.60
	var leaf := Color(0.45, 0.82, 0.32, 0.85)
	if v == 1: # Dây leo quấn chân
		for row in range(2):
			var pts := PackedVector2Array()
			for i in range(13):
				var frac := float(i) / 12.0
				var x := lerpf(-hw * 0.66, hw * 0.66, frac)
				var y := base_y - float(row) * 12.0 + sin(frac * TAU * 2.0 + t * 2.5 + float(row)) * 4.5
				pts.append(Vector2(x, y))
			draw_polyline(pts, col, 3.0)
	elif v == 2: # Rễ cây trồi lên
		var sway := sin(t * 2.4) * 3.0
		for i in range(5):
			var x := lerpf(-hw * 0.56, hw * 0.56, float(i) / 4.0)
			var h_r := 18.0 + float(i % 2) * 8.0
			draw_line(Vector2(x, base_y + 4.0), Vector2(x + sway, base_y - h_r), col, 3.2)
			draw_circle(Vector2(x + sway, base_y - h_r), 3.0, leaf)
	else: # Vòng gai giữ chặt
		_draw_ellipse_outline(Vector2(0, base_y - 4.0), hw * 0.62, hh * 0.16, col, 3.0)
		for i in range(8):
			var ang := t * 0.9 + TAU * float(i) / 8.0
			var p := Vector2(cos(ang) * hw * 0.62, base_y - 4.0 + sin(ang) * hh * 0.16)
			draw_circle(p, 2.8, leaf)


# --- 12. ANTI_HEAL ---
func _fx_anti_heal(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Mảnh tim vỡ rơi
		for i in range(5):
			var phase := fmod(t * 1.0 + float(i) * 0.21, 1.0)
			var x := lerpf(-hw * 0.48, hw * 0.48, float(i) / 4.0)
			var y := -hh * 0.42 + phase * hh * 0.95
			var a := sin(phase * PI) * 0.9
			draw_colored_polygon(PackedVector2Array([
				Vector2(x, y - 4.5), Vector2(x + 4.5, y), Vector2(x, y + 5.0), Vector2(x - 4.5, y)
			]), Color(col.r, col.g, col.b, a))
	elif v == 2: # Chữ thập gạch chéo
		var pulse := 0.6 + 0.4 * sin(t * 4.5)
		_draw_plus(Vector2.ZERO, 12.0, Color(0.55, 0.9, 0.65, 0.45 * pulse), 3.2)
		draw_line(Vector2(-14, -14), Vector2(14, 14), Color(col.r, col.g, col.b, 0.95 * pulse), 3.4)
	else: # Khói huyết hút ngược xuống
		for i in range(6):
			var phase := fmod(t * 1.15 + float(i) * 0.17, 1.0)
			var ang := float(i) * 1.1 + t * 1.5
			var rad := r * (0.72 - phase * 0.5)
			var p := Vector2(cos(ang) * rad, -hh * 0.2 + phase * hh * 0.72)
			draw_circle(p, 4.5 * (1.0 - phase * 0.4), Color(col.r, col.g, col.b, sin(phase * PI) * 0.75))


# --- 13. VULNERABLE ---
func _fx_vulnerable(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.85 + 0.15 * sin(t * 5.0)
	var c := Color(col.r, col.g, col.b, 0.88)
	if v == 1: # Hồng tâm khóa
		var rad := r * 0.56 * pulse
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, c, 2.2)
		draw_line(Vector2(-rad - 5, 0), Vector2(-rad + 6, 0), c, 2.4)
		draw_line(Vector2(rad - 6, 0), Vector2(rad + 5, 0), c, 2.4)
		draw_line(Vector2(0, -rad - 5), Vector2(0, -rad + 6), c, 2.4)
		draw_line(Vector2(0, rad - 6), Vector2(0, rad + 5), c, 2.4)
	elif v == 2: # Vết nứt vỡ giáp
		var a := 0.55 + 0.45 * absf(sin(t * 4.0))
		var cr := Color(col.r, col.g, col.b, a)
		draw_polyline(PackedVector2Array([Vector2(-18, -16), Vector2(-4, -3), Vector2(-10, 10), Vector2(4, 20)]), cr, 2.4)
		draw_polyline(PackedVector2Array([Vector2(16, -14), Vector2(3, -1), Vector2(12, 12)]), cr, 2.2)
	else: # Mũi tên chỉ xuống
		for i in range(3):
			var phase := fmod(t * 1.4 + float(i) * 0.33, 1.0)
			var x := float(i - 1) * 16.0
			var y := -hh * 0.55 + phase * 18.0
			var a := sin(phase * PI) * 0.92
			draw_polyline(PackedVector2Array([Vector2(x - 5, y - 5), Vector2(x, y + 2), Vector2(x + 5, y - 5)]), Color(col.r, col.g, col.b, a), 2.4)


# --- 14. FORTIFY ---
func _fx_fortify(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.72 + 0.28 * sin(t * 3.0)
	if v == 1: # Khiên lục giác
		_draw_polygon_ring(Vector2.ZERO, r * 0.84, 6, PI / 6.0, Color(col.r, col.g, col.b, 0.78 * pulse), 2.6)
	elif v == 2: # Vòng giáp xoay
		for i in range(3):
			var a0 := t * 1.8 + TAU * float(i) / 3.0
			draw_arc(Vector2.ZERO, r * 0.80, a0, a0 + 1.1, 10, Color(col.r, col.g, col.b, 0.88), 3.4)
	else: # Sóng bảo vệ quét dọc
		var phase := fmod(t * 1.0, 1.0)
		var y := lerpf(hh * 0.62, -hh * 0.62, phase)
		draw_line(Vector2(-hw * 0.64, y), Vector2(hw * 0.64, y), Color(col.r, col.g, col.b, sin(phase * PI) * 0.9), 3.0)
		draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.28), 1.6)


# --- 15. DAMAGE_IMMUNE ---
func _fx_damage_immune(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Cầu pha lê
		draw_circle(Vector2.ZERO, r * 0.84, Color(col.r, col.g, col.b, 0.16))
		draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.88), 2.8)
		draw_arc(Vector2.ZERO, r * 0.72, -2.4 + sin(t * 2.0) * 0.2, -1.5 + sin(t * 2.0) * 0.2, 8, Color(1, 1, 1, 0.75), 2.2)
	elif v == 2: # Vòng hào quang đôi
		_draw_ellipse_outline(Vector2.ZERO, r * 0.90, r * 0.42, Color(col.r, col.g, col.b, 0.82), 2.2, t * 2.2)
		_draw_ellipse_outline(Vector2.ZERO, r * 0.90, r * 0.42, Color(1, 1, 1, 0.72), 2.0, -t * 2.2 + PI * 0.5)
	else: # Khiên kim cương 4 góc
		for i in range(4):
			var ang := t * 1.6 + TAU * float(i) / 4.0
			var p := Vector2(cos(ang) * r * 0.82, sin(ang) * r * 0.82)
			_draw_star4(p, 7.5, Color(col.r, col.g, col.b, 0.92))


# --- 16. SPELL_IMMUNE ---
func _fx_spell_immune(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Vòng cổ ngữ
		draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.75), 2.0)
		_draw_polygon_ring(Vector2.ZERO, r * 0.76, 4, t * 1.3, Color(col.r, col.g, col.b, 0.65), 1.8)
		_draw_polygon_ring(Vector2.ZERO, r * 0.76, 4, t * 1.3 + PI * 0.25, Color(0.92, 0.85, 1.0, 0.65), 1.8)
	elif v == 2: # Lăng kính phản xạ
		for i in range(6):
			var ang := t * 1.5 + TAU * float(i) / 6.0
			var p1 := Vector2(cos(ang) * r * 0.62, sin(ang) * r * 0.62)
			var p2 := Vector2(cos(ang) * r * 0.92, sin(ang) * r * 0.92)
			draw_line(p1, p2, Color(col.r, col.g, col.b, 0.85), 2.4)
	else: # Màn sao phép
		for i in range(5):
			var ang := -t * 2.0 + TAU * float(i) / 5.0
			var p := Vector2(cos(ang) * r * 0.82, sin(ang) * r * 0.82)
			_draw_star4(p, 6.5, Color(0.95, 0.88, 1.0, 0.92))


# --- 17. LAND_SEAL ---
func _fx_land_seal(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Vòng ma pháp phong ấn
		draw_arc(Vector2.ZERO, r * 0.86, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.85), 2.6)
		_draw_star_polygon(Vector2.ZERO, r * 0.82, 5, t * 0.7, Color(col.r, col.g, col.b, 0.78), 2.0)
	elif v == 2: # Xích khóa 4 góc
		var pulse := 0.72 + 0.28 * sin(t * 3.5)
		var c := Color(col.r, col.g, col.b, 0.88 * pulse)
		draw_line(Vector2(-hw * 0.78, -hh * 0.72), Vector2(hw * 0.78, hh * 0.72), c, 3.0)
		draw_line(Vector2(hw * 0.78, -hh * 0.72), Vector2(-hw * 0.78, hh * 0.72), c, 3.0)
		draw_circle(Vector2.ZERO, 9.0, c)
	else: # 4 Trụ phong ấn
		var corners := [
			Vector2(-hw * 0.72, -hh * 0.62), Vector2(hw * 0.72, -hh * 0.62),
			Vector2(hw * 0.72, hh * 0.62), Vector2(-hw * 0.72, hh * 0.62),
		]
		var pulse := 0.6 + 0.4 * sin(t * 4.0)
		for p in corners:
			draw_line(p + Vector2(0, 8), p + Vector2(0, -14), Color(col.r, col.g, col.b, 0.9 * pulse), 3.2)
			draw_circle(p + Vector2(0, -14), 3.6, Color(0.95, 0.82, 1.0, pulse))


# --- 18. LAND_HAZARD ---
func _fx_land_hazard(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Đầm lầy sủi bọt
		_draw_ellipse_outline(Vector2(0, hh * 0.15), hw * 0.72, hh * 0.45, Color(col.r, col.g, col.b, 0.55), 2.2)
		for i in range(6):
			var phase := fmod(t * 1.05 + float(i) * 0.19, 1.0)
			var p := Vector2(sin(float(i) * 2.4) * hw * 0.55, hh * 0.2 + cos(float(i) * 1.9) * hh * 0.28)
			var rad := 3.0 + phase * 8.0
			draw_arc(p, rad, 0.0, TAU, 14, Color(col.r, col.g, col.b, (1.0 - phase) * 0.9), 2.0)
	elif v == 2: # Khí độc bốc lên
		for i in range(5):
			var phase := fmod(t * 0.85 + float(i) * 0.21, 1.0)
			var x := lerpf(-hw * 0.6, hw * 0.6, float(i) / 4.0) + sin(t * 3.0 + float(i)) * 6.0
			var y := hh * 0.55 - phase * hh * 1.1
			draw_circle(Vector2(x, y), 7.0 + phase * 6.0, Color(col.r, col.g, col.b, sin(phase * PI) * 0.35))
	else: # Gai độc nhô lên
		var pulse := 0.7 + 0.3 * sin(t * 4.0)
		for i in range(5):
			var x := lerpf(-hw * 0.62, hw * 0.62, float(i) / 4.0)
			var y := hh * 0.45 + (8.0 if i % 2 == 0 else -8.0)
			var pts := PackedVector2Array([Vector2(x - 5, y + 6), Vector2(x, y - 12.0 * pulse), Vector2(x + 5, y + 6)])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.75))


# --- 19. LAND_BLESSING ---
func _fx_land_blessing(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	if v == 1: # Cột nắng thánh quang
		for i in range(3):
			var x := float(i - 1) * hw * 0.42
			var a := 0.16 + 0.10 * sin(t * 2.8 + float(i))
			var pts := PackedVector2Array([
				Vector2(x - 9.0, -hh * 0.75), Vector2(x + 9.0, -hh * 0.75),
				Vector2(x + 15.0, hh * 0.72), Vector2(x - 15.0, hh * 0.72),
			])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, a))
	elif v == 2: # Vòng hào quang vàng
		_draw_ellipse_outline(Vector2.ZERO, hw * 0.76, hh * 0.58, Color(col.r, col.g, col.b, 0.72), 2.4)
		_draw_ellipse_outline(Vector2.ZERO, hw * 0.54, hh * 0.40, Color(1.0, 0.98, 0.78, 0.65), 1.8)
	else: # Sao phước lành bay lên
		for i in range(7):
			var phase := fmod(t * 0.85 + float(i) * 0.16, 1.0)
			var x := sin(float(i) * 2.6) * hw * 0.65
			var y := hh * 0.65 - phase * hh * 1.28
			_draw_star4(Vector2(x, y), 6.0 * sin(phase * PI), Color(col.r, col.g, col.b, sin(phase * PI) * 0.95))


# --- Drawing Primitives ---
func _draw_flame_tongue(pos: Vector2, sz: float, outer: Color, inner: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -sz * 1.5),
		pos + Vector2(sz * 0.72, 0.0),
		pos + Vector2(0.0, sz * 0.65),
		pos + Vector2(-sz * 0.72, 0.0),
	])
	draw_colored_polygon(pts, outer)
	var pts_in := PackedVector2Array([
		pos + Vector2(0.0, -sz * 0.85),
		pos + Vector2(sz * 0.36, sz * 0.05),
		pos + Vector2(0.0, sz * 0.42),
		pos + Vector2(-sz * 0.36, sz * 0.05),
	])
	draw_colored_polygon(pts_in, inner)


func _draw_droplet(pos: Vector2, sz: float, col: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -sz * 1.3),
		pos + Vector2(sz * 0.75, sz * 0.25),
		pos + Vector2(0.0, sz * 0.9),
		pos + Vector2(-sz * 0.75, sz * 0.25),
	])
	draw_colored_polygon(pts, col)


func _draw_snowflake(pos: Vector2, sz: float, rot: float, col: Color) -> void:
	for i in range(3):
		var ang := rot + float(i) * PI / 3.0
		var d := Vector2(cos(ang), sin(ang)) * sz
		draw_line(pos - d, pos + d, col, 1.6)


func _draw_lightning_bolt(p1: Vector2, p2: Vector2, seed_val: int, outer: Color, core: Color) -> void:
	var pts := PackedVector2Array([p1])
	var diff := p2 - p1
	var perp := Vector2(-diff.y, diff.x).normalized()
	for i in range(1, 4):
		var frac := float(i) / 4.0
		var jitter := float(((seed_val * 31 + i * 73) % 19) - 9) * 1.4
		pts.append(p1.lerp(p2, frac) + perp * jitter)
	pts.append(p2)
	draw_polyline(pts, outer, 3.2)
	draw_polyline(pts, core, 1.4)


func _draw_plus(pos: Vector2, sz: float, col: Color, width: float) -> void:
	draw_line(pos + Vector2(-sz, 0), pos + Vector2(sz, 0), col, width)
	draw_line(pos + Vector2(0, -sz), pos + Vector2(0, sz), col, width)


func _draw_star4(pos: Vector2, sz: float, col: Color) -> void:
	if sz <= 0.5:
		return
	var pts := PackedVector2Array([
		pos + Vector2(0, -sz), pos + Vector2(sz * 0.28, -sz * 0.28),
		pos + Vector2(sz, 0), pos + Vector2(sz * 0.28, sz * 0.28),
		pos + Vector2(0, sz), pos + Vector2(-sz * 0.28, sz * 0.28),
		pos + Vector2(-sz, 0), pos + Vector2(-sz * 0.28, -sz * 0.28),
	])
	draw_colored_polygon(pts, col)


func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float, rot: float = 0.0) -> void:
	var pts := PackedVector2Array()
	var cr := cos(rot)
	var sr := sin(rot)
	for i in range(25):
		var a := TAU * float(i) / 24.0
		var lx := cos(a) * rx
		var ly := sin(a) * ry
		pts.append(center + Vector2(lx * cr - ly * sr, lx * sr + ly * cr))
	draw_polyline(pts, col, width)


func _draw_polygon_ring(center: Vector2, rad: float, sides: int, rot: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(sides + 1):
		var a := rot + TAU * float(i) / float(sides)
		pts.append(center + Vector2(cos(a) * rad, sin(a) * rad))
	draw_polyline(pts, col, width)


func _draw_star_polygon(center: Vector2, rad: float, points: int, rot: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in range(points + 1):
		var idx := (i * 2) % points
		var a := rot + TAU * float(idx) / float(points)
		pts.append(center + Vector2(cos(a) * rad, sin(a) * rad))
	draw_polyline(pts, col, width)
