class_name EnemyAI
extends RefCounted

## AI tuân thủ đúng quy trình 1 Round:
## 1) Đặt quái vật lên các ô Land trống (ưu tiên chặn trước mặt quái địch mạnh nhất)
## 2) Dùng lá bài Phép có ích
## 3) Kích hoạt Kĩ năng đặc biệt của quái vật (trước khi tấn công)
## 4) Cho từng quái vật trên Land tấn công ô đối diện


static func build_ai_action_plan(state: GameState, team: String = GameState.TEAM_ENEMY) -> Array[Dictionary]:
	## Trả về danh sách các hành động tuần tự để UI chạy animation mượt mà,
	## hoặc dùng execute_ai_turn() cho chế độ headless.
	return []


static func execute_ai_turn(engine: CombatEngine, catalog: CatalogData) -> void:
	var state := engine.state
	var team := GameState.TEAM_ENEMY

	# 1. ĐẶT QUÁI VẬT LÊN CÁC LAND TRỐNG
	var safety := 0
	while safety < 6 and not engine.turn_manager.is_game_over():
		safety += 1
		var empty_lands := state.get_empty_land_indices(team)
		if empty_lands.is_empty():
			break
		var monster_idx := _find_best_monster_in_hand(state.get_deck(team).hand, catalog)
		if monster_idx < 0:
			break
		var target_land := _pick_best_land_to_summon(state, team, empty_lands)
		if not engine.summon_creature(team, monster_idx, target_land, catalog):
			break

	# 2. DÙNG LÁ BÀI PHÉP
	safety = 0
	while safety < 6 and not engine.turn_manager.is_game_over():
		safety += 1
		var spell_act := pick_next_spell(state, team)
		if spell_act.is_empty():
			break
		var s_tids: PackedStringArray = spell_act.get("target_ids", PackedStringArray())
		if not engine.cast_spell(team, int(spell_act["hand_index"]), str(spell_act["target_id"]), s_tids):
			break

	# 3. KÍCH HOẠT KĨ NĂNG ĐẶC BIỆT (trước khi tấn công)
	for land_idx in range(GameState.LAND_COUNT):
		if engine.turn_manager.is_game_over():
			break
		var c := state.get_creature_at(team, land_idx)
		if c != null and c.is_alive():
			var chk := engine.can_activate_skill(team, c.id)
			if chk["ok"]:
				var target_id := _pick_ai_skill_target(state, team, c)
				engine.activate_skill(team, c.id, target_id)

	# 4. TẤN CÔNG Ô LAND ĐỐI DIỆN (mỗi quái vật 1 lần/lượt)
	for land_idx in range(GameState.LAND_COUNT):
		if engine.turn_manager.is_game_over():
			break
		var c := state.get_creature_at(team, land_idx)
		if c != null and c.is_alive() and bool(engine.can_attack_with_creature(team, c.id)["ok"]):
			engine.attack_opposite_land(team, c.id)


static func pick_next_monster_summon(state: GameState, team: String, catalog: CatalogData) -> Dictionary:
	var empty_lands := state.get_empty_land_indices(team)
	if empty_lands.is_empty():
		return {}
	var idx := _find_best_monster_in_hand(state.get_deck(team).hand, catalog)
	if idx < 0:
		return {}
	return {"hand_index": idx, "land_index": _pick_best_land_to_summon(state, team, empty_lands)}


