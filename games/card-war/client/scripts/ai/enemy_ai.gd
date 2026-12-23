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

	# 1. ĐẶT QUÁI VẬT (ưu tiên 1★ lên Land trống trước, sau đó hi sinh triệu hồi 2★–5★ khi có lợi)
	var safety := 0
	while safety < 8 and not engine.turn_manager.is_game_over():
		safety += 1
		var act := pick_next_monster_summon(state, team, catalog)
		if act.is_empty():
			break
		var tributes: Array = act.get("tribute_lands", [])
		if not engine.summon_creature(team, int(act["hand_index"]), int(act["land_index"]), catalog, tributes):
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
	var hand := state.get_deck(team).hand
	var empty_lands := state.get_summonable_empty_land_indices(team)

	# Ưu tiên 1: Đặt các quái vật 1★ (không cần hi sinh) lên ô trống trước để xây sân & làm nguồn sao
	if not empty_lands.is_empty():
		var free_idx := _find_best_free_monster_in_hand(hand, catalog)
		if free_idx >= 0:
			return {
				"hand_index": free_idx,
				"land_index": _pick_best_land_to_summon(state, team, empty_lands),
				"tribute_lands": [],
			}

	# Ưu tiên 2: Hi sinh triệu hồi quái vật 2★–5★ nếu lợi hơn lực chiến của các lá hi sinh
	var allies := state.get_alive_creatures(team)
	if allies.is_empty():
		return {}

	var best_gain := -1e9
	var best_action: Dictionary = {}
	for i in range(hand.size()):
		var card: CardDef = hand[i]
		if not card.is_creature_card():
			continue
		var req := card.get_required_tribute_stars()
		if req <= 0:
			continue
		var c_def := catalog.get_creature(card.creature_code)
		var card_val := _score_creature_def(c_def)
		var sub := _find_best_tribute_subset(allies, req)
		if sub.is_empty():
			continue
		var trib_lands: Array = sub["lands"]
		var sac_val: float = float(sub["value"])
		# Chỉ hi sinh khi quái mới có giá trị cạnh tranh hơn (hoặc khi sân đầy/quái cũ thấp máu)
		var gain := card_val - sac_val * 0.78
		if gain <= 0.0 and allies.size() < GameState.LAND_COUNT:
			continue
		# Xác định các ô Land hợp lệ để đặt (ô trống không bị Phong Ấn + các ô vừa hi sinh không bị Phong Ấn)
		var candidate_lands: Array[int] = []
		for el in empty_lands:
			candidate_lands.append(el)
		for tl in trib_lands:
			var tl_idx := int(tl)
			var ls := state.get_land_state(team, tl_idx)
			if (ls == null or not ls.is_sealed()) and not candidate_lands.has(tl_idx):
				candidate_lands.append(tl_idx)
		if candidate_lands.is_empty():
			continue
		if gain > best_gain:
			best_gain = gain
			best_action = {
				"hand_index": i,
				"land_index": _pick_best_land_to_summon(state, team, candidate_lands),
				"tribute_lands": trib_lands,
			}

	return best_action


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
		var has_swap_land := false
		var revive_pool := ""
		var skip_ai_interactive := false
		for s_item in steps:
			if not (s_item is Dictionary):
				continue
			var s_cost: Dictionary = s_item
			var c_eff := str(s_cost.get("effectType", ""))
			if c_eff == "PEEK_AND_DISCARD" or c_eff == "SEARCH_DECK":
				skip_ai_interactive = true
				break
			if c_eff == "SWAP_LAND":
				has_swap_land = true
			elif c_eff == "REVIVE":
				revive_pool = str(s_cost.get("revivePool", "SELF")).to_upper()
				if revive_pool.is_empty():
					revive_pool = "SELF"
			if str(s_cost.get("role", SpellSpec.ROLE_EFFECT)) != SpellSpec.ROLE_COST:
				continue
			if c_eff == "PAY_HERO_HP":
				total_pay_hp += maxi(1, int(s_cost.get("amount", 0)))
			elif c_eff == "SACRIFICE_ALLY":
				sac_count += 1
		if skip_ai_interactive:
			continue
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
		var swap_bonus_score := 0.0
		if not revive_pool.is_empty():
			var rev_empty := state.get_summonable_empty_land_indices(team)
			var rev_entry := _pick_ai_revive_entry(state, team, revive_pool)
			if rev_empty.is_empty() or rev_entry.is_empty():
				slots_ok = false
			else:
				var rev_land := _pick_best_land_to_summon(state, team, rev_empty)
				picked_ids.append("GRAVE:%s:%d" % [str(rev_entry.get("graveId", "")), rev_land])
				swap_bonus_score += 28.0
		elif has_swap_land:
			var swap_pick := _pick_ai_swap_lands(state, team, slots, steps)
			if swap_pick.is_empty():
				slots_ok = false
			else:
				picked_ids = swap_pick["target_ids"]
				swap_bonus_score = float(swap_pick["score"])
		else:
			for s_idx in range(slots.size()):
				var slot: Dictionary = slots[s_idx]
				var flt := str(slot.get("filter", "ENEMY_CREATURE")).to_upper()
				var distinct := s_idx > 0 and bool(slot.get("distinct", false))
				var exclude_id := picked_ids[0] if (distinct and picked_ids.size() > 0) else ""
				var slot_id := str(slot.get("id", "T%d" % s_idx))
				if SpellSpec.is_land_slot_filter(flt):
					var chosen_land_tok := _pick_ai_land_slot_target(state, team, slot_id, flt, steps, exclude_id, SpellSpec.is_offensive(spec))
					if chosen_land_tok.is_empty():
						slots_ok = false
						break
					picked_ids.append(chosen_land_tok)
				else:
					var chosen := _pick_ai_slot_target(allies, enemies, slot_id, flt, steps, exclude_id, SpellSpec.is_offensive(spec))
					if chosen == null:
						slots_ok = false
						break
					picked_ids.append(chosen.id)
		if not slots_ok:
			continue

		var score := _score_ai_spell(state, team, deck, allies, enemies, steps, picked_ids) + swap_bonus_score
		if score > best_score:
			best_score = score
			best = {
				"hand_index": i,
				"target_id": picked_ids[0] if picked_ids.size() > 0 else "",
				"target_ids": picked_ids,
			}

	return best


