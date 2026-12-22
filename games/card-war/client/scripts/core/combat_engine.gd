class_name CombatEngine
extends RefCounted

## Pure GDScript Combat Engine cho Card War 5-Land (không Energy, toàn bộ tiếng Việt).
## Tuân thủ quy trình 1 lượt: Rút bài -> Đặt quái vật -> Phép -> Kĩ năng -> Tấn công -> Kết thúc lượt.

const INITIAL_DRAW: int = 5
const TURN_DRAW: int = 1

signal match_started(state: GameState)
signal turn_changed(team: String, turn_number: int)
signal step_changed(step: int)
signal board_updated()
signal hand_updated(team: String)
signal creature_summoned(team: String, land_index: int, creature: CreatureInstance)
signal creature_recalled(team: String, land_index: int, card: CardDef)
signal spell_cast(team: String, card: CardDef, target_ids: PackedStringArray)
signal skill_activated(team: String, creature_id: String, skill_name: String)
signal attack_executed(attacker_id: String, target_id: String, target_land: int, hit_hero: bool)
signal creature_damaged(creature_id: String, hp_damage: int, shield_absorbed: int, source_type: String)
signal hero_damaged(team: String, damage: int, remaining_hp: int)
signal creature_healed(creature_id: String, amount: int)
signal creature_shielded(creature_id: String, amount: int)
signal creature_buffed(creature_id: String, stat_name: String, amount: int)
signal creature_status_applied(creature_id: String, status_type: String, turns: int, value: int)
signal creature_immune(creature_id: String, status_type: String)
signal creature_died(team: String, land_index: int, creature_id: String)
signal match_ended(winner: String, summary: Dictionary)

var state: GameState
var turn_manager: TurnManager
var _rng: RandomNumberGenerator
var _next_uid: int = 1


func _init(rng_seed: int = -1) -> void:
	_rng = RandomNumberGenerator.new()
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	turn_manager = TurnManager.new()
	turn_manager.step_changed.connect(func(_old: int, new_step: int): step_changed.emit(new_step))


func start_match(
	stage: StageDef,
	player_deck_defs: Array[CardDef],
	enemy_deck_defs: Array[CardDef]
) -> void:
	state = GameState.new()
	state.stage = stage
	state.turn_number = 0
	state.winner = ""
	state.cards_played_count = 0
	_next_uid = 1

	state.player_deck = DeckManager.new(player_deck_defs, _rng)
	state.enemy_deck = DeckManager.new(enemy_deck_defs, _rng)

	# Rút 5 lá mở đầu (đảm bảo có ít nhất 2 lá quái vật trên tay để mở màn mượt mà)
	_draw_opening_hand(state.player_deck)
	_draw_opening_hand(state.enemy_deck)

	match_started.emit(state)
	hand_updated.emit(GameState.TEAM_PLAYER)
	hand_updated.emit(GameState.TEAM_ENEMY)

	_begin_turn(GameState.TEAM_PLAYER)


func _draw_opening_hand(deck: DeckManager) -> void:
	# Đưa 2 quái vật lên đầu rút nếu có để người chơi luôn đặt được bài lượt 1
	var monster_indices: Array[int] = []
	for i in range(deck.draw_pile.size()):
		if deck.draw_pile[i].is_creature_card():
			monster_indices.append(i)
	if monster_indices.size() >= 2:
		var picked: Array[CardDef] = []
		for _k in range(2):
			var idx: int = monster_indices.pop_back()
			picked.append(deck.draw_pile[idx])
			deck.draw_pile.remove_at(idx)
		for p in picked:
			deck.draw_pile.append(p) # pop_back() sẽ rút những lá cuối trước
	deck.draw(INITIAL_DRAW)


# ==============================================================================
# BƯỚC 2: ĐẶT / THU HỒI / THAY THẾ QUÁI VẬT LÊN 5 LAND
# ==============================================================================

func can_summon_creature(team: String, hand_index: int, land_index: int) -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc"}
	if state.active_team != team:
		return {"ok": false, "reason": "Chưa tới lượt của bạn"}
	if team == GameState.TEAM_PLAYER and not turn_manager.can_summon():
		return {"ok": false, "reason": "Đã qua bước Đặt Quái Vật trong lượt này!"}
	if land_index < 0 or land_index >= GameState.LAND_COUNT:
		return {"ok": false, "reason": "Ô Land không hợp lệ"}

	var deck := state.get_deck(team)
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"ok": false, "reason": "Lá bài không hợp lệ"}
	var card: CardDef = deck.hand[hand_index]
	if not card.is_creature_card():
		return {"ok": false, "reason": "Đây không phải lá bài quái vật"}

	var existing := state.get_creature_at(team, land_index)
	if existing != null and existing.is_alive():
		if not existing.summoned_this_turn:
			return {"ok": false, "reason": "Ô Land này đã có quái vật từ lượt trước"}
		if existing.is_blocked(StatusRegistry.BLOCK_RECALL):
			var block_reason := "Quái vật đang bị Choáng, không thể thay thế!" if existing.has_status(StatusRegistry.STUN) else "Quái vật đang bị Trói chân, không thể thay thế!"
			return {"ok": false, "reason": block_reason}
		# Cho phép kéo thả thay thế quái vật vừa đặt trong lượt (nếu tay không bị kẹt)

	return {"ok": true, "reason": ""}


