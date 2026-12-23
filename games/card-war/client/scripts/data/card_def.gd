class_name CardDef
extends Resource

const SpellSpecScript = preload("res://scripts/core/spell_spec.gd")

## Lá bài trên tay gồm 2 nhóm chính (không dùng Energy):
## - CREATURE: Lá bài quái vật, kéo thả để đặt lên Land trống ở bước ĐẶT QUÁI VẬT.
## - SPELL: Lá bài phép, sử dụng ở bước DÙNG PHÉP.

@export var code: String = ""
@export var display_name: String = ""
@export var card_type: String = "SPELL" # CREATURE | SPELL
@export var creature_code: String = "" # Chỉ dùng khi card_type == "CREATURE"
@export var power: int = 0
@export var rarity: String = "THƯỜNG"
@export var artwork_key: String = ""
@export var artwork_path: String = "" # Đường dẫn file ảnh PNG/JPG/WebP tùy chỉnh (VD: user://custom_art/...)
@export var description: String = ""
@export var effect: Dictionary = {}


func is_creature_card() -> bool:
	return card_type == "CREATURE"


func is_spell_card() -> bool:
	return card_type == "SPELL"


static func rarity_to_stars(rarity_str: String) -> int:
	match rarity_str.strip_edges().to_upper():
		"THƯỜNG", "NORMAL", "COMMON", "1", "1*":
			return 1
		"HIẾM", "RARE", "2", "2*":
			return 2
		"SỬ THI", "EPIC", "3", "3*":
			return 3
		"HUYỀN THOẠI", "LEGENDARY", "4", "4*":
			return 4
		"THẦN THOẠI", "MYTHIC", "5", "5*":
			return 5
		_:
			return 1


static func required_tribute_stars_for_rarity(rarity_str: String) -> int:
	return maxi(0, rarity_to_stars(rarity_str) - 1)


func get_star_level() -> int:
	return rarity_to_stars(rarity)


func get_required_tribute_stars() -> int:
	if not is_creature_card():
		return 0
	return required_tribute_stars_for_rarity(rarity)


func get_spell_spec() -> Dictionary:
	return SpellSpecScript.normalize(effect, power)


func get_target_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_creature_card():
		return out
	var spec := get_spell_spec()
	var raw_slots: Variant = spec.get("targetSlots", [])
	if raw_slots is Array:
		for item in raw_slots as Array:
			if item is Dictionary:
				var copy: Dictionary = (item as Dictionary).duplicate(true)
				out.append(copy)
	return out


func get_target_mode() -> String:
	if is_creature_card():
		return "EMPTY_LAND"
	var raw_ver: Variant = effect.get("schemaVersion", 1)
	var schema_ver := int(raw_ver) if (raw_ver is int or raw_ver is float) else 1
	if schema_ver < 2:
		var raw_tgt: Variant = effect.get("target", "SINGLE_ENEMY")
		return "SINGLE_ENEMY" if raw_tgt == null else str(raw_tgt)
	var slots := get_target_slots()
	if slots.size() >= 2:
		return "TWO_TARGETS"
	if slots.size() == 1:
		var flt := str(slots[0].get("filter", "ENEMY_CREATURE")).to_upper()
		if flt == "ALLY_CREATURE":
			return "SINGLE_ALLY"
		if flt == "ANY_CREATURE":
			return "SINGLE_ANY"
		if flt == "ENEMY_LAND":
			return "SINGLE_ENEMY_LAND"
		if flt == "ALLY_LAND":
			return "SINGLE_ALLY_LAND"
		if flt == "ANY_LAND":
			return "SINGLE_ANY_LAND"
		return "SINGLE_ENEMY"
	var spec := get_spell_spec()
	var raw_steps: Variant = spec.get("steps", [])
	if raw_steps is Array:
		for item in raw_steps as Array:
			if item is Dictionary and str((item as Dictionary).get("role", "EFFECT")) == SpellSpecScript.ROLE_EFFECT:
				return str((item as Dictionary).get("targetMode", "NONE"))
	return "NONE"


func requires_target() -> bool:
	if is_creature_card():
		return true
	return not get_target_slots().is_empty()


static func from_dict(d: Dictionary) -> CardDef:
	var res := CardDef.new()
	res.code = str(d.get("code", ""))
	res.display_name = str(d.get("name", d.get("displayName", res.code)))
	res.card_type = str(d.get("cardType", d.get("card_type", "SPELL")))
	res.creature_code = str(d.get("creatureCode", d.get("creature_code", "")))
	res.power = int(d.get("power", 0))
	res.rarity = str(d.get("rarity", "THƯỜNG"))
	res.artwork_key = str(d.get("artworkKey", d.get("artwork_key", res.code)))
	res.artwork_path = str(d.get("artworkPath", d.get("artwork_path", "")))
	res.description = str(d.get("description", ""))
	var eff = d.get("effect", d.get("effectJson", {}))
	res.effect = eff.duplicate(true) if eff is Dictionary else {}
	if res.creature_code.is_empty() and res.effect.has("creatureCode"):
		res.creature_code = str(res.effect["creatureCode"])
	return res


func to_dict() -> Dictionary:
	return {
		"code": code,
		"name": display_name,
		"cardType": card_type,
		"creatureCode": creature_code,
		"power": power,
		"rarity": rarity,
		"artworkKey": artwork_key if not artwork_key.is_empty() else code,
		"artworkPath": artwork_path,
		"description": description,
		"effect": effect.duplicate(true),
	}
