class_name BattlefieldMapDef
extends Resource

## Định nghĩa Bản Đồ Chiến Trường (Battlefield Map) do Admin thiết kế.
## Toàn bộ tọa độ slot & vật trang trí lưu ở hệ tọa độ chuẩn hóa (0.0 .. 1.0) theo vùng chiến trường
## để luôn đảm bảo responsive 100% ở mọi kích thước / tỷ lệ màn hình.

const MP_ROOT := "res://assets/ui/Margin-Pals-Free-v1.1/Margin-Pals-Free"
const COZY_ROOT := "res://assets/ui/DEMO_Cozy_UI_Pack_doboui/DEMO_Cozy_UI_Pack_doboui"
const FREE_ROOT := "res://assets/ui/Free_version/Free_version/PNG"
const ART_ICONS := "res://assets/art/icons"

## Lưới ô vuông chi tiết 64x36 (gấp 4 lần số ô so với 32x18, ranh giới chia đôi nằm đúng hàng 18)
const GRID_COLS := 64
const GRID_ROWS := 36

## Tỷ lệ khung bản đồ 16:9 chuẩn khớp 100% với màn hình BattleScene (1280 x 720) để không bị cắt ảnh nền 16:9
const ARENA_REF_ASPECT := 16.0 / 9.0

## Kích thước ô đặt thẻ giữ tỷ lệ cố định (W / H = 0.94), chia 20 mức (1 = 50% cạnh .. 20 = 200% cạnh = gấp đôi mức max cũ)
const SLOT_SIZE_STEPS := 20
const DEFAULT_SLOT_SIZE_LEVEL := 7
const MIN_SLOT_SCALE := 0.5
const MAX_SLOT_SCALE := 2.0
const BASE_SLOT_H_RATIO := 0.31
const SLOT_ASPECT_W_OVER_H := 0.94

const SLOT_STYLES := [
	{"code": "none", "label": "Trong suốt (Tối giản)"},
	{"code": "cozy_slot", "label": "Ô Vuông Cozy (ItemSlot)"},
	{"code": "cozy_wood", "label": "Khung Thẻ Gỗ Cozy"},
	{"code": "cozy_red", "label": "Khung Thẻ Đỏ Cozy"},
	{"code": "mp_card", "label": "Khung Giấy Margin-Pals"},
	{"code": "glow_outline", "label": "Viền Sáng Chiến Trường"},
]

const BG_OVERLAYS := [
	{"code": "none", "label": "Không phủ hoa văn"},
	{"code": "grid", "label": "Giấy Kẻ Ô (Margin-Pals)"},
	{"code": "rays", "label": "Tia Nắng Tỏa (Margin-Pals)"},
	{"code": "wood_frame", "label": "Viền Khung Gỗ (Cozy)"},
]

const PRESETS := [
	{"code": "classic", "label": "Hàng Ngang Chuẩn (5x2)"},
	{"code": "v_shape", "label": "Đội Hình Chữ V"},
	{"code": "arc", "label": "Đội Hình Vòng Cung"},
	{"code": "zigzag", "label": "Đội Hình So Le (Zig-Zag)"},
	{"code": "compact", "label": "Tập Trung Trung Tâm"},
]

