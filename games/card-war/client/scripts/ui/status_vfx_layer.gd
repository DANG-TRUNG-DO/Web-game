class_name StatusVfxLayer
extends Node2D

## Hệ thống icon SVG màu (game-icons.net) + Animation VFX 2D Cartoon cho toàn bộ hiệu ứng
## trên cả Quái vật (TARGET_CREATURE) và Ô đất (TARGET_LAND).
## Mỗi hiệu ứng hỗ trợ 8 mẫu animation (variant 1..8), có thể đổi trực tiếp hoặc qua VFX Preview.

const TARGET_CREATURE := 0
const TARGET_LAND := 1
const VARIANT_COUNT := 8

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
	"BURN": [
		"Ngọn lửa bùng", "Vòng lửa xoay", "Bão tàn lửa",
		"Cột hỏa ngục", "Vết nứt dung nham", "Cầu lửa quay", "Sóng nhiệt bốc hơi", "Ấn ký hỏa diễm",
	],
	"POISON": [
		"Bọt độc nổi", "Sương mù độc", "Giọt axit nhỏ",
		"Vũng độc sôi", "Xoáy bào tử độc", "Luồng khí ăn mòn", "Đầu lâu kịch độc", "Nanh độc rỉ dịch",
	],
	"WET": [
		"Giọt nước rơi", "Gợn sóng tròn", "Sương ẩm lấp lánh",
		"Cơn mưa rào", "Vòng xoáy nước", "Bong bóng nước", "Sóng vỗ dập dềnh", "Màn thủy triều",
	],
	"CHILL": [
		"Tuyết rơi xoay", "Tinh thể băng", "Vòng sương giá",
		"Bão tuyết cuộn", "Khối băng phong", "Mảnh băng vỡ", "Hơi lạnh bốc sương", "Hoa băng nở rộ",
	],
	"SHOCK": [
		"Tia sét giật", "Vòng điện tĩnh", "Xung chớp sao",
		"Sét đánh từ trên", "Cuộn Tesla xoay", "Mạng điện chằng chịt", "Sóng xung từ", "Cầu plasma rung",
	],
	"REGEN": [
		"Dấu cộng bay", "Hạt sáng xoắn", "Nhịp sinh lực",
		"Lá xanh đâm chồi", "Cột ánh sáng chữa", "Nhịp tim hồi sinh", "Mưa phấn tiên", "Hoa sen nở sáng",
	],
	"STUN": [
		"Sao quay đầu", "Xoắn chóng mặt", "Chớp sao va đập",
		"Chim nhỏ bay vòng", "Dấu chấm hỏi xoay", "Vòng mắt choáng", "Tia va chạm truyện", "Con lắc choáng váng",
	],
	"DISARM": [
		"Chữ X cấm đánh", "Vòng cấm xoay", "Xích khóa ngang",
		"Kiếm gãy rơi", "Đóng dấu cấm", "Dây trói chéo", "Tia phản đòn tắt", "Khóa kẹp vũ khí",
	],
	"SKILL_LOCK": [
		"Khóa năng lượng", "Xích chéo đỏ", "Lưới phong tỏa",
		"Ổ khóa rung lắc", "Rào chắn laser", "Con dấu phong ấn", "Xung nhiễu kỹ năng", "Cùm khóa 4 góc",
	],
	"SILENCE": [
		"Sóng âm đứt", "Dấu ... im lặng", "Vòng câm lặng",
		"Loa bị gạch chéo", "Băng dán chữ X", "Sóng âm tắt dần", "Bóng thoại trống", "Sương tím tĩnh lặng",
	],
	"ROOT": [
		"Dây leo quấn", "Rễ cây trồi", "Vòng gai trói",
		"Cọc gỗ kẹp chân", "Lưới rễ đan chéo", "Tua gai cuốn lên", "Khối đá khóa đất", "Mầm cây bám chặt",
	],
	"ANTI_HEAL": [
		"Tim vỡ rơi", "Chữ thập gạch", "Khói huyết tối",
		"Tim bị xích khóa", "Giọt máu khô rơi", "Vòng nguyền rủa đỏ", "Tia hút sinh lực", "Dấu cấm hồi phục",
	],
	"VULNERABLE": [
		"Hồng tâm khóa", "Vết nứt vỡ giáp", "Mũi tên ép xuống",
		"Khiên vỡ mảnh", "Dấu chấm than đỏ", "Khung ngắm xoay", "Sóng yếu điểm", "Vết chém chí mạng",
	],
	"FORTIFY": [
		"Khiên lục giác", "Vòng giáp xoay", "Sóng bảo vệ",
		"Tường thành xoay", "Lưới tổ ong giáp", "4 Tấm khiên bay", "Hào quang thép sáng", "Trụ giáp kiên cường",
	],
	"DAMAGE_IMMUNE": [
		"Cầu pha lê", "Vòng hào quang đôi", "Khiên kim cương",
		"Lồng ánh sáng 3D", "Màn kính phản quang", "Vương miện bất tử", "Bát giác bất diệt", "Mái vòm bật đòn",
	],
	"SPELL_IMMUNE": [
		"Vòng cổ ngữ", "Lăng kính phản xạ", "Màn sao phép",
		"Gương ma thuật xoay", "Ngôi sao 6 cánh", "Xoáy triệt tiêu phép", "Kết giới chữ rune", "Kén năng lượng tím",
	],
	"LAND_SEAL": [
		"Vòng ma pháp", "Xích khóa 4 góc", "4 Trụ phong ấn",
		"Lá bùa phong ấn", "Khóa bát giác cổ", "Lưới kết giới vuông", "Xoáy hút phong ấn", "Song sắt phong tỏa",
	],
	"LAND_HAZARD": [
		"Đầm lầy sủi bọt", "Khí độc bốc lên", "Gai độc nhô lên",
		"Vết nứt độc sáng", "Mưa axit ăn mòn", "Bẫy chông bật lên", "Xoáy bùn lầy", "Nấm độc phát tán",
	],
	"LAND_BLESSING": [
		"Cột nắng thánh", "Hào quang vàng", "Sao phước lành",
		"Mưa ánh sáng vàng", "Cánh hoa thần bay", "Vòng thánh ca xoay", "Suối nguồn sinh khí", "Đôi cánh thiên thần",
	],
}

static var _icon_cache: Dictionary = {}
static var _variant_overrides: Dictionary = {}
static var _config_loaded: bool = false

var target_kind: int = TARGET_CREATURE
var area_size: Vector2 = Vector2(140.0, 140.0)
var active_statuses: Array[String] = []
var forced_variant: int = 0 # 0 = dùng cấu hình theo từng status; 1..8 = ép mẫu cố định (cho Preview)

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
			var v := clampi(int(cfg.get_value("variants", key, 1)), 1, VARIANT_COUNT)
			_variant_overrides[str(key).to_upper()] = v


static func get_variant(status_code: String) -> int:
	_ensure_config_loaded()
	var u := status_code.strip_edges().to_upper()
	return clampi(int(_variant_overrides.get(u, 1)), 1, VARIANT_COUNT)


static func set_variant(status_code: String, variant: int) -> void:
	_ensure_config_loaded()
	var u := status_code.strip_edges().to_upper()
	var v := clampi(variant, 1, VARIANT_COUNT)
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
	var fallback: Array[String] = []
	for i in range(1, VARIANT_COUNT + 1):
		fallback.append("Mẫu %d" % i)
	return fallback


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
		var v := forced_variant if (forced_variant >= 1 and forced_variant <= VARIANT_COUNT) else get_variant(code)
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
	var deep := Color(0.92, 0.22, 0.08, 0.85)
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
	elif v == 3: # Bão tàn lửa xoáy
		for i in range(10):
			var phase := fmod(t * 1.3 + float(i) * 0.17, 1.0)
			var ang := t * 3.4 + float(i) * 1.25
			var rad := r * (0.28 + 0.62 * (1.0 - phase * 0.4))
			var p := Vector2(cos(ang) * rad, hh * 0.55 - phase * hh * 1.25)
			var a := sin(phase * PI) * 0.92
			draw_circle(p, 3.0 + (1.0 - phase) * 3.0, Color(col.r, col.g, col.b, a))
			draw_circle(p, 1.6, Color(1.0, 0.96, 0.72, a))
	elif v == 4: # Cột hỏa ngục
		for i in range(3):
			var x := float(i - 1) * hw * 0.44
			var w := (8.5 + 3.0 * sin(t * 7.0 + float(i) * 2.1))
			var top_y := -hh * (0.42 + 0.24 * absf(sin(t * 4.5 + float(i) * 1.7)))
			var sway := sin(t * 6.0 + float(i)) * 4.5
			var pts := PackedVector2Array([
				Vector2(x - w, hh * 0.62),
				Vector2(x - w * 0.45 + sway, top_y),
				Vector2(x + sway, top_y - 10.0),
				Vector2(x + w * 0.45 + sway, top_y),
				Vector2(x + w, hh * 0.62),
			])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.42))
			var inner := PackedVector2Array([
				Vector2(x - w * 0.48, hh * 0.60),
				Vector2(x + sway * 0.8, top_y + 6.0),
				Vector2(x + w * 0.48, hh * 0.60),
			])
			draw_colored_polygon(inner, Color(hot.r, hot.g, hot.b, 0.58))
	elif v == 5: # Vết nứt dung nham
		var base_y := hh * 0.46 if target_kind == TARGET_CREATURE else 0.0
		var pulse := 0.55 + 0.45 * sin(t * 4.2)
		var glow := Color(col.r, col.g, col.b, 0.85 * pulse)
		var core := Color(hot.r, hot.g, hot.b, 0.95 * pulse)
		var cracks := [
			[Vector2(-hw * 0.68, base_y + 4), Vector2(-hw * 0.25, base_y - 8), Vector2(0, base_y + 2), Vector2(hw * 0.34, base_y - 10), Vector2(hw * 0.68, base_y + 6)],
			[Vector2(-hw * 0.25, base_y - 8), Vector2(-hw * 0.42, base_y - 24)],
			[Vector2(0, base_y + 2), Vector2(hw * 0.14, base_y + 20)],
		]
		for cr in cracks:
			var arr := PackedVector2Array(cr)
			draw_polyline(arr, Color(deep.r, deep.g, deep.b, 0.55 * pulse), 5.0)
			draw_polyline(arr, glow, 2.8)
			draw_polyline(arr, core, 1.2)
		for i in range(5):
			var ph := fmod(t * 1.1 + float(i) * 0.22, 1.0)
			var px := lerpf(-hw * 0.52, hw * 0.52, float(i) / 4.0)
			draw_circle(Vector2(px, base_y - ph * 28.0), 2.2 * (1.0 - ph), Color(hot.r, hot.g, hot.b, sin(ph * PI)))
	elif v == 6: # Cầu lửa quay
		for i in range(3):
			var base_ang := t * 2.8 + TAU * float(i) / 3.0
			for tr in range(4, -1, -1):
				var ang := base_ang - float(tr) * 0.22
				var p := Vector2(cos(ang) * r * 0.78, sin(ang) * r * 0.58)
				var rad := (6.5 - float(tr) * 1.1)
				var a := (1.0 - float(tr) * 0.2) * 0.88
				draw_circle(p, rad, Color(col.r, col.g, col.b, a))
				if tr == 0:
					draw_circle(p, rad * 0.52, Color(hot.r, hot.g, hot.b, 0.96))
	elif v == 7: # Sóng nhiệt bốc hơi
		for i in range(4):
			var x_base := lerpf(-hw * 0.58, hw * 0.58, float(i) / 3.0)
			var pts := PackedVector2Array()
			for s in range(11):
				var frac := float(s) / 10.0
				var y := lerpf(hh * 0.58, -hh * 0.58, frac)
				var x := x_base + sin(frac * TAU * 1.6 - t * 5.2 + float(i) * 1.4) * 6.5
				pts.append(Vector2(x, y))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.48), 2.6)
			draw_polyline(pts, Color(hot.r, hot.g, hot.b, 0.38), 1.1)
	else: # 8: Ấn ký hỏa diễm
		var pulse := 0.86 + 0.14 * sin(t * 5.0)
		_draw_star_polygon(Vector2.ZERO, r * 0.78 * pulse, 5, t * 1.1, Color(col.r, col.g, col.b, 0.76), 2.2)
		draw_arc(Vector2.ZERO, r * 0.84 * pulse, 0.0, TAU, 24, Color(deep.r, deep.g, deep.b, 0.6), 2.0)
		for i in range(5):
			var ang := t * 1.1 + TAU * float(i) / 5.0
			var p := Vector2(cos(ang), sin(ang)) * (r * 0.80 * pulse)
			_draw_flame_tongue(p, 7.0, Color(col.r, col.g, col.b, 0.9), hot)


