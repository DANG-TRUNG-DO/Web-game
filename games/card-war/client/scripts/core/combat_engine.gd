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
signal creature_sacrificed(team: String, land_index: int, creature_id: String, stars: int)
signal creature_recalled(team: String, land_index: int, card: CardDef)
signal spell_cast(team: String, card: CardDef, target_ids: PackedStringArray)
signal skill_activated(team: String, creature_id: String, skill_name: String)
signal attack_executed(attacker_id: String, target_id: String, target_land: int, hit_hero: bool)
signal creature_damaged(creature_id: String, hp_damage: int, shield_absorbed: int, source_type: String)
signal hero_damaged(team: String, damage: int, remaining_hp: int)
signal hero_healed(team: String, amount: int, remaining_hp: int)
signal creature_healed(creature_id: String, amount: int)
signal creature_shielded(creature_id: String, amount: int)
signal creature_buffed(creature_id: String, stat_name: String, amount: int)
signal creature_status_applied(creature_id: String, status_type: String, turns: int, value: int)
signal creature_status_removed(creature_id: String, statuses: PackedStringArray, kind: String)
signal creature_bounced(team: String, land_index: int, creature_id: String, card_code: String, to_discard: bool)
signal creature_cooldown_changed(creature_id: String, cooldown_left: int, delta: int)
signal creature_immune(creature_id: String, status_type: String)
signal creature_died(team: String, land_index: int, creature_id: String)
signal land_status_changed(team: String, land_index: int, statuses: Array)
signal lands_swapped(team: String, land_a: int, land_b: int)
signal creature_revived(team: String, land_index: int, grave_id: String, creature: CreatureInstance)
signal reaction_triggered(creature_id: String, reaction_id: String, label_vi: String, bonus_damage: int)
signal private_reveal(viewer_team: String, cards: PackedStringArray, until_turn: int)
signal choice_required(viewer_team: String, choice_id: String, kind: String, options: Array)
signal choice_resolved(team: String, choice_id: String, kind: String, option_id: String)
signal match_ended(winner: String, summary: Dictionary)

var state: GameState
var turn_manager: TurnManager
var _rng: RandomNumberGenerator
var _next_uid: int = 1
var _grave_def_cache: Dictionary = {}
var _grave_card_cache: Dictionary = {}
var pending_choice: Dictionary = {}


func _gen_uid(prefix: String = "U") -> String:
	var uid := "%s_%d" % [prefix, _next_uid]
	_next_uid += 1
	return uid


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

	# Rút 5 lá mở đầu (ưu tiên đảm bảo có ít nhất 2 quái vật 1★ trên tay để mở màn mượt mà)
	_draw_opening_hand(state.player_deck)
	_draw_opening_hand(state.enemy_deck)

	match_started.emit(state)
	hand_updated.emit(GameState.TEAM_PLAYER)
	hand_updated.emit(GameState.TEAM_ENEMY)

	_begin_turn(GameState.TEAM_PLAYER)


func _draw_opening_hand(deck: DeckManager) -> void:
	# Ưu tiên đưa tối đa 2 quái vật 1★ lên đầu rút để người chơi luôn đặt được bài lượt 1
	var star1_indices: Array[int] = []
	var other_monster_indices: Array[int] = []
	for i in range(deck.draw_pile.size()):
		var c: CardDef = deck.draw_pile[i]
		if c.is_creature_card():
			if c.get_required_tribute_stars() == 0:
				star1_indices.append(i)
			else:
				other_monster_indices.append(i)
	var chosen_indices: Array[int] = []
	while chosen_indices.size() < 2 and not star1_indices.is_empty():
		chosen_indices.append(star1_indices.pop_back())
	while chosen_indices.size() < 2 and not other_monster_indices.is_empty():
		chosen_indices.append(other_monster_indices.pop_back())
	if chosen_indices.size() >= 1:
		chosen_indices.sort()
		var picked: Array[CardDef] = []
		for k in range(chosen_indices.size() - 1, -1, -1):
			var idx: int = chosen_indices[k]
			picked.append(deck.draw_pile[idx])
			deck.draw_pile.remove_at(idx)
		for p in picked:
			deck.draw_pile.append(p) # pop_back() sẽ rút những lá cuối trước
	deck.draw(INITIAL_DRAW)


# ==============================================================================
# BƯỚC 2: ĐẶT / HI SINH TRIỆU HỒI / THU HỒI QUÁI VẬT LÊN 5 LAND
# ==============================================================================

func get_total_board_stars(team: String) -> int:
	if state == null:
		return 0
	var total := 0
	for c in state.get_alive_creatures(team):
		total += c.get_star_level()
	return total


func can_afford_tribute(team: String, hand_index: int) -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc", "required_stars": 0, "board_stars": 0}
	if state.active_team != team:
		return {"ok": false, "reason": "Chưa tới lượt của bạn", "required_stars": 0, "board_stars": 0}
	if team == GameState.TEAM_PLAYER and not turn_manager.can_summon():
		return {"ok": false, "reason": "Đã qua bước Đặt Quái Vật trong lượt này!", "required_stars": 0, "board_stars": 0}
	var deck := state.get_deck(team)
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"ok": false, "reason": "Lá bài không hợp lệ", "required_stars": 0, "board_stars": 0}
	var card: CardDef = deck.hand[hand_index]
	if not card.is_creature_card():
		return {"ok": false, "reason": "Đây không phải lá bài quái vật", "required_stars": 0, "board_stars": 0}
	var req := card.get_required_tribute_stars()
	var board_stars := get_total_board_stars(team)
	if req > 0 and board_stars < req:
		return {
			"ok": false,
			"reason": "Cần hi sinh ít nhất %d★ trên sân để triệu hồi %s (hiện có %d★)!" % [req, card.display_name, board_stars],
			"required_stars": req,
			"board_stars": board_stars,
		}
	# Kiểm tra xem có ít nhất 1 ô Land hợp lệ không (không bị Phong Ấn)
	var has_valid_land := false
	for i in range(GameState.LAND_COUNT):
		var ls := state.get_land_state(team, i)
		if ls != null and ls.is_sealed():
			continue
		var occ := state.get_creature_at(team, i)
		if occ == null or not occ.is_alive():
			has_valid_land = true
			break
		if req > 0:
			# Có thể đặt lên chính ô của quái vật bị hi sinh
			has_valid_land = true
			break
		if occ.summoned_this_turn and not occ.summoned_by_tribute and not occ.is_blocked(StatusRegistry.BLOCK_RECALL):
			has_valid_land = true
			break
	if not has_valid_land:
		return {
			"ok": false,
			"reason": "Không có Ô Đất hợp lệ để triệu hồi!",
			"required_stars": req,
			"board_stars": board_stars,
		}
	return {"ok": true, "reason": "", "required_stars": req, "board_stars": board_stars}


func validate_tribute_selection(team: String, required_stars: int, tribute_land_indices: Array) -> Dictionary:
	var norm: Array[int] = []
	for raw in tribute_land_indices:
		var idx := int(raw)
		if idx < 0 or idx >= GameState.LAND_COUNT:
			return {"ok": false, "reason": "Ô Đất hi sinh không hợp lệ!", "indices": norm, "total_stars": 0}
		if norm.has(idx):
			return {"ok": false, "reason": "Không thể chọn trùng 1 quái vật để hi sinh!", "indices": norm, "total_stars": 0}
		norm.append(idx)

	if required_stars <= 0:
		if not norm.is_empty():
			return {"ok": false, "reason": "Quái vật 1★ không cần hi sinh!", "indices": norm, "total_stars": 0}
		return {"ok": true, "reason": "", "indices": norm, "total_stars": 0}

	if norm.is_empty():
		return {"ok": false, "reason": "Cần chọn quái vật trên sân để hi sinh ít nhất %d★!" % required_stars, "indices": norm, "total_stars": 0}

	var total_stars := 0
	var min_star := 999
	for idx in norm:
		var c := state.get_creature_at(team, idx)
		if c == null or not c.is_alive():
			return {"ok": false, "reason": "Ô Đất %d không có quái vật phe ta để hi sinh!" % (idx + 1), "indices": norm, "total_stars": total_stars}
		var st := c.get_star_level()
		total_stars += st
		if st < min_star:
			min_star = st

	if total_stars < required_stars:
		return {
			"ok": false,
			"reason": "Tổng sao hi sinh chưa đủ (%d/%d★)!" % [total_stars, required_stars],
			"indices": norm,
			"total_stars": total_stars,
		}
	if total_stars - min_star >= required_stars:
		return {
			"ok": false,
			"reason": "Đang chọn thừa quái vật hi sinh (đã đủ %d★ mà không cần hi sinh thêm)!" % required_stars,
			"indices": norm,
			"total_stars": total_stars,
		}
	return {"ok": true, "reason": "", "indices": norm, "total_stars": total_stars}