func summon_creature(team: String, hand_index: int, land_index: int, catalog: CatalogData) -> bool:
	var check := can_summon_creature(team, hand_index, land_index)
	if not check["ok"]:
		return false

	var deck := state.get_deck(team)
	var card: CardDef = deck.hand[hand_index]
	var c_def := catalog.get_creature(card.creature_code)
	if c_def == null:
		return false

	# Lấy lá bài ra khỏi tay trước để nếu ô Land đang có quái vừa đặt thì thu hồi không bị chặn bởi HAND_LIMIT
	deck.hand.remove_at(hand_index)

	var existing := state.get_creature_at(team, land_index)
	if existing != null and existing.is_alive() and existing.summoned_this_turn:
		recall_creature(team, land_index)

	var uid := "%s_%d" % ["P" if team == GameState.TEAM_PLAYER else "E", _next_uid]
	_next_uid += 1
	var inst := CreatureInstance.new(uid, team, land_index, c_def, card)
	state.set_creature_at(team, land_index, inst)

	_apply_passive_on_summon(inst)

	creature_summoned.emit(team, land_index, inst)
	hand_updated.emit(team)
	board_updated.emit()
	return true


func can_recall_creature(team: String, land_index: int) -> bool:
	if state == null or turn_manager.is_game_over() or state.active_team != team:
		return false
	if team == GameState.TEAM_PLAYER and not turn_manager.can_summon():
		return false
	var inst := state.get_creature_at(team, land_index)
	if inst == null or not inst.is_alive() or not inst.summoned_this_turn:
		return false
	if inst.is_blocked(StatusRegistry.BLOCK_RECALL):
		return false
	return true


func recall_creature(team: String, land_index: int) -> bool:
	if not can_recall_creature(team, land_index):
		return false

	var inst := state.get_creature_at(team, land_index)
	var deck := state.get_deck(team)
	if deck.hand.size() >= DeckManager.HAND_LIMIT:
		return false

	# Hoàn tác các buff nội tại đã cấp cho đồng minh khi đặt nhầm
	for buff_info in inst.granted_ally_atk_buffs:
		var ally := state.get_creature_by_id(str(buff_info.get("creature_id", "")))
		if ally != null and ally.is_alive():
			ally.atk = maxi(1, ally.atk - int(buff_info.get("amount", 0)))

	state.set_creature_at(team, land_index, null)
	if inst.source_card != null:
		deck.hand.append(inst.source_card)

	creature_recalled.emit(team, land_index, inst.source_card)
	hand_updated.emit(team)
	board_updated.emit()
	return true


# ==============================================================================
# BƯỚC 3: SỬ DỤNG LÁ BÀI PHÉP (KHÓA BƯỚC ĐẶT QUÁI VẬT)
# ==============================================================================

func can_cast_spell(team: String, hand_index: int, target_id: String = "") -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc"}
	if state.active_team != team:
		return {"ok": false, "reason": "Chưa tới lượt của bạn"}
	if team == GameState.TEAM_PLAYER and not turn_manager.can_cast_spell():
		return {"ok": false, "reason": "Đã qua bước Dùng Phép trong lượt này!"}

	var deck := state.get_deck(team)
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"ok": false, "reason": "Lá bài không hợp lệ"}
	var card: CardDef = deck.hand[hand_index]
	if not card.is_spell_card():
		return {"ok": false, "reason": "Đây không phải lá bài phép"}

	var mode := card.get_target_mode()
	if mode == "SINGLE_ENEMY":
		var t := state.get_creature_by_id(target_id)
		if t == null or not t.is_alive() or t.team == team:
			return {"ok": false, "reason": "Cần chọn 1 quái vật phe địch đang sống"}
	elif mode == "SINGLE_ALLY":
		var t := state.get_creature_by_id(target_id)
		if t == null or not t.is_alive() or t.team != team:
			return {"ok": false, "reason": "Cần chọn 1 quái vật phe ta đang sống"}
	elif mode == "ALL_ENEMIES" and state.get_alive_creatures(state.get_enemy_team(team)).is_empty():
		return {"ok": false, "reason": "Không có quái vật địch trên sân"}
	elif mode == "ALL_ALLIES" and state.get_alive_creatures(team).is_empty():
		return {"ok": false, "reason": "Không có quái vật đồng minh trên sân"}

	return {"ok": true, "reason": ""}


func cast_spell(team: String, hand_index: int, target_id: String = "") -> bool:
	var check := can_cast_spell(team, hand_index, target_id)
	if not check["ok"]:
		return false

	# Tiến lên bước SPELL -> khóa bước Đặt Quái Vật & Thu hồi
	if team == GameState.TEAM_PLAYER:
		_lock_summoned_creatures(team)
		turn_manager.transition_to(TurnManager.Step.SPELL)

	var deck := state.get_deck(team)
	var card := deck.discard_from_hand(hand_index)
	state.cards_played_count += 1

	var targets := _resolve_spell_targets(team, card, target_id)
	var target_ids := PackedStringArray()
	for t in targets:
		target_ids.append(t.id)

	spell_cast.emit(team, card, target_ids)
	_execute_spell_effects(team, card, targets)

	hand_updated.emit(team)
	board_updated.emit()
	_check_win_condition()
	return true