static func pick_next_spell(state: GameState, team: String) -> Dictionary:
	var deck := state.get_deck(team)
	var allies := state.get_alive_creatures(team)
	var enemy_team := state.get_enemy_team(team)
	var enemies := state.get_alive_creatures(enemy_team)

	var best_score := 0.0
	var best := {}

	for i in range(deck.hand.size()):
		var card: CardDef = deck.hand[i]
		if not card.is_spell_card():
			continue
		var spec := card.get_spell_spec()
		if not _ai_spell_condition_met(state, team, allies, spec):
			continue
		var raw_steps: Variant = spec.get("steps", [])
		if not (raw_steps is Array) or (raw_steps as Array).is_empty():
			continue
		var steps: Array = raw_steps

		# Kiểm tra an toàn cộng dồn các bước COST
		var cost_ok := true
		var total_pay_hp := 0
		var sac_count := 0
		for s_item in steps:
			if not (s_item is Dictionary):
				continue
			var s_cost: Dictionary = s_item
			if str(s_cost.get("role", SpellSpec.ROLE_EFFECT)) != SpellSpec.ROLE_COST:
				continue
			var c_eff := str(s_cost.get("effectType", ""))
			if c_eff == "PAY_HERO_HP":
				total_pay_hp += maxi(1, int(s_cost.get("amount", 0)))
			elif c_eff == "SACRIFICE_ALLY":
				sac_count += 1
		if total_pay_hp > 0 and state.get_hero_hp(team) <= total_pay_hp + 15:
			cost_ok = false
		if sac_count > 0 and allies.size() < sac_count + 1:
			cost_ok = false
		if not cost_ok:
			continue

		# Chọn mục tiêu cho 0..2 slot thủ công
		var slots: Array = spec.get("targetSlots", []) if spec.get("targetSlots", []) is Array else []
		var picked_ids := PackedStringArray()
		var slots_ok := true
		for s_idx in range(slots.size()):
			var slot: Dictionary = slots[s_idx]
			var flt := str(slot.get("filter", "ENEMY_CREATURE")).to_upper()
			var distinct := s_idx > 0 and bool(slot.get("distinct", false))
			var exclude_id := picked_ids[0] if (distinct and picked_ids.size() > 0) else ""
			var slot_id := str(slot.get("id", "T%d" % s_idx))
			var chosen := _pick_ai_slot_target(allies, enemies, slot_id, flt, steps, exclude_id, SpellSpec.is_offensive(spec))
			if chosen == null:
				slots_ok = false
				break
			picked_ids.append(chosen.id)
		if not slots_ok:
			continue

		var score := _score_ai_spell(state, team, deck, allies, enemies, steps, picked_ids)
		if score > best_score:
			best_score = score
			best = {
				"hand_index": i,
				"target_id": picked_ids[0] if picked_ids.size() > 0 else "",
				"target_ids": picked_ids,
			}

	return best


static func _ai_spell_condition_met(state: GameState, team: String, allies: Array[CreatureInstance], spec: Dictionary) -> bool:
	var raw_cond: Variant = spec.get("castCondition", {})
	if not (raw_cond is Dictionary):
		return true
	var cond: Dictionary = raw_cond
	var ct := str(cond.get("type", "NONE")).to_upper()
	var cv := int(cond.get("value", 0))
	var cf := SpellSpec.normalize_faction(str(cond.get("faction", "")))
	match ct:
		"FROM_TURN":
			return state.turn_number >= maxi(1, cv)
		"MIN_ALLIES":
			return allies.size() >= maxi(1, cv)
		"HAS_FACTION":
			for a in allies:
				if SpellSpec.normalize_faction(a.def.faction) == cf:
					return true
			return false
		"HERO_HP_BELOW_PCT":
			var pct := clampi(cv if cv > 0 else 50, 1, 100)
			return state.get_hero_hp(team) * 100 < state.get_hero_max_hp(team) * pct
	return true


static func _pick_ai_slot_target(
	allies: Array[CreatureInstance],
	enemies: Array[CreatureInstance],
	slot_id: String,
	flt: String,
	steps: Array,
	exclude_id: String,
	prefer_enemy_for_any: bool
) -> CreatureInstance:
	var wants_sacrifice := false
	var wants_heal := false
	var wants_buff := false
	var wants_control := false
	for item in steps:
		if not (item is Dictionary):
			continue
		var st: Dictionary = item
		if str(st.get("targetMode", "")).to_upper() != slot_id.to_upper():
			continue
		var et := str(st.get("effectType", ""))
		if str(st.get("role", SpellSpec.ROLE_EFFECT)) == SpellSpec.ROLE_COST and et == "SACRIFICE_ALLY":
			wants_sacrifice = true
		elif et == "HEAL":
			wants_heal = true
		elif et == "STAT_BUFF":
			wants_buff = true
		elif et == "BOUNCE" or (et == "APPLY_STATUS" and StatusRegistry.has_tag(str(st.get("status", "")), "CROWD_CONTROL")):
			wants_control = true

	var pool: Array[CreatureInstance] = []
	if flt == "ENEMY_CREATURE":
		for e in enemies:
			if e.id != exclude_id:
				pool.append(e)
	elif flt == "ALLY_CREATURE" or wants_sacrifice:
		for a in allies:
			if a.id != exclude_id:
				pool.append(a)
	else:
		var first_list := enemies if prefer_enemy_for_any else allies
		var second_list := allies if prefer_enemy_for_any else enemies
		for c in first_list:
			if c.id != exclude_id:
				pool.append(c)
		for c in second_list:
			if c.id != exclude_id:
				pool.append(c)
	if pool.is_empty():
		return null

	if flt == "ALLY_CREATURE" or wants_sacrifice:
		if wants_sacrifice:
			var weakest: CreatureInstance = pool[0]
			var weakest_val := weakest.hp + weakest.get_effective_atk() * 2
			for i in range(1, pool.size()):
				var cur := pool[i]
				var cur_val := cur.hp + cur.get_effective_atk() * 2
				if cur_val < weakest_val:
					weakest = cur
					weakest_val = cur_val
			return weakest
		if wants_heal:
			var healable: Array[CreatureInstance] = []
			for a in pool:
				if a.hp < a.max_hp and not a.is_blocked(StatusRegistry.BLOCK_HEAL):
					healable.append(a)
			if not healable.is_empty():
				return _pick_lowest_hp_ratio(healable)
		if wants_buff:
			return _pick_highest_atk(pool)
		return _pick_lowest_hp_ratio(pool)

	if wants_control:
		return _pick_highest_atk(pool)
	return _pick_lowest_hp(pool)