# --- 2. POISON ---
func _fx_poison(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var dark := Color(0.32, 0.75, 0.18, 0.75)
	var purple := Color(0.68, 0.28, 0.88, 0.78)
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
	elif v == 3: # Giọt axit nhỏ xuống
		for i in range(6):
			var phase := fmod(t * 1.35 + float(i) * 0.19, 1.0)
			var x := lerpf(-hw * 0.65, hw * 0.65, float(i) / 5.0)
			var y := -hh * 0.55 + phase * hh * 1.18
			var a := sin(phase * PI) * 0.9
			_draw_droplet(Vector2(x, y), 5.5, Color(col.r, col.g, col.b, a))
			if phase > 0.82:
				var ring := (phase - 0.82) / 0.18
				_draw_ellipse_outline(Vector2(x, hh * 0.58), 5.0 + ring * 10.0, 2.5 + ring * 4.0, Color(col.r, col.g, col.b, (1.0 - ring) * 0.8), 1.5)
	elif v == 4: # Vũng độc sôi
		var cy := hh * 0.48 if target_kind == TARGET_CREATURE else hh * 0.12
		var rx := hw * 0.74
		var ry := hh * 0.20 if target_kind == TARGET_CREATURE else hh * 0.44
		_draw_ellipse_filled(Vector2(0, cy), rx, ry, Color(dark.r, dark.g, dark.b, 0.35))
		_draw_ellipse_outline(Vector2(0, cy), rx, ry, Color(col.r, col.g, col.b, 0.82), 2.2)
		for i in range(5):
			var ph := fmod(t * 1.25 + float(i) * 0.23, 1.0)
			var p := Vector2(sin(float(i) * 2.1) * rx * 0.68, cy + cos(float(i) * 1.7) * ry * 0.55)
			if ph < 0.72:
				var rad := 2.0 + ph * 7.0
				draw_circle(p, rad, Color(col.r, col.g, col.b, 0.55))
				draw_arc(p, rad, 0.0, TAU, 12, Color(0.9, 1.0, 0.82, 0.85), 1.4)
			else:
				var pop := (ph - 0.72) / 0.28
				draw_arc(p, 7.0 + pop * 7.0, 0.0, TAU, 12, Color(col.r, col.g, col.b, (1.0 - pop) * 0.9), 1.6)
	elif v == 5: # Xoáy bào tử độc
		for i in range(12):
			var ph := fmod(t * 0.9 + float(i) / 12.0, 1.0)
			var ang := t * 2.4 + float(i) * 1.05 + ph * 2.2
			var rad := r * (0.22 + 0.64 * ph)
			var p := Vector2(cos(ang) * rad, sin(ang) * rad * 0.78)
			var a := sin(ph * PI) * 0.9
			var c_sp := col if i % 3 != 0 else purple
			draw_circle(p, 4.2 * (1.0 - ph * 0.3), Color(c_sp.r, c_sp.g, c_sp.b, a * 0.55))
			draw_circle(p, 1.8, Color(0.95, 1.0, 0.82, a))
	elif v == 6: # Luồng khí ăn mòn
		for i in range(3):
			var x_off := float(i - 1) * hw * 0.42
			var pts := PackedVector2Array()
			for s in range(12):
				var frac := float(s) / 11.0
				var y := lerpf(hh * 0.62, -hh * 0.58, frac)
				var x := x_off + sin(frac * TAU * 1.4 - t * 3.4 + float(i) * 2.0) * 9.0
				pts.append(Vector2(x, y))
			draw_polyline(pts, Color(dark.r, dark.g, dark.b, 0.42), 6.0)
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.75), 2.2)
	elif v == 7: # Đầu lâu kịch độc
		var bob := sin(t * 3.2) * 5.0
		var c_pos := Vector2(0.0, -hh * 0.14 + bob)
		var pulse := 0.85 + 0.15 * sin(t * 5.0)
		var sc := r * 0.30 * pulse
		draw_circle(c_pos, sc * 1.15, Color(dark.r, dark.g, dark.b, 0.26))
		draw_circle(c_pos, sc, Color(col.r, col.g, col.b, 0.85))
		draw_rect(Rect2(c_pos + Vector2(-sc * 0.52, sc * 0.48), Vector2(sc * 1.04, sc * 0.52)), Color(col.r, col.g, col.b, 0.85))
		draw_circle(c_pos + Vector2(-sc * 0.36, -sc * 0.08), sc * 0.24, Color(0.08, 0.14, 0.06, 0.92))
		draw_circle(c_pos + Vector2(sc * 0.36, -sc * 0.08), sc * 0.24, Color(0.08, 0.14, 0.06, 0.92))
		for ti in range(-1, 2):
			draw_line(c_pos + Vector2(float(ti) * sc * 0.26, sc * 0.64), c_pos + Vector2(float(ti) * sc * 0.26, sc * 0.98), Color(0.08, 0.14, 0.06, 0.9), 1.6)
	else: # 8: Nanh độc rỉ dịch
		var top_y := -hh * 0.48
		for side: float in [-1.0, 1.0]:
			var fx := side * hw * 0.34
			var fang := PackedVector2Array([
				Vector2(fx - 7.0, top_y),
				Vector2(fx + 7.0, top_y),
				Vector2(fx + side * 2.0, top_y + 24.0),
			])
			draw_colored_polygon(fang, Color(0.92, 1.0, 0.88, 0.88))
			draw_polyline(PackedVector2Array([fang[0], fang[2], fang[1]]), col, 2.0)
			var ph := fmod(t * 1.3 + (0.0 if side < 0.0 else 0.5), 1.0)
			var dy := top_y + 24.0 + ph * (hh * 0.78)
			_draw_droplet(Vector2(fx + side * 2.0, dy), 4.8, Color(col.r, col.g, col.b, sin(ph * PI) * 0.92))


# --- 3. WET ---
func _fx_wet(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var shine := Color(0.84, 0.97, 1.0, 0.9)
	var deep := Color(0.10, 0.46, 0.86, 0.75)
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
	elif v == 3: # Sương ẩm lấp lánh
		for i in range(8):
			var ang := t * 1.1 + float(i) * 0.95
			var p := Vector2(cos(ang) * hw * 0.56, sin(ang * 0.8 + float(i)) * hh * 0.48)
			var pulse := 0.4 + 0.6 * absf(sin(t * 3.0 + float(i) * 1.3))
			draw_circle(p, 3.0 + pulse * 3.5, Color(col.r, col.g, col.b, 0.28 * pulse))
			_draw_star4(p, 4.5 * pulse, Color(shine.r, shine.g, shine.b, 0.85 * pulse))
	elif v == 4: # Cơn mưa rào
		for i in range(10):
			var ph := fmod(t * 2.1 + float(i) * 0.13, 1.0)
			var x := lerpf(-hw * 0.68, hw * 0.72, float(i) / 9.0) - ph * 14.0
			var y := lerpf(-hh * 0.68, hh * 0.62, ph)
			var a := sin(ph * PI) * 0.9
			draw_line(Vector2(x + 4.0, y - 10.0), Vector2(x, y), Color(col.r, col.g, col.b, a), 2.0)
			if ph > 0.84:
				var sp := (ph - 0.84) / 0.16
				draw_line(Vector2(x, hh * 0.56), Vector2(x - 6.0 * sp, hh * 0.56 - 5.0 * (1.0 - sp)), Color(shine.r, shine.g, shine.b, 1.0 - sp), 1.4)
				draw_line(Vector2(x, hh * 0.56), Vector2(x + 6.0 * sp, hh * 0.56 - 5.0 * (1.0 - sp)), Color(shine.r, shine.g, shine.b, 1.0 - sp), 1.4)
	elif v == 5: # Vòng xoáy nước
		for arm in range(3):
			var pts := PackedVector2Array()
			for s in range(18):
				var frac := float(s) / 17.0
				var ang := t * 3.2 + float(arm) * TAU / 3.0 + frac * PI * 1.6
				var rad := r * (0.16 + frac * 0.72)
				pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * 0.72))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.76), 2.4)
			draw_polyline(pts, Color(shine.r, shine.g, shine.b, 0.52), 1.0)
	elif v == 6: # Bong bóng nước
		for i in range(8):
			var ph := fmod(t * 0.78 + float(i) * 0.17, 1.0)
			var x := sin(float(i) * 2.5) * hw * 0.62 + sin(t * 2.6 + float(i)) * 6.0
			var y := hh * 0.62 - ph * hh * 1.24
			var rad := 4.0 + fmod(float(i) * 1.9, 4.5)
			var a := sin(ph * PI) * 0.9
			draw_circle(Vector2(x, y), rad, Color(col.r, col.g, col.b, a * 0.25))
			draw_arc(Vector2(x, y), rad, 0.0, TAU, 16, Color(shine.r, shine.g, shine.b, a), 1.6)
			draw_circle(Vector2(x - rad * 0.32, y - rad * 0.32), rad * 0.26, Color(1, 1, 1, a))
	elif v == 7: # Sóng vỗ dập dềnh
		for row in range(2):
			var y_base := hh * 0.34 - float(row) * 14.0 if target_kind == TARGET_CREATURE else float(row - 1) * 16.0 + 8.0
			var pts := PackedVector2Array()
			for s in range(17):
				var frac := float(s) / 16.0
				var x := lerpf(-hw * 0.74, hw * 0.74, frac)
				var y := y_base + sin(frac * TAU * 1.8 + t * (3.6 if row == 0 else -2.9) + float(row)) * 6.0
				pts.append(Vector2(x, y))
			draw_polyline(pts, Color(deep.r, deep.g, deep.b, 0.65), 4.2)
			draw_polyline(pts, Color(shine.r, shine.g, shine.b, 0.85), 1.8)
	else: # 8: Màn thủy triều
		for i in range(5):
			var x := lerpf(-hw * 0.56, hw * 0.56, float(i) / 4.0)
			var ph := fmod(t * 1.3 + float(i) * 0.21, 1.0)
			var y_top := -hh * 0.62 + ph * 16.0
			var y_bot := hh * 0.58
			draw_line(Vector2(x, y_top), Vector2(x, y_bot), Color(col.r, col.g, col.b, 0.34), 4.0)
			var drop_y := lerpf(y_top, y_bot, ph)
			draw_line(Vector2(x, drop_y - 12.0), Vector2(x, drop_y + 4.0), Color(shine.r, shine.g, shine.b, sin(ph * PI) * 0.9), 2.0)