# ==============================================================================
# BƯỚC 4: KĨ NĂNG ĐẶC BIỆT CỦA QUÁI VẬT (KHÓA ĐẶT QUÁI & DÙNG PHÉP)
# ==============================================================================

func can_activate_skill(team: String, creature_id: String, target_id: String = "") -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc"}
	if state.active_team != team:
		return {"ok": false, "reason": "Chưa tới lượt của bạn"}
	if team == GameState.TEAM_PLAYER and not turn_manager.can_use_skill():
		return {"ok": false, "reason": "Không thể dùng kĩ năng sau khi đã Tấn Công!"}

	var c := state.get_creature_by_id(creature_id)
	if c == null or not c.is_alive() or c.team != team:
		return {"ok": false, "reason": "Quái vật không hợp lệ"}
	var has_custom := c.def.has_custom_skill_spec()
	if (c.def.skill_code.is_empty() or c.def.skill_code == "NONE") and not has_custom:
		return {"ok": false, "reason": "Quái vật không có kĩ năng đặc biệt"}
	if c.is_blocked(StatusRegistry.BLOCK_SKILL):
		var reason := "Quái vật đang bị Choáng!" if c.has_status(StatusRegistry.STUN) else "Kĩ năng đang bị khóa!"
		return {"ok": false, "reason": reason}
	if c.skill_used_this_turn:
		return {"ok": false, "reason": "Đã dùng kĩ năng trong lượt này"}
	if c.has_attacked_this_turn:
		return {"ok": false, "reason": "Chỉ được dùng kĩ năng trước khi tấn công"}
	var usage_mode := str(c.def.skill_spec.get("usageMode", "COOLDOWN")) if has_custom else "COOLDOWN"
	if usage_mode == "ONCE_PER_MATCH":
		if c.skill_used_in_match:
			return {"ok": false, "reason": "Kĩ năng chỉ dùng 1 lần mỗi trận"}
	elif c.skill_cooldown_left > 0:
		return {"ok": false, "reason": "Đang hồi chiêu (%d lượt)" % c.skill_cooldown_left}

	var cond_code := str(c.def.skill_spec.get("condition", "NONE")) if has_custom else c.def.skill_condition
	var cond_val := int(c.def.skill_spec.get("conditionValue", 0)) if has_custom else 0
	match cond_code:
		"HP_BELOW_PCT":
			var pct := clampi(cond_val if cond_val > 0 else 70, 1, 100)
			if c.hp_ratio() * 100.0 >= float(pct):
				return {"ok": false, "reason": "Chỉ kích hoạt khi HP dưới %d%%" % pct}
		"LOW_HP_70":
			if c.hp_ratio() >= 0.70:
				return {"ok": false, "reason": "Chỉ kích hoạt khi HP dưới 70%"}
		"MIN_ALLIES":
			var need := maxi(1, cond_val)
			if state.get_alive_creatures(team).size() - 1 < need:
				return {"ok": false, "reason": "Cần có ít nhất %d đồng minh khác trên sân" % need}
		"NEED_ALLY":
			if state.get_alive_creatures(team).size() < 2:
				return {"ok": false, "reason": "Cần có ít nhất 1 đồng minh khác trên sân"}
		"NEED_OPPOSITE_ENEMY":
			var opp := state.get_creature_at(state.get_enemy_team(team), c.land_index)
			if opp == null or not opp.is_alive():
				return {"ok": false, "reason": "Cần có quái địch ở Land đối diện"}
		"FROM_TURN":
			var req_turn := maxi(1, cond_val)
			if state.turn_number < req_turn:
				return {"ok": false, "reason": "Chỉ kích hoạt từ Lượt %d trở đi" % req_turn}
		"ONCE_PER_MATCH":
			if c.skill_used_in_match:
				return {"ok": false, "reason": "Kĩ năng chỉ dùng 1 lần mỗi trận"}

	if has_custom:
		var tm := c.def.get_skill_target_mode()
		var enemy_team := state.get_enemy_team(team)
		if tm == "MANUAL_ENEMY":
			if state.get_alive_creatures(enemy_team).is_empty():
				return {"ok": false, "reason": "Không có quái địch để chọn"}
			if not target_id.is_empty():
				var t := state.get_creature_by_id(target_id)
				if t == null or not t.is_alive() or t.team == team:
					return {"ok": false, "reason": "Cần chọn 1 quái địch đang sống"}
		elif tm == "MANUAL_ALLY":
			if state.get_alive_creatures(team).is_empty():
				return {"ok": false, "reason": "Không có quái phe ta để chọn"}
			if not target_id.is_empty():
				var t2 := state.get_creature_by_id(target_id)
				if t2 == null or not t2.is_alive() or t2.team != team:
					return {"ok": false, "reason": "Cần chọn 1 quái phe ta đang sống"}
		elif tm == "MANUAL_ANY":
			if not target_id.is_empty():
				var t3 := state.get_creature_by_id(target_id)
				if t3 == null or not t3.is_alive():
					return {"ok": false, "reason": "Mục tiêu không hợp lệ"}

	return {"ok": true, "reason": ""}