func can_summon_creature(team: String, hand_index: int, land_index: int, tribute_land_indices: Array = []) -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc"}
	if state.active_team != team:
		return {"ok": false, "reason": "Chưa tới lượt của bạn"}
	if team == GameState.TEAM_PLAYER and not turn_manager.can_summon():
		return {"ok": false, "reason": "Đã qua bước Đặt Quái Vật trong lượt này!"}
	if land_index < 0 or land_index >= GameState.LAND_COUNT:
		return {"ok": false, "reason": "Ô Land không hợp lệ"}
	var land_st := state.get_land_state(team, land_index)
	if land_st != null and land_st.is_sealed():
		return {"ok": false, "reason": "Ô Đất này đang bị Phong Ấn, không thể triệu hồi!"}

	var deck := state.get_deck(team)
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"ok": false, "reason": "Lá bài không hợp lệ"}
	var card: CardDef = deck.hand[hand_index]
	if not card.is_creature_card():
		return {"ok": false, "reason": "Đây không phải lá bài quái vật"}

	var req_stars := card.get_required_tribute_stars()
	var trib_chk := validate_tribute_selection(team, req_stars, tribute_land_indices)
	if not bool(trib_chk["ok"]):
		return {"ok": false, "reason": str(trib_chk["reason"])}
	var norm_tributes: Array = trib_chk["indices"]

	var existing := state.get_creature_at(team, land_index)
	if existing != null and existing.is_alive() and not norm_tributes.has(land_index):
		if not existing.summoned_this_turn:
			return {"ok": false, "reason": "Ô Land này đã có quái vật từ lượt trước"}
		if existing.summoned_by_tribute:
			return {"ok": false, "reason": "Không thể thay thế quái vật đã hi sinh để triệu hồi!"}
		if existing.is_blocked(StatusRegistry.BLOCK_RECALL):
			var block_reason := "Quái vật đang bị Choáng, không thể thay thế!" if existing.has_status(StatusRegistry.STUN) else "Quái vật đang bị Trói chân, không thể thay thế!"
			return {"ok": false, "reason": block_reason}
		# Cho phép kéo thả thay thế quái vật vừa đặt trong lượt (nếu tay không bị kẹt)

	return {"ok": true, "reason": ""}


func summon_creature(team: String, hand_index: int, land_index: int, catalog: CatalogData, tribute_land_indices: Array = []) -> bool:
	var check := can_summon_creature(team, hand_index, land_index, tribute_land_indices)
	if not check["ok"]:
		return false

	var deck := state.get_deck(team)
	var card: CardDef = deck.hand[hand_index]
	var c_def := catalog.get_creature(card.creature_code)
	if c_def == null:
		return false

	var req_stars := card.get_required_tribute_stars()
	var norm_tributes: Array[int] = []
	for raw in tribute_land_indices:
		norm_tributes.append(int(raw))

	# Lấy lá bài ra khỏi tay trước để nếu ô Land đang có quái vừa đặt thì thu hồi không bị chặn bởi HAND_LIMIT
	deck.hand.remove_at(hand_index)

	# Thực hiện hi sinh các quái vật đã chọn (đưa vào Mộ bài, không kích hoạt ON_DEATH)
	for t_land in norm_tributes:
		var sac := state.get_creature_at(team, t_land)
		if sac != null and sac.is_alive():
			var sac_stars := sac.get_star_level()
			sac.remove_stat_modifiers_by_source_prefix(LandState.AURA_SOURCE_PREFIX)
			sac.hp = 0
			sac.shield = 0
			sac.statuses.clear()
			sac.stat_modifiers.clear()
			creature_sacrificed.emit(team, t_land, sac.id, sac_stars)
			_handle_creature_death(sac, true)

	var existing := state.get_creature_at(team, land_index)
	if existing != null and existing.is_alive() and existing.summoned_this_turn and not existing.summoned_by_tribute:
		recall_creature(team, land_index)

	var uid := "%s_%d" % ["P" if team == GameState.TEAM_PLAYER else "E", _next_uid]
	_next_uid += 1
	var inst := CreatureInstance.new(uid, team, land_index, c_def, card)
	inst.summoned_by_tribute = req_stars > 0
	state.set_creature_at(team, land_index, inst)
	_sync_land_auras_for_land(team, land_index)
	_propagate_land_elementals_to_creature(team, land_index)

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
	if inst.summoned_by_tribute:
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

	inst.remove_stat_modifiers_by_source_prefix(LandState.AURA_SOURCE_PREFIX)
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

func can_start_cast_spell(team: String, hand_index: int) -> Dictionary:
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

	var spec := card.get_spell_spec()
	var cond_chk := _check_spell_cast_condition(team, spec)
	if not bool(cond_chk["ok"]):
		return cond_chk

	var raw_steps: Variant = spec.get("steps", [])
	var total_pay_hp := 0
	var sac_cost_count := 0
	var has_swap_land := false
	if raw_steps is Array:
		for item in raw_steps as Array:
			if not (item is Dictionary):
				continue
			var step: Dictionary = item
			var eff_type := str(step.get("effectType", ""))
			if eff_type == "SWAP_LAND":
				has_swap_land = true
			if str(step.get("role", SpellSpec.ROLE_EFFECT)) != SpellSpec.ROLE_COST:
				continue
			if eff_type == "PAY_HERO_HP":
				total_pay_hp += maxi(1, int(step.get("amount", 0)))
			elif eff_type == "SACRIFICE_ALLY":
				sac_cost_count += 1
	if total_pay_hp > 0 and state.get_hero_hp(team) <= total_pay_hp:
		return {"ok": false, "reason": "HP Chủ Tướng không đủ để trả giá (%d HP)" % total_pay_hp}
	if sac_cost_count > 0 and state.get_alive_creatures(team).size() < sac_cost_count:
		return {"ok": false, "reason": "Cần có đồng minh để hiến tế!"}
	var enemy_team_start := state.get_enemy_team(team)
	if raw_steps is Array:
		for item_s in raw_steps as Array:
			if not (item_s is Dictionary):
				continue
			var eff_s := str((item_s as Dictionary).get("effectType", ""))
			if eff_s == "PEEK_AND_DISCARD" and state.get_deck(enemy_team_start).hand.is_empty():
				return {"ok": false, "reason": "Đối thủ không có lá bài nào trên tay để xem và loại!"}
			elif eff_s == "SEARCH_DECK" and state.get_deck(team).draw_pile.is_empty():
				return {"ok": false, "reason": "Bộ bài đã hết, không thể tìm lá bài!"}

	var slots: Array = spec.get("targetSlots", []) if spec.get("targetSlots", []) is Array else []
	if has_swap_land:
		if slots.size() < 2:
			return {"ok": false, "reason": "Hoán đổi Đất cần chọn 2 Ô Đất!"}
		var flt0_sw := str((slots[0] as Dictionary).get("filter", "ALLY_LAND")).to_upper()
		var flt1_sw := str((slots[1] as Dictionary).get("filter", "ALLY_LAND")).to_upper()
		if (flt0_sw == "ALLY_LAND" and flt1_sw == "ENEMY_LAND") or (flt0_sw == "ENEMY_LAND" and flt1_sw == "ALLY_LAND"):
			return {"ok": false, "reason": "Chỉ có thể hoán đổi 2 Ô Đất cùng một phe!"}
		var can_ally_sw := flt0_sw != "ENEMY_LAND" and flt1_sw != "ENEMY_LAND" and not state.get_alive_creatures(team).is_empty()
		var can_enemy_sw := flt0_sw != "ALLY_LAND" and flt1_sw != "ALLY_LAND" and not state.get_alive_creatures(state.get_enemy_team(team)).is_empty()
		if not can_ally_sw and not can_enemy_sw:
			return {"ok": false, "reason": "Cần có ít nhất 1 quái vật trên 2 Ô Đất để hoán đổi!"}

	if not slots.is_empty():
		var flt_0 := str((slots[0] as Dictionary).get("filter", "ENEMY_CREATURE"))
		var cands_0 := _get_valid_slot_candidate_keys(team, flt_0)
		if cands_0.is_empty():
			return {"ok": false, "reason": _slot_mismatch_message(flt_0)}
		if slots.size() >= 2:
			var s1: Dictionary = slots[1]
			var flt_1 := str(s1.get("filter", "ENEMY_CREATURE"))
			var cands_1 := _get_valid_slot_candidate_keys(team, flt_1)
			if cands_1.is_empty():
				return {"ok": false, "reason": _slot_mismatch_message(flt_1)}
			if bool(s1.get("distinct", false)):
				var found_pair := false
				for a in cands_0:
					for b in cands_1:
						if a != b:
							found_pair = true
							break
					if found_pair:
						break
				if not found_pair:
					return {"ok": false, "reason": "Cần 2 mục tiêu khác nhau trên sân"}
	else:
		return _check_no_slot_dead_cast(team, spec)

	return {"ok": true, "reason": ""}