# --- 4. CHILL ---
func _fx_chill(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var ice_w := Color(0.90, 0.99, 1.0, 0.92)
	var deep := Color(0.28, 0.68, 0.95, 0.65)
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
	elif v == 3: # Vòng sương giá lục giác
		_draw_polygon_ring(Vector2.ZERO, r * 0.84, 6, t * 0.7, Color(col.r, col.g, col.b, 0.72), 2.2)
		_draw_polygon_ring(Vector2.ZERO, r * 0.58, 6, -t * 1.0, Color(ice_w.r, ice_w.g, ice_w.b, 0.55), 1.5)
	elif v == 4: # Bão tuyết cuộn
		for i in range(3):
			var pts := PackedVector2Array()
			var y_off := float(i - 1) * hh * 0.34
			for s in range(13):
				var frac := float(s) / 12.0
				var x := lerpf(-hw * 0.78, hw * 0.78, frac)
				var y := y_off + sin(frac * TAU * 1.3 - t * 4.5 + float(i) * 1.7) * 8.0
				pts.append(Vector2(x, y))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.52), 2.4)
		for i in range(8):
			var ph := fmod(t * 1.4 + float(i) * 0.15, 1.0)
			var x := lerpf(-hw * 0.75, hw * 0.75, ph)
			var y := sin(float(i) * 2.2 + ph * 4.0) * hh * 0.56
			draw_circle(Vector2(x, y), 2.4, Color(ice_w.r, ice_w.g, ice_w.b, sin(ph * PI) * 0.9))
	elif v == 5: # Khối băng phong
		var bw := hw * 0.68
		var bh := hh * 0.62
		var poly := PackedVector2Array([
			Vector2(-bw * 0.82, -bh), Vector2(bw * 0.82, -bh),
			Vector2(bw, -bh * 0.45), Vector2(bw * 0.92, bh),
			Vector2(-bw * 0.92, bh), Vector2(-bw, -bh * 0.45),
		])
		draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.24))
		var closed := poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, Color(ice_w.r, ice_w.g, ice_w.b, 0.82), 2.2)
		var glint := fmod(t * 0.75, 1.0)
		var gx := lerpf(-bw * 0.7, bw * 0.7, glint)
		draw_line(Vector2(gx - 10.0, bh * 0.75), Vector2(gx + 14.0, -bh * 0.75), Color(1, 1, 1, sin(glint * PI) * 0.72), 3.0)
	elif v == 6: # Mảnh băng vỡ
		for i in range(6):
			var ang := t * 1.8 + TAU * float(i) / 6.0
			var p := Vector2(cos(ang) * r * 0.78, sin(ang) * r * 0.66)
			_draw_diamond(p, 7.5, 4.2, ang + t * 2.0, Color(col.r, col.g, col.b, 0.72), ice_w)
	elif v == 7: # Hơi lạnh bốc sương
		for i in range(6):
			var ph := fmod(t * 0.75 + float(i) * 0.19, 1.0)
			var x := lerpf(-hw * 0.58, hw * 0.58, float(i) / 5.0) + sin(t * 2.0 + float(i)) * 5.0
			var y := hh * 0.48 - ph * hh * 0.75
			var rad := 7.0 + ph * 8.0
			draw_circle(Vector2(x, y), rad, Color(deep.r, deep.g, deep.b, sin(ph * PI) * 0.24))
			_draw_star4(Vector2(x, y - 4.0), 4.0 * sin(ph * PI), Color(ice_w.r, ice_w.g, ice_w.b, sin(ph * PI) * 0.9))
	else: # 8: Hoa băng nở rộ
		var pulse := 0.78 + 0.22 * sin(t * 2.6)
		var rad := r * 0.78 * pulse
		for i in range(6):
			var ang := t * 0.45 + TAU * float(i) / 6.0
			var dir := Vector2(cos(ang), sin(ang))
			var tip := dir * rad
			draw_line(Vector2.ZERO, tip, Color(col.r, col.g, col.b, 0.78), 2.2)
			var mid := dir * (rad * 0.58)
			var br1 := Vector2(cos(ang + 0.65), sin(ang + 0.65)) * (rad * 0.26)
			var br2 := Vector2(cos(ang - 0.65), sin(ang - 0.65)) * (rad * 0.26)
			draw_line(mid, mid + br1, ice_w, 1.6)
			draw_line(mid, mid + br2, ice_w, 1.6)
		draw_circle(Vector2.ZERO, 4.5, ice_w)


# --- 5. SHOCK ---
func _fx_shock(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var core := Color(1.0, 1.0, 0.88, 0.95)
	var cyan := Color(0.45, 0.92, 1.0, 0.85)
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
	elif v == 3: # Xung chớp sao
		for i in range(5):
			var ang := float((step * 53 + i * 71) % 360) * PI / 180.0
			var dist := r * (0.28 + 0.58 * float((step * 13 + i * 29) % 10) / 10.0)
			var p := Vector2(cos(ang) * dist, sin(ang) * dist)
			_draw_star4(p, 7.0, col)
			_draw_star4(p, 3.6, core)
	elif v == 4: # Sét đánh từ trên
		var flash := fmod(t * 1.8, 1.0)
		var x_off := float(((step * 19) % 21) - 10) * 1.4
		if flash < 0.62:
			_draw_lightning_bolt(Vector2(x_off, -hh * 0.82), Vector2(0.0, hh * 0.48), step * 7, col, core)
			_draw_ellipse_outline(Vector2(0.0, hh * 0.48), 12.0 + flash * 26.0, 5.0 + flash * 10.0, Color(col.r, col.g, col.b, (1.0 - flash / 0.62) * 0.9), 2.2)
		else:
			_draw_star4(Vector2(0.0, hh * 0.48), 8.0 * (1.0 - flash), core)
	elif v == 5: # Cuộn Tesla xoay
		var a1 := t * 3.2
		var p1 := Vector2(cos(a1) * r * 0.78, sin(a1) * r * 0.56)
		var p2 := -p1
		draw_circle(p1, 5.5, col)
		draw_circle(p1, 2.8, core)
		draw_circle(p2, 5.5, cyan)
		draw_circle(p2, 2.8, core)
		_draw_lightning_bolt(p1, p2, step * 13, col, core)
	elif v == 6: # Mạng điện chằng chịt
		var nodes: Array[Vector2] = []
		for i in range(5):
			var ang := float(i) * TAU / 5.0 + sin(t * 2.0 + float(i)) * 0.25
			nodes.append(Vector2(cos(ang) * r * 0.80, sin(ang) * r * 0.72))
		for i in range(5):
			if (step + i) % 2 == 0:
				_draw_lightning_bolt(nodes[i], nodes[(i + 2) % 5], step + i * 23, col, core)
	elif v == 7: # Sóng xung từ
		for i in range(2):
			var ph := fmod(t * 1.45 + float(i) * 0.5, 1.0)
			var rad := r * (0.20 + ph * 0.74)
			var pts := PackedVector2Array()
			for s in range(21):
				var a := TAU * float(s) / 20.0
				var jit := rad + (4.5 if (s + step) % 2 == 0 else -4.5) * (1.0 - ph * 0.4)
				pts.append(Vector2(cos(a) * jit, sin(a) * jit))
			draw_polyline(pts, Color(col.r, col.g, col.b, (1.0 - ph) * 0.9), 2.2)
	else: # 8: Cầu plasma rung
		var rad := r * (0.44 + 0.06 * sin(t * 18.0))
		draw_circle(Vector2.ZERO, rad, Color(col.r, col.g, col.b, 0.22))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, col, 2.2)
		for i in range(6):
			var ang := float((step * 29 + i * 61) % 360) * PI / 180.0
			var p1 := Vector2(cos(ang), sin(ang)) * rad
			var p2 := Vector2(cos(ang + 0.15), sin(ang + 0.15)) * (r * 0.92)
			_draw_lightning_bolt(p1, p2, step + i * 19, cyan, core)