static func _pick_ai_revive_entry(state: GameState, team: String, pool: String) -> Dictionary:
	var cands: Array[Dictionary] = []
	if pool == "SELF" or pool == "ANY":
		for e in state.get_deck(team).graveyard:
			cands.append(e)
	if pool == "ENEMY" or pool == "ANY":
		for e in state.get_deck(state.get_enemy_team(team)).graveyard:
			cands.append(e)
	if cands.is_empty():
		return {}
	return cands[cands.size() - 1]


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


static func _pick_ai_land_slot_target(
	state: GameState,
	team: String,
	slot_id: String,
	flt: String,
	steps: Array,
	exclude_tok: String,
	prefer_enemy_for_any: bool
) -> String:
	var enemy_team := state.get_enemy_team(team)
	var candidate_teams: Array[String] = []
	if flt == "ENEMY_LAND":
		candidate_teams.append(enemy_team)
	elif flt == "ALLY_LAND":
		candidate_teams.append(team)
	else:
		candidate_teams.append(enemy_team if prefer_enemy_for_any else team)
		candidate_teams.append(team if prefer_enemy_for_any else enemy_team)

	var best_tok := ""
	var best_val := -1e9
	for c_team in candidate_teams:
		var side_str := "ALLY" if c_team == team else "ENEMY"
		for idx in range(GameState.LAND_COUNT):
			var tok := "LAND:%s:%d" % [side_str, idx]
			if tok == exclude_tok:
				continue
			var val := _evaluate_ai_land_target(state, team, c_team, idx, slot_id, steps)
			if val > best_val:
				best_val = val
				best_tok = tok
	return best_tok


