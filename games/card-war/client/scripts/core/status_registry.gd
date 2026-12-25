class_name StatusRegistry
extends RefCounted

## Bảng đăng ký siêu dữ liệu (Metadata Registry) cho tất cả hiệu ứng trạng thái.
## Dùng chung cho Bài Phép, Kĩ năng chủ động, Nội tại và UI hiển thị.

const POLARITY_BUFF := "BUFF"
const POLARITY_DEBUFF := "DEBUFF"

const TICK_TURN_START := "TURN_START"
const TICK_TURN_END := "TURN_END"
const TICK_ON_CONSUME := "ON_CONSUME"

const BLOCK_ATTACK := "ATTACK"
const BLOCK_SKILL := "SKILL"
const BLOCK_RECALL := "RECALL"
const BLOCK_PASSIVE := "PASSIVE"
const BLOCK_HEAL := "HEAL"

const BURN := "BURN"
const POISON := "POISON"
const WET := "WET"
const CHILL := "CHILL"
const SHOCK := "SHOCK"
const REGEN := "REGEN"
const STUN := "STUN"
const DISARM := "DISARM"
const SKILL_LOCK := "SKILL_LOCK"
const SILENCE := "SILENCE"
const ROOT := "ROOT"
const ANTI_HEAL := "ANTI_HEAL"
const VULNERABLE := "VULNERABLE"
const FORTIFY := "FORTIFY"
const DAMAGE_IMMUNE := "DAMAGE_IMMUNE"
const SPELL_IMMUNE := "SPELL_IMMUNE"

static var _registry: Dictionary = {}