func activate_skill(team: String, creature_id: String, target_id: String = "") -> bool:
	var check := can_activate_skill(team, creature_id, target_id)
	if not check["ok"]:
		return false

	if team == GameState.TEAM_PLAYER:
		_lock_summoned_creatures(team)
		turn_manager.transition_to(TurnManager.Step.SKILL)

	var c := state.get_creature_by_id(creature_id)
	c.skill_used_this_turn = true
	c.skill_used_in_match = true

	var s_name := c.def.skill_name if not c.def.skill_name.is_empty() else "Kĩ năng"
	skill_activated.emit(team, c.id, s_name)

	if c.def.has_custom_skill_spec():
		var usage_mode := str(c.def.skill_spec.get("usageMode", "COOLDOWN"))
		if usage_mode != "ONCE_PER_MATCH":
			var cd := int(c.def.skill_spec.get("cooldown", 0))
			if cd > 0:
				c.skill_cooldown_left = cd
		_execute_skill_spec(c, c.def.skill_spec, target_id, true)
	else:
		var enemy_team := state.get_enemy_team(team)
		match c.def.skill_code:
			"SHIELD_BASH":
				c.temp_atk_bonus_this_turn += 4
				creature_buffed.emit(c.id, "ATK", 4)
			"EMBER_SPARK":
				c.skill_cooldown_left = 2
				var opp := state.get_creature_at(enemy_team, c.land_index)
				if opp != null and opp.is_alive():
					if EffectResolver.consume_spell_immune(opp):
						creature_immune.emit(opp.id, "SPELL_IMMUNE")
					else:
						_apply_status_with_event(opp, "BURN", 2, 4)
			"TOXIC_SPIT":
				c.skill_cooldown_left = 1
				var opp2 := state.get_creature_at(enemy_team, c.land_index)
				if opp2 != null and opp2.is_alive():
					if EffectResolver.consume_spell_immune(opp2):
						creature_immune.emit(opp2.id, "SPELL_IMMUNE")
					else:
						_apply_damage_with_event(opp2, 6, true, "SKILL")
						if opp2.is_alive():
							_apply_status_with_event(opp2, "POISON", 2, 3)
			"HOWL_HEAL":
				c.skill_cooldown_left = 2
				for ally in state.get_alive_creatures(team):
					var healed := EffectResolver.apply_heal(ally, 6)
					if healed > 0:
						creature_healed.emit(ally.id, healed)
			"DRAGON_ROAR":
				EffectResolver.apply_atk_buff(c, 5)
				creature_buffed.emit(c.id, "ATK", 5)
				for enemy in state.get_alive_creatures(enemy_team):
					if EffectResolver.consume_spell_immune(enemy):
						creature_immune.emit(enemy.id, "SPELL_IMMUNE")
					else:
						_apply_damage_with_event(enemy, 6, false, "SKILL")

	board_updated.emit()
	_check_win_condition()
	return true


# ==============================================================================
# BƯỚC 5: TẤN CÔNG LAND ĐỐI DIỆN (MỖI QUÁI VẬT 1 LẦN/LƯỢT)
# ==============================================================================

func is_first_turn_attack_blocked(team: String) -> bool:
	return state != null and state.turn_number <= 1 and team == GameState.TEAM_PLAYER


func can_attack_with_creature(team: String, creature_id: String) -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc"}
	if state.active_team != team:
		return {"ok": false, "reason": "Chưa tới lượt của bạn"}
	if is_first_turn_attack_blocked(team):
		return {"ok": false, "reason": "Người chơi đi trước không được tấn công ở Lượt 1"}
	if team == GameState.TEAM_PLAYER and not turn_manager.can_attack():
		return {"ok": false, "reason": "Không thể tấn công ở bước hiện tại"}

	var c := state.get_creature_by_id(creature_id)
	if c == null or not c.is_alive() or c.team != team:
		return {"ok": false, "reason": "Quái vật không hợp lệ"}
	if c.has_attacked_this_turn:
		return {"ok": false, "reason": "Quái vật này đã tấn công trong lượt rồi"}
	if c.is_blocked(StatusRegistry.BLOCK_ATTACK):
		var reason := "Quái vật đang bị Choáng, không thể tấn công!" if c.has_status(StatusRegistry.STUN) else "Quái vật đang bị cấm tấn công!"
		return {"ok": false, "reason": reason}

	return {"ok": true, "reason": ""}


