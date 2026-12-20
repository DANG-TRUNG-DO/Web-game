class_name CreatureInstance
extends RefCounted

var id: String = ""
var team: String = "PLAYER" # PLAYER hoặc ENEMY
var land_index: int = 0 # 0..4
var def: CreatureDef
var source_card: CardDef

var max_hp: int = 35
var hp: int = 35
var atk: int = 8
var defense: int = 2
var shield: int = 0
## Danh sách hiệu ứng: {"type": "BURN"|"POISON", "turns": int, "value": int}
var statuses: Array[Dictionary] = []

## Trạng thái trong lượt & kĩ năng
var summoned_this_turn: bool = false
var has_attacked_this_turn: bool = false
var skill_used_this_turn: bool = false
var skill_cooldown_left: int = 0
var skill_used_in_match: bool = false
var temp_atk_bonus_this_turn: int = 0
var pending_summon_passive: bool = false
## Lưu các buff nội tại đã cấp cho đồng minh khi vừa đặt xuống (để hoàn tác nếu thu hồi)
var granted_ally_atk_buffs: Array[Dictionary] = []


func _init(p_id: String, p_team: String, p_land: int, p_def: CreatureDef, p_card: CardDef = null) -> void:
	id = p_id
	team = p_team
	land_index = p_land
	def = p_def
	source_card = p_card
	max_hp = p_def.base_hp
	hp = p_def.base_hp
	atk = p_def.base_atk
	defense = p_def.base_def
	shield = 0
	statuses = []
	summoned_this_turn = true


func is_alive() -> bool:
	return hp > 0


func hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(hp) / float(max_hp)


func get_effective_atk() -> int:
	return maxi(1, atk + temp_atk_bonus_this_turn)


func has_status(status_type: String) -> bool:
	for s in statuses:
		if str(s.get("type", "")) == status_type:
			return true
	return false


func is_immune_to(status_type: String) -> bool:
	match def.passive_code:
		"TOUGH_HUSK":
			return status_type == "BURN"
		"BLAZING_AURA", "VENOM_SKIN":
			return status_type == "POISON"
		"PYRO_SCALE":
			return status_type == "BURN" or status_type == "POISON"
		_:
			return false