const DECOR_ASSETS := [
	# Khung & Trang trí Margin-Pals
	{"key": "mp_banner", "cat": "Khung & Ruy-băng", "label": "Ruy-băng Vàng", "path": MP_ROOT + "/ui/decor/banner.png", "w": 0.22, "h": 0.10},
	{"key": "mp_tape", "cat": "Khung & Ruy-băng", "label": "Băng Keo Trang Trí", "path": MP_ROOT + "/ui/decor/tape.png", "w": 0.14, "h": 0.06},
	{"key": "mp_twinkles", "cat": "Khung & Ruy-băng", "label": "Sao Lấp Lánh", "path": MP_ROOT + "/ui/decor/twinkles.png", "w": 0.10, "h": 0.10},
	{"key": "mp_rays", "cat": "Khung & Ruy-băng", "label": "Vầng Tia Sáng", "path": MP_ROOT + "/ui/decor/rays.png", "w": 0.34, "h": 0.42},
	{"key": "mp_peek", "cat": "Linh vật & Icon", "label": "Thỏ Ló Đầu", "path": MP_ROOT + "/ui/decor/peek.png", "w": 0.10, "h": 0.14},
	{"key": "mp_card", "cat": "Khung & Ruy-băng", "label": "Khung Giấy Kem", "path": MP_ROOT + "/ui/panels/card.png", "w": 0.22, "h": 0.26},
	{"key": "mp_notebook", "cat": "Khung & Ruy-băng", "label": "Trang Sổ Tay", "path": MP_ROOT + "/ui/panels/notebook.png", "w": 0.22, "h": 0.28},
	# Khung Cozy & Free Pack
	{"key": "cozy_wood_bar", "cat": "Gỗ & Địa hình", "label": "Thanh Gỗ Ngang", "path": COZY_ROOT + "/Containers/Containers/WoodenContainer1.png", "w": 0.32, "h": 0.10},
	{"key": "cozy_note", "cat": "Gỗ & Địa hình", "label": "Tờ Ghi Chú", "path": COZY_ROOT + "/Containers/Containers/NoteContainerSimple.png", "w": 0.26, "h": 0.11},
	{"key": "cozy_blue_box", "cat": "Gỗ & Địa hình", "label": "Khung Xanh Ngọc", "path": COZY_ROOT + "/Containers/Containers/ContainerAdvanced4.png", "w": 0.16, "h": 0.22},
	{"key": "cozy_card_wood", "cat": "Gỗ & Địa hình", "label": "Bệ Thẻ Gỗ", "path": COZY_ROOT + "/Cards/CardRegular/CardRegular1_wood.png", "w": 0.15, "h": 0.26},
	{"key": "cozy_card_red", "cat": "Gỗ & Địa hình", "label": "Bệ Thẻ Đỏ", "path": COZY_ROOT + "/Cards/CardRegular/CardRegular1_red.png", "w": 0.15, "h": 0.26},
	{"key": "cozy_hotbar", "cat": "Gỗ & Địa hình", "label": "Khay Gỗ Dài", "path": COZY_ROOT + "/Inventory/InventoryHotbar.png", "w": 0.36, "h": 0.12},
	{"key": "cozy_arrow", "cat": "Gỗ & Địa hình", "label": "Mũi Tên Nâu", "path": COZY_ROOT + "/Arrows/BrownOutline/ArrowBrownOuline16.png", "w": 0.08, "h": 0.10},
	{"key": "free_brown_panel", "cat": "Gỗ & Địa hình", "label": "Bảng Gỗ Nâu", "path": FREE_ROOT + "/Brown Main Panel Rectangle.png", "w": 0.20, "h": 0.28},
	{"key": "free_brown_pill", "cat": "Gỗ & Địa hình", "label": "Cầu Gỗ Nâu", "path": FREE_ROOT + "/Panel 2_Brown.png", "w": 0.22, "h": 0.10},
	{"key": "free_green_circle", "cat": "Gỗ & Địa hình", "label": "Đảo Cỏ Xanh", "path": FREE_ROOT + "/Dark Green/Large Circle_Dark Green.png", "w": 0.18, "h": 0.24},
	{"key": "free_green_spikey", "cat": "Gỗ & Địa hình", "label": "Bụi Cây Gai Xanh", "path": FREE_ROOT + "/Dark Green/Small Spikey_Dark Green.png", "w": 0.10, "h": 0.14},
	{"key": "free_red_circle", "cat": "Gỗ & Địa hình", "label": "Vòng Dung Nham Đỏ", "path": FREE_ROOT + "/Red/Large Circle_Red.png", "w": 0.18, "h": 0.24},
	{"key": "free_red_spikey", "cat": "Gỗ & Địa hình", "label": "Tinh Thể Gai Đỏ", "path": FREE_ROOT + "/Red/Small Spikey_Red.png", "w": 0.10, "h": 0.14},
	# Linh vật & Icon 256px
	{"key": "ico_star", "cat": "Linh vật & Icon", "label": "Ngôi Sao", "path": MP_ROOT + "/icons/256/star.png", "w": 0.07, "h": 0.11},
	{"key": "ico_trophy", "cat": "Linh vật & Icon", "label": "Cúp Chiến Thắng", "path": MP_ROOT + "/icons/256/trophy.png", "w": 0.08, "h": 0.12},
	{"key": "ico_heart", "cat": "Linh vật & Icon", "label": "Trái Tim", "path": MP_ROOT + "/icons/256/heart.png", "w": 0.07, "h": 0.10},
	{"key": "ico_gem", "cat": "Linh vật & Icon", "label": "Kim Cương", "path": MP_ROOT + "/icons/256/gem.png", "w": 0.07, "h": 0.10},
	{"key": "ico_coin", "cat": "Linh vật & Icon", "label": "Đồng Xu Vàng", "path": MP_ROOT + "/icons/256/coin.png", "w": 0.07, "h": 0.10},
	{"key": "ico_gift", "cat": "Linh vật & Icon", "label": "Hộp Quà", "path": MP_ROOT + "/icons/256/gift.png", "w": 0.08, "h": 0.11},
	{"key": "ico_bunny", "cat": "Linh vật & Icon", "label": "Bé Thỏ", "path": MP_ROOT + "/icons/256/bunny.png", "w": 0.08, "h": 0.12},
	{"key": "ico_cat", "cat": "Linh vật & Icon", "label": "Bé Mèo", "path": MP_ROOT + "/icons/256/cat.png", "w": 0.08, "h": 0.12},
	{"key": "ico_frog", "cat": "Linh vật & Icon", "label": "Bé Ếch", "path": MP_ROOT + "/icons/256/frog.png", "w": 0.08, "h": 0.12},
	{"key": "ico_apple", "cat": "Linh vật & Icon", "label": "Quả Táo", "path": MP_ROOT + "/icons/256/apple.png", "w": 0.07, "h": 0.10},
	{"key": "ico_carrot", "cat": "Linh vật & Icon", "label": "Củ Cà Rốt", "path": MP_ROOT + "/icons/256/carrot.png", "w": 0.07, "h": 0.10},
	# Biểu tượng Hệ Game
	{"key": "fac_corn", "cat": "Biểu Tượng Hệ", "label": "Hệ Ngô", "path": ART_ICONS + "/corn.png", "w": 0.08, "h": 0.12},
	{"key": "fac_fire", "cat": "Biểu Tượng Hệ", "label": "Hệ Lửa", "path": ART_ICONS + "/fire.png", "w": 0.08, "h": 0.12},
	{"key": "fac_swamp", "cat": "Biểu Tượng Hệ", "label": "Hệ Đầm Lầy", "path": ART_ICONS + "/damlay.png", "w": 0.08, "h": 0.12},
	{"key": "fac_plains", "cat": "Biểu Tượng Hệ", "label": "Hệ Đồng Bằng", "path": ART_ICONS + "/dongbang.png", "w": 0.08, "h": 0.12},
]

