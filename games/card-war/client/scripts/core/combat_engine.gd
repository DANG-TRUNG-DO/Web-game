class_name CombatEngine
extends RefCounted

## Pure GDScript Combat Engine — 100% decoupled from Godot UI Nodes.
## All UI animations & HUD updates subscribe to these signals.

const INITIAL_ENERGY: int = 2
const MAX_ENERGY: int = 10
const INITIAL_DRAW: int = 4
const TURN_DRAW: int = 1

signal match_started(state: GameState)
signal turn_changed(team: String, turn_number: int, energy: int, max_energy: int)
signal hand_updated(team: String)
signal card_played(team: String, card: CardDef, attacker_id: String, target_ids: PackedStringArray)
signal creature_damaged(creature_id: String, hp_damage: int, shield_absorbed: int, source_type: String)
signal creature_healed(creature_id: String, amount: int)
signal creature_shielded(creature_id: String, amount: int)
signal creature_buffed(creature_id: String, stat_name: String, amount: int)
signal creature_status_applied(creature_id: String, status_type: String, turns: int, value: int)
signal creature_died(creature_id: String)
signal match_ended(winner: String, summary: Dictionary)

var state: GameState
var turn_manager: TurnManager
var _rng: RandomNumberGenerator


func _init(rng_seed: int = -1) -> void:
	_rng = RandomNumberGenerator.new()
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	turn_manager = TurnManager.new()


func start_match(
	stage: StageDef,
	player_creature_defs: Array[CreatureDef],
	player_deck_defs: Array[CardDef],
	enemy_creature_defs: Array[CreatureDef],
	enemy_deck_defs: Array[CardDef]
) -> void:
	state = GameState.new()
	state.stage = stage
	state.turn_number = 0
	state.winner = ""
	state.cards_played_count = 0

	for i in range(player_creature_defs.size()):
		var inst := CreatureInstance.new("P_%d" % i, GameState.TEAM_PLAYER, i, player_creature_defs[i])
		state.player_creatures.append(inst)

	for i in range(enemy_creature_defs.size()):
		var inst := CreatureInstance.new("E_%d" % i, GameState.TEAM_ENEMY, i, enemy_creature_defs[i])
		state.enemy_creatures.append(inst)

	state.player_deck = DeckManager.new(player_deck_defs, _rng)
	state.enemy_deck = DeckManager.new(enemy_deck_defs, _rng)

	# Apply start-of-battle passives
	for c in state.player_creatures:
		_apply_start_battle_passive(c)
	for c in state.enemy_creatures:
		_apply_start_battle_passive(c)

	# Initial draw (4 cards each)
	state.player_deck.draw(INITIAL_DRAW)
	state.enemy_deck.draw(INITIAL_DRAW)

	match_started.emit(state)
	hand_updated.emit(GameState.TEAM_PLAYER)
	hand_updated.emit(GameState.TEAM_ENEMY)

	_begin_turn(GameState.TEAM_PLAYER)


func can_play_card(team: String, hand_index: int, attacker_id: String = "", target_id: String = "") -> Dictionary:
	if state == null or turn_manager.is_game_over():
		return {"ok": false, "reason": "Match is not active"}
	if state.active_team != team:
		return {"ok": false, "reason": "Not %s's turn" % team}

	var deck := state.get_deck(team)
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"ok": false, "reason": "Invalid hand index"}

	var card: CardDef = deck.hand[hand_index]
	if state.get_energy(team) < card.energy_cost:
		return {"ok": false, "reason": "Not enough Energy"}

	var allies := state.get_alive_creatures(team)
	var enemies := state.get_alive_creatures(state.get_enemy_team(team))
	if allies.is_empty() or enemies.is_empty():
		return {"ok": false, "reason": "No valid creatures"}

	if card.requires_attacker():
		var atk_creature := _resolve_attacker(team, attacker_id)
		if atk_creature == null:
			return {"ok": false, "reason": "Valid alive attacker required"}

	var target_mode := card.get_target_mode()
	if target_mode == "SINGLE_ENEMY":
		var t := state.get_creature_by_id(target_id)
		if t == null or not t.is_alive() or t.team == team:
			return {"ok": false, "reason": "Valid alive enemy target required"}
	elif target_mode == "SINGLE_ALLY":
		var t := state.get_creature_by_id(target_id)
		if t == null or not t.is_alive() or t.team != team:
			return {"ok": false, "reason": "Valid alive ally target required"}

	return {"ok": true, "reason": ""}


