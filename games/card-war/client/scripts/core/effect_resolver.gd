class_name EffectResolver
extends RefCounted

## Bộ tính toán sát thương, giáp, hồi máu và hiệu ứng trạng thái thuần túy.


static func calculate_damage(raw_damage: int, target: CreatureInstance, armor_pierce: bool = false) -> int:
	if raw_damage <= 0:
		return 0
	if armor_pierce:
		return raw_damage
	return maxi(1, raw_damage - target.defense)


static func apply_damage(target: CreatureInstance, raw_damage: int, armor_pierce: bool = false) -> Dictionary:
	if target == null or not target.is_alive() or raw_damage <= 0:
		return {"final_damage": 0, "shield_absorbed": 0, "hp_damage": 0, "died": false, "immune": false}

	if consume_damage_immune(target):
		return {"final_damage": 0, "shield_absorbed": 0, "hp_damage": 0, "died": false, "immune": true, "immune_type": "DAMAGE_IMMUNE"}

	var effective := calculate_damage(raw_damage, target, armor_pierce)
	var shield_absorbed := mini(target.shield, effective)
	target.shield -= shield_absorbed
	var remaining := effective - shield_absorbed
	var hp_damage := mini(target.hp, remaining)
	target.hp = maxi(0, target.hp - remaining)
	var died := target.hp == 0

	if died:
		target.shield = 0
		target.statuses.clear()

	return {
		"final_damage": effective,
		"shield_absorbed": shield_absorbed,
		"hp_damage": hp_damage,
		"died": died,
		"immune": false,
	}


static func consume_damage_immune(target: CreatureInstance) -> bool:
	return _consume_charged_status(target, "DAMAGE_IMMUNE")


static func consume_spell_immune(target: CreatureInstance) -> bool:
	return _consume_charged_status(target, "SPELL_IMMUNE")


static func _consume_charged_status(target: CreatureInstance, status_type: String) -> bool:
	if target == null or not target.is_alive():
		return false
	for i in range(target.statuses.size()):
		var s: Dictionary = target.statuses[i]
		if str(s.get("type", "")) != status_type:
			continue
		var charges := int(s.get("charges", 0))
		var turns := int(s.get("turns", 0))
		if charges > 0:
			charges -= 1
			s["charges"] = charges
			if charges <= 0 and turns <= 0:
				target.statuses.remove_at(i)
			return true
		if turns > 0:
			return true
	return false


static func apply_heal(target: CreatureInstance, amount: int) -> int:
	if target == null or not target.is_alive() or amount <= 0:
		return 0
	var before := target.hp
	target.hp = mini(target.max_hp, target.hp + amount)
	return target.hp - before


static func apply_max_hp_buff(target: CreatureInstance, amount: int) -> int:
	if target == null or not target.is_alive() or amount <= 0:
		return 0
	target.max_hp += amount
	target.hp = mini(target.max_hp, target.hp + amount)
	return amount


static func apply_shield(target: CreatureInstance, amount: int) -> int:
	if target == null or not target.is_alive() or amount <= 0:
		return 0
	target.shield += amount
	return amount


static func apply_atk_buff(target: CreatureInstance, amount: int) -> int:
	if target == null or not target.is_alive() or amount == 0:
		return 0
	var before := target.atk
	target.atk = maxi(1, target.atk + amount)
	return target.atk - before


static func apply_def_buff(target: CreatureInstance, amount: int) -> int:
	if target == null or not target.is_alive() or amount == 0:
		return 0
	var before := target.defense
	target.defense = maxi(0, target.defense + amount)
	return target.defense - before


static func apply_status(target: CreatureInstance, status_type: String, turns: int, value: int, charges: int = 0) -> Dictionary:
	if target == null or not target.is_alive() or status_type.is_empty() or (turns <= 0 and charges <= 0):
		return {"applied": false, "immune": false}
	if target.is_immune_to(status_type):
		return {"applied": false, "immune": true}
	for s in target.statuses:
		if str(s.get("type", "")) == status_type:
			s["turns"] = maxi(int(s.get("turns", 0)), turns)
			s["value"] = maxi(int(s.get("value", 0)), value)
			s["charges"] = maxi(int(s.get("charges", 0)), charges)
			return {"applied": true, "immune": false}
	target.statuses.append({
		"type": status_type,
		"turns": turns,
		"value": value,
		"charges": charges,
	})
	return {"applied": true, "immune": false}


static func tick_statuses(target: CreatureInstance) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if target == null or not target.is_alive() or target.statuses.is_empty():
		return events

	var next_statuses: Array[Dictionary] = []
	for s in target.statuses:
		if not target.is_alive():
			break
		var s_type := str(s.get("type", ""))
		var s_val := int(s.get("value", 0))
		var s_turns := int(s.get("turns", 0))
		var s_charges := int(s.get("charges", 0))
		if (s_type == "BURN" or s_type == "POISON") and s_val > 0:
			var dmg_res := apply_damage(target, s_val, true)
			if not bool(dmg_res.get("immune", false)):
				events.append({
					"status_type": s_type,
					"hp_damage": dmg_res["hp_damage"],
					"shield_absorbed": dmg_res["shield_absorbed"],
					"died": dmg_res["died"],
				})
		# SKILL_LOCK giảm ở CUỐI lượt của đơn vị bị khóa để không hết hạn trước bước Kĩ năng!
		if s_type == "SKILL_LOCK":
			next_statuses.append({
				"type": s_type,
				"turns": s_turns,
				"value": s_val,
				"charges": s_charges,
			})
			continue
		if s_turns > 0:
			s_turns -= 1
		var keep := (s_turns > 0) or (s_turns <= 0 and s_charges > 0)
		if keep and target.is_alive():
			next_statuses.append({
				"type": s_type,
				"turns": s_turns,
				"value": s_val,
				"charges": s_charges,
			})

	if target.is_alive():
		target.statuses = next_statuses
	else:
		target.statuses.clear()
	return events


static func tick_end_of_turn_statuses(target: CreatureInstance) -> void:
	if target == null or not target.is_alive() or target.statuses.is_empty():
		return
	var next_statuses: Array[Dictionary] = []
	for s in target.statuses:
		var s_type := str(s.get("type", ""))
		var s_turns := int(s.get("turns", 0))
		if s_type == "SKILL_LOCK":
			s_turns -= 1
			if s_turns <= 0:
				continue
			var updated := s.duplicate(true)
			updated["turns"] = s_turns
			next_statuses.append(updated)
		else:
			next_statuses.append(s)
	target.statuses = next_statuses
