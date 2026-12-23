class_name EffectResolver
extends RefCounted

## Bộ tính toán sát thương, giáp, hồi máu và hiệu ứng trạng thái thuần túy.

const CHANNEL_COMBAT_ATTACK := "COMBAT_ATTACK"
const CHANNEL_ACTIVE_SKILL := "ACTIVE_SKILL"
const CHANNEL_SPELL := "SPELL"
const CHANNEL_STATUS_DOT := "STATUS_DOT"
const CHANNEL_LAND_HAZARD := "LAND_HAZARD"
const CHANNEL_REACTION := "REACTION"


static func normalize_channel(channel: String) -> String:
	var ch := channel.strip_edges().to_upper()
	match ch:
		"", "ATTACK":
			return CHANNEL_COMBAT_ATTACK
		"SKILL":
			return CHANNEL_ACTIVE_SKILL
		"BURN", "POISON", "SHOCK":
			return CHANNEL_STATUS_DOT
		_:
			return ch


static func channel_triggers_damage_immune(channel: String) -> bool:
	var ch := normalize_channel(channel)
	return ch == CHANNEL_COMBAT_ATTACK or ch == CHANNEL_ACTIVE_SKILL or ch == CHANNEL_SPELL


static func calculate_damage(
	raw_damage: int,
	target: CreatureInstance,
	armor_pierce: bool = false,
	channel: String = CHANNEL_COMBAT_ATTACK
) -> int:
	if raw_damage <= 0:
		return 0
	var base := raw_damage if armor_pierce else maxi(1, raw_damage - target.get_effective_defense())
	if normalize_channel(channel) == CHANNEL_STATUS_DOT:
		return base
	var vuln_pct := target.get_status_value(StatusRegistry.VULNERABLE, 0)
	if vuln_pct == 0 and target.has_status(StatusRegistry.VULNERABLE):
		vuln_pct = StatusRegistry.get_default_value(StatusRegistry.VULNERABLE)
	var fortify_pct := target.get_status_value(StatusRegistry.FORTIFY, 0)
	if fortify_pct == 0 and target.has_status(StatusRegistry.FORTIFY):
		fortify_pct = StatusRegistry.get_default_value(StatusRegistry.FORTIFY)
	var pct := clampi(100 + vuln_pct - fortify_pct, 25, 300)
	if pct == 100:
		return base
	@warning_ignore("integer_division")
	var scaled := (base * pct + 50) / 100
	return maxi(1, scaled)


static func apply_damage(
	target: CreatureInstance,
	raw_damage: int,
	armor_pierce: bool = false,
	channel: String = CHANNEL_COMBAT_ATTACK
) -> Dictionary:
	if target == null or not target.is_alive() or raw_damage <= 0:
		return {
			"final_damage": 0,
			"shield_absorbed": 0,
			"hp_damage": 0,
			"died": false,
			"immune": false,
			"was_silenced": false,
		}

	var ch := normalize_channel(channel)
	var was_silenced := target.is_blocked(StatusRegistry.BLOCK_PASSIVE)
	if channel_triggers_damage_immune(ch) and consume_damage_immune(target):
		return {
			"final_damage": 0,
			"shield_absorbed": 0,
			"hp_damage": 0,
			"died": false,
			"immune": true,
			"immune_type": StatusRegistry.DAMAGE_IMMUNE,
			"was_silenced": was_silenced,
		}

	var effective := calculate_damage(raw_damage, target, armor_pierce, ch)
	var shield_absorbed := mini(target.shield, effective)
	target.shield -= shield_absorbed
	var remaining := effective - shield_absorbed
	var hp_damage := mini(target.hp, remaining)
	target.hp = maxi(0, target.hp - remaining)
	var died := target.hp == 0

	if died:
		target.shield = 0
		target.statuses.clear()
		target.stat_modifiers.clear()

	return {
		"final_damage": effective,
		"shield_absorbed": shield_absorbed,
		"hp_damage": hp_damage,
		"died": died,
		"immune": false,
		"was_silenced": was_silenced,
	}


static func consume_damage_immune(target: CreatureInstance) -> bool:
	return _consume_charged_status(target, StatusRegistry.DAMAGE_IMMUNE)


static func consume_spell_immune(target: CreatureInstance) -> bool:
	return _consume_charged_status(target, StatusRegistry.SPELL_IMMUNE)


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
	if target.is_blocked(StatusRegistry.BLOCK_HEAL):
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


static func apply_timed_stat_modifier(
	target: CreatureInstance,
	stat: String,
	op: String,
	value: int,
	turns: int,
	tick_timing: String = "",
	source: String = ""
) -> int:
	if target == null or not target.is_alive():
		return 0
	var st := stat.to_upper()
	var before := target.get_effective_defense() if st == "DEF" else target.get_effective_atk()
	target.add_stat_modifier(st, op, value, turns, tick_timing, source)
	var after := target.get_effective_defense() if st == "DEF" else target.get_effective_atk()
	return after - before