func play_card(team: String, hand_index: int, attacker_id: String = "", target_id: String = "") -> bool:
	var check := can_play_card(team, hand_index, attacker_id, target_id)
	if not check["ok"]:
		return false

	var deck := state.get_deck(team)
	var card := deck.discard_from_hand(hand_index)
	state.set_energy(team, state.get_energy(team) - card.energy_cost)
	state.cards_played_count += 1

	var attacker: CreatureInstance = _resolve_attacker(team, attacker_id) if card.requires_attacker() else null
	var targets: Array[CreatureInstance] = _resolve_targets(team, card, target_id)

	var target_ids := PackedStringArray()
	for t in targets:
		target_ids.append(t.id)

	card_played.emit(team, card, attacker.id if attacker != null else "", target_ids)

	_execute_card_effects(team, card, attacker, targets)

	hand_updated.emit(team)
	_check_win_condition()
	return true


func end_player_turn() -> void:
	if state == null or not turn_manager.is_player_turn():
		return
	_begin_turn(GameState.TEAM_ENEMY)


func step_ai_action() -> bool:
	if state == null or not turn_manager.is_ai_turn():
		return false
	var action := EnemyAI.choose_next_action(state, GameState.TEAM_ENEMY)
	if action.is_empty():
		return false
	return play_card(
		GameState.TEAM_ENEMY,
		int(action["hand_index"]),
		str(action["attacker_id"]),
		str(action["target_id"])
	)


func end_ai_turn() -> void:
	if state == null or not turn_manager.is_ai_turn():
		return
	_begin_turn(GameState.TEAM_PLAYER)


func run_full_ai_turn() -> int:
	## Executes all AI actions synchronously (useful for headless tests or fast turns).
	var actions_taken := 0
	var safety_limit := 12
	while turn_manager.is_ai_turn() and actions_taken < safety_limit:
		if not step_ai_action():
			break
		actions_taken += 1
	if turn_manager.is_ai_turn():
		end_ai_turn()
	return actions_taken


func _begin_turn(team: String) -> void:
	if turn_manager.is_game_over():
		return

	state.active_team = team
	if team == GameState.TEAM_PLAYER:
		state.turn_number += 1
		turn_manager.transition_to(TurnManager.Phase.PLAYER_TURN)
	else:
		turn_manager.transition_to(TurnManager.Phase.AI_TURN)

	var max_e := mini(MAX_ENERGY, INITIAL_ENERGY + (state.turn_number - 1))
	state.set_max_energy(team, max_e)
	state.set_energy(team, max_e)

	# Draw 1 card on Turn 2+ (Turn 1 already has the 4-card opening hand)
	if state.turn_number > 1:
		state.get_deck(team).draw(TURN_DRAW)
		hand_updated.emit(team)

	# Start-of-turn passives & status ticks for the active team
	for c in state.get_alive_creatures(team):
		if c.def.passive_code == "PACK_SPIRIT" and c.hp < c.max_hp:
			var healed := EffectResolver.apply_heal(c, 3)
			if healed > 0:
				creature_healed.emit(c.id, healed)

		var tick_events := EffectResolver.tick_statuses(c)
		for ev in tick_events:
			creature_damaged.emit(c.id, int(ev["hp_damage"]), int(ev["shield_absorbed"]), str(ev["status_type"]))
			if bool(ev["died"]):
				creature_died.emit(c.id)

	if _check_win_condition():
		return

	turn_changed.emit(team, state.turn_number, state.get_energy(team), state.get_max_energy(team))


