class_name CreatureDef
extends Resource

## Định nghĩa Sinh vật / Quái thú (không dùng Energy).
## Có Nội tại (kích hoạt ngay khi đặt xuống Land) và Kĩ năng đặc biệt (dùng ở bước Kĩ năng).

@export var code: String = ""
@export var display_name: String = ""
@export var faction: String = "ĐỒNG BẰNG" # ĐỒNG BẰNG, NGÔ, ĐẦM LẦY, LỬA
@export var base_hp: int = 35
@export var base_atk: int = 8
@export var base_def: int = 2
@export var rarity: String = "THƯỜNG"
@export var sprite_key: String = ""
@export var artwork_path: String = ""
## Độ lớn model khi đặt xuống sân: thang 1..10 (1 = 50% kích thước chuẩn, 10 = 100% kích thước tối đa hiện tại).
@export_range(1, 10) var model_scale_level: int = 10

const MIN_MODEL_SCALE_FACTOR := 0.5
const MAX_MODEL_SCALE_FACTOR := 1.0
const MODEL_SCALE_STEPS := 10
const ANIM_VARIANT_COUNT := 4

const ANIM_IDLE_STYLES := [
	{"id": 1, "label": "1. Hít thở nhẹ (Mặc định)"},
	{"id": 2, "label": "2. Lơ lửng bay bổng"},
	{"id": 3, "label": "3. Nhảy nhót năng động"},
	{"id": 4, "label": "4. Lắc lư đe dọa"},
]
const ANIM_ATTACK_STYLES := [
	{"id": 1, "label": "1. Lao tới húc (Mặc định)"},
	{"id": 2, "label": "2. Nhảy bổ đập xuống"},
	{"id": 3, "label": "3. Xoay lốc 360°"},
	{"id": 4, "label": "4. Liên hoàn 2 nhịp"},
]
const ANIM_HIT_STYLES := [
	{"id": 1, "label": "1. Giật lùi lắc ngang (Mặc định)"},
	{"id": 2, "label": "2. Hất tung lên cao"},
	{"id": 3, "label": "3. Choáng váng lảo đảo"},
	{"id": 4, "label": "4. Ép bẹp chịu lực"},
]
const ANIM_DEATH_STYLES := [
	{"id": 1, "label": "1. Ngã nghiêng tan biến (Mặc định)"},
	{"id": 2, "label": "2. Xoáy lốc hút mất"},
	{"id": 3, "label": "3. Nổ tung phồng vỡ"},
	{"id": 4, "label": "4. Đổ sập tan cát"},
]

@export_range(1, 4) var anim_idle: int = 1
@export_range(1, 4) var anim_attack: int = 1
@export_range(1, 4) var anim_hit: int = 1
@export_range(1, 4) var anim_death: int = 1

## Nội tại (kĩ năng thụ động)
@export var passive_code: String = ""
@export var passive_name: String = ""
@export var passive_description: String = ""

## Kĩ năng đặc biệt (kĩ năng chủ động kích hoạt ở bước SKILL trước khi tấn công)
@export var skill_code: String = ""
@export var skill_name: String = ""
@export var skill_description: String = ""
@export var skill_condition: String = "" # VD: ALWAYS, LOW_HP_50, NEED_ALLY, ONCE_PER_MATCH, COOLDOWN_2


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
	res.model_scale_level = clampi(int(d.get("modelScaleLevel", d.get("model_scale_level", 10))), 1, MODEL_SCALE_STEPS)
	res.anim_idle = clampi(int(d.get("animIdle", d.get("anim_idle", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_attack = clampi(int(d.get("animAttack", d.get("anim_attack", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_hit = clampi(int(d.get("animHit", d.get("anim_hit", 1))), 1, ANIM_VARIANT_COUNT)
	res.anim_death = clampi(int(d.get("animDeath", d.get("anim_death", 1))), 1, ANIM_VARIANT_COUNT)
	res.passive_code = str(d.get("passiveCode", d.get("passive_code", "")))
	res.passive_name = str(d.get("passiveName", d.get("passive_name", "")))
	res.passive_description = str(d.get("passiveDescription", d.get("passive_description", "")))
	res.skill_code = str(d.get("skillCode", d.get("skill_code", "")))
	res.skill_name = str(d.get("skillName", d.get("skill_name", "")))
	res.skill_description = str(d.get("skillDescription", d.get("skill_description", "")))
	res.skill_condition = str(d.get("skillCondition", d.get("skill_condition", "ALWAYS")))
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
		"modelScaleLevel": clampi(model_scale_level, 1, MODEL_SCALE_STEPS),
		"animIdle": clampi(anim_idle, 1, ANIM_VARIANT_COUNT),
		"animAttack": clampi(anim_attack, 1, ANIM_VARIANT_COUNT),
		"animHit": clampi(anim_hit, 1, ANIM_VARIANT_COUNT),
		"animDeath": clampi(anim_death, 1, ANIM_VARIANT_COUNT),
		"passiveCode": passive_code,
		"passiveName": passive_name,
		"passiveDescription": passive_description,
		"skillCode": skill_code,
		"skillName": skill_name,
		"skillDescription": skill_description,
		"skillCondition": skill_condition if not skill_condition.is_empty() else "ALWAYS",
	}


static func scale_level_to_factor(level: int) -> float:
	var clamped := clampi(level, 1, MODEL_SCALE_STEPS)
	return lerpf(MIN_MODEL_SCALE_FACTOR, MAX_MODEL_SCALE_FACTOR, float(clamped - 1) / float(MODEL_SCALE_STEPS - 1))


func get_model_scale_factor() -> float:
	return scale_level_to_factor(model_scale_level)