static func _ensure_init() -> void:
	if not _registry.is_empty():
		return
	_registry = {
		BURN: {
			"code": BURN,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_START,
			"tags": ["DOT", "FIRE", "ELEMENTAL", "DEBUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 3,
			"label": "THIÊU ĐỐT",
			"floating_text": "THIÊU ĐỐT!",
			"color": Color(1.0, 0.56, 0.18),
		},
		POISON: {
			"code": POISON,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_START,
			"tags": ["DOT", "TOXIC", "ELEMENTAL", "DEBUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 3,
			"label": "ĐỘC",
			"floating_text": "TRÚNG ĐỘC!",
			"color": Color(0.56, 0.94, 0.34),
		},
		WET: {
			"code": WET,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["WATER", "ELEMENTAL", "DEBUFF"],
			"blocks": [],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "ƯỚT",
			"floating_text": "BỊ ƯỚT!",
			"color": Color(0.24, 0.72, 1.0),
		},
		CHILL: {
			"code": CHILL,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["ICE", "STAT_DEBUFF", "ELEMENTAL", "DEBUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 2,
			"label": "GIÁ LẠNH",
			"floating_text": "GIÁ LẠNH!",
			"color": Color(0.58, 0.90, 1.0),
		},
		SHOCK: {
			"code": SHOCK,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_START,
			"tags": ["DOT", "ELECTRIC", "ELEMENTAL", "DEBUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 2,
			"label": "NHIỄM ĐIỆN",
			"floating_text": "NHIỄM ĐIỆN!",
			"color": Color(0.98, 0.90, 0.30),
		},
		REGEN: {
			"code": REGEN,
			"polarity": POLARITY_BUFF,
			"tick_timing": TICK_TURN_START,
			"tags": ["HOT", "HEAL", "BUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 3,
			"label": "HỒI PHỤC",
			"floating_text": "HỒI PHỤC!",
			"color": Color(0.32, 0.96, 0.58),
		},
		STUN: {
			"code": STUN,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["CROWD_CONTROL", "DEBUFF"],
			"blocks": [BLOCK_ATTACK, BLOCK_SKILL, BLOCK_RECALL],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "CHOÁNG",
			"floating_text": "CHOÁNG!",
			"color": Color(1.0, 0.86, 0.24),
		},
		DISARM: {
			"code": DISARM,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["CROWD_CONTROL", "DEBUFF"],
			"blocks": [BLOCK_ATTACK],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "CẤM ĐÁNH",
			"floating_text": "CẤM ĐÁNH!",
			"color": Color(1.0, 0.62, 0.28),
		},
		SKILL_LOCK: {
			"code": SKILL_LOCK,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["CROWD_CONTROL", "DEBUFF"],
			"blocks": [BLOCK_SKILL],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "KHÓA KN",
			"floating_text": "KHÓA KĨ NĂNG!",
			"color": Color(1.0, 0.36, 0.42),
		},
		SILENCE: {
			"code": SILENCE,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["CROWD_CONTROL", "PASSIVE_BLOCK", "DEBUFF"],
			"blocks": [BLOCK_PASSIVE],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "CÂM LẶNG",
			"floating_text": "CÂM LẶNG!",
			"color": Color(0.72, 0.54, 0.96),
		},
		ROOT: {
			"code": ROOT,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["CROWD_CONTROL", "DEBUFF"],
			"blocks": [BLOCK_RECALL],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "TRÓI CHÂN",
			"floating_text": "TRÓI CHÂN!",
			"color": Color(0.68, 0.50, 0.30),
		},
		ANTI_HEAL: {
			"code": ANTI_HEAL,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["HEAL_BLOCK", "DEBUFF"],
			"blocks": [BLOCK_HEAL],
			"input_fields": ["turns"],
			"default_value": 0,
			"label": "CẤM HỒI",
			"floating_text": "CẤM HỒI MÁU!",
			"color": Color(0.92, 0.28, 0.48),
		},
		VULNERABLE: {
			"code": VULNERABLE,
			"polarity": POLARITY_DEBUFF,
			"tick_timing": TICK_TURN_END,
			"tags": ["DAMAGE_AMP", "DEBUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 30,
			"label": "TRỌNG THƯƠNG",
			"floating_text": "TRỌNG THƯƠNG!",
			"color": Color(1.0, 0.34, 0.26),
		},
		FORTIFY: {
			"code": FORTIFY,
			"polarity": POLARITY_BUFF,
			"tick_timing": TICK_TURN_START,
			"tags": ["DAMAGE_REDUCE", "BUFF"],
			"blocks": [],
			"input_fields": ["turns", "value"],
			"default_value": 30,
			"label": "KIÊN CỐ",
			"floating_text": "KIÊN CỐ!",
			"color": Color(0.42, 0.78, 1.0),
		},
		DAMAGE_IMMUNE: {
			"code": DAMAGE_IMMUNE,
			"polarity": POLARITY_BUFF,
			"tick_timing": TICK_ON_CONSUME,
			"tags": ["IMMUNITY", "BUFF"],
			"blocks": [],
			"input_fields": ["charges"],
			"default_value": 0,
			"label": "MIỄN ST",
			"floating_text": "MIỄN SÁT THƯƠNG!",
			"color": Color(0.50, 0.92, 1.0),
		},
		SPELL_IMMUNE: {
			"code": SPELL_IMMUNE,
			"polarity": POLARITY_BUFF,
			"tick_timing": TICK_TURN_START,
			"tags": ["IMMUNITY", "BUFF"],
			"blocks": [],
			"input_fields": ["turns", "charges"],
			"default_value": 0,
			"label": "KHÁNG PHÉP",
			"floating_text": "KHÁNG PHÉP!",
			"color": Color(0.76, 0.62, 1.0),
		},
	}


static func get_status_meta(status_type: String) -> Dictionary:
	_ensure_init()
	var key := status_type.to_upper()
	if _registry.has(key):
		return _registry[key]
	return {}


static func is_known(status_type: String) -> bool:
	_ensure_init()
	return _registry.has(status_type.to_upper())


static func get_polarity(status_type: String) -> String:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return POLARITY_DEBUFF
	return str(meta.get("polarity", POLARITY_DEBUFF))


static func is_debuff(status_type: String) -> bool:
	return get_polarity(status_type) == POLARITY_DEBUFF


static func is_buff(status_type: String) -> bool:
	return get_polarity(status_type) == POLARITY_BUFF


static func get_tick_timing(status_type: String) -> String:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return TICK_TURN_START
	return str(meta.get("tick_timing", TICK_TURN_START))


static func has_tag(status_type: String, tag: String) -> bool:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return false
	var target_tag := tag.to_upper()
	var tags: Array = meta.get("tags", [])
	for t in tags:
		if str(t) == target_tag:
			return true
	return false


static func is_elemental(status_type: String) -> bool:
	return has_tag(status_type, "ELEMENTAL")


static func blocks_action(status_type: String, action: String) -> bool:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return false
	var target_action := action.to_upper()
	var blocks: Array = meta.get("blocks", [])
	for b in blocks:
		if str(b) == target_action:
			return true
	return false


static func get_default_value(status_type: String) -> int:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return 0
	return int(meta.get("default_value", 0))


static func get_label(status_type: String) -> String:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return status_type
	return str(meta.get("label", status_type))


static func get_floating_text(status_type: String) -> String:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return status_type + "!"
	return str(meta.get("floating_text", status_type + "!"))


static func get_color(status_type: String) -> Color:
	var meta := get_status_meta(status_type)
	if meta.is_empty():
		return Color(1.0, 0.70, 0.35)
	return meta.get("color", Color(1.0, 0.70, 0.35)) as Color


static func list_all_codes() -> Array[String]:
	_ensure_init()
	var out: Array[String] = []
	for key in _registry.keys():
		out.append(str(key))
	return out


static func list_by_polarity(polarity: String) -> Array[Dictionary]:
	_ensure_init()
	var target_pol := polarity.to_upper()
	var out: Array[Dictionary] = []
	for key in _registry.keys():
		var meta: Dictionary = _registry[key]
		if str(meta.get("polarity", "")) == target_pol:
			out.append(meta)
	return out