func can_cast_spell(
	team: String,
	hand_index: int,
	target_id: String = "",
	target_ids: PackedStringArray = PackedStringArray()
) -> Dictionary:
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

	var spec := card.get_spell_spec()
	var cond_chk := _check_spell_cast_condition(team, spec)
	if not bool(cond_chk["ok"]):
		return cond_chk

	var clean_ids := _normalize_target_ids(target_id, target_ids)
	var slots: Array = spec.get("targetSlots", []) if spec.get("targetSlots", []) is Array else []
	var steps: Array = spec.get("steps", []) if spec.get("steps", []) is Array else []

	var bound_slots: Dictionary = {}
	var slot_teams: Dictionary = {}
	var slot_land_indices: Dictionary = {}
	for i in range(slots.size()):
		var slot: Dictionary = slots[i]
		var slot_id := str(slot.get("id", "T%d" % i))
		var flt := str(slot.get("filter", "ENEMY_CREATURE"))
		var distinct := bool(slot.get("distinct", false))
		if i >= clean_ids.size():
			return {"ok": false, "reason": _slot_mismatch_message(flt)}
		if SpellSpec.is_land_slot_filter(flt):
			var parsed_land := _parse_land_target(team, clean_ids[i])
			if parsed_land.is_empty() or not _matches_land_slot_filter(team, str(parsed_land["team"]), flt):
				return {"ok": false, "reason": _slot_mismatch_message(flt)}
			var canonical_key := "LAND:%s:%d" % [str(parsed_land["team"]), int(parsed_land["land_index"])]
			if distinct and bound_slots.values().has(canonical_key):
				return {"ok": false, "reason": "Mục tiêu thứ 2 phải khác mục tiêu thứ 1"}
			bound_slots[slot_id] = canonical_key
			slot_teams[slot_id] = str(parsed_land["team"])
			slot_land_indices[slot_id] = int(parsed_land["land_index"])
		else:
			var t := state.get_creature_by_id(clean_ids[i])
			if t == null or not t.is_alive() or not _matches_slot_filter(team, t, flt):
				return {"ok": false, "reason": _slot_mismatch_message(flt)}
			if distinct and bound_slots.values().has(t.id):
				return {"ok": false, "reason": "Mục tiêu thứ 2 phải khác mục tiêu thứ 1"}
			bound_slots[slot_id] = t.id
			slot_teams[slot_id] = t.team
			slot_land_indices[slot_id] = t.land_index

	# Tiền kiểm tra các bước SWAP_LAND
	for item in steps:
		if not (item is Dictionary):
			continue
		var step_sw: Dictionary = item
		if str(step_sw.get("effectType", "")) == "SWAP_LAND":
			var t0_team := str(slot_teams.get("T0", ""))
			var t1_team := str(slot_teams.get("T1", ""))
			var t0_land := int(slot_land_indices.get("T0", -1))
			var t1_land := int(slot_land_indices.get("T1", -1))
			if t0_team.is_empty() or t1_team.is_empty() or t0_land < 0 or t1_land < 0:
				return {"ok": false, "reason": "Hoán đổi Đất cần chọn 2 Ô Đất!"}
			if t0_team != t1_team:
				return {"ok": false, "reason": "Chỉ có thể hoán đổi 2 Ô Đất cùng một phe!"}
			if t0_land == t1_land:
				return {"ok": false, "reason": "Cần chọn 2 Ô Đất khác nhau để hoán đổi!"}
			var c_a := state.get_creature_at(t0_team, t0_land)
			var c_b := state.get_creature_at(t0_team, t1_land)
			if (c_a == null or not c_a.is_alive()) and (c_b == null or not c_b.is_alive()):
				return {"ok": false, "reason": "Cần có ít nhất 1 quái vật trên 2 Ô Đất để hoán đổi!"}

	# Tiền kiểm tra các bước REVIVE
	var grave_pick := _parse_grave_selection(clean_ids)
	for item_r in steps:
		if not (item_r is Dictionary):
			continue
		var step_r: Dictionary = item_r
		if str(step_r.get("effectType", "")) == "REVIVE":
			var pool_r := str(step_r.get("revivePool", "SELF")).to_upper()
			if pool_r.is_empty():
				pool_r = "SELF"
			if state.get_summonable_empty_land_indices(team).is_empty():
				return {"ok": false, "reason": "Không còn Ô Đất trống (chưa bị Phong Ấn) để hồi sinh!"}
			if not _has_eligible_grave(team, pool_r):
				return {"ok": false, "reason": "Không có quái vật phù hợp trong Mộ để hồi sinh!"}
			if grave_pick.is_empty():
				return {"ok": false, "reason": "Hãy chọn 1 quái vật trong Mộ và 1 Ô Đất trống để hồi sinh!"}
			var r_land := int(grave_pick["land_index"])
			if r_land < 0 or r_land >= GameState.LAND_COUNT:
				return {"ok": false, "reason": "Ô Đất hồi sinh không hợp lệ!"}
			var r_ls := state.get_land_state(team, r_land)
			if r_ls != null and r_ls.is_sealed():
				return {"ok": false, "reason": "Ô Đất đang bị Phong Ấn, không thể hồi sinh lên ô này!"}
			var r_occ := state.get_creature_at(team, r_land)
			if r_occ != null and r_occ.is_alive():
				return {"ok": false, "reason": "Ô Đất đã có quái vật, hãy chọn Ô Đất trống!"}
			if _find_grave_in_pool(team, pool_r, str(grave_pick["grave_id"])).is_empty():
				return {"ok": false, "reason": "Quái vật đã chọn không tồn tại trong Mộ hợp lệ!"}

	# Tiền kiểm tra các bước PEEK_AND_DISCARD / SEARCH_DECK
	var enemy_team_chk := state.get_enemy_team(team)
	for item_ch in steps:
		if not (item_ch is Dictionary):
			continue
		var eff_ch := str((item_ch as Dictionary).get("effectType", ""))
		if eff_ch == "PEEK_AND_DISCARD" and state.get_deck(enemy_team_chk).hand.is_empty():
			return {"ok": false, "reason": "Đối thủ không có lá bài nào trên tay để xem và loại!"}
		elif eff_ch == "SEARCH_DECK" and state.get_deck(team).draw_pile.is_empty():
			return {"ok": false, "reason": "Bộ bài đã hết, không thể tìm lá bài!"}

	# Tiền kiểm tra cộng dồn tất cả bước COST
	var total_pay_hp := 0
	var claimed_sac_ids: Dictionary = {}
	for item in steps:
		if not (item is Dictionary):
			continue
		var step: Dictionary = item
		if str(step.get("role", SpellSpec.ROLE_EFFECT)) != SpellSpec.ROLE_COST:
			continue
		var eff_type := str(step.get("effectType", ""))
		if eff_type == "PAY_HERO_HP":
			total_pay_hp += maxi(1, int(step.get("amount", 0)))
		elif eff_type == "SACRIFICE_ALLY":
			var sac_tm := str(step.get("targetMode", "")).to_upper()
			var found_unclaimed_ally := false
			if sac_tm == "T0" or sac_tm == "T1":
				var sac_targets := _resolve_spell_step_targets(team, step, bound_slots, slot_teams, slot_land_indices)
				for st in sac_targets:
					if st.is_alive() and st.team == team and not claimed_sac_ids.has(st.id):
						found_unclaimed_ally = true
						claimed_sac_ids[st.id] = true
						break
			elif sac_tm == "ALL_ALLIES":
				for st in state.get_alive_creatures(team):
					if not claimed_sac_ids.has(st.id):
						found_unclaimed_ally = true
						claimed_sac_ids[st.id] = true
			else:
				var norm_fac := SpellSpec.normalize_faction(str(step.get("faction", "")))
				for st in state.get_alive_creatures(team):
					if claimed_sac_ids.has(st.id):
						continue
					if sac_tm == "FACTION_ALLIES" and SpellSpec.normalize_faction(st.def.faction) != norm_fac:
						continue
					found_unclaimed_ally = true
					claimed_sac_ids[st.id] = true
					break
			if not found_unclaimed_ally:
				return {"ok": false, "reason": "Cần có đồng minh để hiến tế!"}
	if total_pay_hp > 0 and state.get_hero_hp(team) <= total_pay_hp:
		return {"ok": false, "reason": "HP Chủ Tướng không đủ để trả giá (%d HP)" % total_pay_hp}

	if slots.is_empty():
		return _check_no_slot_dead_cast(team, spec)

	return {"ok": true, "reason": ""}