func attack_opposite_land(team: String, creature_id: String) -> bool:
	var check := can_attack_with_creature(team, creature_id)
	if not check["ok"]:
		return false

	if team == GameState.TEAM_PLAYER:
		_lock_summoned_creatures(team)
		turn_manager.transition_to(TurnManager.Step.ATTACK)

	var attacker := state.get_creature_by_id(creature_id)
	attacker.has_attacked_this_turn = true

	var enemy_team := state.get_enemy_team(team)
	var target := state.get_creature_at(enemy_team, attacker.land_index)
	var dmg := attacker.get_effective_atk()

	if target != null and target.is_alive():
		attack_executed.emit(attacker.id, target.id, attacker.land_index, false)
		_trigger_passive_event(attacker, "ON_ATTACK", target.id)
		var target_silenced := target.is_blocked(StatusRegistry.BLOCK_PASSIVE)
		_apply_damage_with_event(target, dmg, false, "ATTACK")
		# Nội tại phản độc VENOM_SKIN hoặc passive_spec ON_HIT
		if target.is_alive():
			_trigger_passive_event(target, "ON_HIT", attacker.id)
		if target.def.passive_code == "VENOM_SKIN" and not target_silenced and attacker.is_alive():
			_apply_status_with_event(attacker, "POISON", 2, 3)
	else:
		# Land đối diện trống -> đánh trực tiếp vào Máu Chủ Tướng đối phương!
		attack_executed.emit(attacker.id, "", attacker.land_index, true)
		_trigger_passive_event(attacker, "ON_ATTACK", "")
		var dealt := state.damage_hero(enemy_team, dmg)
		hero_damaged.emit(enemy_team, dealt, state.get_hero_hp(enemy_team))

	board_updated.emit()
	_check_win_condition()
	return true


# ==============================================================================
# QUẢN LÝ LƯỢT & BƯỚC
# ==============================================================================

func advance_step_to(next_step: int) -> void:
	if state == null or not turn_manager.is_player_active():
		return
	if next_step > turn_manager.current_step and next_step <= TurnManager.Step.ATTACK:
		_lock_summoned_creatures(GameState.TEAM_PLAYER)
		turn_manager.transition_to(next_step)


func end_player_turn() -> void:
	if state == null or not turn_manager.is_player_active():
		return
	_end_turn_cleanup(GameState.TEAM_PLAYER)
	_begin_turn(GameState.TEAM_ENEMY)


func end_ai_turn() -> void:
	if state == null or not turn_manager.is_ai_turn():
		return
	_end_turn_cleanup(GameState.TEAM_ENEMY)
	_begin_turn(GameState.TEAM_PLAYER)


func run_full_ai_turn(catalog: CatalogData) -> void:
	if state == null or not turn_manager.is_ai_turn():
		return
	EnemyAI.execute_ai_turn(self, catalog)
	if turn_manager.is_ai_turn():
		end_ai_turn()


func _begin_turn(team: String) -> void:
	if turn_manager.is_game_over():
		return

	state.active_team = team
	if team == GameState.TEAM_PLAYER:
		state.turn_number += 1
		turn_manager.transition_to(TurnManager.Step.SUMMON)
	else:
		turn_manager.transition_to(TurnManager.Step.AI_TURN)

	# Bước 1: Tự động rút 1 lá (từ lượt 2 trở đi; lượt 1 đã có 5 lá mở đầu)
	if state.turn_number > 1:
		state.get_deck(team).draw(TURN_DRAW)
		hand_updated.emit(team)

	# Reset trạng thái lượt cho quái vật của phe đang đi & xử lý hồi chiêu / trạng thái
	for c in state.get_alive_creatures(team):
		c.summoned_this_turn = false
		c.has_attacked_this_turn = false
		c.skill_used_this_turn = false
		c.temp_atk_bonus_this_turn = 0
		if c.skill_cooldown_left > 0:
			c.skill_cooldown_left -= 1

		var tick_events := EffectResolver.tick_statuses(c)
		for ev in tick_events:
			if str(ev.get("kind", "DAMAGE")) == "HEAL":
				creature_healed.emit(c.id, int(ev.get("amount", 0)))
			else:
				creature_damaged.emit(c.id, int(ev["hp_damage"]), int(ev["shield_absorbed"]), str(ev["status_type"]))
				if bool(ev["died"]):
					_handle_creature_death(c, bool(ev.get("was_silenced", false)))
		if c.is_alive():
			_trigger_passive_event(c, "ON_TURN_START", "")

	board_updated.emit()
	if _check_win_condition():
		return
	turn_changed.emit(team, state.turn_number)


func _end_turn_cleanup(team: String) -> void:
	_lock_summoned_creatures(team)
	for c in state.get_alive_creatures(team):
		c.summoned_this_turn = false
		c.temp_atk_bonus_this_turn = 0
		EffectResolver.tick_end_of_turn_statuses(c)


func _lock_summoned_creatures(team: String) -> void:
	for c in state.get_alive_creatures(team):
		c.summoned_this_turn = false
		if c.pending_summon_passive:
			c.pending_summon_passive = false
			if not c.is_blocked(StatusRegistry.BLOCK_PASSIVE) and c.def.has_custom_passive_spec() and str(c.def.passive_spec.get("trigger", "ON_SUMMON")) == "ON_SUMMON":
				_execute_skill_spec(c, c.def.passive_spec, "", false)