static func _evaluate_ai_land_target(
	state: GameState,
	caster_team: String,
	land_team: String,
	land_idx: int,
	slot_id: String,
	steps: Array
) -> float:
	var occ := state.get_creature_at(land_team, land_idx)
	var ls := state.get_land_state(land_team, land_idx)
	var is_enemy_land := (land_team != caster_team)
	var val := 0.0
	for item in steps:
		if not (item is Dictionary):
			continue
		var st: Dictionary = item
		var tm := str(st.get("targetMode", "")).to_upper()
		if tm != slot_id.to_upper() and not (slot_id.to_upper() == "T0" and tm == "ADJACENT_TO_T0"):
			continue
		var et := str(st.get("effectType", "")).to_upper()
		if et == "APPLY_LAND_STATUS":
			var l_st := str(st.get("landStatus", LandState.LAND_HAZARD)).to_upper()
			if l_st == LandState.LAND_SEAL:
				if is_enemy_land:
					if occ == null or not occ.is_alive():
						val += 22.0 if (ls == null or not ls.is_sealed()) else -5.0
						var my_opp := state.get_creature_at(caster_team, land_idx)
						if my_opp != null and my_opp.is_alive():
							val += float(my_opp.get_effective_atk()) * 1.5
					else:
						val -= 8.0
				else:
					val -= 25.0
			elif l_st == LandState.LAND_HAZARD:
				var h_dmg := maxi(1, int(st.get("value", LandState.DEFAULT_HAZARD_DAMAGE)))
				if is_enemy_land:
					val += (18.0 + float(h_dmg) * 2.5) if (occ != null and occ.is_alive()) else 7.0
				else:
					val -= 20.0
			elif l_st == LandState.LAND_BLESSING:
				var b_val := maxi(1, int(st.get("value", LandState.DEFAULT_BLESSING_VALUE)))
				if not is_enemy_land:
					val += (20.0 + float(b_val) * 3.0) if (occ != null and occ.is_alive()) else 8.0
				else:
					val -= 20.0
		elif et == "CLEAR_LAND_STATUS":
			var clr := str(st.get("landStatus", "")).to_upper()
			if ls != null and not ls.statuses.is_empty():
				if not is_enemy_land and (clr.is_empty() or clr == "DEBUFF" or clr == LandState.LAND_SEAL or clr == LandState.LAND_HAZARD):
					if ls.has_status(LandState.LAND_SEAL) or ls.has_status(LandState.LAND_HAZARD):
						val += 22.0
				elif is_enemy_land and (clr.is_empty() or clr == "BUFF" or clr == LandState.LAND_BLESSING):
					if ls.has_status(LandState.LAND_BLESSING):
						val += 20.0
		elif occ != null and occ.is_alive():
			if SpellSpec.is_step_hostile(st) and is_enemy_land:
				val += 15.0 + float(occ.get_effective_atk())
			elif not SpellSpec.is_step_hostile(st) and not is_enemy_land:
				val += 14.0 + float(occ.get_effective_atk())
	return val


static func _pick_ai_swap_lands(state: GameState, team: String, slots: Array, steps: Array) -> Dictionary:
	if slots.size() < 2:
		return {}
	var flt0 := str((slots[0] as Dictionary).get("filter", "ALLY_LAND")).to_upper() if slots[0] is Dictionary else "ALLY_LAND"
	var flt1 := str((slots[1] as Dictionary).get("filter", "ALLY_LAND")).to_upper() if slots[1] is Dictionary else "ALLY_LAND"
	var enemy_team := state.get_enemy_team(team)
	var sides: Array[String] = []
	if (flt0 == "ALLY_LAND" or flt0 == "ANY_LAND") and (flt1 == "ALLY_LAND" or flt1 == "ANY_LAND"):
		sides.append(team)
	if (flt0 == "ENEMY_LAND" or flt0 == "ANY_LAND") and (flt1 == "ENEMY_LAND" or flt1 == "ANY_LAND"):
		sides.append(enemy_team)

	var best_pair := {}
	var best_gain := 2.0 # Chỉ đổi vị trí khi thực sự có lợi (> 2 điểm)
	var has_blessing := false
	for item in steps:
		if item is Dictionary and str((item as Dictionary).get("effectType", "")).to_upper() == "APPLY_LAND_STATUS" \
				and str((item as Dictionary).get("landStatus", "")).to_upper() == LandState.LAND_BLESSING:
			has_blessing = true
			break
	for s_team in sides:
		var side_tok := "ALLY" if s_team == team else "ENEMY"
		for a in range(GameState.LAND_COUNT):
			for b in range(a + 1, GameState.LAND_COUNT):
				var ca := state.get_creature_at(s_team, a)
				var cb := state.get_creature_at(s_team, b)
				var has_a := ca != null and ca.is_alive()
				var has_b := cb != null and cb.is_alive()
				if not has_a and not has_b:
					continue
				var gain := _evaluate_ai_swap_gain(state, team, s_team, a, b, steps)
				if gain > best_gain:
					best_gain = gain
					best_pair = {
						"target_ids": PackedStringArray(["LAND:%s:%d" % [side_tok, a], "LAND:%s:%d" % [side_tok, b]]),
						"score": gain,
					}
				if has_blessing:
					var rev_gain := _evaluate_ai_swap_gain(state, team, s_team, b, a, steps)
					if rev_gain > best_gain:
						best_gain = rev_gain
						best_pair = {
							"target_ids": PackedStringArray(["LAND:%s:%d" % [side_tok, b], "LAND:%s:%d" % [side_tok, a]]),
							"score": rev_gain,
						}
	return best_pair


