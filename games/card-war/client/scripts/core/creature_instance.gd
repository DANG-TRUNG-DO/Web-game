class_name CreatureInstance
extends RefCounted

var id: String = ""
var team: String = "PLAYER" # PLAYER or ENEMY
var slot_index: int = 0
var def: CreatureDef

var max_hp: int = 35
var hp: int = 35
var atk: int = 8
var defense: int = 2
var shield: int = 0
## Array of Dictionaries: {"type": "BURN"|"POISON", "turns": int, "value": int}
var statuses: Array[Dictionary] = []


func _init(p_id: String, p_team: String, p_slot: int, p_def: CreatureDef) -> void:
	id = p_id
	team = p_team
	slot_index = p_slot
	def = p_def
	max_hp = p_def.base_hp
	hp = p_def.base_hp
	atk = p_def.base_atk
	defense = p_def.base_def
	shield = 0
	statuses = []


func is_alive() -> bool:
	return hp > 0


func hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(hp) / float(max_hp)


func has_status(status_type: String) -> bool:
	for s in statuses:
		if str(s.get("type", "")) == status_type:
			return true
	return false