# --- 6. REGEN ---
func _fx_regen(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var bright := Color(0.88, 1.0, 0.92, 0.95)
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
			draw_circle(p, 1.6, Color(bright.r, bright.g, bright.b, a))
	elif v == 3: # Vòng sinh lực nhịp đập
		for i in range(2):
			var phase := fmod(t * 0.8 + float(i) * 0.5, 1.0)
			var rad := r * (0.25 + phase * 0.72)
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, Color(col.r, col.g, col.b, (1.0 - phase) * 0.82), 2.6)
	elif v == 4: # Lá xanh đâm chồi
		for i in range(6):
			var ph := fmod(t * 0.78 + float(i) * 0.19, 1.0)
			var x := sin(float(i) * 2.1 + ph * 3.0) * hw * 0.62
			var y := hh * 0.60 - ph * hh * 1.20
			var a := sin(ph * PI) * 0.92
			_draw_leaf(Vector2(x, y), 7.0, t * 2.2 + float(i), Color(col.r, col.g, col.b, a))
	elif v == 5: # Cột ánh sáng chữa
		var pulse := 0.22 + 0.14 * sin(t * 3.2)
		var pts := PackedVector2Array([
			Vector2(-hw * 0.34, -hh * 0.78), Vector2(hw * 0.34, -hh * 0.78),
			Vector2(hw * 0.52, hh * 0.68), Vector2(-hw * 0.52, hh * 0.68),
		])
		draw_colored_polygon(pts, Color(col.r, col.g, col.b, pulse))
		for i in range(6):
			var ph := fmod(t * 1.15 + float(i) * 0.18, 1.0)
			var x := lerpf(-hw * 0.32, hw * 0.32, float(i) / 5.0)
			var y := hh * 0.58 - ph * hh * 1.18
			draw_circle(Vector2(x, y), 2.6, Color(bright.r, bright.g, bright.b, sin(ph * PI) * 0.95))
	elif v == 6: # Nhịp tim hồi sinh
		var ph := fmod(t * 1.1, 1.0)
		var x_scan := lerpf(-hw * 0.72, hw * 0.72, ph)
		var pts := PackedVector2Array([
			Vector2(-hw * 0.72, 0.0), Vector2(-hw * 0.30, 0.0),
			Vector2(-hw * 0.16, -hh * 0.28), Vector2(-hw * 0.02, hh * 0.24),
			Vector2(hw * 0.12, -hh * 0.14), Vector2(hw * 0.26, 0.0),
			Vector2(hw * 0.72, 0.0),
		])
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.42), 2.0)
		draw_circle(Vector2(x_scan, 0.0), 4.5, bright)
		draw_arc(Vector2(x_scan, 0.0), 8.0, 0.0, TAU, 12, Color(col.r, col.g, col.b, 0.85), 1.8)
	elif v == 7: # Mưa phấn tiên
		for i in range(9):
			var ph := fmod(t * 0.85 + float(i) * 0.14, 1.0)
			var x := sin(float(i) * 2.8) * hw * 0.68 + cos(t * 2.2 + float(i)) * 5.0
			var y := -hh * 0.58 + ph * hh * 1.16
			var tw := sin(ph * PI) * (0.5 + 0.5 * sin(t * 7.0 + float(i)))
			_draw_star4(Vector2(x, y), 5.5 * tw, Color(bright.r, bright.g, bright.b, tw))
			draw_circle(Vector2(x, y), 2.0, Color(col.r, col.g, col.b, tw))
	else: # 8: Hoa sen nở sáng
		var pulse := 0.78 + 0.22 * sin(t * 2.8)
		for i in range(6):
			var ang := t * 0.8 + TAU * float(i) / 6.0
			var p := Vector2(cos(ang), sin(ang)) * (r * 0.48 * pulse)
			_draw_leaf(p, 9.5 * pulse, ang + PI * 0.5, Color(col.r, col.g, col.b, 0.62))
		draw_circle(Vector2.ZERO, 6.0 * pulse, Color(bright.r, bright.g, bright.b, 0.9))


# --- 7. STUN ---
func _fx_stun(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var head := Vector2(0.0, -hh * 0.56)
	var white := Color(1.0, 0.98, 0.85, 0.95)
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
	elif v == 3: # Chớp sao va đập
		for i in range(5):
			var ang := float(i) * TAU / 5.0 + 0.3
			var pulse := 0.35 + 0.65 * absf(sin(t * 5.0 + float(i) * 1.4))
			var p := head + Vector2(cos(ang) * hw * 0.48, sin(ang) * hh * 0.18)
			_draw_star4(p, 7.5 * pulse, Color(col.r, col.g, col.b, pulse))
	elif v == 4: # Chim nhỏ bay vòng
		_draw_ellipse_outline(head, hw * 0.56, hh * 0.15, Color(col.r, col.g, col.b, 0.35), 1.4)
		for i in range(3):
			var ang := t * 3.4 + TAU * float(i) / 3.0
			var p := head + Vector2(cos(ang) * hw * 0.56, sin(ang) * hh * 0.15)
			var flap := sin(t * 14.0 + float(i) * 2.0) * 4.0
			draw_polyline(PackedVector2Array([p + Vector2(-7, -flap), p, p + Vector2(7, -flap)]), col, 2.4)
			draw_circle(p, 2.2, white)
	elif v == 5: # Dấu chấm hỏi xoay
		for i in range(3):
			var ang := t * 2.6 + TAU * float(i) / 3.0
			var p := head + Vector2(cos(ang) * hw * 0.48, sin(ang) * hh * 0.16 + sin(t * 5.0 + float(i)) * 3.0)
			draw_arc(p + Vector2(0, -4), 4.2, PI * 0.9, TAU + 0.6, 10, col, 2.2)
			draw_line(p + Vector2(0, 0), p + Vector2(0, 3.5), col, 2.2)
			draw_circle(p + Vector2(0, 7.0), 1.6, white)
	elif v == 6: # Vòng mắt choáng
		for i in range(3):
			var ph := fmod(t * 1.3 + float(i) / 3.0, 1.0)
			var rx := hw * (0.14 + ph * 0.44)
			var ry := hh * (0.06 + ph * 0.16)
			_draw_ellipse_outline(head, rx, ry, Color(col.r, col.g, col.b, (1.0 - ph) * 0.92), 2.2)
	elif v == 7: # Tia va chạm truyện
		var pulse := 0.75 + 0.25 * sin(t * 9.0)
		var pts := PackedVector2Array()
		for i in range(17):
			var a := t * 1.6 + TAU * float(i) / 16.0
			var rad := (r * 0.42 if i % 2 == 0 else r * 0.20) * pulse
			pts.append(head + Vector2(cos(a) * rad * 1.25, sin(a) * rad * 0.72))
		draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.35))
		draw_polyline(pts, white, 2.0)
	else: # 8: Con lắc choáng váng
		var swing := sin(t * 4.8) * 0.75
		var pivot := head + Vector2(0.0, -10.0)
		var tip := pivot + Vector2(sin(swing) * 26.0, cos(swing) * 22.0)
		draw_arc(pivot, 24.0, PI * 0.25, PI * 0.75, 14, Color(col.r, col.g, col.b, 0.45), 1.6)
		draw_line(pivot, tip, col, 2.2)
		_draw_star4(tip, 7.5, white)


# --- 8. DISARM ---
func _fx_disarm(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.65 + 0.35 * sin(t * 4.2)
	var c := Color(col.r, col.g, col.b, 0.85 * pulse)
	var steel := Color(0.88, 0.92, 0.98, 0.9)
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
	elif v == 3: # Xích khóa ngang
		var y_off := sin(t * 8.0) * 1.8
		draw_line(Vector2(-hw * 0.68, y_off - 6.0), Vector2(hw * 0.68, y_off - 6.0), c, 2.8)
		draw_line(Vector2(-hw * 0.68, y_off + 6.0), Vector2(hw * 0.68, y_off + 6.0), c, 2.8)
		for i in range(-2, 3):
			draw_arc(Vector2(float(i) * 13.0, y_off), 5.0, 0.0, TAU, 10, c, 1.8)
	elif v == 4: # Kiếm gãy rơi
		var ph := fmod(t * 1.1, 1.0)
		var sep := ph * 14.0
		var a := (1.0 - ph * 0.55) * 0.92
		draw_line(Vector2(-16 - sep, 16 + sep * 0.4), Vector2(-2 - sep * 0.4, 2), Color(steel.r, steel.g, steel.b, a), 3.6)
		draw_line(Vector2(-18 - sep, 8 + sep * 0.4), Vector2(-8 - sep, 18 + sep * 0.4), Color(col.r, col.g, col.b, a), 3.0)
		draw_line(Vector2(3 + sep * 0.4, -3 - sep * 0.3), Vector2(18 + sep, -18 - sep * 0.6), Color(steel.r, steel.g, steel.b, a), 3.6)
		_draw_star4(Vector2.ZERO, 6.5 * (1.0 - ph), col)
	elif v == 5: # Đóng dấu cấm
		var slam := 0.88 + 0.12 * absf(sin(t * 4.5))
		_draw_polygon_ring(Vector2.ZERO, r * 0.62 * slam, 8, PI / 8.0, c, 3.2)
		var s := r * 0.30 * slam
		draw_line(Vector2(-s, -s), Vector2(s, s), Color(1, 0.9, 0.75, 0.9 * pulse), 3.0)
		draw_line(Vector2(s, -s), Vector2(-s, s), Color(1, 0.9, 0.75, 0.9 * pulse), 3.0)
	elif v == 6: # Dây trói chéo
		var vib := sin(t * 14.0) * 1.5
		for off: float in [-8.0, 8.0]:
			draw_line(Vector2(-hw * 0.62, -hh * 0.44 + off + vib), Vector2(hw * 0.62, hh * 0.44 + off - vib), c, 2.4)
			draw_line(Vector2(hw * 0.62, -hh * 0.44 + off - vib), Vector2(-hw * 0.62, hh * 0.44 + off + vib), c, 2.4)
	elif v == 7: # Tia phản đòn tắt
		for i in range(2):
			var ph := fmod(t * 1.3 + float(i) * 0.5, 1.0)
			var rad := r * (0.78 - ph * 0.42)
			var a := sin(ph * PI) * 0.92
			draw_arc(Vector2.ZERO, rad, -0.9 + float(i) * PI, 0.9 + float(i) * PI, 14, Color(col.r, col.g, col.b, a), 3.0)
	else: # 8: Khóa kẹp vũ khí
		var rad := r * 0.64
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.5), 2.0)
		var clamp_in := 0.5 + 0.5 * sin(t * 4.0)
		for i in range(4):
			var ang := t * 1.1 + TAU * float(i) / 4.0
			var p1 := Vector2(cos(ang), sin(ang)) * (rad + 6.0)
			var p2 := Vector2(cos(ang), sin(ang)) * (rad - 10.0 - clamp_in * 6.0)
			draw_line(p1, p2, c, 3.4)


