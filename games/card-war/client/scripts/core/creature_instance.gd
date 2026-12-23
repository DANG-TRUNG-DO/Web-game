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
## Danh sách hiệu ứng: {"type": String, "turns": int, "value": int, "charges": int}
var statuses: Array[Dictionary] = []
## Danh sách bộ điều chỉnh chỉ số tạm thời / aura:
## {"id": String, "stat": "ATK"|"DEF", "op": "ADD"|"SET", "value": int, "turns": int, "tick_timing": "TURN_END"|"TURN_START", "source": String}
var stat_modifiers: Array[Dictionary] = []
var _next_mod_uid: int = 1

## Trạng thái trong lượt & kĩ năng
var summoned_this_turn: bool = false
var summoned_by_tribute: bool = false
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
	stat_modifiers = []
	_next_mod_uid = 1
	summoned_this_turn = true
	summoned_by_tribute = false


func is_alive() -> bool:
	return hp > 0


func get_star_level() -> int:
	if source_card != null and not source_card.rarity.strip_edges().is_empty():
		return source_card.get_star_level()
	if def != null:
		return def.get_star_level()
	return 1


func hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(hp) / float(max_hp)


func get_effective_atk() -> int:
	var has_set := false
	var last_set_val := atk
	var add_sum := 0
	for m in stat_modifiers:
		if str(m.get("stat", "")).to_upper() != "ATK":
			continue
		if str(m.get("op", "ADD")).to_upper() == "SET":
			has_set = true
			last_set_val = int(m.get("value", 0))
		else:
			add_sum += int(m.get("value", 0))
	var chill_pen := 0
	if has_status(StatusRegistry.CHILL):
		chill_pen = get_status_value(StatusRegistry.CHILL, StatusRegistry.get_default_value(StatusRegistry.CHILL))
	if has_set:
		return maxi(1, last_set_val - chill_pen)
	return maxi(1, atk + temp_atk_bonus_this_turn + add_sum - chill_pen)


func get_effective_defense() -> int:
	var has_set := false
	var last_set_val := defense
	var add_sum := 0
	for m in stat_modifiers:
		if str(m.get("stat", "")).to_upper() != "DEF":
			continue
		if str(m.get("op", "ADD")).to_upper() == "SET":
			has_set = true
			last_set_val = int(m.get("value", 0))
		else:
			add_sum += int(m.get("value", 0))
	if has_set:
		return maxi(0, last_set_val)
	return maxi(0, defense + add_sum)


func add_stat_modifier(
	stat: String,
	op: String,
	value: int,
	turns: int,
	tick_timing: String = "",
	source: String = ""
) -> Dictionary:
	var st := stat.to_upper()
	if st != "ATK" and st != "DEF":
		st = "ATK"
	var norm_op := "SET" if op.to_upper() == "SET" else "ADD"
	var timing := tick_timing.to_upper()
	if timing.is_empty():
		if st == "DEF" and norm_op == "ADD" and value > 0:
			timing = StatusRegistry.TICK_TURN_START
		else:
			timing = StatusRegistry.TICK_TURN_END
	var entry := {
		"id": "M_%d" % _next_mod_uid,
		"stat": st,
		"op": norm_op,
		"value": value,
		"turns": turns,
		"tick_timing": timing,
		"source": source,
	}
	_next_mod_uid += 1
	stat_modifiers.append(entry)
	return entry


func remove_stat_modifiers_by_source(source: String) -> int:
	if source.is_empty() or stat_modifiers.is_empty():
		return 0
	var kept: Array[Dictionary] = []
	var removed := 0
	for m in stat_modifiers:
		if str(m.get("source", "")) == source:
			removed += 1
		else:
			kept.append(m)
	stat_modifiers = kept
	return removed


func remove_stat_modifiers_by_source_prefix(prefix: String) -> int:
	if prefix.is_empty() or stat_modifiers.is_empty():
		return 0
	var kept: Array[Dictionary] = []
	var removed := 0
	for m in stat_modifiers:
		if str(m.get("source", "")).begins_with(prefix):
			removed += 1
		else:
			kept.append(m)
	stat_modifiers = kept
	return removed


func tick_stat_modifiers(timing: String) -> void:
	if stat_modifiers.is_empty():
		return
	var norm_timing := timing.to_upper()
	var kept: Array[Dictionary] = []
	for m in stat_modifiers:
		var t := int(m.get("turns", 0))
		if t < 0:
			kept.append(m)
			continue
		if str(m.get("tick_timing", StatusRegistry.TICK_TURN_END)).to_upper() == norm_timing:
			t -= 1
			if t <= 0:
				continue
			var updated: Dictionary = m.duplicate(true)
			updated["turns"] = t
			kept.append(updated)
		else:
			kept.append(m)
	stat_modifiers = kept


func has_status(status_type: String) -> bool:
	var norm := status_type.to_upper()
	for s in statuses:
		if str(s.get("type", "")).to_upper() == norm:
			return true
	return false


func remove_status(status_type: String) -> bool:
	if status_type.is_empty() or statuses.is_empty():
		return false
	var norm := status_type.to_upper()
	var kept: Array[Dictionary] = []
	var removed := false
	for s in statuses:
		if str(s.get("type", "")).to_upper() == norm:
			removed = true
		else:
			kept.append(s)
	statuses = kept
	return removed


func get_status_entry(status_type: String) -> Dictionary:
	var norm := status_type.to_upper()
	for s in statuses:
		if str(s.get("type", "")).to_upper() == norm:
			return s
	return {}


func get_status_value(status_type: String, fallback: int = 0) -> int:
	var entry := get_status_entry(status_type)
	if entry.is_empty():
		return fallback
	var v := int(entry.get("value", 0))
	return v if v > 0 else fallback


func has_status_tag(tag: String) -> bool:
	for s in statuses:
		if StatusRegistry.has_tag(str(s.get("type", "")), tag):
			return true
	return false


func is_blocked(action: String) -> bool:
	for s in statuses:
		if StatusRegistry.blocks_action(str(s.get("type", "")), action):
			return true
	return false


func is_immune_to(status_type: String) -> bool:
	if is_blocked(StatusRegistry.BLOCK_PASSIVE):
		return false
	var norm := status_type.to_upper()
	match def.passive_code:
		"TOUGH_HUSK":
			return norm == "BURN"
		"BLAZING_AURA", "VENOM_SKIN":
			return norm == "POISON"
		"PYRO_SCALE":
			return norm == "BURN" or norm == "POISON"
		_:
			return false