@export var code: String = "map_classic"
@export var name: String = "Thảo Nguyên Chuẩn"
@export var is_default: bool = false
@export var is_builtin: bool = false
## Chế độ dựng bản đồ: "2D" (mặc định) hoặc "3D" (độc lập với 2D).
@export var render_mode: String = "2D"
## Cấu hình bản đồ 3D (khi render_mode == "3D"): {scenePath, packUrl, packSha256, cameraPreset, defaultQuality}
var arena3d: Dictionary = {}

@export var enemy_bg_color: String = "#528fb8"
@export var player_bg_color: String = "#599e5c"
@export var divider_color: String = "#fae694"
@export var divider_thickness: float = 4.0

@export var bg_overlay_asset: String = "none" # none | grid | rays | wood_frame
@export var bg_overlay_alpha: float = 0.16
@export var background_image_path: String = ""

@export var slot_style: String = "cozy_slot"
@export_range(1, 20) var slot_size_level: int = DEFAULT_SLOT_SIZE_LEVEL
## Độ nghiêng phối cảnh 3D (Camera Calibration Homography): 0.0 = phẳng chữ nhật, 0.01..0.70 = hình thang cân (đỉnh tối thiểu 30%)
@export_range(0.0, 0.70, 0.01) var perspective_tilt: float = 0.0
## Chiều cao hình thang phối cảnh (0.30..1.0): < 1.0 sẽ thu gọn chiều cao hình thang
@export_range(0.30, 1.0, 0.01) var perspective_height: float = 1.0
## Vị trí cạnh dưới hình thang (0.35..1.0): 1.0 = sát đáy màn hình, < 1.0 = dịch sàn đấu lên trên
@export_range(0.35, 1.0, 0.01) var perspective_bottom: float = 1.0