func cast_spell(
	team: String,
	hand_index: int,
	target_id: String = "",
	target_ids: PackedStringArray = PackedStringArray()
) -> bool:
	var check := can_cast_spell(team, hand_index, target_id, target_ids)
	if not bool(check["ok"]):
		return false

	# Tiến lên bước SPELL -> khóa bước Đặt Quái Vật & Thu hồi
	if team == GameState.TEAM_PLAYER:
		_lock_summoned_creatures(team)
		turn_manager.transition_to(TurnManager.Step.SPELL)

	var deck := state.get_deck(team)
	var card := deck.discard_from_hand(hand_index)
	state.cards_played_count += 1

	var spec := card.get_spell_spec()
	var clean_ids := _normalize_target_ids(target_id, target_ids)
	var slots: Array = spec.get("targetSlots", []) if spec.get("targetSlots", []) is Array else []
	var steps: Array = spec.get("steps", []) if spec.get("steps", []) is Array else []

	var bound_slots: Dictionary = {}
	var slot_teams: Dictionary = {}
	var slot_land_indices: Dictionary = {}
	for i in range(slots.size()):
		var slot: Dictionary = slots[i]
		var slot_id := str(slot.get("id", "T%d" % i))
		var flt := str(slot.get("filter", "ENEMY_CREATURE"))
		if SpellSpec.is_land_slot_filter(flt):
			var parsed_land := _parse_land_target(team, clean_ids[i])
			if not parsed_land.is_empty():
				var l_team := str(parsed_land["team"])
				var l_idx := int(parsed_land["land_index"])
				bound_slots[slot_id] = "LAND:%s:%d" % [l_team, l_idx]
				slot_teams[slot_id] = l_team
				slot_land_indices[slot_id] = l_idx
		else:
			var t := state.get_creature_by_id(clean_ids[i])
			if t != null:
				bound_slots[slot_id] = t.id
				slot_teams[slot_id] = t.team
				slot_land_indices[slot_id] = t.land_index

	var event_target_ids := PackedStringArray()
	if not bound_slots.is_empty():
		for k in bound_slots.keys():
			var b_val := str(bound_slots[k])
			if b_val.begins_with("LAND:"):
				var occ := state.get_creature_at(str(slot_teams.get(k, "")), int(slot_land_indices.get(k, -1)))
				if occ != null and occ.is_alive() and not event_target_ids.has(occ.id):
					event_target_ids.append(occ.id)
			elif not b_val.is_empty() and not event_target_ids.has(b_val):
				event_target_ids.append(b_val)
	else:
		for item in steps:
			if not (item is Dictionary):
				continue
			var step: Dictionary = item
			if str(step.get("role", SpellSpec.ROLE_EFFECT)) != SpellSpec.ROLE_EFFECT:
				continue
			var tm := str(step.get("targetMode", ""))
			if tm in ["SELF_PLAYER", "SELF_HERO", "ENEMY_HERO"]:
				continue
			var first_targets := _resolve_spell_step_targets(team, step, bound_slots, slot_teams, slot_land_indices)
			for t in first_targets:
				if not event_target_ids.has(t.id):
					event_target_ids.append(t.id)
			if not event_target_ids.is_empty():
				break

	spell_cast.emit(team, card, event_target_ids)

	var ctx := {
		"slots": bound_slots,
		"slot_teams": slot_teams,
		"slot_land_indices": slot_land_indices,
		"grave_pick": _parse_grave_selection(clean_ids),
		"last_damage_dealt": 0,
		"total_damage_dealt": 0,
		"last_killed_count": 0,
		"any_killed": false,
		"last_removed_status_count": 0,
		"blocked_by_immune": {},
		"bounced_teams": {},
	}
	_execute_spell_v2(team, card, spec, ctx)

	hand_updated.emit(team)
	var bounced_teams: Dictionary = ctx["bounced_teams"]
	for bt in bounced_teams.keys():
		if str(bt) != team:
			hand_updated.emit(str(bt))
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
	if state == null:
		return
	if turn_manager.current_step == TurnManager.Step.AWAITING_CHOICE and not pending_choice.is_empty():
		_auto_resolve_pending_choice()
	if not turn_manager.is_player_active():
		return
	_end_turn_cleanup(GameState.TEAM_PLAYER)
	_begin_turn(GameState.TEAM_ENEMY)


func resolve_choice(team: String, option_id: String) -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Trận đấu đã kết thúc"}
	if pending_choice.is_empty() or turn_manager.current_step != TurnManager.Step.AWAITING_CHOICE:
		return {"ok": false, "reason": "Hiện không có lựa chọn nào đang chờ"}
	if str(pending_choice.get("team", "")) != team:
		return {"ok": false, "reason": "Không phải lượt chọn của bạn"}
	var options: Array = pending_choice.get("options", [])
	var found := false
	for raw_opt in options:
		if raw_opt is Dictionary and str((raw_opt as Dictionary).get("optionId", "")) == option_id:
			found = true
			break
	if not found:
		return {"ok": false, "reason": "Lựa chọn không hợp lệ"}
	var ch := pending_choice.duplicate(true)
	_apply_pending_choice_selection(ch, option_id)
	return {"ok": true, "reason": ""}


func _auto_resolve_pending_choice() -> void:
	if pending_choice.is_empty():
		return
	var ch := pending_choice.duplicate(true)
	var options: Array = ch.get("options", [])
	if options.is_empty():
		pending_choice = {}
		turn_manager.transition_to(int(ch.get("returnStep", TurnManager.Step.SPELL)))
		return
	var first_opt_id := str((options[0] as Dictionary).get("optionId", ""))
	_apply_pending_choice_selection(ch, first_opt_id)


func _apply_pending_choice_selection(ch: Dictionary, option_id: String) -> void:
	var ch_team := str(ch.get("team", GameState.TEAM_PLAYER))
	var kind := str(ch.get("kind", ""))
	var enemy_team := state.get_enemy_team(ch_team)
	if kind == "PEEK_AND_DISCARD":
		var opp_deck := state.get_deck(enemy_team)
		var pick_idx := option_id.to_int() if option_id.is_valid_int() else 0
		if pick_idx >= 0 and pick_idx < opp_deck.hand.size():
			opp_deck.discard_from_hand(pick_idx)
			hand_updated.emit(enemy_team)
	elif kind == "SEARCH_DECK":
		var my_deck := state.get_deck(ch_team)
		var draw_idx := option_id.to_int() if option_id.is_valid_int() else -1
		if draw_idx >= 0 and draw_idx < my_deck.draw_pile.size():
			var picked: CardDef = my_deck.draw_pile[draw_idx]
			my_deck.draw_pile.remove_at(draw_idx)
			my_deck.add_to_hand_or_discard(picked)
			hand_updated.emit(ch_team)
	pending_choice = {}
	turn_manager.transition_to(int(ch.get("returnStep", TurnManager.Step.SPELL)))
	choice_resolved.emit(ch_team, str(ch.get("choiceId", "")), kind, option_id)
	board_updated.emit()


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

	# Lây hiệu ứng nguyên tố từ ô đất sang quái TRƯỚC khi tick DoT để tránh mất máu 2 lần trong cùng 1 lượt
	for land_idx in range(GameState.LAND_COUNT):
		_propagate_land_elementals_to_creature(team, land_idx)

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

	# Xử lý hiệu ứng địa hình đầu lượt (LAND_HAZARD)
	for land_idx in range(GameState.LAND_COUNT):
		var ls := state.get_land_state(team, land_idx)
		if ls == null:
			continue
		var land_tick := ls.tick_turn_start()
		var haz_dmg := int(land_tick.get("hazard_damage", 0))
		if haz_dmg > 0:
			var occ := state.get_creature_at(team, land_idx)
			if occ != null and occ.is_alive():
				_apply_damage_with_event(occ, haz_dmg, true, EffectResolver.CHANNEL_LAND_HAZARD)
		if bool(land_tick.get("expired", false)):
			land_status_changed.emit(team, land_idx, ls.to_statuses_copy())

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
	for land_idx in range(GameState.LAND_COUNT):
		var ls := state.get_land_state(team, land_idx)
		if ls != null and ls.tick_turn_end():
			_sync_land_auras_for_land(team, land_idx)
			land_status_changed.emit(team, land_idx, ls.to_statuses_copy())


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
					_apply_status_with_event(t, status_type, maxi(1, status_turns), maxi(0, status_val))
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


func _check_spell_cast_condition(team: String, spec: Dictionary) -> Dictionary:
	var raw_cond: Variant = spec.get("castCondition", {})
	if not (raw_cond is Dictionary):
		return {"ok": true, "reason": ""}
	var cond: Dictionary = raw_cond
	var ct := str(cond.get("type", "NONE")).to_upper()
	var cv := int(cond.get("value", 0))
	var cf := SpellSpec.normalize_faction(str(cond.get("faction", "")))
	match ct:
		"FROM_TURN":
			var req_turn := maxi(1, cv)
			if state.turn_number < req_turn:
				return {"ok": false, "reason": "Chỉ dùng được từ Lượt %d trở đi" % req_turn}
		"MIN_ALLIES":
			var need := maxi(1, cv)
			if state.get_alive_creatures(team).size() < need:
				return {"ok": false, "reason": "Cần có ít nhất %d đồng minh trên sân" % need}
		"HAS_FACTION":
			var matched := false
			for ally in state.get_alive_creatures(team):
				if SpellSpec.normalize_faction(ally.def.faction) == cf:
					matched = true
					break
			if not matched:
				return {"ok": false, "reason": "Cần có đồng minh hệ %s trên sân" % SpellSpec.faction_label(cf)}
		"HERO_HP_BELOW_PCT":
			var pct := clampi(cv if cv > 0 else 50, 1, 100)
			if state.get_hero_hp(team) * 100 >= state.get_hero_max_hp(team) * pct:
				return {"ok": false, "reason": "Chỉ dùng được khi HP Chủ Tướng dưới %d%%" % pct}
	return {"ok": true, "reason": ""}