func _apply_passive_on_summon(c: CreatureInstance) -> void:
	if c.def.has_custom_passive_spec():
		var trig := str(c.def.passive_spec.get("trigger", "ON_SUMMON"))
		if trig == "ON_SUMMON":
			# Trì hoãn kích hoạt tới khi khóa bước Đặt Quái để chặn exploit đặt-thu hồi spam
			c.pending_summon_passive = true
		return
	match c.def.passive_code:
		"TOUGH_HUSK":
			var gained := EffectResolver.apply_max_hp_buff(c, 8)
			if gained > 0:
				creature_buffed.emit(c.id, "MAX_HP", gained)
		"BLAZING_AURA":
			EffectResolver.apply_atk_buff(c, 2)
			creature_buffed.emit(c.id, "ATK", 2)
		"PACK_SPIRIT":
			var healed := EffectResolver.apply_heal(c, 4)
			if healed > 0:
				creature_healed.emit(c.id, healed)
			for adj in [c.land_index - 1, c.land_index + 1]:
				var ally := state.get_creature_at(c.team, adj)
				if ally != null and ally.is_alive():
					EffectResolver.apply_atk_buff(ally, 2)
					c.granted_ally_atk_buffs.append({"creature_id": ally.id, "amount": 2})
					creature_buffed.emit(ally.id, "ATK", 2)
		"PYRO_SCALE":
			EffectResolver.apply_atk_buff(c, 3)
			c.defense += 2
			creature_buffed.emit(c.id, "ATK", 3)


func _trigger_passive_event(c: CreatureInstance, trigger_name: String, context_target_id: String = "") -> void:
	if c == null or not c.def.has_custom_passive_spec():
		return
	if c.is_blocked(StatusRegistry.BLOCK_PASSIVE):
		return
	if str(c.def.passive_spec.get("trigger", "ON_SUMMON")) != trigger_name:
		return
	_execute_skill_spec(c, c.def.passive_spec, context_target_id, false)


func _resolve_spec_targets(caster: CreatureInstance, target_mode: String, manual_target_id: String = "") -> Array[CreatureInstance]:
	var out: Array[CreatureInstance] = []
	var team := caster.team
	var enemy_team := state.get_enemy_team(team)
	match target_mode:
		"SELF":
			if caster.is_alive():
				out.append(caster)
		"TARGET_OF_EVENT":
			var ev_t := state.get_creature_by_id(manual_target_id)
			if ev_t != null and ev_t.is_alive():
				out.append(ev_t)
		"OPPOSITE_ENEMY":
			var opp := state.get_creature_at(enemy_team, caster.land_index)
			if opp != null and opp.is_alive():
				out.append(opp)
		"LEFT_ALLY":
			var left := state.get_creature_at(team, caster.land_index - 1)
			if left != null and left.is_alive():
				out.append(left)
		"RIGHT_ALLY":
			var right := state.get_creature_at(team, caster.land_index + 1)
			if right != null and right.is_alive():
				out.append(right)
		"ADJACENT_ALLIES":
			for idx in [caster.land_index - 1, caster.land_index + 1]:
				var adj := state.get_creature_at(team, idx)
				if adj != null and adj.is_alive():
					out.append(adj)
		"ALL_ENEMIES":
			out = state.get_alive_creatures(enemy_team)
		"ALL_ALLIES":
			out = state.get_alive_creatures(team)
		"LOWEST_HP_ALLY":
			var picked := _pick_by_stat(state.get_alive_creatures(team), "HP", true)
			if picked != null:
				out.append(picked)
		"LOWEST_ATK_ALLY":
			var picked2 := _pick_by_stat(state.get_alive_creatures(team), "ATK", true)
			if picked2 != null:
				out.append(picked2)
		"LOWEST_DEF_ALLY":
			var picked3 := _pick_by_stat(state.get_alive_creatures(team), "DEF", true)
			if picked3 != null:
				out.append(picked3)
		"LOWEST_HP_ENEMY":
			var picked4 := _pick_by_stat(state.get_alive_creatures(enemy_team), "HP", true)
			if picked4 != null:
				out.append(picked4)
		"HIGHEST_ATK_ENEMY":
			var picked5 := _pick_by_stat(state.get_alive_creatures(enemy_team), "ATK", false)
			if picked5 != null:
				out.append(picked5)
		"LOWEST_DEF_ENEMY":
			var picked6 := _pick_by_stat(state.get_alive_creatures(enemy_team), "DEF", true)
			if picked6 != null:
				out.append(picked6)
		"MANUAL_ENEMY":
			var t := state.get_creature_by_id(manual_target_id)
			if t != null and t.is_alive() and t.team != team:
				out.append(t)
			else:
				var fallback := _pick_by_stat(state.get_alive_creatures(enemy_team), "HP", true)
				if fallback != null:
					out.append(fallback)
		"MANUAL_ALLY":
			var t2 := state.get_creature_by_id(manual_target_id)
			if t2 != null and t2.is_alive() and t2.team == team:
				out.append(t2)
			else:
				var fallback2 := _pick_by_stat(state.get_alive_creatures(team), "HP", true)
				if fallback2 != null:
					out.append(fallback2)
		"MANUAL_ANY":
			var t3 := state.get_creature_by_id(manual_target_id)
			if t3 != null and t3.is_alive():
				out.append(t3)
			elif caster.is_alive():
				out.append(caster)
	return out