const MAX_PERSPECTIVE_TILT := 0.70
const MIN_PERSPECTIVE_HEIGHT := 0.30
const MIN_PERSPECTIVE_BOTTOM := 0.35

## 5 vị trí tâm chuẩn hóa (0..1) cho 5 ô Địch (nửa trên: y in 0.08..0.46)
var enemy_slots: Array[Dictionary] = []
## 5 vị trí tâm chuẩn hóa (0..1) cho 5 ô Người Chơi (nửa dưới: y in 0.54..0.92)
var player_slots: Array[Dictionary] = []
## Danh sách vật trang trí UI đặt trên sân: {id, asset_key, asset_path, x, y, w, h, rotation_deg, alpha, tint, layer}
var decorations: Array[Dictionary] = []


func _init() -> void:
	apply_slot_preset("classic")


func apply_slot_preset(preset_code: String) -> void:
	enemy_slots.clear()
	player_slots.clear()
	var cols: Array[int] = [8, 20, 32, 44, 56]
	var e_rows: Array[int] = [10, 10, 10, 10, 10]
	match preset_code:
		"v_shape":
			e_rows = [8, 10, 12, 10, 8]
		"arc":
			e_rows = [12, 10, 8, 10, 12]
		"zigzag":
			e_rows = [8, 12, 8, 12, 8]
		"compact":
			cols = [12, 22, 32, 42, 52]
			e_rows = [10, 10, 10, 10, 10]
		_: # "classic"
			cols = [8, 20, 32, 44, 56]
			e_rows = [10, 10, 10, 10, 10]

	for i in range(5):
		var nx := float(cols[i]) / float(GRID_COLS)
		var ey := float(e_rows[i]) / float(GRID_ROWS)
		var py := float(GRID_ROWS - e_rows[i]) / float(GRID_ROWS)
		enemy_slots.append({"x": nx, "y": ey})
		player_slots.append({"x": nx, "y": py})


static func slot_level_to_factor(level: int) -> float:
	var clamped := clampi(level, 1, SLOT_SIZE_STEPS)
	return lerpf(MIN_SLOT_SCALE, MAX_SLOT_SCALE, float(clamped - 1) / float(SLOT_SIZE_STEPS - 1))


func get_slot_scale_factor() -> float:
	return slot_level_to_factor(slot_size_level)


static func snap_to_grid(nx: float, ny: float) -> Vector2:
	var col := roundf(nx * float(GRID_COLS))
	var row := roundf(ny * float(GRID_ROWS))
	return Vector2(col / float(GRID_COLS), row / float(GRID_ROWS))


## Phép chiếu phối cảnh Homography (Pinhole Camera) biến hình chữ nhật [0..1]x[0..1] thành hình thang cân:
## Cạnh đáy (v=1) rộng 100%, cạnh đỉnh (v=0) thu hẹp còn (1 - tilt).
static func perspective_scale(v: float, tilt: float) -> float:
	var t := clampf(tilt, 0.0, MAX_PERSPECTIVE_TILT)
	if t <= 0.0001:
		return 1.0
	var k := t / (1.0 - t)
	return 1.0 / (1.0 + k * (1.0 - clampf(v, 0.0, 1.0)))


static func effective_perspective_height(height: float, bottom: float = 1.0) -> float:
	var y_bot := clampf(bottom, MIN_PERSPECTIVE_BOTTOM, 1.0)
	return minf(clampf(height, MIN_PERSPECTIVE_HEIGHT, 1.0), y_bot)


static func project_normalized(u: float, v: float, tilt: float, height: float = 1.0, bottom: float = 1.0) -> Vector2:
	var t := clampf(tilt, 0.0, MAX_PERSPECTIVE_TILT)
	var y_bot := clampf(bottom, MIN_PERSPECTIVE_BOTTOM, 1.0)
	var h := minf(clampf(height, MIN_PERSPECTIVE_HEIGHT, 1.0), y_bot)
	var y_top := y_bot - h
	if t <= 0.0001:
		return Vector2(u, y_top + clampf(v, 0.0, 1.0) * h)
	var s := perspective_scale(v, t)
	var sx := 0.5 + (u - 0.5) * s
	var sy := y_top + (v * s) * h
	return Vector2(sx, sy)