func _check_no_slot_dead_cast(team: String, spec: Dictionary) -> Dictionary:
	var steps: Array = spec.get("steps", []) if spec.get("steps", []) is Array else []
	var has_global_effect := false
	var any_creature_target := false
	var saw_all_enemies := false
	var saw_all_allies := false
	var empty_map: Dictionary = {}
	for item in steps:
		if not (item is Dictionary):
			continue
		var step: Dictionary = item
		if str(step.get("role", SpellSpec.ROLE_EFFECT)) != SpellSpec.ROLE_EFFECT:
			continue
		if str(step.get("runIf", SpellSpec.RUN_ALWAYS)) != SpellSpec.RUN_ALWAYS:
			continue
		var tm := str(step.get("targetMode", ""))
		var eff_t := str(step.get("effectType", ""))
		if tm in ["SELF_PLAYER", "SELF_HERO", "ENEMY_HERO", "ALL_ENEMY_LANDS", "ALL_ALLY_LANDS", "ALL_LANDS"] or eff_t in ["REVIVE", "REVEAL_ZONE", "PEEK_AND_DISCARD", "SEARCH_DECK"]:
			has_global_effect = true
			break
		if tm == "ALL_ENEMIES":
			saw_all_enemies = true
		if tm == "ALL_ALLIES":
			saw_all_allies = true
		if eff_t == "APPLY_LAND_STATUS" or eff_t == "CLEAR_LAND_STATUS":
			if not _resolve_spell_step_lands(team, step, empty_map, empty_map).is_empty():
				any_creature_target = true
		elif not _resolve_spell_step_targets(team, step, empty_map, empty_map, empty_map).is_empty():
			any_creature_target = true
	if not has_global_effect and not any_creature_target:
		if saw_all_enemies and state.get_alive_creatures(state.get_enemy_team(team)).is_empty():
			return {"ok": false, "reason": "Không có quái vật địch trên sân"}
		if saw_all_allies and state.get_alive_creatures(team).is_empty():
			return {"ok": false, "reason": "Không có quái vật đồng minh trên sân"}
		return {"ok": false, "reason": "Không có mục tiêu hợp lệ trên sân"}
	return {"ok": true, "reason": ""}