static func _evaluate_ai_swap_gain(state: GameState, caster_team: String, swap_team: String, a: int, b: int, steps: Array) -> float:
	var before := _evaluate_ai_lane_pos(state, caster_team, swap_team, a, state.get_creature_at(swap_team, a)) \
		+ _evaluate_ai_lane_pos(state, caster_team, swap_team, b, state.get_creature_at(swap_team, b))
	var after := _evaluate_ai_lane_pos(state, caster_team, swap_team, a, state.get_creature_at(swap_team, b)) \
		+ _evaluate_ai_lane_pos(state, caster_team, swap_team, b, state.get_creature_at(swap_team, a))
	var gain := after - before
	# Nếu phép vừa Thánh Địa lên T0 vừa SWAP_LAND, ưu tiên T0 có quái sau khi swap
	for item in steps:
		if item is Dictionary:
			var st: Dictionary = item
			if str(st.get("effectType", "")).to_upper() == "APPLY_LAND_STATUS" and str(st.get("landStatus", "")).to_upper() == LandState.LAND_BLESSING:
				var tm := str(st.get("targetMode", "")).to_upper()
				var occ_after_t0 := state.get_creature_at(swap_team, b)
				var occ_after_t1 := state.get_creature_at(swap_team, a)
				if tm == "T0" and occ_after_t0 != null and occ_after_t0.is_alive() and swap_team == caster_team:
					gain += 16.0
				elif tm == "T1" and occ_after_t1 != null and occ_after_t1.is_alive() and swap_team == caster_team:
					gain += 16.0
	return gain


static func _evaluate_ai_lane_pos(state: GameState, caster_team: String, side_team: String, land_idx: int, c: CreatureInstance) -> float:
	if c == null or not c.is_alive():
		return 0.0
	var sign_mult := 1.0 if side_team == caster_team else -1.0
	var val := 0.0
	var ls := state.get_land_state(side_team, land_idx)
	if ls != null:
		if ls.has_status(LandState.LAND_BLESSING):
			val += 14.0
		if ls.has_status(LandState.LAND_HAZARD):
			val -= 16.0
	var opp_team := state.get_enemy_team(side_team)
	var opp := state.get_creature_at(opp_team, land_idx)
	if side_team == caster_team:
		if opp != null and opp.is_alive():
			# Đứng chặn đòn quái địch mạnh
			val += float(mini(c.hp, opp.get_effective_atk())) * 0.8
	return val * sign_mult