static func unproject_normalized(sx: float, sy: float, tilt: float, height: float = 1.0, bottom: float = 1.0) -> Vector2:
	var t := clampf(tilt, 0.0, MAX_PERSPECTIVE_TILT)
	var y_bot := clampf(bottom, MIN_PERSPECTIVE_BOTTOM, 1.0)
	var h := minf(clampf(height, MIN_PERSPECTIVE_HEIGHT, 1.0), y_bot)
	var y_top := y_bot - h
	var cy := clampf((sy - y_top) / maxf(0.01, h), 0.0, 1.0)
	if t <= 0.0001:
		return Vector2(sx, cy)
	var k := t / (1.0 - t)
	var v := (cy * (1.0 + k)) / (1.0 + k * cy)
	var s := perspective_scale(v, t)
	var u := 0.5 + (sx - 0.5) / maxf(0.15, s)
	return Vector2(u, v)


static func project_to_px(u: float, v: float, tilt: float, arena_size: Vector2, height: float = 1.0, bottom: float = 1.0) -> Vector2:
	var p := project_normalized(u, v, tilt, height, bottom)
	return Vector2(p.x * arena_size.x, p.y * arena_size.y)


func ensure_valid_slots() -> void:
	slot_size_level = clampi(slot_size_level, 1, SLOT_SIZE_STEPS)
	if enemy_slots.size() != 5 or player_slots.size() != 5:
		apply_slot_preset("classic")
	for i in range(5):
		enemy_slots[i]["x"] = clampf(float(enemy_slots[i].get("x", float(8 + i * 12) / float(GRID_COLS))), 4.0 / float(GRID_COLS), 60.0 / float(GRID_COLS))
		enemy_slots[i]["y"] = clampf(float(enemy_slots[i].get("y", 10.0 / float(GRID_ROWS))), 4.0 / float(GRID_ROWS), 14.0 / float(GRID_ROWS))
		player_slots[i]["x"] = clampf(float(player_slots[i].get("x", float(8 + i * 12) / float(GRID_COLS))), 4.0 / float(GRID_COLS), 60.0 / float(GRID_COLS))
		player_slots[i]["y"] = clampf(float(player_slots[i].get("y", 26.0 / float(GRID_ROWS))), 22.0 / float(GRID_ROWS), 32.0 / float(GRID_ROWS))


func is_3d() -> bool:
	return render_mode.to_upper() == "3D" and not str(arena3d.get("scenePath", arena3d.get("scene_path", ""))).is_empty()


func get_arena3d_scene_path() -> String:
	return str(arena3d.get("scenePath", arena3d.get("scene_path", "")))


func to_layout_dict() -> Dictionary:
	ensure_valid_slots()
	var out := {
		"renderMode": render_mode.to_upper(),
		"enemyBgColor": enemy_bg_color,
		"playerBgColor": player_bg_color,
		"dividerColor": divider_color,
		"dividerThickness": divider_thickness,
		"bgOverlayAsset": bg_overlay_asset,
		"bgOverlayAlpha": bg_overlay_alpha,
		"backgroundImagePath": background_image_path,
		"slotStyle": slot_style,
		"slotSizeLevel": slot_size_level,
		"perspectiveTilt": perspective_tilt,
		"perspectiveHeight": perspective_height,
		"perspectiveBottom": perspective_bottom,
		"enemySlots": enemy_slots.duplicate(true),
		"playerSlots": player_slots.duplicate(true),
		"decorations": decorations.duplicate(true),
	}
	if not arena3d.is_empty():
		out["arena3d"] = arena3d.duplicate(true)
	return out


func to_dict() -> Dictionary:
	return {
		"code": code,
		"name": name,
		"isDefault": is_default,
		"layout": to_layout_dict(),
	}


func clone() -> BattlefieldMapDef:
	var copy := BattlefieldMapDef.from_dict(to_dict())
	copy.is_builtin = is_builtin
	return copy