static func cleanse_statuses(
	target: CreatureInstance,
	polarity: String = StatusRegistry.POLARITY_DEBUFF,
	tag_filter: String = "",
	max_remove: int = 0
) -> Array[String]:
	var removed: Array[String] = []
	if target == null or not target.is_alive() or target.statuses.is_empty():
		return removed
	var norm_pol := polarity.to_upper()
	var norm_tag := tag_filter.to_upper()
	var kept: Array[Dictionary] = []
	for s in target.statuses:
		var s_type := str(s.get("type", ""))
		var match_pol := norm_pol.is_empty() or StatusRegistry.get_polarity(s_type) == norm_pol
		var match_tag := norm_tag.is_empty() or StatusRegistry.has_tag(s_type, norm_tag)
		var can_remove := max_remove <= 0 or removed.size() < max_remove
		if match_pol and match_tag and can_remove:
			removed.append(s_type)
		else:
			kept.append(s)
	target.statuses = kept
	return removed


static func cleanse_debuffs(target: CreatureInstance, tag_filter: String = "", max_remove: int = 0) -> Array[String]:
	return cleanse_statuses(target, StatusRegistry.POLARITY_DEBUFF, tag_filter, max_remove)


static func dispel_buffs(target: CreatureInstance, tag_filter: String = "", max_remove: int = 0) -> Array[String]:
	return cleanse_statuses(target, StatusRegistry.POLARITY_BUFF, tag_filter, max_remove)


static func apply_status(target: CreatureInstance, status_type: String, turns: int, value: int, charges: int = 0) -> Dictionary:
	if target == null or not target.is_alive() or status_type.is_empty() or (turns <= 0 and charges <= 0):
		return {"applied": false, "immune": false}
	var st_type := status_type.to_upper()
	if target.is_immune_to(st_type):
		return {"applied": false, "immune": true}
	var eff_val := value
	if eff_val <= 0:
		var def_val := StatusRegistry.get_default_value(st_type)
		if def_val > 0:
			eff_val = def_val
	for s in target.statuses:
		if str(s.get("type", "")) == st_type:
			s["turns"] = maxi(int(s.get("turns", 0)), turns)
			s["value"] = maxi(int(s.get("value", 0)), eff_val)
			s["charges"] = maxi(int(s.get("charges", 0)), charges)
			return {"applied": true, "immune": false}
	target.statuses.append({
		"type": st_type,
		"turns": turns,
		"value": eff_val,
		"charges": charges,
	})
	return {"applied": true, "immune": false}


static func tick_statuses(target: CreatureInstance) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if target == null or not target.is_alive():
		return events

	target.tick_stat_modifiers(StatusRegistry.TICK_TURN_START)
	if target.statuses.is_empty():
		return events

	var next_statuses: Array[Dictionary] = []
	for s in target.statuses:
		if not target.is_alive():
			break
		var s_type := str(s.get("type", ""))
		var s_val := int(s.get("value", 0))
		var s_turns := int(s.get("turns", 0))
		var s_charges := int(s.get("charges", 0))
		if StatusRegistry.has_tag(s_type, "DOT") and s_val > 0:
			var dmg_res := apply_damage(target, s_val, true, CHANNEL_STATUS_DOT)
			if not bool(dmg_res.get("immune", false)):
				events.append({
					"kind": "DAMAGE",
					"status_type": s_type,
					"hp_damage": dmg_res["hp_damage"],
					"shield_absorbed": dmg_res["shield_absorbed"],
					"amount": 0,
					"died": dmg_res["died"],
					"was_silenced": bool(dmg_res.get("was_silenced", false)),
				})
			if s_type == StatusRegistry.SHOCK and target.is_alive():
				target.skill_cooldown_left += 1
		elif StatusRegistry.has_tag(s_type, "HOT") and s_val > 0:
			var healed := apply_heal(target, s_val)
			if healed > 0:
				events.append({
					"kind": "HEAL",
					"status_type": s_type,
					"hp_damage": 0,
					"shield_absorbed": 0,
					"amount": healed,
					"died": false,
					"was_silenced": false,
				})
		if StatusRegistry.get_tick_timing(s_type) != StatusRegistry.TICK_TURN_START:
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
		target.stat_modifiers.clear()
	return events


static func tick_end_of_turn_statuses(target: CreatureInstance) -> void:
	if target == null or not target.is_alive():
		return
	target.tick_stat_modifiers(StatusRegistry.TICK_TURN_END)
	if target.statuses.is_empty():
		return
	var next_statuses: Array[Dictionary] = []
	for s in target.statuses:
		var s_type := str(s.get("type", ""))
		var s_turns := int(s.get("turns", 0))
		var s_charges := int(s.get("charges", 0))
		if StatusRegistry.get_tick_timing(s_type) == StatusRegistry.TICK_TURN_END:
			if s_turns > 0:
				s_turns -= 1
			if s_turns <= 0 and s_charges <= 0:
				continue
			var updated: Dictionary = s.duplicate(true)
			updated["turns"] = s_turns
			next_statuses.append(updated)
		else:
			next_statuses.append(s)
	target.statuses = next_statuses
