class_name CardDef
extends Resource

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


func get_target_mode() -> String:
	if is_creature_card():
		return "EMPTY_LAND"
	return str(effect.get("target", "SINGLE_ENEMY"))


func requires_target() -> bool:
	if is_creature_card():
		return true
	var mode := get_target_mode()
	return mode == "SINGLE_ENEMY" or mode == "SINGLE_ALLY"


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