static func from_dict(d: Dictionary) -> BattlefieldMapDef:
	var m := BattlefieldMapDef.new()
	m.code = str(d.get("code", "map_custom"))
	m.name = str(d.get("name", "Bản Đồ Mới"))
	m.is_default = bool(d.get("isDefault", d.get("is_default", false)))
	var layout: Dictionary = d.get("layout", d) if d.get("layout", null) is Dictionary else d

	m.render_mode = str(layout.get("renderMode", layout.get("render_mode", d.get("renderMode", "2D")))).to_upper()
	if m.render_mode != "3D":
		m.render_mode = "2D"
	var raw_a3d = layout.get("arena3d", d.get("arena3d", {}))
	if raw_a3d is Dictionary:
		m.arena3d = (raw_a3d as Dictionary).duplicate(true)
	else:
		m.arena3d = {}

	m.enemy_bg_color = str(layout.get("enemyBgColor", layout.get("enemy_bg_color", "#528fb8")))
	m.player_bg_color = str(layout.get("playerBgColor", layout.get("player_bg_color", "#599e5c")))
	m.divider_color = str(layout.get("dividerColor", layout.get("divider_color", "#fae694")))
	m.divider_thickness = clampf(float(layout.get("dividerThickness", layout.get("divider_thickness", 4.0))), 0.0, 12.0)
	m.bg_overlay_asset = str(layout.get("bgOverlayAsset", layout.get("bg_overlay_asset", "none")))
	m.bg_overlay_alpha = clampf(float(layout.get("bgOverlayAlpha", layout.get("bg_overlay_alpha", 0.16))), 0.0, 1.0)
	m.background_image_path = str(layout.get("backgroundImagePath", layout.get("background_image_path", "")))
	m.slot_style = str(layout.get("slotStyle", layout.get("slot_style", "cozy_slot")))
	m.slot_size_level = clampi(int(layout.get("slotSizeLevel", layout.get("slot_size_level", DEFAULT_SLOT_SIZE_LEVEL))), 1, SLOT_SIZE_STEPS)
	m.perspective_tilt = clampf(float(layout.get("perspectiveTilt", layout.get("perspective_tilt", 0.0))), 0.0, MAX_PERSPECTIVE_TILT)
	m.perspective_height = clampf(float(layout.get("perspectiveHeight", layout.get("perspective_height", 1.0))), MIN_PERSPECTIVE_HEIGHT, 1.0)
	m.perspective_bottom = clampf(float(layout.get("perspectiveBottom", layout.get("perspective_bottom", 1.0))), MIN_PERSPECTIVE_BOTTOM, 1.0)

	var raw_e = layout.get("enemySlots", layout.get("enemy_slots", []))
	var raw_p = layout.get("playerSlots", layout.get("player_slots", []))
	if raw_e is Array and raw_e.size() == 5 and raw_p is Array and raw_p.size() == 5:
		m.enemy_slots.clear()
		m.player_slots.clear()
		for i in range(5):
			var es: Dictionary = raw_e[i] if raw_e[i] is Dictionary else {}
			var ps: Dictionary = raw_p[i] if raw_p[i] is Dictionary else {}
			m.enemy_slots.append({"x": float(es.get("x", 0.11 + i * 0.195)), "y": float(es.get("y", 0.265))})
			m.player_slots.append({"x": float(ps.get("x", 0.11 + i * 0.195)), "y": float(ps.get("y", 0.735))})

	m.decorations.clear()
	var raw_dec = layout.get("decorations", [])
	if raw_dec is Array:
		for item in raw_dec:
			if item is Dictionary:
				m.decorations.append(item.duplicate(true))

	m.ensure_valid_slots()
	return m


static func find_decor_asset(asset_key: String) -> Dictionary:
	for item in DECOR_ASSETS:
		if str(item["key"]) == asset_key:
			return item
	return {}


static func resolve_decor_path(dec: Dictionary) -> String:
	var direct := str(dec.get("asset_path", dec.get("assetPath", "")))
	if not direct.is_empty():
		return direct
	var info := find_decor_asset(str(dec.get("asset_key", dec.get("assetKey", ""))))
	return str(info.get("path", ""))