func _pick_by_stat(list: Array[CreatureInstance], stat: String, find_min: bool) -> CreatureInstance:
	if list.is_empty():
		return null
	var best: CreatureInstance = list[0]
	var best_val := _stat_value(best, stat)
	for i in range(1, list.size()):
		var cur := list[i]
		var val := _stat_value(cur, stat)
		if (find_min and val < best_val) or (not find_min and val > best_val):
			best = cur
			best_val = val
	return best


func _stat_value(c: CreatureInstance, stat: String) -> int:
	match stat:
		"HP":
			return c.hp
		"ATK":
			return c.get_effective_atk()
		"DEF":
			return c.get_effective_defense()
		_:
			return c.hp


func _execute_skill_spec(caster: CreatureInstance, spec: Dictionary, manual_target_id: String, is_active_skill: bool) -> void:
	var eff_type := str(spec.get("effectType", ""))
	var target_mode := str(spec.get("targetMode", "SELF"))
	var hp_val := int(spec.get("hpValue", 0))
	var max_hp_val := int(spec.get("maxHpValue", 0)) + int(spec.get("shieldValue", 0))
	var atk_val := int(spec.get("atkValue", 0))
	var def_val := int(spec.get("defValue", 0))
	var armor_pierce := bool(spec.get("armorPierce", false))
	var charges := maxi(0, int(spec.get("charges", 1)))
	var turns := maxi(0, int(spec.get("turns", 1)))
	var dur_mode := str(spec.get("durationMode", "TURNS"))
	var status_type := str(spec.get("status", ""))
	var status_turns := int(spec.get("statusTurns", 2))
	var status_val := int(spec.get("statusValue", 3))

	if target_mode == "ENEMY_HERO":
		if eff_type == "DAMAGE_DEBUFF" and hp_val > 0:
			var enemy_team := state.get_enemy_team(caster.team)
			var dealt := state.damage_hero(enemy_team, hp_val)
			hero_damaged.emit(enemy_team, dealt, state.get_hero_hp(enemy_team))
		return

	var targets := _resolve_spec_targets(caster, target_mode, manual_target_id)
	for t in targets:
		if not t.is_alive():
			continue
		var is_enemy_target := t.team != caster.team
		match eff_type:
			"DAMAGE_DEBUFF":
				if is_enemy_target and is_active_skill and EffectResolver.consume_spell_immune(t):
					creature_immune.emit(t.id, "SPELL_IMMUNE")
					continue
				if hp_val > 0:
					_apply_damage_with_event(t, hp_val, armor_pierce, "SKILL")
				if not t.is_alive():
					continue
				if atk_val > 0:
					var d_atk := EffectResolver.apply_atk_buff(t, -atk_val)
					if d_atk != 0:
						creature_buffed.emit(t.id, "ATK", d_atk)
				if def_val > 0:
					var d_def := EffectResolver.apply_def_buff(t, -def_val)
					if d_def != 0:
						creature_buffed.emit(t.id, "DEF", d_def)
				if not status_type.is_empty():
					_apply_status_with_event(t, status_type, maxi(1, status_turns), maxi(1, status_val))
			"BUFF":
				if max_hp_val > 0:
					var g_max := EffectResolver.apply_max_hp_buff(t, max_hp_val)
					if g_max > 0:
						creature_buffed.emit(t.id, "MAX_HP", g_max)
				if hp_val > 0:
					var healed := EffectResolver.apply_heal(t, hp_val)
					if healed > 0:
						creature_healed.emit(t.id, healed)
				if atk_val > 0:
					var g_atk := EffectResolver.apply_atk_buff(t, atk_val)
					if g_atk != 0:
						creature_buffed.emit(t.id, "ATK", g_atk)
				if def_val > 0:
					var g_def := EffectResolver.apply_def_buff(t, def_val)
					if g_def != 0:
						creature_buffed.emit(t.id, "DEF", g_def)
			"DAMAGE_IMMUNE":
				var c_cnt := maxi(1, charges)
				_apply_status_with_event(t, "DAMAGE_IMMUNE", 0, 0, c_cnt)
			"SPELL_IMMUNE":
				if dur_mode == "HITS":
					_apply_status_with_event(t, "SPELL_IMMUNE", 0, 0, maxi(1, charges))
				else:
					_apply_status_with_event(t, "SPELL_IMMUNE", maxi(1, turns), 0, 0)
			"SKILL_LOCK":
				if is_enemy_target and is_active_skill and EffectResolver.consume_spell_immune(t):
					creature_immune.emit(t.id, "SPELL_IMMUNE")
					continue
				_apply_status_with_event(t, "SKILL_LOCK", maxi(1, turns), 0, 0)