# --- 9. SKILL_LOCK ---
func _fx_skill_lock(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.68 + 0.32 * sin(t * 4.8)
	var c := Color(col.r, col.g, col.b, 0.88 * pulse)
	if v == 1: # Vòng khóa năng lượng
		draw_arc(Vector2.ZERO, r * 0.62, 0.0, TAU, 20, c, 2.6)
		_draw_padlock(Vector2.ZERO, 10.0, c)
	elif v == 2: # Xích chéo đỏ
		var dx := hw * 0.65
		var dy := hh * 0.55
		draw_line(Vector2(-dx, -dy), Vector2(dx, dy), c, 2.8)
		draw_line(Vector2(dx, -dy), Vector2(-dx, dy), c, 2.8)
		draw_circle(Vector2.ZERO, 6.5, c)
	elif v == 3: # Lưới phong tỏa
		for i in range(-2, 3):
			var off := float(i) * (r * 0.34)
			draw_line(Vector2(off, -r * 0.65), Vector2(off, r * 0.65), Color(col.r, col.g, col.b, 0.45 * pulse), 1.8)
			draw_line(Vector2(-r * 0.65, off), Vector2(r * 0.65, off), Color(col.r, col.g, col.b, 0.45 * pulse), 1.8)
	elif v == 4: # Ổ khóa rung lắc
		var shake := Vector2(sin(t * 28.0) * 2.4, cos(t * 22.0) * 1.2)
		draw_circle(shake, r * 0.44, Color(col.r, col.g, col.b, 0.18 * pulse))
		_draw_padlock(shake, 14.0, c)
	elif v == 5: # Rào chắn laser
		var scan := sin(t * 3.0) * hh * 0.42
		for i in range(-1, 2):
			var y := float(i) * 18.0 + scan * 0.35
			draw_line(Vector2(-hw * 0.68, y), Vector2(hw * 0.68, y), Color(col.r, col.g, col.b, 0.85), 2.4)
			draw_line(Vector2(-hw * 0.68, y), Vector2(hw * 0.68, y), Color(1.0, 0.85, 0.85, 0.7), 1.0)
	elif v == 6: # Con dấu phong ấn
		_draw_polygon_ring(Vector2.ZERO, r * 0.72, 6, -t * 1.4, c, 2.4)
		_draw_polygon_ring(Vector2.ZERO, r * 0.46, 3, t * 2.0, Color(1.0, 0.76, 0.8, 0.8), 2.0)
	elif v == 7: # Xung nhiễu kỹ năng
		var step := int(floor(t * 12.0))
		for i in range(6):
			var y := lerpf(-hh * 0.52, hh * 0.52, float(i) / 5.0)
			var w := hw * (0.28 + 0.42 * float((step * 17 + i * 31) % 10) / 10.0)
			var x := float(((step * 13 + i * 29) % 19) - 9) * 2.0
			draw_line(Vector2(x - w, y), Vector2(x + w, y), Color(col.r, col.g, col.b, 0.82), 2.6)
	else: # 8: Cùm khóa 4 góc
		var snap := 6.0 * (0.5 + 0.5 * sin(t * 4.5))
		var bx := hw * 0.56 - snap
		var by := hh * 0.52 - snap
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var corner := Vector2(sx * bx, sy * by)
				draw_polyline(PackedVector2Array([
					corner + Vector2(-sx * 14.0, 0.0),
					corner,
					corner + Vector2(0.0, -sy * 14.0),
				]), c, 3.0)


# --- 10. SILENCE ---
func _fx_silence(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var head := Vector2(0.0, -hh * 0.38)
	var slash_c := Color(1.0, 0.4, 0.5, 0.9)
	if v == 1: # Sóng âm đứt đoạn
		for i in range(2):
			var phase := fmod(t * 1.1 + float(i) * 0.5, 1.0)
			var rad := 8.0 + phase * 18.0
			draw_arc(head, rad, -0.7, 0.7, 10, Color(col.r, col.g, col.b, (1.0 - phase) * 0.9), 2.2)
		draw_line(head + Vector2(-12, -10), head + Vector2(14, 10), slash_c, 2.6)
	elif v == 2: # Dấu ... im lặng
		for i in range(3):
			var bob := sin(t * 4.5 + float(i) * 0.9) * 3.5
			draw_circle(head + Vector2(float(i - 1) * 10.0, bob), 3.4, Color(col.r, col.g, col.b, 0.92))
	elif v == 3: # Vòng phong ấn thu hẹp
		var phase := fmod(t * 0.9, 1.0)
		var rad := r * (0.78 - phase * 0.48)
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(col.r, col.g, col.b, sin(phase * PI) * 0.85), 2.4)
	elif v == 4: # Loa bị gạch chéo
		var pulse := 0.75 + 0.25 * sin(t * 4.0)
		var c := Color(col.r, col.g, col.b, 0.9 * pulse)
		var cone := PackedVector2Array([
			head + Vector2(-10, -4), head + Vector2(-3, -4),
			head + Vector2(6, -11), head + Vector2(6, 11),
			head + Vector2(-3, 4), head + Vector2(-10, 4),
		])
		draw_colored_polygon(cone, Color(c.r, c.g, c.b, 0.45))
		draw_polyline(cone, c, 2.0)
		draw_line(head + Vector2(-14, -12), head + Vector2(14, 12), slash_c, 3.0)
	elif v == 5: # Băng dán chữ X
		var pulse := 0.82 + 0.18 * sin(t * 4.5)
		var s := 13.0 * pulse
		draw_line(head + Vector2(-s, -s * 0.65), head + Vector2(s, s * 0.65), Color(col.r, col.g, col.b, 0.88), 5.5)
		draw_line(head + Vector2(s, -s * 0.65), head + Vector2(-s, s * 0.65), Color(col.r, col.g, col.b, 0.88), 5.5)
		draw_line(head + Vector2(-s, -s * 0.65), head + Vector2(s, s * 0.65), Color(0.95, 0.90, 1.0, 0.85), 1.6)
		draw_line(head + Vector2(s, -s * 0.65), head + Vector2(-s, s * 0.65), Color(0.95, 0.90, 1.0, 0.85), 1.6)
	elif v == 6: # Sóng âm tắt dần
		var ph := fmod(t * 1.05, 1.0)
		var damp := maxf(0.12, 1.0 - ph)
		for i in range(5):
			var x := float(i - 2) * 8.0
			var bh := (6.0 + 12.0 * absf(sin(t * 5.0 + float(i) * 1.1))) * damp
			draw_line(head + Vector2(x, bh * 0.5), head + Vector2(x, -bh * 0.5), Color(col.r, col.g, col.b, 0.9), 3.0)
	elif v == 7: # Bóng thoại trống
		var bob := sin(t * 3.0) * 3.0
		var bc := head + Vector2(0.0, bob)
		_draw_ellipse_filled(bc, 19.0, 12.0, Color(col.r, col.g, col.b, 0.25))
		_draw_ellipse_outline(bc, 19.0, 12.0, Color(col.r, col.g, col.b, 0.9), 2.0)
		draw_line(bc + Vector2(-6, -5), bc + Vector2(6, 5), slash_c, 2.4)
		draw_line(bc + Vector2(6, -5), bc + Vector2(-6, 5), slash_c, 2.4)
	else: # 8: Sương tím tĩnh lặng
		for i in range(6):
			var ph := fmod(t * 0.85 + float(i) / 6.0, 1.0)
			var ang := float(i) * TAU / 6.0 + t * 0.9
			var rad := r * (0.82 - ph * 0.56)
			var p := Vector2(cos(ang) * rad, sin(ang) * rad)
			draw_circle(p, 4.0 * (1.0 - ph * 0.4), Color(col.r, col.g, col.b, sin(ph * PI) * 0.85))


# --- 11. ROOT ---
func _fx_root(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var base_y := hh * 0.60
	var leaf := Color(0.45, 0.82, 0.32, 0.85)
	var bark := Color(0.46, 0.30, 0.16, 0.9)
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
	elif v == 3: # Vòng gai giữ chặt
		_draw_ellipse_outline(Vector2(0, base_y - 4.0), hw * 0.62, hh * 0.16, col, 3.0)
		for i in range(8):
			var ang := t * 0.9 + TAU * float(i) / 8.0
			var p := Vector2(cos(ang) * hw * 0.62, base_y - 4.0 + sin(ang) * hh * 0.16)
			draw_circle(p, 2.8, leaf)
	elif v == 4: # Cọc gỗ kẹp chân
		var clamp_x := 4.0 * sin(t * 3.6)
		for side: float in [-1.0, 1.0]:
			var sx := side * (hw * 0.48 - clamp_x)
			var stake := PackedVector2Array([
				Vector2(sx - 6.0, base_y + 6.0),
				Vector2(sx - side * 4.0, base_y - 26.0),
				Vector2(sx + 6.0, base_y + 6.0),
			])
			draw_colored_polygon(stake, bark)
			draw_polyline(PackedVector2Array([stake[0], stake[1], stake[2]]), col, 2.0)
	elif v == 5: # Lưới rễ đan chéo
		var pulse := 0.8 + 0.2 * sin(t * 2.8)
		for i in range(4):
			var x1 := lerpf(-hw * 0.58, hw * 0.28, float(i) / 3.0)
			var x2 := x1 + hw * 0.34
			draw_line(Vector2(x1, base_y + 2.0), Vector2(x2, base_y - 28.0 * pulse), col, 2.6)
			draw_line(Vector2(x2, base_y + 2.0), Vector2(x1, base_y - 28.0 * pulse), bark, 2.4)
	elif v == 6: # Tua gai cuốn lên
		for side: float in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for s in range(12):
				var frac := float(s) / 11.0
				var y := base_y - frac * hh * 0.92
				var x := side * (hw * 0.44 - frac * 10.0) + sin(frac * TAU * 1.5 + t * 2.8) * 6.0 * side
				pts.append(Vector2(x, y))
			draw_polyline(pts, leaf, 2.6)
			_draw_leaf(pts[pts.size() - 1], 5.5, side * 0.6, leaf)
	elif v == 7: # Khối đá khóa đất
		var pulse := 0.88 + 0.12 * sin(t * 3.2)
		for i in range(3):
			var x := float(i - 1) * hw * 0.40
			var bh := (12.0 + (4.0 if i == 1 else 0.0)) * pulse
			var blk := PackedVector2Array([
				Vector2(x - 12.0, base_y + 4.0), Vector2(x - 8.0, base_y - bh),
				Vector2(x + 8.0, base_y - bh), Vector2(x + 12.0, base_y + 4.0),
			])
			draw_colored_polygon(blk, Color(col.r, col.g, col.b, 0.78))
			draw_polyline(blk, Color(0.88, 0.78, 0.62, 0.7), 1.6)
	else: # 8: Mầm cây bám chặt
		for i in range(5):
			var ph := fmod(t * 0.8 + float(i) * 0.2, 1.0)
			var grow := sin(ph * PI)
			var x := lerpf(-hw * 0.56, hw * 0.56, float(i) / 4.0)
			var tip := Vector2(x, base_y - 6.0 - grow * 24.0)
			draw_line(Vector2(x, base_y + 2.0), tip, col, 2.6)
			_draw_leaf(tip + Vector2(-4, -2), 5.0 * grow, -0.7, leaf)
			_draw_leaf(tip + Vector2(4, -2), 5.0 * grow, 0.7, leaf)


# --- 12. ANTI_HEAL ---
func _fx_anti_heal(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var dark := Color(0.45, 0.08, 0.20, 0.85)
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
	elif v == 3: # Khói huyết hút ngược xuống
		for i in range(6):
			var phase := fmod(t * 1.15 + float(i) * 0.17, 1.0)
			var ang := float(i) * 1.1 + t * 1.5
			var rad := r * (0.72 - phase * 0.5)
			var p := Vector2(cos(ang) * rad, -hh * 0.2 + phase * hh * 0.72)
			draw_circle(p, 4.5 * (1.0 - phase * 0.4), Color(col.r, col.g, col.b, sin(phase * PI) * 0.75))
	elif v == 4: # Tim bị xích khóa
		var pulse := 0.88 + 0.12 * sin(t * 5.0)
		_draw_heart(Vector2.ZERO, 14.0 * pulse, Color(col.r, col.g, col.b, 0.78))
		draw_line(Vector2(-18, -10), Vector2(18, 12), dark, 3.0)
		draw_line(Vector2(18, -10), Vector2(-18, 12), dark, 3.0)
	elif v == 5: # Giọt máu khô rơi
		for i in range(6):
			var ph := fmod(t * 1.2 + float(i) * 0.18, 1.0)
			var x := lerpf(-hw * 0.55, hw * 0.55, float(i) / 5.0)
			var y := -hh * 0.52 + ph * hh * 1.08
			_draw_droplet(Vector2(x, y), 5.0 * (1.0 - ph * 0.35), Color(col.r, col.g, col.b, sin(ph * PI) * 0.92))
	elif v == 6: # Vòng nguyền rủa đỏ
		draw_arc(Vector2.ZERO, r * 0.76, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.82), 2.4)
		for i in range(8):
			var ang := -t * 1.5 + TAU * float(i) / 8.0
			var p1 := Vector2(cos(ang), sin(ang)) * (r * 0.76)
			var p2 := Vector2(cos(ang), sin(ang)) * (r * 0.52)
			draw_line(p1, p2, dark, 2.6)
	elif v == 7: # Tia hút sinh lực
		for i in range(3):
			var pts := PackedVector2Array()
			for s in range(12):
				var frac := float(s) / 11.0
				var ang := t * 2.8 + float(i) * TAU / 3.0 + frac * PI
				var rad := r * (0.76 - frac * 0.56)
				pts.append(Vector2(cos(ang) * rad, lerpf(-hh * 0.42, hh * 0.52, frac)))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.78), 2.4)
	else: # 8: Dấu cấm hồi phục
		var pulse := 0.75 + 0.25 * sin(t * 4.2)
		_draw_plus(Vector2.ZERO, 10.0, Color(0.4, 0.95, 0.6, 0.5 * pulse), 3.0)
		draw_arc(Vector2.ZERO, r * 0.54, 0.0, TAU, 22, Color(col.r, col.g, col.b, 0.92 * pulse), 2.8)
		var d := r * 0.38
		draw_line(Vector2(-d, -d), Vector2(d, d), Color(col.r, col.g, col.b, 0.95 * pulse), 3.0)


