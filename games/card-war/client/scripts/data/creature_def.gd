class_name CreatureDef
extends Resource

@export var code: String = ""
@export var display_name: String = ""
@export var faction: String = "PLAINS" # PLAINS, CORN, SWAMP, FLAME
@export var base_hp: int = 35
@export var base_atk: int = 8
@export var base_def: int = 2
@export var rarity: String = "COMMON"
@export var sprite_key: String = ""
@export var passive_code: String = ""
@export var passive_description: String = ""


static func from_dict(d: Dictionary) -> CreatureDef:
	var res := CreatureDef.new()
	res.code = str(d.get("code", ""))
	res.display_name = str(d.get("name", d.get("displayName", res.code)))
	res.faction = str(d.get("faction", "PLAINS"))
	res.base_hp = int(d.get("baseHp", d.get("base_hp", 35)))
	res.base_atk = int(d.get("baseAtk", d.get("base_atk", 8)))
	res.base_def = int(d.get("baseDef", d.get("base_def", 2)))
	res.rarity = str(d.get("rarity", "COMMON"))
	res.sprite_key = str(d.get("spriteKey", d.get("sprite_key", res.code)))
	res.passive_code = str(d.get("passiveCode", d.get("passive_code", "")))
	res.passive_description = str(d.get("passiveDescription", d.get("passive_description", "")))
	return res