func _execute_card_effects(
	team: String,
	card: CardDef,
	attacker: CreatureInstance,
	targets: Array[CreatureInstance]
) -> void:
	var eff := card.effect
	var armor_pierce := bool(eff.get("armor_pierce", false))
	var status_type := str(eff.get("status", ""))
	var status_turns := int(eff.get("status_turns", 0))
	var status_value := int(eff.get("status_value", 0))
	var heal_amt := int(eff.get("heal", 0))
	var shield_amt := int(eff.get("shield", 0))
	var atk_buff := int(eff.get("atk_buff", 0))
	var lifesteal := int(eff.get("lifesteal", 0))
	var draw_amt := int(eff.get("draw", 0))

	if card.card_type == "ATTACK" or card.card_type == "SPELL":
		for target in targets:
			if not target.is_alive():
				continue
			var raw_dmg := card.power
			if card.card_type == "ATTACK" and attacker != null:
				raw_dmg += attacker.atk
				if attacker.def.passive_code == "BLAZING_AURA":
					raw_dmg += 2

			var res := EffectResolver.apply_damage(target, raw_dmg, armor_pierce)
			creature_damaged.emit(target.id, int(res["hp_damage"]), int(res["shield_absorbed"]), card.card_type)

			if bool(res["died"]):
				creature_died.emit(target.id)
			elif not status_type.is_empty():
				if EffectResolver.apply_status(target, status_type, status_turns, status_value):
					creature_status_applied.emit(target.id, status_type, status_turns, status_value)

			# Defender passive: VENOM_SKIN poisons attacker on ATTACK cards
			if card.card_type == "ATTACK" and attacker != null and attacker.is_alive():
				if target.def.passive_code == "VENOM_SKIN":
					if EffectResolver.apply_status(attacker, "POISON", 1, 3):
						creature_status_applied.emit(attacker.id, "POISON", 1, 3)

		if lifesteal > 0 and attacker != null and attacker.is_alive():
			var healed := EffectResolver.apply_heal(attacker, lifesteal)
			if healed > 0:
				creature_healed.emit(attacker.id, healed)

	elif card.card_type == "BUFF":
		for target in targets:
			if not target.is_alive():
				continue
			if heal_amt > 0:
				var healed := EffectResolver.apply_heal(target, heal_amt)
				if healed > 0:
					creature_healed.emit(target.id, healed)
			if shield_amt > 0:
				var added := EffectResolver.apply_shield(target, shield_amt)
				if added > 0:
					creature_shielded.emit(target.id, added)
			if atk_buff != 0:
				var delta := EffectResolver.apply_atk_buff(target, atk_buff)
				if delta != 0:
					creature_buffed.emit(target.id, "ATK", delta)

	if draw_amt > 0:
		state.get_deck(team).draw(draw_amt)


func _apply_start_battle_passive(c: CreatureInstance) -> void:
	match c.def.passive_code:
		"TOUGH_HUSK":
			c.shield += 6
		"PYRO_SCALE":
			c.atk += 2


func _resolve_attacker(team: String, attacker_id: String) -> CreatureInstance:
	if not attacker_id.is_empty():
		var c := state.get_creature_by_id(attacker_id)
		if c != null and c.is_alive() and c.team == team:
			return c
		return null
	# Fallback to first alive ally if caller didn't explicitly specify attacker
	var alive := state.get_alive_creatures(team)
	return alive[0] if not alive.is_empty() else null


func _resolve_targets(team: String, card: CardDef, target_id: String) -> Array[CreatureInstance]:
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
		_:
			pass
	return out


func _check_win_condition() -> bool:
	if turn_manager.is_game_over():
		return true

	var player_alive := state.get_alive_creatures(GameState.TEAM_PLAYER).size()
	var enemy_alive := state.get_alive_creatures(GameState.TEAM_ENEMY).size()

	if enemy_alive == 0:
		state.winner = GameState.TEAM_PLAYER
		turn_manager.transition_to(TurnManager.Phase.GAME_OVER)
		match_ended.emit(GameState.TEAM_PLAYER, _build_summary("WIN"))
		return true
	if player_alive == 0:
		state.winner = GameState.TEAM_ENEMY
		turn_manager.transition_to(TurnManager.Phase.GAME_OVER)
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