# --- 13. VULNERABLE ---
func _fx_vulnerable(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.85 + 0.15 * sin(t * 5.0)
	var c := Color(col.r, col.g, col.b, 0.88)
	var hi := Color(1.0, 0.88, 0.65, 0.92)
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
	elif v == 3: # Mũi tên chỉ xuống
		for i in range(3):
			var phase := fmod(t * 1.4 + float(i) * 0.33, 1.0)
			var x := float(i - 1) * 16.0
			var y := -hh * 0.55 + phase * 18.0
			var a := sin(phase * PI) * 0.92
			draw_polyline(PackedVector2Array([Vector2(x - 5, y - 5), Vector2(x, y + 2), Vector2(x + 5, y - 5)]), Color(col.r, col.g, col.b, a), 2.4)
	elif v == 4: # Khiên vỡ mảnh
		var ph := fmod(t * 1.05, 1.0)
		var sep := ph * 12.0
		var a := (1.0 - ph * 0.5) * 0.9
		var left_sh := PackedVector2Array([Vector2(-14 - sep, -12), Vector2(-2 - sep * 0.4, -14), Vector2(-4 - sep * 0.4, 14), Vector2(-14 - sep, 2)])
		var right_sh := PackedVector2Array([Vector2(2 + sep * 0.4, -14), Vector2(14 + sep, -12), Vector2(14 + sep, 2), Vector2(4 + sep * 0.4, 14)])
		draw_colored_polygon(left_sh, Color(col.r, col.g, col.b, a * 0.55))
		draw_colored_polygon(right_sh, Color(col.r, col.g, col.b, a * 0.55))
		draw_polyline(left_sh, Color(hi.r, hi.g, hi.b, a), 1.8)
		draw_polyline(right_sh, Color(hi.r, hi.g, hi.b, a), 1.8)
	elif v == 5: # Dấu chấm than đỏ
		for i in range(3):
			var x := float(i - 1) * 18.0
			var bob := sin(t * 6.0 + float(i) * 1.2) * 3.5
			var base := Vector2(x, -hh * 0.44 + bob)
			draw_line(base + Vector2(0, -10), base + Vector2(0, 1), c, 3.2)
			draw_circle(base + Vector2(0, 6.5), 2.2, hi)
	elif v == 6: # Khung ngắm xoay
		var rad := r * 0.68 * pulse
		for i in range(4):
			var a0 := t * 1.6 + float(i) * PI * 0.5
			draw_arc(Vector2.ZERO, rad, a0 - 0.32, a0 + 0.32, 8, c, 2.8)
		draw_circle(Vector2.ZERO, 3.5, hi)
	elif v == 7: # Sóng yếu điểm
		for i in range(2):
			var ph := fmod(t * 1.25 + float(i) * 0.5, 1.0)
			var rad := r * (0.86 - ph * 0.62)
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 22, Color(col.r, col.g, col.b, sin(ph * PI) * 0.9), 2.6)
	else: # 8: Vết chém chí mạng
		var ph := fmod(t * 1.5, 1.0)
		var a := sin(ph * PI)
		var s := r * 0.56
		draw_line(Vector2(-s, -s * 0.7), Vector2(s, s * 0.7), Color(col.r, col.g, col.b, a), 4.0)
		draw_line(Vector2(-s, -s * 0.7), Vector2(s, s * 0.7), Color(hi.r, hi.g, hi.b, a), 1.6)
		draw_line(Vector2(s * 0.8, -s * 0.8), Vector2(-s * 0.8, s * 0.8), Color(col.r, col.g, col.b, a * 0.85), 3.4)


# --- 14. FORTIFY ---
func _fx_fortify(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pulse := 0.72 + 0.28 * sin(t * 3.0)
	var shine := Color(0.86, 0.96, 1.0, 0.92)
	if v == 1: # Khiên lục giác
		_draw_polygon_ring(Vector2.ZERO, r * 0.84, 6, PI / 6.0, Color(col.r, col.g, col.b, 0.78 * pulse), 2.6)
	elif v == 2: # Vòng giáp xoay
		for i in range(3):
			var a0 := t * 1.8 + TAU * float(i) / 3.0
			draw_arc(Vector2.ZERO, r * 0.80, a0, a0 + 1.1, 10, Color(col.r, col.g, col.b, 0.88), 3.4)
	elif v == 3: # Sóng bảo vệ quét dọc
		var phase := fmod(t * 1.0, 1.0)
		var y := lerpf(hh * 0.62, -hh * 0.62, phase)
		draw_line(Vector2(-hw * 0.64, y), Vector2(hw * 0.64, y), Color(col.r, col.g, col.b, sin(phase * PI) * 0.9), 3.0)
		draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.28), 1.6)
	elif v == 4: # Tường thành xoay
		var rad := r * 0.78
		for i in range(6):
			var ang := t * 1.2 + TAU * float(i) / 6.0
			draw_arc(Vector2.ZERO, rad, ang, ang + 0.55, 6, Color(col.r, col.g, col.b, 0.88), 5.0)
		draw_arc(Vector2.ZERO, rad - 7.0, 0.0, TAU, 24, Color(shine.r, shine.g, shine.b, 0.45), 1.5)
	elif v == 5: # Lưới tổ ong giáp
		var cell_r := r * 0.26
		var offsets := [
			Vector2.ZERO,
			Vector2(cell_r * 1.55, -cell_r * 0.9), Vector2(-cell_r * 1.55, -cell_r * 0.9),
			Vector2(cell_r * 1.55, cell_r * 0.9), Vector2(-cell_r * 1.55, cell_r * 0.9),
		]
		for i in range(offsets.size()):
			var a := 0.35 + 0.5 * absf(sin(t * 2.8 + float(i) * 0.9))
			_draw_polygon_ring(offsets[i], cell_r, 6, 0.0, Color(col.r, col.g, col.b, a), 1.8)
	elif v == 6: # 4 Tấm khiên bay
		for i in range(4):
			var ang := t * 1.5 + TAU * float(i) / 4.0
			var p := Vector2(cos(ang) * r * 0.78, sin(ang) * r * 0.66)
			_draw_shield(p, 8.5, Color(col.r, col.g, col.b, 0.78), shine)
	elif v == 7: # Hào quang thép sáng
		_draw_shield(Vector2.ZERO, r * 0.54, Color(col.r, col.g, col.b, 0.22), Color(col.r, col.g, col.b, 0.86))
		var ph := fmod(t * 0.95, 1.0)
		var gx := lerpf(-r * 0.42, r * 0.42, ph)
		draw_line(Vector2(gx - 8.0, r * 0.36), Vector2(gx + 10.0, -r * 0.36), Color(1, 1, 1, sin(ph * PI) * 0.85), 3.0)
	else: # 8: Trụ giáp kiên cường
		var sway := sin(t * 3.0) * 3.0
		for side: float in [-1.0, 1.0]:
			var x := side * (hw * 0.62 - sway)
			draw_line(Vector2(x, -hh * 0.48), Vector2(x, hh * 0.48), Color(col.r, col.g, col.b, 0.88), 4.4)
			draw_line(Vector2(x - side * 5.0, -hh * 0.36), Vector2(x - side * 5.0, hh * 0.36), Color(shine.r, shine.g, shine.b, 0.65), 1.8)


