class_name CreatureDef
extends Resource

## Định nghĩa Sinh vật / Quái thú (không dùng Energy).
## Có Nội tại (kích hoạt ngay khi đặt xuống Land) và Kĩ năng đặc biệt (dùng ở bước Kĩ năng).

@export var code: String = ""
@export var display_name: String = ""
@export var faction: String = "ĐỒNG BẰNG" # ĐỒNG BẰNG, NGÔ, ĐẦM LẦY, LỬA, NƯỚC, KẸO
@export var base_hp: int = 35
@export var base_atk: int = 8
@export var base_def: int = 2
@export var rarity: String = "THƯỜNG"
@export var sprite_key: String = ""
@export var artwork_path: String = ""
## Đường dẫn model 3D (.glb) tùy chọn dùng trên bản đồ 3D; nếu trống sẽ tự dò theo quy ước res://arena3d/creatures/<faction>/<stem>.glb
@export var model_3d_path: String = ""
## Độ lớn model khi đặt xuống sân: thang 1..40 (1 = 50% kích thước chuẩn, 40 = 400%).
@export_range(1, 40) var model_scale_level: int = 7

const MIN_MODEL_SCALE_FACTOR := 0.5
const MAX_MODEL_SCALE_FACTOR := 4.0
const MODEL_SCALE_STEPS := 40
const DEFAULT_MODEL_SCALE_LEVEL := 7
const ANIM_VARIANT_COUNT := 9
const SKILL_ANIM_VARIANT_COUNT := 3
const SUMMON_ANIM_VARIANT_COUNT := 6
const BUFF_ANIM_VARIANT_COUNT := 6

const ANIM_IDLE_STYLES := [
	{"id": 1, "label": "1. Hít thở nhẹ (Mặc định)"},
	{"id": 2, "label": "2. Lơ lửng bay bổng"},
	{"id": 3, "label": "3. Nhảy nhót năng động"},
	{"id": 4, "label": "4. Lắc lư đe dọa"},
	{"id": 5, "label": "5. Đập cánh bay lượn (Bay)"},
	{"id": 6, "label": "6. Bơi lượn dưới nước (Bơi)"},
	{"id": 7, "label": "7. Gồng uy lực nặng (Khổng lồ)"},
	{"id": 8, "label": "8. Tụ linh lực lơ lửng (Phép)"},
	{"id": 9, "label": "9. Rung tốc độ cao (Nhanh)"},
]
const ANIM_ATTACK_STYLES := [
	{"id": 1, "label": "1. Lao tới húc (Mặc định)"},
	{"id": 2, "label": "2. Nhảy bổ đập xuống"},
	{"id": 3, "label": "3. Xoay lốc 360°"},
	{"id": 4, "label": "4. Liên hoàn 2 nhịp (Cận chiến)"},
	{"id": 5, "label": "5. Bổ nhào từ trên cao (Bay)"},
	{"id": 6, "label": "6. Sóng cuộn lao tới (Bơi)"},
	{"id": 7, "label": "7. Giáng búa rung chấn (Khổng lồ)"},
	{"id": 8, "label": "8. Bắn chưởng tầm xa (Đánh xa/Phép)"},
	{"id": 9, "label": "9. Chớp nhoáng tốc biến (Nhanh)"},
]
const ANIM_HIT_STYLES := [
	{"id": 1, "label": "1. Giật lùi lắc ngang (Mặc định)"},
	{"id": 2, "label": "2. Hất tung lên cao"},
	{"id": 3, "label": "3. Choáng váng lảo đảo"},
	{"id": 4, "label": "4. Ép bẹp chịu lực"},
	{"id": 5, "label": "5. Chệch cánh chao đảo (Bay)"},
	{"id": 6, "label": "6. Dạt sóng lắc mềm (Bơi)"},
	{"id": 7, "label": "7. Đứng vững rung nhẹ (Khổng lồ)"},
	{"id": 8, "label": "8. Lệch pha chớp nhòe (Phép/Nhanh)"},
	{"id": 9, "label": "9. Lộn ngược bật dậy (Cận chiến)"},
]
const ANIM_DEATH_STYLES := [
	{"id": 1, "label": "1. Ngã nghiêng tan biến (Mặc định)"},
	{"id": 2, "label": "2. Xoáy lốc hút mất"},
	{"id": 3, "label": "3. Nổ tung phồng vỡ"},
	{"id": 4, "label": "4. Đổ sập tan cát"},
	{"id": 5, "label": "5. Rơi xoắn từ trên cao (Bay)"},
	{"id": 6, "label": "6. Chìm sâu tan bọt (Bơi)"},
	{"id": 7, "label": "7. Đổ rầm rung chuyển (Khổng lồ)"},
	{"id": 8, "label": "8. Tan thành linh quang (Phép)"},
	{"id": 9, "label": "9. Biến mất tia chớp (Nhanh)"},
]
const ANIM_SKILL_READY_STYLES := [
	{"id": 1, "label": "1. Bừng sáng tụ năng (Mặc định)"},
	{"id": 2, "label": "2. Xoay năng lượng bùng nổ"},
	{"id": 3, "label": "3. Gầm gừ gồng khí thế"},
]
const ANIM_SKILL_CAST_STYLES := [
	{"id": 1, "label": "1. Bùng nổ hào quang (Mặc định)"},
	{"id": 2, "label": "2. Triệu hồi pháp trận xoay"},
	{"id": 3, "label": "3. Nộ khí xung thiên"},
]
const ANIM_SUMMON_STYLES := [
	{"id": 1, "label": "1. Rơi đáp nảy nhẹ (Mặc định)"},
	{"id": 2, "label": "2. Sà cánh đáp xuống (Bay)"},
	{"id": 3, "label": "3. Trồi lên từ mặt nước (Bơi)"},
	{"id": 4, "label": "4. Giáng xuống rung đất (Khổng lồ)"},
	{"id": 5, "label": "5. Dịch chuyển pháp trận (Phép)"},
	{"id": 6, "label": "6. Lao tới tia chớp (Nhanh)"},
]
const ANIM_BUFF_STYLES := [
	{"id": 1, "label": "1. Tỏa sáng tăng lực (Mặc định)"},
	{"id": 2, "label": "2. Vỗ cánh vút cao (Bay)"},
	{"id": 3, "label": "3. Sóng nước bao bọc (Bơi)"},
	{"id": 4, "label": "4. Gồng cơ bắp rung đất (Khổng lồ)"},
	{"id": 5, "label": "5. Hấp thụ linh quang (Phép)"},
	{"id": 6, "label": "6. Chớp điện tăng tốc (Nhanh)"},
]