static func create_default_maps() -> Array[BattlefieldMapDef]:
	# Bản đồ 1: Thảo Nguyên Chuẩn (Sạch đẹp, sáng rõ)
	var m1 := BattlefieldMapDef.new()
	m1.code = "map_classic_meadow"
	m1.name = "Thảo Nguyên Khởi Đầu"
	m1.is_default = true
	m1.is_builtin = true
	m1.enemy_bg_color = "#528fb8"
	m1.player_bg_color = "#599e5c"
	m1.divider_color = "#fae694"
	m1.bg_overlay_asset = "rays"
	m1.bg_overlay_alpha = 0.14
	m1.slot_style = "glow_outline"
	m1.apply_slot_preset("classic")
	m1.decorations = [
		{"id": "d_top_l", "asset_key": "mp_twinkles", "asset_path": MP_ROOT + "/ui/decor/twinkles.png", "x": 0.04, "y": 0.10, "w": 0.06, "h": 0.09, "rotation_deg": -10.0, "alpha": 0.65, "tint": "#ffffff", "layer": "BACK"},
		{"id": "d_top_r", "asset_key": "mp_twinkles", "asset_path": MP_ROOT + "/ui/decor/twinkles.png", "x": 0.96, "y": 0.10, "w": 0.06, "h": 0.09, "rotation_deg": 12.0, "alpha": 0.65, "tint": "#ffffff", "layer": "BACK"},
		{"id": "d_mid_l", "asset_key": "free_green_spikey", "asset_path": FREE_ROOT + "/Dark Green/Small Spikey_Dark Green.png", "x": 0.03, "y": 0.50, "w": 0.06, "h": 0.10, "rotation_deg": 0.0, "alpha": 0.85, "tint": "#ffffff", "layer": "BACK"},
		{"id": "d_mid_r", "asset_key": "free_green_spikey", "asset_path": FREE_ROOT + "/Dark Green/Small Spikey_Dark Green.png", "x": 0.97, "y": 0.50, "w": 0.06, "h": 0.10, "rotation_deg": 0.0, "alpha": 0.85, "tint": "#ffffff", "layer": "BACK"},
	]

	# Bản đồ 2: Đấu Trường Sổ Tay & Gỗ Cozy (Đội hình Vòng Cung đẹp mắt)
	var m2 := BattlefieldMapDef.new()
	m2.code = "map_cozy_arena"
	m2.name = "Đấu Trường Gỗ Cozy (Vòng Cung)"
	m2.is_default = false
	m2.is_builtin = true
	m2.enemy_bg_color = "#8b5e54"
	m2.player_bg_color = "#6b8f5e"
	m2.divider_color = "#ffd24c"
	m2.bg_overlay_asset = "grid"
	m2.bg_overlay_alpha = 0.20
	m2.slot_style = "cozy_wood"
	m2.slot_size_level = 6
	m2.apply_slot_preset("arc")
	m2.decorations = [
		{"id": "c_mid_banner", "asset_key": "mp_banner", "asset_path": MP_ROOT + "/ui/decor/banner.png", "x": 0.50, "y": 0.50, "w": 0.18, "h": 0.075, "rotation_deg": 0.0, "alpha": 0.92, "tint": "#ffffff", "layer": "BACK"},
		{"id": "c_e_circle", "asset_key": "free_red_circle", "asset_path": FREE_ROOT + "/Red/Large Circle_Red.png", "x": 0.50, "y": 0.22, "w": 0.22, "h": 0.28, "rotation_deg": 0.0, "alpha": 0.22, "tint": "#ffffff", "layer": "BACK"},
		{"id": "c_p_circle", "asset_key": "free_green_circle", "asset_path": FREE_ROOT + "/Dark Green/Large Circle_Dark Green.png", "x": 0.50, "y": 0.78, "w": 0.22, "h": 0.28, "rotation_deg": 0.0, "alpha": 0.22, "tint": "#ffffff", "layer": "BACK"},
		{"id": "c_peek", "asset_key": "mp_peek", "asset_path": MP_ROOT + "/ui/decor/peek.png", "x": 0.95, "y": 0.88, "w": 0.07, "h": 0.11, "rotation_deg": -8.0, "alpha": 0.95, "tint": "#ffffff", "layer": "BACK"},
	]

	# Bản đồ 3: Vương Quốc Kẹo (2D) — Bản đồ 2D độc lập sử dụng ảnh Candy 2D
	var m3 := BattlefieldMapDef.new()
	m3.code = "map_candy_2d"
	m3.name = "Vương Quốc Kẹo (2D)"
	m3.is_default = false
	m3.is_builtin = true
	m3.render_mode = "2D"
	m3.enemy_bg_color = "#f2a7c3"
	m3.player_bg_color = "#f7c4d6"
	m3.divider_color = "#ffe680"
	m3.bg_overlay_asset = "none"
	m3.background_image_path = "res://assets/lane/candy/candy1.png"
	m3.slot_style = "none"
	m3.slot_size_level = 7
	m3.perspective_tilt = 0.28
	m3.perspective_height = 0.68
	m3.perspective_bottom = 0.90
	m3.apply_slot_preset("classic")

	# Bản đồ 4: Vương Quốc Kẹo (3D) — Bản đồ 3D độc lập hoàn toàn với bản 2D
	var m4 := BattlefieldMapDef.new()
	m4.code = "map_candy_3d"
	m4.name = "Vương Quốc Kẹo (3D)"
	m4.is_default = false
	m4.is_builtin = true
	m4.render_mode = "3D"
	m4.slot_style = "none"
	m4.arena3d = {
		"scenePath": "res://arena3d/candy/candy_arena.tscn",
		"packUrl": "/packs/arena3d_candy_v1.pck",
		"cameraPreset": "bounded_orbit_42",
		"defaultQuality": "HIGH",
	}
	m4.apply_slot_preset("classic")

	var candy_world := BattlefieldMapDef.new()
	candy_world.code = "map_gpt_candy_world_3d"
	candy_world.name = "GPT candy world 3D"
	candy_world.is_builtin = true
	candy_world.render_mode = "3D"
	candy_world.slot_style = "none"
	candy_world.arena3d = {
		"scenePath": "res://arena3d/gpt_candy_world/gpt_candy_world_arena.tscn",
		"packUrl": "/packs/arena3d_gpt_candy_world_v2.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	var meadow_mill := BattlefieldMapDef.new()
	meadow_mill.code = "map_meadow_mill_3d"
	meadow_mill.name = "Đồi Hoa Đón Gió 3D"
	meadow_mill.is_builtin = true
	meadow_mill.render_mode = "3D"
	meadow_mill.slot_style = "none"
	meadow_mill.arena3d = {
		"scenePath": "res://arena3d/meadow_mill/meadow_mill_arena.tscn",
		"packUrl": "/packs/arena3d_meadow_mill_v2.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	var vietnam := BattlefieldMapDef.new()
	vietnam.code = "map_non_song_gam_voc_3d"
	vietnam.name = "Non Sông Gấm Vóc 3D"
	vietnam.is_builtin = true
	vietnam.render_mode = "3D"
	vietnam.slot_style = "none"
	vietnam.arena3d = {
		"scenePath": "res://arena3d/non_song_gam_voc/non_song_gam_voc_arena.tscn",
		"packUrl": "/packs/arena3d_non_song_gam_voc_v1.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	var noel := BattlefieldMapDef.new()
	noel.code = "map_noel_3d"
	noel.name = "Làng Đêm Noel 3D"
	noel.is_builtin = true
	noel.render_mode = "3D"
	noel.slot_style = "none"
	noel.arena3d = {
		"scenePath": "res://arena3d/noel/noel_arena.tscn",
		"packUrl": "/packs/arena3d_noel_v1.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	var mario_world := BattlefieldMapDef.new()
	mario_world.code = "map_mario_world_3d"
	mario_world.name = "Super Mario 3D World"
	mario_world.is_builtin = true
	mario_world.render_mode = "3D"
	mario_world.slot_style = "none"
	mario_world.arena3d = {
		"scenePath": "res://arena3d/mario_world/mario_world_arena.tscn",
		"packUrl": "/packs/arena3d_mario_world_v1.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	var moon_base := BattlefieldMapDef.new()
	moon_base.code = "map_moon_base_3d"
	moon_base.name = "Căn Cứ Mặt Trăng 3D"
	moon_base.is_builtin = true
	moon_base.render_mode = "3D"
	moon_base.slot_style = "none"
	moon_base.arena3d = {
		"scenePath": "res://arena3d/moon_base/moon_base_arena.tscn",
		"packUrl": "/packs/arena3d_moon_base_v1.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	var jurassic := BattlefieldMapDef.new()
	jurassic.code = "map_jurassic_3d"
	jurassic.name = "Kỷ Jura 3D"
	jurassic.is_builtin = true
	jurassic.render_mode = "3D"
	jurassic.slot_style = "none"
	jurassic.arena3d = {
		"scenePath": "res://arena3d/jurassic/jurassic_arena.tscn",
		"packUrl": "/packs/arena3d_jurassic_v1.pck",
		"cameraPreset": m4.arena3d.cameraPreset,
		"defaultQuality": "HIGH",
	}

	return [m1, m2, m3, m4, candy_world, meadow_mill, vietnam, noel, mario_world, moon_base, jurassic]