# --- 15. DAMAGE_IMMUNE ---
func _fx_damage_immune(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var white := Color(1.0, 1.0, 1.0, 0.88)
	if v == 1: # Cầu pha lê
		draw_circle(Vector2.ZERO, r * 0.84, Color(col.r, col.g, col.b, 0.16))
		draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.88), 2.8)
		draw_arc(Vector2.ZERO, r * 0.72, -2.4 + sin(t * 2.0) * 0.2, -1.5 + sin(t * 2.0) * 0.2, 8, Color(1, 1, 1, 0.75), 2.2)
	elif v == 2: # Vòng hào quang đôi
		_draw_ellipse_outline(Vector2.ZERO, r * 0.90, r * 0.42, Color(col.r, col.g, col.b, 0.82), 2.2, t * 2.2)
		_draw_ellipse_outline(Vector2.ZERO, r * 0.90, r * 0.42, Color(1, 1, 1, 0.72), 2.0, -t * 2.2 + PI * 0.5)
	elif v == 3: # Khiên kim cương 4 góc
		for i in range(4):
			var ang := t * 1.6 + TAU * float(i) / 4.0
			var p := Vector2(cos(ang) * r * 0.82, sin(ang) * r * 0.82)
			_draw_star4(p, 7.5, Color(col.r, col.g, col.b, 0.92))
	elif v == 4: # Lồng ánh sáng 3D
		for i in range(3):
			var rot := float(i) * PI / 3.0 + t * 0.9
			var squash := 0.32 + 0.48 * absf(sin(t * 1.7 + float(i) * 1.05))
			_draw_ellipse_outline(Vector2.ZERO, r * 0.86, r * squash, Color(col.r, col.g, col.b, 0.72), 2.0, rot)
	elif v == 5: # Màn kính phản quang
		draw_circle(Vector2.ZERO, r * 0.82, Color(col.r, col.g, col.b, 0.14))
		draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 28, white, 2.2)
		var ph := fmod(t * 0.85, 1.0)
		var off := lerpf(-r * 0.55, r * 0.55, ph)
		draw_line(Vector2(off - 14.0, r * 0.55), Vector2(off + 14.0, -r * 0.55), Color(1, 1, 1, sin(ph * PI) * 0.75), 4.0)
	elif v == 6: # Vương miện bất tử
		var head := Vector2(0.0, -hh * 0.56 + sin(t * 3.0) * 3.0)
		_draw_ellipse_outline(head, hw * 0.46, hh * 0.12, Color(col.r, col.g, col.b, 0.92), 2.8)
		_draw_ellipse_outline(head, hw * 0.34, hh * 0.08, white, 1.5)
		for i in range(5):
			var x := lerpf(-hw * 0.42, hw * 0.42, float(i) / 4.0)
			draw_line(Vector2(x, head.y), Vector2(x, head.y - 12.0 - 4.0 * sin(t * 5.0 + float(i))), Color(col.r, col.g, col.b, 0.65), 1.8)
	elif v == 7: # Bát giác bất diệt
		_draw_polygon_ring(Vector2.ZERO, r * 0.86, 8, t * 0.9, Color(col.r, col.g, col.b, 0.82), 2.2)
		_draw_polygon_ring(Vector2.ZERO, r * 0.68, 8, -t * 1.2, white, 1.6)
	else: # 8: Mái vòm bật đòn
		for i in range(2):
			var ph := fmod(t * 1.1 + float(i) * 0.5, 1.0)
			var rad := r * (0.48 + ph * 0.44)
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 26, Color(col.r, col.g, col.b, (1.0 - ph) * 0.88), 2.6)
		draw_arc(Vector2.ZERO, r * 0.76, 0.0, TAU, 26, Color(1, 1, 1, 0.55), 1.6)


# --- 16. SPELL_IMMUNE ---
func _fx_spell_immune(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pale := Color(0.95, 0.88, 1.0, 0.92)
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
	elif v == 3: # Màn sao phép
		for i in range(5):
			var ang := -t * 2.0 + TAU * float(i) / 5.0
			var p := Vector2(cos(ang) * r * 0.82, sin(ang) * r * 0.82)
			_draw_star4(p, 6.5, pale)
	elif v == 4: # Gương ma thuật xoay
		for i in range(4):
			var ang := t * 1.4 + TAU * float(i) / 4.0
			var p := Vector2(cos(ang) * r * 0.78, sin(ang) * r * 0.78)
			var tan_v := Vector2(-sin(ang), cos(ang)) * 10.0
			draw_line(p - tan_v, p + tan_v, Color(col.r, col.g, col.b, 0.9), 4.0)
			draw_line(p - tan_v * 0.7, p + tan_v * 0.7, pale, 1.6)
	elif v == 5: # Ngôi sao 6 cánh
		_draw_polygon_ring(Vector2.ZERO, r * 0.82, 3, t * 1.0, Color(col.r, col.g, col.b, 0.82), 2.2)
		_draw_polygon_ring(Vector2.ZERO, r * 0.82, 3, t * 1.0 + PI, pale, 2.0)
	elif v == 6: # Xoáy triệt tiêu phép
		for i in range(3):
			var a0 := t * 2.4 + TAU * float(i) / 3.0
			draw_arc(Vector2.ZERO, r * 0.82, a0, a0 + 1.2, 12, Color(col.r, col.g, col.b, 0.85), 2.6)
			draw_arc(Vector2.ZERO, r * 0.56, -a0, -a0 + 1.0, 10, pale, 2.0)
	elif v == 7: # Kết giới chữ rune
		draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.45), 1.8)
		for i in range(6):
			var ang := t * 1.1 + TAU * float(i) / 6.0
			var p := Vector2(cos(ang), sin(ang)) * (r * 0.82)
			_draw_diamond(p, 5.5, 3.5, ang, Color(col.r, col.g, col.b, 0.75), pale)
	else: # 8: Kén năng lượng tím
		var pulse := 0.88 + 0.12 * sin(t * 3.4)
		_draw_ellipse_filled(Vector2.ZERO, hw * 0.66 * pulse, hh * 0.72 * pulse, Color(col.r, col.g, col.b, 0.18))
		_draw_ellipse_outline(Vector2.ZERO, hw * 0.66 * pulse, hh * 0.72 * pulse, Color(col.r, col.g, col.b, 0.85), 2.4)
		_draw_ellipse_outline(Vector2.ZERO, hw * 0.50 * pulse, hh * 0.56 * pulse, pale, 1.4)


# --- 17. LAND_SEAL ---
func _fx_land_seal(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var pale := Color(0.95, 0.82, 1.0, 0.92)
	if v == 1: # Vòng ma pháp phong ấn
		draw_arc(Vector2.ZERO, r * 0.86, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.85), 2.6)
		_draw_star_polygon(Vector2.ZERO, r * 0.82, 5, t * 0.7, Color(col.r, col.g, col.b, 0.78), 2.0)
	elif v == 2: # Xích khóa 4 góc
		var pulse := 0.72 + 0.28 * sin(t * 3.5)
		var c := Color(col.r, col.g, col.b, 0.88 * pulse)
		draw_line(Vector2(-hw * 0.78, -hh * 0.72), Vector2(hw * 0.78, hh * 0.72), c, 3.0)
		draw_line(Vector2(hw * 0.78, -hh * 0.72), Vector2(-hw * 0.78, hh * 0.72), c, 3.0)
		draw_circle(Vector2.ZERO, 9.0, c)
	elif v == 3: # 4 Trụ phong ấn
		var corners := [
			Vector2(-hw * 0.72, -hh * 0.62), Vector2(hw * 0.72, -hh * 0.62),
			Vector2(hw * 0.72, hh * 0.62), Vector2(-hw * 0.72, hh * 0.62),
		]
		var pulse := 0.6 + 0.4 * sin(t * 4.0)
		for p in corners:
			draw_line(p + Vector2(0, 8), p + Vector2(0, -14), Color(col.r, col.g, col.b, 0.9 * pulse), 3.2)
			draw_circle(p + Vector2(0, -14), 3.6, Color(pale.r, pale.g, pale.b, pulse))
	elif v == 4: # Lá bùa phong ấn
		var bob := sin(t * 3.0) * 4.0
		var tilt := sin(t * 2.2) * 3.0
		var pts := PackedVector2Array([
			Vector2(-11 + tilt, -18 + bob), Vector2(11 + tilt, -18 + bob),
			Vector2(11 - tilt, 18 + bob), Vector2(-11 - tilt, 18 + bob),
		])
		draw_colored_polygon(pts, Color(0.98, 0.92, 0.72, 0.88))
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, col, 2.2)
		draw_line(Vector2(0, -11 + bob), Vector2(0, 11 + bob), col, 2.2)
		draw_line(Vector2(-6, -3 + bob), Vector2(6, -3 + bob), col, 2.0)
	elif v == 5: # Khóa bát giác cổ
		_draw_polygon_ring(Vector2.ZERO, r * 0.84, 8, t * 0.8, Color(col.r, col.g, col.b, 0.85), 2.4)
		_draw_polygon_ring(Vector2.ZERO, r * 0.56, 8, -t * 1.1, pale, 1.8)
		_draw_padlock(Vector2.ZERO, 9.0, Color(col.r, col.g, col.b, 0.9))
	elif v == 6: # Lưới kết giới vuông
		var pulse := 0.65 + 0.35 * sin(t * 3.6)
		var rect := Rect2(Vector2(-hw * 0.74, -hh * 0.66), Vector2(hw * 1.48, hh * 1.32))
		draw_rect(rect, Color(col.r, col.g, col.b, 0.14 * pulse), true)
		draw_rect(rect, Color(col.r, col.g, col.b, 0.86 * pulse), false, 2.6)
		for i in range(-1, 2):
			var x := float(i) * hw * 0.36
			draw_line(Vector2(x, -hh * 0.66), Vector2(x, hh * 0.66), Color(pale.r, pale.g, pale.b, 0.42 * pulse), 1.6)
	elif v == 7: # Xoáy hút phong ấn
		for arm in range(3):
			var pts := PackedVector2Array()
			for s in range(16):
				var frac := float(s) / 15.0
				var ang := -t * 2.5 + float(arm) * TAU / 3.0 + frac * PI * 1.4
				var rad := r * (0.86 - frac * 0.68)
				pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * 0.8))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.82), 2.2)
		draw_circle(Vector2.ZERO, 5.5, pale)
	else: # 8: Song sắt phong tỏa
		var pulse := 0.75 + 0.25 * sin(t * 4.0)
		for i in range(5):
			var x := lerpf(-hw * 0.66, hw * 0.66, float(i) / 4.0)
			draw_line(Vector2(x, -hh * 0.68), Vector2(x, hh * 0.68), Color(col.r, col.g, col.b, 0.82 * pulse), 3.0)
		draw_line(Vector2(-hw * 0.72, -hh * 0.32), Vector2(hw * 0.72, -hh * 0.32), pale, 2.2)
		draw_line(Vector2(-hw * 0.72, hh * 0.32), Vector2(hw * 0.72, hh * 0.32), pale, 2.2)


