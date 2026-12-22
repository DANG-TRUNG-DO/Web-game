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
		if not engine.cast_spell(team, int(spell_act["hand_index"]), str(spell_act["target_id"])):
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
		var mode := card.get_target_mode()
		var score := 0.0
		var target_id := ""

		if card.power > 0:
			if mode == "ALL_ENEMIES":
				if enemies.is_empty():
					continue
				score = float(card.power * enemies.size()) + 15.0
			elif mode == "SINGLE_ENEMY":
				if enemies.is_empty():
					continue
				var weakest := _pick_lowest_hp(enemies)
				target_id = weakest.id
				score = float(card.power) + (30.0 if card.power >= weakest.hp + weakest.shield else 10.0)
		else:
			var heal_amt := int(card.effect.get("heal", 0))
			var max_hp_amt := int(card.effect.get("max_hp_buff", 0)) + int(card.effect.get("shield", 0))
			var atk_buff := int(card.effect.get("atk_buff", 0))
			var draw_amt := int(card.effect.get("draw", 0))
			if mode == "ALL_ALLIES":
				if allies.is_empty():
					continue
				score = 18.0 + float((heal_amt + max_hp_amt) * allies.size())
			elif mode == "SINGLE_ALLY":
				if allies.is_empty():
					continue
				var wounded := _pick_lowest_hp_ratio(allies)
				if max_hp_amt > 0:
					target_id = wounded.id
					score = 18.0 + float(max_hp_amt)
				elif heal_amt > 0:
					if wounded.hp >= wounded.max_hp or wounded.is_blocked(StatusRegistry.BLOCK_HEAL):
						continue
					target_id = wounded.id
					score = 24.0 + float(mini(heal_amt, wounded.max_hp - wounded.hp))
				elif atk_buff > 0:
					var strongest := _pick_highest_atk(allies)
					target_id = strongest.id
					score = 20.0 + float(atk_buff * 3)
			elif mode == "NONE" and draw_amt > 0:
				if deck.hand.size() < DeckManager.HAND_LIMIT:
					score = 22.0 + float(draw_amt * 4)

		if score > best_score:
			best_score = score
			best = {"hand_index": i, "target_id": target_id}

	return best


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