@export_range(1, 9) var anim_idle: int = 1
@export_range(1, 9) var anim_attack: int = 1
@export_range(1, 9) var anim_hit: int = 1
@export_range(1, 9) var anim_death: int = 1
@export_range(1, 3) var anim_skill_ready: int = 1
@export_range(1, 3) var anim_skill_cast: int = 1
@export_range(1, 6) var anim_summon: int = 1
@export_range(1, 6) var anim_buff: int = 1

## Nội tại (kĩ năng thụ động)
@export var passive_code: String = ""
@export var passive_name: String = ""
@export var passive_description: String = ""
@export var passive_spec: Dictionary = {}

## Kĩ năng đặc biệt (kĩ năng chủ động kích hoạt ở bước SKILL trước khi tấn công)
@export var skill_code: String = ""
@export var skill_name: String = ""
@export var skill_description: String = ""
@export var skill_condition: String = "" # VD: ALWAYS, LOW_HP_50, NEED_ALLY, ONCE_PER_MATCH, COOLDOWN_2
@export var skill_spec: Dictionary = {}


static func from_dict(d: Dictionary) -> CreatureDef:
	var res := CreatureDef.new()
	res.code = str(d.get("code", ""))
	res.display_name = str(d.get("name", d.get("displayName", res.code)))
	res.faction = str(d.get("faction", "ĐỒNG BẰNG"))
	res.base_hp = int(d.get("baseHp", d.get("base_hp", 35)))
	res.base_atk = int(d.get("baseAtk", d.get("base_atk", 8)))
	res.base_def = int(d.get("baseDef", d.get("base_def", 2)))
	res.rarity = str(d.get("rarity", "THƯỜNG"))
	res.sprite_key = str(d.get("spriteKey", d.get("sprite_key", res.code)))
	res.artwork_path = str(d.get("artworkPath", d.get("artwork_path", "")))
	res.model_3d_path = str(d.get("model3dPath", d.get("model_3d_path", "")))
	res.model_scale_level = clampi(int(d.get("modelScaleLevel", d.get("model_scale_level", DEFAULT_MODEL_SCALE_LEVEL))), 1, MODEL_SCALE_STEPS)
	res.anim_idle = clampi(int(d.get("animIdle", d.get("anim_idle", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_attack = clampi(int(d.get("animAttack", d.get("anim_attack", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_hit = clampi(int(d.get("animHit", d.get("anim_hit", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_death = clampi(int(d.get("animDeath", d.get("anim_death", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_skill_ready = clampi(int(d.get("animSkillReady", d.get("anim_skill_ready", 1))), 1, SKILL_ANIM_VARIANT_COUNT)
	res.anim_skill_cast = clampi(int(d.get("animSkillCast", d.get("anim_skill_cast", 1))), 1, SKILL_ANIM_VARIANT_COUNT)
	res.anim_summon = clampi(int(d.get("animSummon", d.get("anim_summon", 1))), 1, SUMMON_ANIM_VARIANT_COUNT)
	res.anim_buff = clampi(int(d.get("animBuff", d.get("anim_buff", 1))), 1, BUFF_ANIM_VARIANT_COUNT)
	res.passive_code = str(d.get("passiveCode", d.get("passive_code", "")))
	res.passive_name = str(d.get("passiveName", d.get("passive_name", "")))
	res.passive_description = str(d.get("passiveDescription", d.get("passive_description", "")))
	var raw_ps = d.get("passiveSpec", d.get("passive_spec", {}))
	res.passive_spec = raw_ps.duplicate(true) if raw_ps is Dictionary else {}
	res.skill_code = str(d.get("skillCode", d.get("skill_code", "")))
	res.skill_name = str(d.get("skillName", d.get("skill_name", "")))
	res.skill_description = str(d.get("skillDescription", d.get("skill_description", "")))
	res.skill_condition = str(d.get("skillCondition", d.get("skill_condition", "ALWAYS")))
	var raw_ss = d.get("skillSpec", d.get("skill_spec", {}))
	res.skill_spec = raw_ss.duplicate(true) if raw_ss is Dictionary else {}
	return res


func to_dict() -> Dictionary:
	return {
		"code": code,
		"name": display_name,
		"faction": faction,
		"baseHp": base_hp,
		"baseAtk": base_atk,
		"baseDef": base_def,
		"rarity": rarity,
		"spriteKey": sprite_key if not sprite_key.is_empty() else code,
		"artworkPath": artwork_path,
		"model3dPath": model_3d_path,
		"modelScaleLevel": clampi(model_scale_level, 1, MODEL_SCALE_STEPS),
		"animIdle": clampi(anim_idle, 1, ANIM_VARIANT_COUNT),
		"animAttack": clampi(anim_attack, 1, ANIM_VARIANT_COUNT),
		"animHit": clampi(anim_hit, 1, ANIM_VARIANT_COUNT),
		"animDeath": clampi(anim_death, 1, ANIM_VARIANT_COUNT),
		"animSkillReady": clampi(anim_skill_ready, 1, SKILL_ANIM_VARIANT_COUNT),
		"animSkillCast": clampi(anim_skill_cast, 1, SKILL_ANIM_VARIANT_COUNT),
		"animSummon": clampi(anim_summon, 1, SUMMON_ANIM_VARIANT_COUNT),
		"animBuff": clampi(anim_buff, 1, BUFF_ANIM_VARIANT_COUNT),
		"passiveCode": passive_code,
		"passiveName": passive_name,
		"passiveDescription": passive_description,
		"passiveSpec": passive_spec.duplicate(true),
		"skillCode": skill_code,
		"skillName": skill_name,
		"skillDescription": skill_description,
		"skillCondition": skill_condition if not skill_condition.is_empty() else "ALWAYS",
		"skillSpec": skill_spec.duplicate(true),
	}


func has_custom_skill_spec() -> bool:
	return not skill_spec.is_empty() and not str(skill_spec.get("effectType", "")).is_empty()


func has_custom_passive_spec() -> bool:
	return not passive_spec.is_empty() and not str(passive_spec.get("effectType", "")).is_empty()


func get_skill_target_mode() -> String:
	if has_custom_skill_spec():
		return str(skill_spec.get("targetMode", "SELF"))
	return ""


func requires_manual_skill_target() -> bool:
	var tm := get_skill_target_mode()
	return tm == "MANUAL_ENEMY" or tm == "MANUAL_ALLY" or tm == "MANUAL_ANY"


static func scale_level_to_factor(level: int) -> float:
	var clamped := clampi(level, 1, MODEL_SCALE_STEPS)
	return lerpf(MIN_MODEL_SCALE_FACTOR, MAX_MODEL_SCALE_FACTOR, float(clamped - 1) / float(MODEL_SCALE_STEPS - 1))


func get_model_scale_factor() -> float:
	return scale_level_to_factor(model_scale_level)


func get_star_level() -> int:
	return CardDef.rarity_to_stars(rarity)


func resolve_model_3d_path() -> String:
	if not model_3d_path.is_empty() and ResourceLoader.exists(model_3d_path):
		return model_3d_path
	var fac_slug := "candy"
	var norm_f := faction.strip_edges().to_upper()
	if norm_f in ["NƯỚC", "WATER"]:
		fac_slug = "ocean"
	elif norm_f in ["NGÔ", "CORN"]:
		fac_slug = "corn"
	elif norm_f in ["LỬA", "FIRE"]:
		fac_slug = "fire"
	elif norm_f in ["ĐẦM LẦY", "SWAMP"]:
		fac_slug = "swamp"
	elif norm_f in ["ĐỒNG BẰNG", "PLAINS"]:
		fac_slug = "plains"

	var candidates: Array[String] = []
	if not code.is_empty():
		var stem := code
		if stem.begins_with("custom_" + fac_slug + "_"):
			stem = stem.substr(("custom_" + fac_slug + "_").length())
		if stem.ends_with("_unit"):
			stem = stem.substr(0, stem.length() - 5)
		candidates.append("res://arena3d/creatures/%s/%s.glb" % [fac_slug, stem])
	if not artwork_path.is_empty():
		var fname := artwork_path.get_file().get_basename()
		if fname.ends_with("_x"):
			fname = fname.substr(0, fname.length() - 2)
		candidates.append("res://arena3d/creatures/%s/%s.glb" % [fac_slug, fname])
	for p in candidates:
		if ResourceLoader.exists(p):
			return p
	return ""


func get_required_tribute_stars() -> int:
	return CardDef.required_tribute_stars_for_rarity(rarity)