# --- 18. LAND_HAZARD ---
func _fx_land_hazard(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var glow := Color(0.86, 1.0, 0.42, 0.9)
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
	elif v == 3: # Gai độc nhô lên
		var pulse := 0.7 + 0.3 * sin(t * 4.0)
		for i in range(5):
			var x := lerpf(-hw * 0.62, hw * 0.62, float(i) / 4.0)
			var y := hh * 0.45 + (8.0 if i % 2 == 0 else -8.0)
			var pts := PackedVector2Array([Vector2(x - 5, y + 6), Vector2(x, y - 12.0 * pulse), Vector2(x + 5, y + 6)])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.75))
	elif v == 4: # Vết nứt độc sáng
		var pulse := 0.55 + 0.45 * sin(t * 3.8)
		var cr1 := PackedVector2Array([Vector2(-hw * 0.65, -hh * 0.22), Vector2(-hw * 0.18, 0.0), Vector2(hw * 0.22, -hh * 0.14), Vector2(hw * 0.64, hh * 0.18)])
		var cr2 := PackedVector2Array([Vector2(-hw * 0.18, 0.0), Vector2(-hw * 0.36, hh * 0.42)])
		draw_polyline(cr1, Color(col.r, col.g, col.b, 0.85 * pulse), 4.2)
		draw_polyline(cr1, Color(glow.r, glow.g, glow.b, 0.95 * pulse), 1.6)
		draw_polyline(cr2, Color(col.r, col.g, col.b, 0.8 * pulse), 3.4)
		draw_polyline(cr2, Color(glow.r, glow.g, glow.b, 0.9 * pulse), 1.4)
	elif v == 5: # Mưa axit ăn mòn
		for i in range(6):
			var ph := fmod(t * 1.45 + float(i) * 0.19, 1.0)
			var x := lerpf(-hw * 0.60, hw * 0.60, float(i) / 5.0)
			var y := lerpf(-hh * 0.62, hh * 0.46, ph)
			if ph < 0.8:
				_draw_droplet(Vector2(x, y), 4.8, Color(col.r, col.g, col.b, sin(ph * PI) * 0.9))
			else:
				var sp := (ph - 0.8) / 0.2
				_draw_ellipse_outline(Vector2(x, hh * 0.46), 4.0 + sp * 11.0, 2.0 + sp * 4.5, Color(glow.r, glow.g, glow.b, 1.0 - sp), 1.8)
	elif v == 6: # Bẫy chông bật lên
		var positions := [
			Vector2(-hw * 0.45, -hh * 0.18), Vector2(hw * 0.45, -hh * 0.18),
			Vector2(0.0, hh * 0.08),
			Vector2(-hw * 0.45, hh * 0.38), Vector2(hw * 0.45, hh * 0.38),
		]
		for i in range(positions.size()):
			var p: Vector2 = positions[i]
			var pop := maxf(0.0, sin(t * 4.2 + float(i) * 1.1))
			_draw_ellipse_filled(p, 8.0, 3.5, Color(0.12, 0.18, 0.10, 0.65))
			if pop > 0.05:
				var sp := PackedVector2Array([p + Vector2(-4.5, 0), p + Vector2(0, -16.0 * pop), p + Vector2(4.5, 0)])
				draw_colored_polygon(sp, Color(col.r, col.g, col.b, 0.88))
				draw_polyline(sp, glow, 1.4)
	elif v == 7: # Xoáy bùn lầy
		for arm in range(3):
			var pts := PackedVector2Array()
			for s in range(16):
				var frac := float(s) / 15.0
				var ang := t * 2.2 + float(arm) * TAU / 3.0 + frac * PI * 1.5
				var rad := r * (0.14 + frac * 0.72)
				pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * 0.56))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.74), 3.0)
	else: # 8: Nấm độc phát tán
		var spots := [Vector2(-hw * 0.42, hh * 0.24), Vector2(0.0, hh * 0.06), Vector2(hw * 0.42, hh * 0.28)]
		for i in range(spots.size()):
			var p: Vector2 = spots[i]
			draw_rect(Rect2(p + Vector2(-3.0, 0.0), Vector2(6.0, 10.0)), Color(0.82, 0.86, 0.72, 0.85))
			draw_arc(p, 9.5, PI, TAU, 12, col, 6.0)
			var ph := fmod(t * 0.95 + float(i) * 0.33, 1.0)
			draw_circle(p + Vector2(sin(t * 3.0 + float(i)) * 5.0, -8.0 - ph * 26.0), 2.5, Color(glow.r, glow.g, glow.b, sin(ph * PI)))


# --- 19. LAND_BLESSING ---
func _fx_land_blessing(v: int, t: float, hw: float, hh: float, r: float, col: Color) -> void:
	var cream := Color(1.0, 0.98, 0.78, 0.92)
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
		_draw_ellipse_outline(Vector2.ZERO, hw * 0.54, hh * 0.40, Color(cream.r, cream.g, cream.b, 0.65), 1.8)
	elif v == 3: # Sao phước lành bay lên
		for i in range(7):
			var phase := fmod(t * 0.85 + float(i) * 0.16, 1.0)
			var x := sin(float(i) * 2.6) * hw * 0.65
			var y := hh * 0.65 - phase * hh * 1.28
			_draw_star4(Vector2(x, y), 6.0 * sin(phase * PI), Color(col.r, col.g, col.b, sin(phase * PI) * 0.95))
	elif v == 4: # Mưa ánh sáng vàng
		for i in range(8):
			var ph := fmod(t * 1.15 + float(i) * 0.15, 1.0)
			var x := lerpf(-hw * 0.64, hw * 0.64, float(i) / 7.0)
			var y := lerpf(-hh * 0.68, hh * 0.58, ph)
			var a := sin(ph * PI) * 0.9
			draw_line(Vector2(x, y - 10.0), Vector2(x, y + 2.0), Color(col.r, col.g, col.b, a * 0.7), 2.0)
			_draw_star4(Vector2(x, y + 2.0), 4.2 * a, Color(cream.r, cream.g, cream.b, a))
	elif v == 5: # Cánh hoa thần bay
		for i in range(7):
			var ph := fmod(t * 0.75 + float(i) * 0.17, 1.0)
			var ang := t * 1.5 + float(i) * 1.1
			var x := cos(ang) * hw * 0.56
			var y := hh * 0.58 - ph * hh * 1.16
			_draw_leaf(Vector2(x, y), 6.5, ang, Color(col.r, col.g, col.b, sin(ph * PI) * 0.88))
	elif v == 6: # Vòng thánh ca xoay
		draw_arc(Vector2.ZERO, r * 0.66, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.76), 2.2)
		for i in range(12):
			var ang := t * 0.9 + TAU * float(i) / 12.0
			var len_r := r * (0.90 if i % 2 == 0 else 0.78)
			draw_line(Vector2(cos(ang), sin(ang)) * (r * 0.66), Vector2(cos(ang), sin(ang)) * len_r, cream, 2.0)
	elif v == 7: # Suối nguồn sinh khí
		for i in range(3):
			var ph := fmod(t * 0.78 + float(i) / 3.0, 1.0)
			var rx := hw * (0.18 + ph * 0.66)
			var ry := hh * (0.14 + ph * 0.50)
			_draw_ellipse_outline(Vector2.ZERO, rx, ry, Color(col.r, col.g, col.b, (1.0 - ph) * 0.88), 2.4)
	else: # 8: Đôi cánh thiên thần
		var flap := sin(t * 3.4) * 0.22
		for side: float in [-1.0, 1.0]:
			for f in range(3):
				var spread := (0.25 + float(f) * 0.22) + flap
				var p0 := Vector2(side * 6.0, 6.0 - float(f) * 4.0)
				var p1 := p0 + Vector2(side * r * (0.58 - float(f) * 0.10), -sin(spread) * r * 0.52)
				var p2 := p1 + Vector2(side * 8.0, 8.0)
				draw_polyline(PackedVector2Array([p0, p1, p2]), Color(col.r, col.g, col.b, 0.86 - float(f) * 0.14), 3.0 - float(f) * 0.5)
				draw_polyline(PackedVector2Array([p0, p1]), cream, 1.2)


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


func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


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


func _draw_diamond(center: Vector2, rx: float, ry: float, rot: float, fill: Color, outline: Color) -> void:
	var cr := cos(rot)
	var sr := sin(rot)
	var local := [Vector2(0, -rx), Vector2(ry, 0), Vector2(0, rx), Vector2(-ry, 0)]
	var pts := PackedVector2Array()
	for p in local:
		pts.append(center + Vector2(p.x * cr - p.y * sr, p.x * sr + p.y * cr))
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, outline, 1.4)


func _draw_leaf(center: Vector2, sz: float, rot: float, col: Color) -> void:
	if sz <= 0.5:
		return
	var cr := cos(rot)
	var sr := sin(rot)
	var local := [Vector2(0, -sz), Vector2(sz * 0.52, 0), Vector2(0, sz), Vector2(-sz * 0.52, 0)]
	var pts := PackedVector2Array()
	for p in local:
		pts.append(center + Vector2(p.x * cr - p.y * sr, p.x * sr + p.y * cr))
	draw_colored_polygon(pts, col)


func _draw_heart(center: Vector2, sz: float, col: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -sz * 0.35),
		center + Vector2(sz * 0.55, -sz * 0.85),
		center + Vector2(sz, -sz * 0.25),
		center + Vector2(0.0, sz * 0.95),
		center + Vector2(-sz, -sz * 0.25),
		center + Vector2(-sz * 0.55, -sz * 0.85),
	])
	draw_colored_polygon(pts, col)


func _draw_shield(center: Vector2, sz: float, fill: Color, outline: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(-sz * 0.82, -sz * 0.75),
		center + Vector2(sz * 0.82, -sz * 0.75),
		center + Vector2(sz * 0.78, sz * 0.15),
		center + Vector2(0.0, sz * 0.95),
		center + Vector2(-sz * 0.78, sz * 0.15),
	])
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, outline, 1.8)


func _draw_padlock(center: Vector2, sz: float, col: Color) -> void:
	draw_rect(Rect2(center + Vector2(-sz, -sz * 0.35), Vector2(sz * 2.0, sz * 1.55)), col, false, 2.4)
	draw_arc(center + Vector2(0.0, -sz * 0.35), sz * 0.68, PI, TAU, 12, col, 2.4)
	draw_circle(center + Vector2(0.0, sz * 0.38), sz * 0.20, col)