static func _decode_ai_land_token(state: GameState, team: String, tok: String) -> Dictionary:
	if not tok.begins_with("LAND:"):
		return {}
	var parts := tok.split(":")
	if parts.size() != 3 or not parts[2].is_valid_int():
		return {}
	var idx := int(parts[2])
	if idx < 0 or idx >= GameState.LAND_COUNT:
		return {}
	var l_team := team if parts[1].to_upper() == "ALLY" else state.get_enemy_team(team)
	return {"team": l_team, "land_index": idx}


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
	var enemy_team := state.get_enemy_team(team)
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
		var step_land: Dictionary = {}
		if tm == "T1" and picked_ids.size() >= 2:
			step_land = _decode_ai_land_token(state, team, picked_ids[1])
			step_target = state.get_creature_at(str(step_land["team"]), int(step_land["land_index"])) if not step_land.is_empty() else state.get_creature_by_id(picked_ids[1])
		elif tm == "T0" and picked_ids.size() >= 1:
			step_land = _decode_ai_land_token(state, team, picked_ids[0])
			step_target = state.get_creature_at(str(step_land["team"]), int(step_land["land_index"])) if not step_land.is_empty() else state.get_creature_by_id(picked_ids[0])
		var targets_enemy := tm == "ALL_ENEMIES" or tm == "ALL_ENEMY_LANDS" or tm == "FACTION_ENEMIES" or tm.ends_with("_ENEMY") or (step_target != null and step_target.team != team) or (not step_land.is_empty() and str(step_land["team"]) != team)
		var targets_ally := tm == "ALL_ALLIES" or tm == "ALL_ALLY_LANDS" or tm == "FACTION_ALLIES" or tm.ends_with("_ALLY") or (step_target != null and step_target.team == team) or (not step_land.is_empty() and str(step_land["team"]) == team)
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
				elif targets_ally and step_target != null:
					score += float(amt) * mult + 10.0
				elif targets_enemy and step_target != null:
					score -= float(amt) * mult + 10.0
			"STAT_DEBUFF":
				if tm == "ALL_ENEMIES":
					score += float(amt * enemies.size()) * 2.0 + (8.0 if not enemies.is_empty() else 0.0)
				elif tm == "ALL_CREATURES":
					score += float(amt * (enemies.size() - allies.size())) * 2.0
				elif targets_enemy and step_target != null:
					score += float(amt) * 2.0 + 8.0
				elif targets_ally and step_target != null:
					score -= float(amt) * 2.0 + 8.0
			"APPLY_STATUS":
				var st_code := str(st.get("status", "")).to_upper()
				if StatusRegistry.is_debuff(st_code):
					if tm == "ALL_CREATURES":
						score += float(enemies.size() - allies.size()) * 12.0
					elif targets_enemy and (tm == "ALL_ENEMIES" or step_target != null) and not enemies.is_empty():
						score += 18.0
					elif targets_ally and (tm == "ALL_ALLIES" or step_target != null):
						score -= 18.0
				elif StatusRegistry.is_buff(st_code):
					if tm == "ALL_CREATURES":
						score += float(allies.size() - enemies.size()) * 10.0
					elif targets_ally and (tm == "ALL_ALLIES" or step_target != null) and not allies.is_empty():
						score += 16.0
					elif targets_enemy and (tm == "ALL_ENEMIES" or step_target != null):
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
					if targets_enemy and step_target != null:
						score += 14.0
					elif targets_ally and step_target != null:
						score -= 14.0
				elif step_target != null and step_target.team == team and (step_target.skill_cooldown_left > 0 or (m_mode == "RESET" and step_target.skill_used_in_match)):
					score += 18.0
			"BOUNCE":
				if tm == "ALL_CREATURES":
					score += float(enemies.size() - allies.size()) * 18.0
				elif targets_enemy and (tm == "ALL_ENEMIES" or step_target != null) and not enemies.is_empty():
					score += 26.0
				elif targets_ally and (tm == "ALL_ALLIES" or step_target != null):
					score -= 22.0
			"DRAW":
				if deck.hand.size() < DeckManager.HAND_LIMIT:
					score += 22.0 + float(amt * 4)
			"REVEAL_ZONE":
				if not state.get_deck(enemy_team).hand.is_empty():
					score += 12.0
			"APPLY_LAND_STATUS":
				var ls_type := str(st.get("landStatus", LandState.LAND_HAZARD)).to_upper()
				if tm == "ALL_ENEMY_LANDS":
					if ls_type == LandState.LAND_SEAL:
						score += float(state.get_summonable_empty_land_indices(enemy_team).size()) * 10.0
					elif ls_type == LandState.LAND_HAZARD:
						score += float(enemies.size()) * 14.0 + 8.0
					else:
						score -= 20.0
				elif tm == "ALL_ALLY_LANDS":
					if ls_type == LandState.LAND_BLESSING:
						score += float(allies.size()) * 14.0 + 8.0
					else:
						score -= 20.0
				elif not step_land.is_empty():
					score += _evaluate_ai_land_target(state, team, str(step_land["team"]), int(step_land["land_index"]), tm, [st])
			"CLEAR_LAND_STATUS":
				var clr_flt := str(st.get("landStatus", "")).to_upper()
				if tm == "ALL_ALLY_LANDS" or (not step_land.is_empty() and str(step_land["team"]) == team):
					for idx_c in range(GameState.LAND_COUNT):
						if not step_land.is_empty() and idx_c != int(step_land["land_index"]):
							continue
						var my_ls := state.get_land_state(team, idx_c)
						if my_ls != null and (my_ls.has_status(LandState.LAND_SEAL) or my_ls.has_status(LandState.LAND_HAZARD)) and clr_flt != "BUFF" and clr_flt != LandState.LAND_BLESSING:
							score += 18.0
				elif tm == "ALL_ENEMY_LANDS" or (not step_land.is_empty() and str(step_land["team"]) == enemy_team):
					for idx_e in range(GameState.LAND_COUNT):
						if not step_land.is_empty() and idx_e != int(step_land["land_index"]):
							continue
						var op_ls := state.get_land_state(enemy_team, idx_e)
						if op_ls != null and op_ls.has_status(LandState.LAND_BLESSING) and clr_flt != "DEBUFF" and clr_flt != LandState.LAND_SEAL and clr_flt != LandState.LAND_HAZARD:
							score += 18.0
			"SWAP_LAND":
				pass # Điểm lợi ích đổi vị trí đã được cộng qua swap_bonus_score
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