static func _score_ai_spell(
	state: GameState,
	team: String,
	deck: DeckManager,
	allies: Array[CreatureInstance],
	enemies: Array[CreatureInstance],
	steps: Array,
	picked_ids: PackedStringArray
) -> float:
	var score := 0.0
	for item in steps:
		if not (item is Dictionary):
			continue
		var st: Dictionary = item
		if str(st.get("role", SpellSpec.ROLE_EFFECT)) == SpellSpec.ROLE_COST:
			score -= float(maxi(1, int(st.get("amount", 4)))) * 0.5
			continue
		var et := str(st.get("effectType", ""))
		var tm := str(st.get("targetMode", "")).to_upper()
		var amt := int(st.get("amount", 0))
		var step_target: CreatureInstance = null
		if tm == "T1" and picked_ids.size() >= 2:
			step_target = state.get_creature_by_id(picked_ids[1])
		elif tm == "T0" and picked_ids.size() >= 1:
			step_target = state.get_creature_by_id(picked_ids[0])
		var targets_enemy := tm == "ALL_ENEMIES" or tm == "FACTION_ENEMIES" or tm.ends_with("_ENEMY") or (step_target != null and step_target.team != team)
		var targets_ally := tm == "ALL_ALLIES" or tm == "FACTION_ALLIES" or tm.ends_with("_ALLY") or (step_target != null and step_target.team == team)
		match et:
			"DAMAGE":
				if tm == "ALL_ENEMIES":
					if not enemies.is_empty():
						score += float(amt * enemies.size()) + 15.0
				elif tm == "ALL_CREATURES":
					score += float(amt * (enemies.size() - allies.size()))
				elif step_target != null and step_target.team != team:
					score += float(amt) + (30.0 if amt >= step_target.hp + step_target.shield else 10.0)
			"DAMAGE_HERO":
				score += float(amt) * (1.2 if tm == "ENEMY_HERO" else -1.5)
			"EXECUTE":
				if step_target != null and step_target.team != team:
					var raw_pct := int(st.get("thresholdPct", 30))
					var pct := clampi(raw_pct if raw_pct > 0 else 30, 1, 100)
					if step_target.hp * 100 <= step_target.max_hp * pct:
						score += 45.0
					else:
						score += float(int(st.get("fallbackDamage", 0))) + 5.0
			"HEAL":
				if tm == "ALL_ALLIES":
					var total_missing := 0
					for a in allies:
						if not a.is_blocked(StatusRegistry.BLOCK_HEAL):
							total_missing += mini(amt, a.max_hp - a.hp)
					if total_missing > 0:
						score += 18.0 + float(total_missing)
				elif step_target != null and step_target.team == team:
					if step_target.hp < step_target.max_hp and not step_target.is_blocked(StatusRegistry.BLOCK_HEAL):
						score += 24.0 + float(mini(amt, step_target.max_hp - step_target.hp))
			"HEAL_HERO":
				var missing_h := state.get_hero_max_hp(team) - state.get_hero_hp(team)
				if missing_h > 0 and tm == "SELF_HERO":
					score += float(mini(amt, missing_h)) + 12.0
			"STAT_BUFF":
				var mult := 3.0 if str(st.get("stat", "ATK")) == "ATK" else 1.5
				if tm == "ALL_ALLIES":
					score += float(amt * allies.size()) * mult + (10.0 if not allies.is_empty() else 0.0)
				elif tm == "ALL_CREATURES":
					score += float(amt * (allies.size() - enemies.size())) * mult
				elif targets_ally:
					score += float(amt) * mult + 10.0
				elif targets_enemy:
					score -= float(amt) * mult + 10.0
			"STAT_DEBUFF":
				if tm == "ALL_ENEMIES":
					score += float(amt * enemies.size()) * 2.0 + (8.0 if not enemies.is_empty() else 0.0)
				elif tm == "ALL_CREATURES":
					score += float(amt * (enemies.size() - allies.size())) * 2.0
				elif targets_enemy:
					score += float(amt) * 2.0 + 8.0
				elif targets_ally:
					score -= float(amt) * 2.0 + 8.0
			"APPLY_STATUS":
				var st_code := str(st.get("status", "")).to_upper()
				if StatusRegistry.is_debuff(st_code):
					if tm == "ALL_CREATURES":
						score += float(enemies.size() - allies.size()) * 12.0
					elif targets_enemy and not enemies.is_empty():
						score += 18.0
					elif targets_ally:
						score -= 18.0
				elif StatusRegistry.is_buff(st_code):
					if tm == "ALL_CREATURES":
						score += float(allies.size() - enemies.size()) * 10.0
					elif targets_ally and not allies.is_empty():
						score += 16.0
					elif targets_enemy:
						score -= 16.0
			"CLEANSE":
				for a in allies:
					for s_entry in a.statuses:
						if StatusRegistry.is_debuff(str(s_entry.get("type", ""))):
							score += 16.0
							break
			"DISPEL":
				for e in enemies:
					for s_entry in e.statuses:
						if StatusRegistry.is_buff(str(s_entry.get("type", ""))):
							score += 20.0
							break
			"MODIFY_COOLDOWN":
				var m_mode := str(st.get("mode", "DELTA")).to_upper()
				var d_cd := int(st.get("delta", 0))
				if m_mode == "DELTA" and d_cd > 0:
					if targets_enemy:
						score += 14.0
					elif targets_ally:
						score -= 14.0
				elif step_target != null and step_target.team == team and (step_target.skill_cooldown_left > 0 or (m_mode == "RESET" and step_target.skill_used_in_match)):
					score += 18.0
			"BOUNCE":
				if tm == "ALL_CREATURES":
					score += float(enemies.size() - allies.size()) * 18.0
				elif targets_enemy and not enemies.is_empty():
					score += 26.0
				elif targets_ally:
					score -= 22.0
			"DRAW":
				if deck.hand.size() < DeckManager.HAND_LIMIT:
					score += 22.0 + float(amt * 4)
	return score