func _execute_spell_effects(team: String, card: CardDef, targets: Array[CreatureInstance]) -> void:
	var eff := card.effect
	var armor_pierce := bool(eff.get("armor_pierce", false))
	var status_type := str(eff.get("status", ""))
	var status_turns := int(eff.get("status_turns", 0))
	var status_value := int(eff.get("status_value", 0))
	var heal_amt := int(eff.get("heal", 0))
	var max_hp_buff := int(eff.get("max_hp_buff", 0)) + int(eff.get("shield", 0))
	var atk_buff := int(eff.get("atk_buff", 0))
	var draw_amt := int(eff.get("draw", 0))

	if card.power > 0:
		for t in targets:
			if not t.is_alive():
				continue
			if t.team != team and EffectResolver.consume_spell_immune(t):
				creature_immune.emit(t.id, "SPELL_IMMUNE")
				continue
			_apply_damage_with_event(t, card.power, armor_pierce, "SPELL")
			if t.is_alive() and not status_type.is_empty():
				_apply_status_with_event(t, status_type, status_turns, status_value)
	else:
		for t in targets:
			if not t.is_alive():
				continue
			if t.team != team and EffectResolver.consume_spell_immune(t):
				creature_immune.emit(t.id, "SPELL_IMMUNE")
				continue
			if max_hp_buff > 0:
				var gained := EffectResolver.apply_max_hp_buff(t, max_hp_buff)
				if gained > 0:
					creature_buffed.emit(t.id, "MAX_HP", gained)
			if heal_amt > 0:
				var healed := EffectResolver.apply_heal(t, heal_amt)
				if healed > 0:
					creature_healed.emit(t.id, healed)
			if atk_buff != 0:
				var delta := EffectResolver.apply_atk_buff(t, atk_buff)
				if delta != 0:
					creature_buffed.emit(t.id, "ATK", delta)
			if not status_type.is_empty():
				_apply_status_with_event(t, status_type, status_turns, status_value)

	if draw_amt > 0:
		state.get_deck(team).draw(draw_amt)


func _apply_damage_with_event(target: CreatureInstance, raw_dmg: int, armor_pierce: bool, source_type: String) -> void:
	var res := EffectResolver.apply_damage(target, raw_dmg, armor_pierce, EffectResolver.normalize_channel(source_type))
	if bool(res.get("immune", false)):
		creature_immune.emit(target.id, str(res.get("immune_type", StatusRegistry.DAMAGE_IMMUNE)))
		return
	creature_damaged.emit(target.id, int(res["hp_damage"]), int(res["shield_absorbed"]), source_type)
	if bool(res["died"]):
		_handle_creature_death(target, bool(res.get("was_silenced", false)))


func _apply_status_with_event(target: CreatureInstance, status_type: String, turns: int, value: int, charges: int = 0) -> void:
	var norm_type := status_type.to_upper()
	var res := EffectResolver.apply_status(target, norm_type, turns, value, charges)
	if bool(res["immune"]):
		creature_immune.emit(target.id, norm_type)
	elif bool(res["applied"]):
		var eff_val := value
		if eff_val <= 0:
			var def_val := StatusRegistry.get_default_value(norm_type)
			if def_val > 0:
				eff_val = def_val
		creature_status_applied.emit(target.id, norm_type, turns, eff_val if charges <= 0 else charges)


func _handle_creature_death(c: CreatureInstance, was_silenced: bool = false) -> void:
	var dead_land := c.land_index
	var dead_team := c.team
	state.set_creature_at(dead_team, dead_land, null)
	if not was_silenced:
		_trigger_passive_event(c, "ON_DEATH", "")
	creature_died.emit(dead_team, dead_land, c.id)


func _resolve_spell_targets(team: String, card: CardDef, target_id: String) -> Array[CreatureInstance]:
	var mode := card.get_target_mode()
	var out: Array[CreatureInstance] = []
	match mode:
		"SINGLE_ENEMY", "SINGLE_ALLY":
			var t := state.get_creature_by_id(target_id)
			if t != null and t.is_alive():
				out.append(t)
		"ALL_ENEMIES":
			out = state.get_alive_creatures(state.get_enemy_team(team))
		"ALL_ALLIES":
			out = state.get_alive_creatures(team)
	return out


func _check_win_condition() -> bool:
	if turn_manager.is_game_over():
		return true

	if state.enemy_hero_hp <= 0:
		state.winner = GameState.TEAM_PLAYER
		turn_manager.transition_to(TurnManager.Step.GAME_OVER)
		match_ended.emit(GameState.TEAM_PLAYER, _build_summary("WIN"))
		return true
	if state.player_hero_hp <= 0:
		state.winner = GameState.TEAM_ENEMY
		turn_manager.transition_to(TurnManager.Step.GAME_OVER)
		match_ended.emit(GameState.TEAM_ENEMY, _build_summary("LOSS"))
		return true
	return false


func _build_summary(result: String) -> Dictionary:
	var exp_gain := state.stage.reward_exp if result == "WIN" else int(state.stage.reward_exp * 0.35)
	var gold_gain := state.stage.reward_gold if result == "WIN" else int(state.stage.reward_gold * 0.25)
	return {
		"result": result,
		"stageCode": state.stage.code,
		"stageName": state.stage.display_name,
		"turns": state.turn_number,
		"cardsPlayed": state.cards_played_count,
		"expGained": exp_gain,
		"goldGained": gold_gain,
	}
