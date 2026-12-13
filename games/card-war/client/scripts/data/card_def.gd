class_name CardDef
extends Resource

## Card types: ATTACK, SPELL, BUFF
@export var code: String = ""
@export var display_name: String = ""
@export var card_type: String = "ATTACK"
@export var energy_cost: int = 1
@export var power: int = 0
@export var rarity: String = "COMMON"
@export var artwork_key: String = ""
@export var description: String = ""
## Structured effect dictionary:
## target: SINGLE_ENEMY | ALL_ENEMIES | SINGLE_ALLY | ALL_ALLIES | NONE
## status: BURN | POISON | ""
## status_turns: int
## status_value: int
## shield: int
## heal: int
## atk_buff: int
## lifesteal: int
## draw: int
## armor_pierce: bool
@export var effect: Dictionary = {}


func get_target_mode() -> String:
	return str(effect.get("target", "SINGLE_ENEMY"))


func requires_target() -> bool:
	var mode := get_target_mode()
	return mode == "SINGLE_ENEMY" or mode == "SINGLE_ALLY"


func requires_attacker() -> bool:
	return card_type == "ATTACK"


static func from_dict(d: Dictionary) -> CardDef:
	var res := CardDef.new()
	res.code = str(d.get("code", ""))
	res.display_name = str(d.get("name", d.get("displayName", res.code)))
	res.card_type = str(d.get("cardType", d.get("card_type", "ATTACK")))
	res.energy_cost = int(d.get("energyCost", d.get("energy_cost", 1)))
	res.power = int(d.get("power", 0))
	res.rarity = str(d.get("rarity", "COMMON"))
	res.artwork_key = str(d.get("artworkKey", d.get("artwork_key", res.code)))
	res.description = str(d.get("description", ""))
	var eff = d.get("effect", d.get("effectJson", {}))
	res.effect = eff.duplicate(true) if eff is Dictionary else {}
	return res