static func _pick_ai_skill_target(state: GameState, team: String, caster: CreatureInstance) -> String:
	if not caster.def.has_custom_skill_spec():
		return ""
	var tm := caster.def.get_skill_target_mode()
	var eff := str(caster.def.skill_spec.get("effectType", ""))
	if tm == "MANUAL_ENEMY":
		var enemies := state.get_alive_creatures(state.get_enemy_team(team))
		if enemies.is_empty():
			return ""
		if eff == "SKILL_LOCK":
			for e in enemies:
				var has_skill := (e.def.has_custom_skill_spec() or (not e.def.skill_code.is_empty() and e.def.skill_code != "NONE"))
				if has_skill and not e.is_blocked(StatusRegistry.BLOCK_SKILL) and e.skill_cooldown_left <= 0:
					return e.id
		return _pick_lowest_hp(enemies).id
	elif tm == "MANUAL_ALLY":
		var allies := state.get_alive_creatures(team)
		if allies.is_empty():
			return ""
		return _pick_lowest_hp_ratio(allies).id
	return ""


static func _find_best_monster_in_hand(hand: Array[CardDef], catalog: CatalogData) -> int:
	var best_idx := -1
	var best_val := -1
	for i in range(hand.size()):
		var c := hand[i]
		if not c.is_creature_card():
			continue
		var def := catalog.get_creature(c.creature_code)
		var val := (def.base_atk * 2 + def.base_hp) if def != null else 10
		if val > best_val:
			best_val = val
			best_idx = i
	return best_idx


static func _pick_best_land_to_summon(state: GameState, team: String, empty_lands: Array[int]) -> int:
	var enemy_team := state.get_enemy_team(team)
	var best_land := empty_lands[0]
	var best_threat := -1
	for idx in empty_lands:
		var opp := state.get_creature_at(enemy_team, idx)
		if opp != null and opp.is_alive():
			var threat := opp.get_effective_atk()
			if threat > best_threat:
				best_threat = threat
				best_land = idx
	return best_land


static func _pick_highest_atk(creatures: Array[CreatureInstance]) -> CreatureInstance:
	var best := creatures[0]
	for c in creatures:
		if c.get_effective_atk() > best.get_effective_atk():
			best = c
	return best


static func _pick_lowest_hp(creatures: Array[CreatureInstance]) -> CreatureInstance:
	var best := creatures[0]
	for c in creatures:
		if (c.hp + c.shield) < (best.hp + best.shield):
			best = c
	return best


static func _pick_lowest_hp_ratio(creatures: Array[CreatureInstance]) -> CreatureInstance:
	var best := creatures[0]
	for c in creatures:
		if c.hp_ratio() < best.hp_ratio():
			best = c
	return best