static func _find_best_free_monster_in_hand(hand: Array[CardDef], catalog: CatalogData) -> int:
	var best_idx := -1
	var best_val := -1.0
	for i in range(hand.size()):
		var c := hand[i]
		if not c.is_creature_card() or c.get_required_tribute_stars() > 0:
			continue
		var def := catalog.get_creature(c.creature_code)
		var val := _score_creature_def(def)
		if val > best_val:
			best_val = val
			best_idx = i
	return best_idx


static func _score_creature_def(def: CreatureDef) -> float:
	if def == null:
		return 10.0
	return float(def.base_atk) * 2.0 + float(def.base_hp) + float(def.base_def) * 3.0 + float(def.get_star_level()) * 8.0


static func _score_creature_instance(c: CreatureInstance) -> float:
	if c == null:
		return 0.0
	return float(c.get_effective_atk()) * 2.0 + float(c.hp) + float(c.get_effective_defense()) * 3.0 + float(c.get_star_level()) * 5.0


static func _find_best_tribute_subset(allies: Array[CreatureInstance], required_stars: int) -> Dictionary:
	var n := allies.size()
	if n == 0 or required_stars <= 0:
		return {}
	var best_val := 1e9
	var best_lands: Array = []
	var max_mask := 1 << n
	for mask in range(1, max_mask):
		var total_stars := 0
		var min_star := 999
		var total_val := 0.0
		var lands: Array = []
		for i in range(n):
			if (mask & (1 << i)) != 0:
				var ally := allies[i]
				var st := ally.get_star_level()
				total_stars += st
				if st < min_star:
					min_star = st
				total_val += _score_creature_instance(ally)
				lands.append(ally.land_index)
		# Hợp lệ tối thiểu: tổng sao >= yêu cầu và bỏ bất kỳ lá nhỏ nhất nào sẽ không đủ
		if total_stars >= required_stars and (total_stars - min_star) < required_stars:
			if total_val < best_val:
				best_val = total_val
				best_lands = lands
	if best_lands.is_empty():
		return {}
	return {"lands": best_lands, "value": best_val}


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
	var best_score := -1e9
	for idx in empty_lands:
		var s := 0.0
		var opp := state.get_creature_at(enemy_team, idx)
		if opp != null and opp.is_alive():
			s += float(opp.get_effective_atk()) * 2.0
		var ls := state.get_land_state(team, idx)
		if ls != null:
			if ls.has_status(LandState.LAND_BLESSING):
				s += 15.0
			if ls.has_status(LandState.LAND_HAZARD):
				s -= 20.0
		if s > best_score:
			best_score = s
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