func _normalize_target_ids(target_id: String, target_ids: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	if not target_ids.is_empty():
		for tid in target_ids:
			var s := str(tid).strip_edges()
			if not s.is_empty():
				out.append(s)
	elif not target_id.strip_edges().is_empty():
		out.append(target_id.strip_edges())
	return out


func _parse_land_target(caster_team: String, raw_id: String) -> Dictionary:
	var norm := raw_id.strip_edges().to_upper()
	if not norm.begins_with("LAND:"):
		return {}
	var parts := norm.split(":")
	if parts.size() != 3:
		return {}
	var idx_str := parts[2].strip_edges()
	if not idx_str.is_valid_int():
		return {}
	var idx := int(idx_str)
	if idx < 0 or idx >= GameState.LAND_COUNT:
		return {}
	var enemy_team := state.get_enemy_team(caster_team)
	var resolved_team := ""
	match parts[1].strip_edges():
		"ALLY", "SELF":
			resolved_team = caster_team
		"ENEMY", "OPPONENT":
			resolved_team = enemy_team
		GameState.TEAM_PLAYER:
			resolved_team = GameState.TEAM_PLAYER
		GameState.TEAM_ENEMY:
			resolved_team = GameState.TEAM_ENEMY
		"HOST":
			resolved_team = GameState.TEAM_PLAYER
		"GUEST":
			resolved_team = GameState.TEAM_ENEMY
		_:
			return {}
	return {"team": resolved_team, "land_index": idx}


func _matches_land_slot_filter(caster_team: String, target_team: String, flt: String) -> bool:
	if target_team.is_empty():
		return false
	match flt.to_upper():
		"ENEMY_LAND":
			return target_team != caster_team
		"ALLY_LAND":
			return target_team == caster_team
		"ANY_LAND":
			return true
		_:
			return false


func _matches_slot_filter(team: String, t: CreatureInstance, flt: String) -> bool:
	if t == null or not t.is_alive():
		return false
	match flt.to_upper():
		"ENEMY_CREATURE":
			return t.team != team
		"ALLY_CREATURE":
			return t.team == team
		"ANY_CREATURE":
			return true
		_:
			return false


func _get_valid_slot_candidate_keys(team: String, flt: String) -> PackedStringArray:
	var out := PackedStringArray()
	var enemy_team := state.get_enemy_team(team)
	var norm := flt.to_upper()
	if SpellSpec.is_land_slot_filter(norm):
		if norm == "ALLY_LAND" or norm == "ANY_LAND":
			for i in range(GameState.LAND_COUNT):
				out.append("LAND:%s:%d" % [team, i])
		if norm == "ENEMY_LAND" or norm == "ANY_LAND":
			for i in range(GameState.LAND_COUNT):
				out.append("LAND:%s:%d" % [enemy_team, i])
		return out
	for c in state.get_alive_creatures(team):
		if _matches_slot_filter(team, c, norm):
			out.append(c.id)
	for c in state.get_alive_creatures(enemy_team):
		if _matches_slot_filter(team, c, norm):
			out.append(c.id)
	return out


func _slot_mismatch_message(flt: String) -> String:
	match flt.to_upper():
		"ENEMY_CREATURE":
			return "Cần chọn 1 quái vật phe địch đang sống"
		"ALLY_CREATURE":
			return "Cần chọn 1 quái vật phe ta đang sống"
		"ANY_CREATURE":
			return "Cần chọn 1 quái vật đang sống"
		"ENEMY_LAND":
			return "Cần chọn 1 Ô Đất bên phe địch"
		"ALLY_LAND":
			return "Cần chọn 1 Ô Đất bên phe ta"
		"ANY_LAND":
			return "Cần chọn 1 Ô Đất trên sân"
		_:
			return "Mục tiêu không hợp lệ"


func _resolve_spell_step_targets(
	team: String,
	step: Dictionary,
	bound_slots: Dictionary,
	slot_teams: Dictionary,
	slot_land_indices: Dictionary
) -> Array[CreatureInstance]:
	var out: Array[CreatureInstance] = []
	var enemy_team := state.get_enemy_team(team)
	var mode := str(step.get("targetMode", "")).to_upper()
	var norm_faction := SpellSpec.normalize_faction(str(step.get("faction", "")))
	match mode:
		"T0", "T1":
			var b_val := str(bound_slots.get(mode, ""))
			var target: CreatureInstance = null
			if b_val.begins_with("LAND:"):
				target = state.get_creature_at(str(slot_teams.get(mode, "")), int(slot_land_indices.get(mode, -1)))
			else:
				target = state.get_creature_by_id(b_val)
			if target != null and target.is_alive():
				out.append(target)
		"ADJACENT_TO_T0":
			var t0_team := str(slot_teams.get("T0", ""))
			var t0_land := int(slot_land_indices.get("T0", -1))
			if not t0_team.is_empty() and t0_land >= 0:
				for adj_idx in [t0_land - 1, t0_land + 1]:
					var adj := state.get_creature_at(t0_team, adj_idx)
					if adj != null and adj.is_alive():
						out.append(adj)
		"ALL_ENEMIES", "ALL_ENEMY_LANDS":
			out = state.get_alive_creatures(enemy_team)
		"ALL_ALLIES", "ALL_ALLY_LANDS":
			out = state.get_alive_creatures(team)
		"ALL_CREATURES", "ALL_LANDS":
			for c in state.get_alive_creatures(team):
				out.append(c)
			for c in state.get_alive_creatures(enemy_team):
				out.append(c)
		"FACTION_ALLIES":
			for c in state.get_alive_creatures(team):
				if SpellSpec.normalize_faction(c.def.faction) == norm_faction:
					out.append(c)
		"FACTION_ENEMIES":
			for c in state.get_alive_creatures(enemy_team):
				if SpellSpec.normalize_faction(c.def.faction) == norm_faction:
					out.append(c)
		"LOWEST_HP_ALLY":
			var p := _pick_by_stat(state.get_alive_creatures(team), "HP", true)
			if p != null:
				out.append(p)
		"LOWEST_ATK_ALLY":
			var p := _pick_by_stat(state.get_alive_creatures(team), "ATK", true)
			if p != null:
				out.append(p)
		"LOWEST_DEF_ALLY":
			var p := _pick_by_stat(state.get_alive_creatures(team), "DEF", true)
			if p != null:
				out.append(p)
		"HIGHEST_ATK_ALLY":
			var p := _pick_by_stat(state.get_alive_creatures(team), "ATK", false)
			if p != null:
				out.append(p)
		"LOWEST_HP_ENEMY":
			var p := _pick_by_stat(state.get_alive_creatures(enemy_team), "HP", true)
			if p != null:
				out.append(p)
		"HIGHEST_ATK_ENEMY":
			var p := _pick_by_stat(state.get_alive_creatures(enemy_team), "ATK", false)
			if p != null:
				out.append(p)
		"LOWEST_DEF_ENEMY":
			var p := _pick_by_stat(state.get_alive_creatures(enemy_team), "DEF", true)
			if p != null:
				out.append(p)
	return out


func _resolve_spell_step_lands(
	team: String,
	step: Dictionary,
	slot_teams: Dictionary,
	slot_land_indices: Dictionary
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var enemy_team := state.get_enemy_team(team)
	var mode := str(step.get("targetMode", "")).to_upper()
	match mode:
		"T0", "T1":
			var s_team := str(slot_teams.get(mode, ""))
			var s_land := int(slot_land_indices.get(mode, -1))
			if not s_team.is_empty() and s_land >= 0 and s_land < GameState.LAND_COUNT:
				out.append({"team": s_team, "land_index": s_land})
		"ADJACENT_TO_T0":
			var t0_team := str(slot_teams.get("T0", ""))
			var t0_land := int(slot_land_indices.get("T0", -1))
			if not t0_team.is_empty() and t0_land >= 0:
				for adj_idx in [t0_land - 1, t0_land + 1]:
					if adj_idx >= 0 and adj_idx < GameState.LAND_COUNT:
						out.append({"team": t0_team, "land_index": adj_idx})
		"ALL_ENEMY_LANDS":
			for i in range(GameState.LAND_COUNT):
				out.append({"team": enemy_team, "land_index": i})
		"ALL_ALLY_LANDS":
			for i in range(GameState.LAND_COUNT):
				out.append({"team": team, "land_index": i})
		"ALL_LANDS":
			for i in range(GameState.LAND_COUNT):
				out.append({"team": team, "land_index": i})
			for i in range(GameState.LAND_COUNT):
				out.append({"team": enemy_team, "land_index": i})
		"ALL_ENEMIES":
			for c in state.get_alive_creatures(enemy_team):
				out.append({"team": enemy_team, "land_index": c.land_index})
		"ALL_ALLIES":
			for c in state.get_alive_creatures(team):
				out.append({"team": team, "land_index": c.land_index})
		"ALL_CREATURES":
			for c in state.get_alive_creatures(team):
				out.append({"team": team, "land_index": c.land_index})
			for c in state.get_alive_creatures(enemy_team):
				out.append({"team": enemy_team, "land_index": c.land_index})
		_:
			var empty_slots: Dictionary = {}
			for c in _resolve_spell_step_targets(team, step, empty_slots, slot_teams, slot_land_indices):
				out.append({"team": c.team, "land_index": c.land_index})
	return out


func _execute_spell_v2(team: String, card: CardDef, spec: Dictionary, ctx: Dictionary) -> void:
	var enemy_team := state.get_enemy_team(team)
	var steps: Array = spec.get("steps", []) if spec.get("steps", []) is Array else []
	var bound_slots: Dictionary = ctx["slots"]
	var slot_teams: Dictionary = ctx["slot_teams"]
	var slot_land_indices: Dictionary = ctx["slot_land_indices"]
	var blocked_by_immune: Dictionary = ctx["blocked_by_immune"]
	var bounced_teams: Dictionary = ctx["bounced_teams"]

	for item in steps:
		if not (item is Dictionary):
			continue
		var step: Dictionary = item
		var run_if := str(step.get("runIf", SpellSpec.RUN_ALWAYS)).to_upper()
		if run_if == SpellSpec.RUN_ON_KILL and not bool(ctx["any_killed"]):
			continue
		if run_if == SpellSpec.RUN_ON_HIT and int(ctx["total_damage_dealt"]) <= 0:
			continue

		ctx["last_damage_dealt"] = 0
		ctx["last_killed_count"] = 0
		ctx["last_removed_status_count"] = 0

		var eff_type := str(step.get("effectType", "")).to_upper()
		var target_mode := str(step.get("targetMode", "")).to_upper()
		var amount := int(step.get("amount", 0))

		match eff_type:
			"PAY_HERO_HP":
				var cost_hp := maxi(1, amount)
				var dealt := state.damage_hero(team, cost_hp)
				if dealt > 0:
					hero_damaged.emit(team, dealt, state.get_hero_hp(team))
			"SACRIFICE_ALLY":
				var sac_targets := _resolve_spell_step_targets(team, step, bound_slots, slot_teams, slot_land_indices)
				for t in sac_targets:
					if not t.is_alive() or t.team != team:
						continue
					var was_silenced := t.is_blocked(StatusRegistry.BLOCK_PASSIVE)
					var prev_hp := t.hp
					t.hp = 0
					t.shield = 0
					t.statuses.clear()
					t.stat_modifiers.clear()
					creature_damaged.emit(t.id, prev_hp, 0, "COST")
					_handle_creature_death(t, was_silenced)
			"DRAW":
				if amount > 0:
					state.get_deck(team).draw(amount)
			"DAMAGE_HERO":
				var dmg_team := team if target_mode == "SELF_HERO" else enemy_team
				var dealt_h := state.damage_hero(dmg_team, maxi(0, amount))
				if dealt_h > 0:
					hero_damaged.emit(dmg_team, dealt_h, state.get_hero_hp(dmg_team))
					if dmg_team != team:
						ctx["last_damage_dealt"] = int(ctx["last_damage_dealt"]) + dealt_h
						ctx["total_damage_dealt"] = int(ctx["total_damage_dealt"]) + dealt_h
			"HEAL_HERO":
				var heal_team := enemy_team if target_mode == "ENEMY_HERO" else team
				var healed_h := state.heal_hero(heal_team, maxi(0, amount))
				if healed_h > 0:
					hero_healed.emit(heal_team, healed_h, state.get_hero_hp(heal_team))
			"APPLY_LAND_STATUS":
				var l_status := str(step.get("landStatus", LandState.LAND_HAZARD)).to_upper()
				if l_status.is_empty():
					l_status = LandState.LAND_HAZARD
				var raw_l_turns := int(step.get("turns", 0))
				var l_turns := maxi(1, raw_l_turns if raw_l_turns > 0 else 2)
				var l_val := int(step.get("value", 0))
				var l_stat := str(step.get("stat", ""))
				for lc in _resolve_spell_step_lands(team, step, slot_teams, slot_land_indices):
					var lc_team := str(lc["team"])
					var lc_idx := int(lc["land_index"])
					var ls := state.get_land_state(lc_team, lc_idx)
					if ls != null and ls.apply_status(l_status, l_turns, l_val, l_stat):
						_sync_land_auras_for_land(lc_team, lc_idx)
						land_status_changed.emit(lc_team, lc_idx, ls.to_statuses_copy())
						if StatusRegistry.is_elemental(l_status):
							_propagate_land_elementals_to_creature(lc_team, lc_idx)
			"CLEAR_LAND_STATUS":
				var l_filter := str(step.get("landStatus", ""))
				for lc in _resolve_spell_step_lands(team, step, slot_teams, slot_land_indices):
					var lc_team := str(lc["team"])
					var lc_idx := int(lc["land_index"])
					var ls := state.get_land_state(lc_team, lc_idx)
					if ls != null:
						var removed_ls := ls.clear_statuses(l_filter)
						if not removed_ls.is_empty():
							_sync_land_auras_for_land(lc_team, lc_idx)
							ctx["last_removed_status_count"] = int(ctx["last_removed_status_count"]) + removed_ls.size()
							land_status_changed.emit(lc_team, lc_idx, ls.to_statuses_copy())
			"SWAP_LAND":
				var s_team := str(slot_teams.get("T0", ""))
				var t1_team := str(slot_teams.get("T1", ""))
				var land_a := int(slot_land_indices.get("T0", -1))
				var land_b := int(slot_land_indices.get("T1", -1))
				if not s_team.is_empty() and s_team == t1_team and land_a >= 0 and land_b >= 0 and land_a != land_b:
					var c_a := state.get_creature_at(s_team, land_a)
					var c_b := state.get_creature_at(s_team, land_b)
					if (c_a != null and c_a.is_alive()) or (c_b != null and c_b.is_alive()):
						state.set_creature_at(s_team, land_a, c_b)
						state.set_creature_at(s_team, land_b, c_a)
						_sync_land_auras_for_land(s_team, land_a)
						_sync_land_auras_for_land(s_team, land_b)
						lands_swapped.emit(s_team, land_a, land_b)
						_propagate_land_elementals_to_creature(s_team, land_a)
						_propagate_land_elementals_to_creature(s_team, land_b)
			"REVIVE":
				var g_pick: Dictionary = ctx.get("grave_pick", {}) if ctx.get("grave_pick", {}) is Dictionary else {}
				if g_pick.is_empty():
					continue
				var r_pool := str(step.get("revivePool", "SELF")).to_upper()
				if r_pool.is_empty():
					r_pool = "SELF"
				var r_land := int(g_pick.get("land_index", -1))
				if r_land < 0 or r_land >= GameState.LAND_COUNT:
					continue
				var r_ls := state.get_land_state(team, r_land)
				if r_ls != null and r_ls.is_sealed():
					continue
				var r_occ := state.get_creature_at(team, r_land)
				if r_occ != null and r_occ.is_alive():
					continue
				var g_entry := _remove_grave_in_pool(team, r_pool, str(g_pick.get("grave_id", "")))
				if g_entry.is_empty():
					continue
				var cr_code := str(g_entry.get("creatureCode", ""))
				var c_def: CreatureDef = _grave_def_cache.get(cr_code, null)
				if c_def == null:
					continue
				var src_card: CardDef = _grave_card_cache.get(str(g_entry.get("cardCode", "")), null)
				var raw_pct := int(step.get("hpPct", 100))
				var hp_pct := clampi(raw_pct if raw_pct > 0 else 100, 1, 100)
				var atk_bonus := int(step.get("atkBonus", 0))
				var def_bonus := int(step.get("defBonus", 0))
				var revived := CreatureInstance.new(_gen_uid("C"), team, r_land, c_def, src_card)
				var rev_hp := maxi(1, int(ceil(float(revived.max_hp) * float(hp_pct) / 100.0)))
				revived.hp = rev_hp
				if atk_bonus != 0:
					revived.atk = maxi(1, revived.atk + atk_bonus)
				if def_bonus != 0:
					revived.defense = maxi(0, revived.defense + def_bonus)
				revived.summoned_this_turn = true
				state.set_creature_at(team, r_land, revived)
				_sync_land_auras_for_land(team, r_land)
				creature_revived.emit(team, r_land, str(g_entry.get("graveId", "")), revived)
				_propagate_land_elementals_to_creature(team, r_land)
			"REVEAL_ZONE":
				var raw_rv_turns := int(step.get("turns", 1))
				var rv_turns := maxi(1, raw_rv_turns if raw_rv_turns > 0 else 1)
				var until_turn := state.turn_number + rv_turns - 1
				if team == GameState.TEAM_PLAYER:
					state.player_enemy_hand_revealed_until_turn = maxi(state.player_enemy_hand_revealed_until_turn, until_turn)
				else:
					state.enemy_enemy_hand_revealed_until_turn = maxi(state.enemy_enemy_hand_revealed_until_turn, until_turn)
				var opp_cards := PackedStringArray()
				for oc in state.get_deck(enemy_team).hand:
					if oc != null:
						opp_cards.append(oc.code)
				private_reveal.emit(team, opp_cards, until_turn)
			"PEEK_AND_DISCARD":
				var opp_deck_p := state.get_deck(enemy_team)
				if not opp_deck_p.hand.is_empty():
					var opts_p: Array = []
					for oi in range(opp_deck_p.hand.size()):
						opts_p.append({"optionId": str(oi), "cardCode": opp_deck_p.hand[oi].code})
					var cid_p := "CH_%d" % _next_uid
					_next_uid += 1
					pending_choice = {
						"choiceId": cid_p,
						"team": team,
						"kind": "PEEK_AND_DISCARD",
						"options": opts_p,
						"returnStep": TurnManager.Step.SPELL,
					}
					turn_manager.transition_to(TurnManager.Step.AWAITING_CHOICE)
					choice_required.emit(team, cid_p, "PEEK_AND_DISCARD", opts_p)
					return
			"SEARCH_DECK":
				var my_deck_s := state.get_deck(team)
				if not my_deck_s.draw_pile.is_empty():
					var opts_s: Array = []
					for di in range(my_deck_s.draw_pile.size()):
						opts_s.append({"optionId": str(di), "cardCode": my_deck_s.draw_pile[di].code})
					var cid_s := "CH_%d" % _next_uid
					_next_uid += 1
					pending_choice = {
						"choiceId": cid_s,
						"team": team,
						"kind": "SEARCH_DECK",
						"options": opts_s,
						"returnStep": TurnManager.Step.SPELL,
					}
					turn_manager.transition_to(TurnManager.Step.AWAITING_CHOICE)
					choice_required.emit(team, cid_s, "SEARCH_DECK", opts_s)
					return
			_:
				var targets := _resolve_spell_step_targets(team, step, bound_slots, slot_teams, slot_land_indices)
				var hostile := SpellSpec.is_step_hostile(step)
				for t in targets:
					if not t.is_alive():
						continue
					if hostile and t.team != team:
						if blocked_by_immune.has(t.id):
							continue
						if EffectResolver.consume_spell_immune(t):
							blocked_by_immune[t.id] = true
							creature_immune.emit(t.id, StatusRegistry.SPELL_IMMUNE)
							continue
					_apply_spell_step_to_creature(team, card.code, step, t, ctx, bounced_teams)


func _apply_spell_step_to_creature(
	team: String,
	card_code: String,
	step: Dictionary,
	t: CreatureInstance,
	ctx: Dictionary,
	bounced_teams: Dictionary
) -> void:
	var eff_type := str(step.get("effectType", "")).to_upper()
	var amount := int(step.get("amount", 0))
	var turns := int(step.get("turns", 0))
	var armor_pierce := bool(step.get("armorPierce", false))

	match eff_type:
		"DAMAGE":
			var res := _apply_damage_with_event_result(t, amount, armor_pierce, "SPELL")
			if not bool(res.get("immune", false)):
				var total_hit := int(res.get("hp_damage", 0)) + int(res.get("shield_absorbed", 0))
				ctx["last_damage_dealt"] = int(ctx["last_damage_dealt"]) + total_hit
				ctx["total_damage_dealt"] = int(ctx["total_damage_dealt"]) + total_hit
				if bool(res.get("died", false)):
					ctx["last_killed_count"] = int(ctx["last_killed_count"]) + 1
					ctx["any_killed"] = true
		"EXECUTE":
			var pct := clampi(int(step.get("thresholdPct", 30)) if int(step.get("thresholdPct", 0)) > 0 else 30, 1, 100)
			if t.hp * 100 <= t.max_hp * pct:
				var was_silenced := t.is_blocked(StatusRegistry.BLOCK_PASSIVE)
				var prev_hp := t.hp
				t.hp = 0
				t.shield = 0
				t.statuses.clear()
				t.stat_modifiers.clear()
				creature_damaged.emit(t.id, prev_hp, 0, "SPELL")
				_handle_creature_death(t, was_silenced)
				ctx["last_damage_dealt"] = int(ctx["last_damage_dealt"]) + prev_hp
				ctx["total_damage_dealt"] = int(ctx["total_damage_dealt"]) + prev_hp
				ctx["last_killed_count"] = int(ctx["last_killed_count"]) + 1
				ctx["any_killed"] = true
			else:
				var fb := int(step.get("fallbackDamage", 0))
				if fb > 0:
					var res_fb := _apply_damage_with_event_result(t, fb, armor_pierce, "SPELL")
					if not bool(res_fb.get("immune", false)):
						var total_fb := int(res_fb.get("hp_damage", 0)) + int(res_fb.get("shield_absorbed", 0))
						ctx["last_damage_dealt"] = int(ctx["last_damage_dealt"]) + total_fb
						ctx["total_damage_dealt"] = int(ctx["total_damage_dealt"]) + total_fb
						if bool(res_fb.get("died", false)):
							ctx["last_killed_count"] = int(ctx["last_killed_count"]) + 1
							ctx["any_killed"] = true
		"HEAL":
			if amount > 0:
				var healed := EffectResolver.apply_heal(t, amount)
				if healed > 0:
					creature_healed.emit(t.id, healed)
		"STAT_BUFF":
			var stat_b := str(step.get("stat", "ATK")).to_upper()
			if amount > 0:
				var delta_b := 0
				if stat_b == "MAX_HP":
					delta_b = EffectResolver.apply_max_hp_buff(t, amount)
				elif turns > 0:
					stat_b = "DEF" if stat_b == "DEF" else "ATK"
					delta_b = EffectResolver.apply_timed_stat_modifier(t, stat_b, "ADD", amount, turns, "", "SPELL_" + card_code)
				elif stat_b == "DEF":
					delta_b = EffectResolver.apply_def_buff(t, amount)
				else:
					stat_b = "ATK"
					delta_b = EffectResolver.apply_atk_buff(t, amount)
				if delta_b != 0:
					creature_buffed.emit(t.id, stat_b, delta_b)
		"STAT_DEBUFF":
			var stat_d := "DEF" if str(step.get("stat", "ATK")).to_upper() == "DEF" else "ATK"
			var op_d := "SET" if str(step.get("op", "ADD")).to_upper() == "SET" else "ADD"
			var delta_d := 0
			if op_d == "SET":
				var set_val := maxi(0 if stat_d == "DEF" else 1, amount)
				if turns > 0:
					delta_d = EffectResolver.apply_timed_stat_modifier(t, stat_d, "SET", set_val, turns, "", "SPELL_" + card_code)
				else:
					var before_s := t.defense if stat_d == "DEF" else t.atk
					if stat_d == "DEF":
						t.defense = set_val
						delta_d = t.defense - before_s
					else:
						t.atk = set_val
						delta_d = t.atk - before_s
			elif amount > 0:
				if turns > 0:
					delta_d = EffectResolver.apply_timed_stat_modifier(t, stat_d, "ADD", -amount, turns, "", "SPELL_" + card_code)
				elif stat_d == "DEF":
					delta_d = EffectResolver.apply_def_buff(t, -amount)
				else:
					delta_d = EffectResolver.apply_atk_buff(t, -amount)
			if delta_d != 0:
				creature_buffed.emit(t.id, stat_d, delta_d)
		"APPLY_STATUS":
			var st_code := str(step.get("status", "")).to_upper()
			if not st_code.is_empty():
				var st_charges := int(step.get("charges", 0))
				var st_val := maxi(0, int(step.get("value", 0)))
				if st_code == StatusRegistry.DAMAGE_IMMUNE or (st_code == StatusRegistry.SPELL_IMMUNE and st_charges > 0):
					_apply_status_with_event(t, st_code, 0, 0, maxi(1, st_charges))
				else:
					_apply_status_with_event(t, st_code, maxi(1, turns), st_val, 0)
		"CLEANSE":
			var c_tag := str(step.get("tag", ""))
			var c_max := int(step.get("maxRemove", 0))
			var removed_c := EffectResolver.cleanse_debuffs(t, c_tag, c_max)
			if not removed_c.is_empty():
				ctx["last_removed_status_count"] = int(ctx["last_removed_status_count"]) + removed_c.size()
				var packed_c := PackedStringArray()
				for s in removed_c:
					packed_c.append(s)
				creature_status_removed.emit(t.id, packed_c, "CLEANSE")
		"DISPEL":
			var d_tag := str(step.get("tag", ""))
			var d_max := int(step.get("maxRemove", 0))
			var removed_d := EffectResolver.dispel_buffs(t, d_tag, d_max)
			if not removed_d.is_empty():
				if removed_d.has(StatusRegistry.SPELL_IMMUNE):
					(ctx["blocked_by_immune"] as Dictionary).erase(t.id)
				ctx["last_removed_status_count"] = int(ctx["last_removed_status_count"]) + removed_d.size()
				var packed_d := PackedStringArray()
				for s in removed_d:
					packed_d.append(s)
				creature_status_removed.emit(t.id, packed_d, "DISPEL")
		"MODIFY_COOLDOWN":
			var m_mode := str(step.get("mode", "DELTA")).to_upper()
			var before_cd := t.skill_cooldown_left
			if m_mode == "RESET":
				t.skill_cooldown_left = 0
				t.skill_used_this_turn = false
				if bool(step.get("restoreOncePerMatch", false)):
					t.skill_used_in_match = false
				creature_cooldown_changed.emit(t.id, 0, -before_cd)
			else:
				var d_cd := int(step.get("delta", 0))
				t.skill_cooldown_left = maxi(0, before_cd + d_cd)
				var actual_delta := t.skill_cooldown_left - before_cd
				if actual_delta != 0:
					creature_cooldown_changed.emit(t.id, t.skill_cooldown_left, actual_delta)
		"BOUNCE":
			var b_team := t.team
			var b_land := t.land_index
			var b_code := t.source_card.code if t.source_card != null else ""
			# Không kích hoạt ON_DEATH khi bị đẩy về tay
			t.remove_stat_modifiers_by_source_prefix(LandState.AURA_SOURCE_PREFIX)
			state.set_creature_at(b_team, b_land, null)
			var to_discard := false
			if t.source_card != null:
				to_discard = state.get_deck(b_team).add_to_hand_or_discard(t.source_card)
			bounced_teams[b_team] = true
			creature_bounced.emit(b_team, b_land, t.id, b_code, to_discard)


func _sync_land_auras_for_land(team: String, land_index: int) -> void:
	if state == null:
		return
	var occ := state.get_creature_at(team, land_index)
	if occ == null or not occ.is_alive():
		return
	occ.remove_stat_modifiers_by_source_prefix(LandState.AURA_SOURCE_PREFIX)
	var ls := state.get_land_state(team, land_index)
	if ls == null:
		return
	var src := "%s%d" % [LandState.AURA_SOURCE_PREFIX, land_index]
	for s in ls.statuses:
		if str(s.get("type", "")).to_upper() == LandState.LAND_BLESSING:
			var val := int(s.get("value", 0))
			if val > 0:
				occ.add_stat_modifier(str(s.get("stat", "ATK")), "ADD", val, -1, StatusRegistry.TICK_TURN_END, src)


func _propagate_land_elementals_to_creature(team: String, land_index: int) -> void:
	if state == null:
		return
	var occ := state.get_creature_at(team, land_index)
	if occ == null or not occ.is_alive():
		return
	var ls := state.get_land_state(team, land_index)
	if ls == null:
		return
	for s in ls.get_elemental_statuses():
		if not occ.is_alive():
			break
		var st_type := str(s.get("type", "")).to_upper()
		var st_turns := maxi(1, int(s.get("turns", 1)))
		var st_val := int(s.get("value", 0))
		_apply_status_with_event(occ, st_type, st_turns, st_val)


func _apply_damage_with_event(target: CreatureInstance, raw_dmg: int, armor_pierce: bool, source_type: String) -> void:
	_apply_damage_with_event_result(target, raw_dmg, armor_pierce, source_type)


func _apply_damage_with_event_result(target: CreatureInstance, raw_dmg: int, armor_pierce: bool, source_type: String) -> Dictionary:
	var res := EffectResolver.apply_damage(target, raw_dmg, armor_pierce, EffectResolver.normalize_channel(source_type))
	if bool(res.get("immune", false)):
		creature_immune.emit(target.id, str(res.get("immune_type", StatusRegistry.DAMAGE_IMMUNE)))
		return res
	creature_damaged.emit(target.id, int(res["hp_damage"]), int(res["shield_absorbed"]), source_type)
	if bool(res["died"]):
		_handle_creature_death(target, bool(res.get("was_silenced", false)))
	return res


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
		# Kích hoạt phản ứng trạng thái theo dữ liệu qua hàng đợi FIFO giới hạn độ sâu
		var r_queue := ReactionSystem.create_initial_queue(target, norm_type)
		var processed := 0
		var target_team := target.team
		var target_land := target.land_index
		while not r_queue.is_empty() and target.is_alive() and processed < ReactionSystem.MAX_REACTION_DEPTH:
			var qr: Dictionary = r_queue.pop_front()
			var rule: Dictionary = qr["rule"]
			var depth := int(qr["depth"])
			if depth > ReactionSystem.MAX_REACTION_DEPTH:
				break
			var req_existing := str(rule["existingStatus"])
			var req_incoming := str(rule["incomingStatus"])
			if not target.has_status(req_existing) or not target.has_status(req_incoming):
				continue
			processed += 1
			if bool(rule["consumeExisting"]):
				target.remove_status(req_existing)
			if bool(rule.get("consumeIncoming", false)):
				target.remove_status(req_incoming)
			var bonus_dmg := int(rule["bonusDamage"])
			reaction_triggered.emit(target.id, str(rule["id"]), str(rule["labelVi"]), bonus_dmg)
			if bonus_dmg > 0:
				_apply_damage_with_event_result(target, bonus_dmg, true, "REACTION")
			var splash_dmg := int(rule.get("splashDamage", 0))
			if splash_dmg > 0:
				for adj_idx in [target_land - 1, target_land + 1]:
					if adj_idx >= 0 and adj_idx < GameState.LAND_COUNT:
						var adj := state.get_creature_at(target_team, adj_idx)
						if adj != null and adj.is_alive():
							_apply_damage_with_event_result(adj, splash_dmg, true, "REACTION")
			var chain_st := str(rule["applyStatus"])
			if target.is_alive() and not chain_st.is_empty() and depth < ReactionSystem.MAX_REACTION_DEPTH:
				var chain_turns := int(rule["applyTurns"])
				var chain_val := int(rule["applyValue"])
				var chained := EffectResolver.apply_status(target, chain_st, chain_turns, chain_val, 0)
				if bool(chained["applied"]):
					creature_status_applied.emit(target.id, chain_st, chain_turns, chain_val)
					for next_rule in ReactionSystem.find_triggered_rules(target, chain_st):
						r_queue.append({"rule": next_rule, "depth": depth + 1})


func _handle_creature_death(c: CreatureInstance, was_silenced: bool = false) -> void:
	var dead_land := c.land_index
	var dead_team := c.team
	state.set_creature_at(dead_team, dead_land, null)
	if c.def != null and not c.def.code.is_empty():
		_grave_def_cache[c.def.code] = c.def
	var src_code := ""
	if c.source_card != null and not c.source_card.code.is_empty():
		src_code = c.source_card.code
		_grave_card_cache[src_code] = c.source_card
	var cr_code := c.def.code if c.def != null else ""
	state.get_deck(dead_team).add_to_graveyard(src_code, cr_code, dead_team, state.turn_number)
	if not was_silenced:
		_trigger_passive_event(c, "ON_DEATH", "")
	creature_died.emit(dead_team, dead_land, c.id)


func _parse_grave_selection(clean_ids: PackedStringArray) -> Dictionary:
	for raw in clean_ids:
		var trimmed := raw.strip_edges()
		if trimmed.to_upper().begins_with("GRAVE:"):
			var parts := trimmed.split(":")
			if parts.size() == 3 and not parts[1].is_empty() and parts[2].is_valid_int():
				return {"grave_id": parts[1], "land_index": int(parts[2])}
	return {}


func _has_eligible_grave(team: String, pool: String) -> bool:
	if pool == "SELF" or pool == "ANY":
		if not state.get_deck(team).graveyard.is_empty():
			return true
	if pool == "ENEMY" or pool == "ANY":
		if not state.get_deck(state.get_enemy_team(team)).graveyard.is_empty():
			return true
	return false


func _find_grave_in_pool(team: String, pool: String, grave_id: String) -> Dictionary:
	if pool == "SELF" or pool == "ANY":
		var e := state.get_deck(team).find_grave_entry(grave_id)
		if not e.is_empty():
			return e
	if pool == "ENEMY" or pool == "ANY":
		return state.get_deck(state.get_enemy_team(team)).find_grave_entry(grave_id)
	return {}


func _remove_grave_in_pool(team: String, pool: String, grave_id: String) -> Dictionary:
	if pool == "SELF" or pool == "ANY":
		var e := state.get_deck(team).remove_grave_entry(grave_id)
		if not e.is_empty():
			return e
	if pool == "ENEMY" or pool == "ANY":
		return state.get_deck(state.get_enemy_team(team)).remove_grave_entry(grave_id)
	return {}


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
