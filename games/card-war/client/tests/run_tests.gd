extends SceneTree

## Headless unit test suite for Card War Pure Combat Engine (Phase 1.1).
## Run with:
##   Godot_v4.8-stable_win64.exe --headless --path games/card-war/client --script res://tests/run_tests.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== Card War Combat Engine Unit Tests ===")

	_test_catalog_completeness()
	_test_deck_draw_hand_limit_and_reshuffle()
	_test_effect_resolver_damage_shield_and_no_negative_hp()
	_test_effect_resolver_burn_and_poison_ticks()
	_test_combat_engine_start_passives_and_energy()
	_test_combat_engine_play_card_and_win_condition()
	_test_full_ai_vs_ai_simulation_no_stuck_turns()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _assert_eq(actual, expected, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _test_catalog_completeness() -> void:
	var cat := CatalogData.new()
	_assert_eq(cat.creatures.size(), 5, "Catalog has 5 creatures")
	_assert_eq(cat.cards.size(), 15, "Catalog has 15 cards")
	_assert_eq(cat.stages.size(), 3, "Catalog has 3 PvE stages")
	_assert_eq(cat.get_default_player_creatures().size(), 3, "Default player team has 3 creatures")
	_assert_eq(cat.get_default_player_deck().size(), 15, "Default player deck has 15 cards")


func _test_deck_draw_hand_limit_and_reshuffle() -> void:
	var cat := CatalogData.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var cards := cat.get_default_player_deck()
	var deck := DeckManager.new(cards, rng)

	var first_draw := deck.draw(4)
	_assert_eq(first_draw.size(), 4, "Initial draw returns 4 cards")
	_assert_eq(deck.hand.size(), 4, "Hand has 4 cards")
	_assert_eq(deck.draw_pile.size(), 11, "Draw pile has 11 cards left")

	# Draw past hand limit (7)
	deck.draw(10)
	_assert_eq(deck.hand.size(), DeckManager.HAND_LIMIT, "Hand capped at HAND_LIMIT (7)")

	# Discard all 7 and empty draw pile, then verify discard reshuffles into draw pile
	while not deck.hand.is_empty():
		deck.discard_from_hand(0)
	_assert_eq(deck.discard_pile.size(), 7, "Discard pile holds 7 cards")

	# Drain remaining draw pile (8 cards)
	while not deck.draw_pile.is_empty():
		deck.draw(1)
		deck.discard_from_hand(0)
	_assert_eq(deck.draw_pile.size(), 0, "Draw pile emptied")
	_assert_eq(deck.discard_pile.size(), 15, "All 15 cards in discard pile")

	var recycled := deck.draw(3)
	_assert_eq(recycled.size(), 3, "Recycled discard pile allows drawing 3 cards")
	_assert_eq(deck.discard_pile.size(), 0, "Discard pile cleared after reshuffle")
	_assert_eq(deck.draw_pile.size(), 12, "Draw pile has 12 cards after recycle & draw 3")


func _test_effect_resolver_damage_shield_and_no_negative_hp() -> void:
	var cat := CatalogData.new()
	var target := CreatureInstance.new("T_0", GameState.TEAM_ENEMY, 0, cat.get_creature("corn_knight"))
	# Kernel Knight: 44 HP, 3 DEF
	EffectResolver.apply_shield(target, 10)
	_assert_eq(target.shield, 10, "Shield applied correctly")

	# Raw 15 dmg vs 3 DEF -> 12 effective dmg -> 10 absorbed by shield, 2 to HP
	var res := EffectResolver.apply_damage(target, 15, false)
	_assert_eq(res["shield_absorbed"], 10, "Shield absorbs 10 damage")
	_assert_eq(res["hp_damage"], 2, "HP takes remaining 2 damage")
	_assert_eq(target.hp, 42, "Target HP is 42")
	_assert_eq(target.shield, 0, "Target shield depleted to 0")

	# Overkill damage must never produce negative HP
	var lethal := EffectResolver.apply_damage(target, 999, true)
	_assert_true(lethal["died"], "Overkill marks creature died")
	_assert_eq(target.hp, 0, "HP clamped at 0 (never negative)")
	_assert_true(not target.is_alive(), "Dead creature reports is_alive() == false")

	# Healing a dead creature does nothing
	var healed_dead := EffectResolver.apply_heal(target, 20)
	_assert_eq(healed_dead, 0, "Dead creature cannot be healed")
	_assert_eq(target.hp, 0, "Dead creature HP stays 0")


func _test_effect_resolver_burn_and_poison_ticks() -> void:
	var cat := CatalogData.new()
	var target := CreatureInstance.new("T_1", GameState.TEAM_ENEMY, 0, cat.get_creature("flame_imp"))
	# Ember Imp: 34 HP
	EffectResolver.apply_status(target, "BURN", 2, 5)
	EffectResolver.apply_status(target, "POISON", 1, 4)

	var tick1 := EffectResolver.tick_statuses(target)
	_assert_eq(tick1.size(), 2, "Both BURN and POISON ticked on turn 1")
	_assert_eq(target.hp, 25, "HP reduced by 5 + 4 = 9 (ignoring DEF)")
	_assert_true(target.has_status("BURN"), "BURN persists with 1 turn left")
	_assert_true(not target.has_status("POISON"), "POISON expired after 1 turn")

	var tick2 := EffectResolver.tick_statuses(target)
	_assert_eq(tick2.size(), 1, "Only BURN ticked on turn 2")
	_assert_eq(target.hp, 20, "HP reduced by 5 to 20")
	_assert_true(target.statuses.is_empty(), "All statuses expired cleanly")


func _test_combat_engine_start_passives_and_energy() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(100)
	var stage := cat.get_stage("stage_novice")
	engine.start_match(
		stage,
		cat.get_default_player_creatures(),
		cat.get_default_player_deck(),
		cat.build_creature_list(stage.enemy_creatures),
		cat.build_card_list(stage.enemy_deck)
	)

	_assert_eq(engine.state.turn_number, 1, "Turn starts at 1")
	_assert_eq(engine.state.player_energy, 2, "Turn 1 starts with 2 Energy")
	_assert_eq(engine.state.player_deck.hand.size(), 4, "Player draws 4 opening cards")
	_assert_eq(engine.state.player_creatures[0].shield, 6, "Kernel Knight TOUGH_HUSK grants 6 Shield")
	_assert_true(engine.turn_manager.is_player_turn(), "Starts in PLAYER_TURN")

	# End player turn -> AI runs -> back to Turn 2 with 3 Energy & +1 card drawn
	engine.end_player_turn()
	engine.run_full_ai_turn()
	_assert_eq(engine.state.turn_number, 2, "Turn incremented to 2")
	_assert_eq(engine.state.player_energy, 3, "Turn 2 has 3 Energy")
	_assert_eq(engine.state.player_deck.hand.size(), 5, "Player drew 1 card on Turn 2")


func _test_combat_engine_play_card_and_win_condition() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(7)
	var stage := cat.get_stage("stage_novice")

	var ended_winners: Array[String] = []
	engine.match_ended.connect(func(w: String, _summary: Dictionary): ended_winners.append(w))

	var nuke_card := CardDef.from_dict({
		"code": "test_nuke",
		"name": "Test Nuke",
		"cardType": "SPELL",
		"energyCost": 1,
		"power": 100,
		"effect": {"target": "ALL_ENEMIES", "armor_pierce": true},
	})
	var player_deck: Array[CardDef] = [nuke_card, nuke_card, nuke_card, nuke_card]

	engine.start_match(
		stage,
		cat.get_default_player_creatures(),
		player_deck,
		cat.build_creature_list(stage.enemy_creatures),
		cat.build_card_list(stage.enemy_deck)
	)

	var ok := engine.play_card(GameState.TEAM_PLAYER, 0, "", "")
	_assert_true(ok, "Playing affordable AoE spell succeeds")
	_assert_true(engine.turn_manager.is_game_over(), "All enemies defeated transitions to GAME_OVER")
	_assert_eq(engine.state.winner, GameState.TEAM_PLAYER, "Winner is PLAYER")
	_assert_eq(ended_winners.size(), 1, "match_ended emitted exactly once")


func _test_full_ai_vs_ai_simulation_no_stuck_turns() -> void:
	var cat := CatalogData.new()
	var engine := CombatEngine.new(2026)
	var stage := cat.get_stage("stage_boss")
	engine.start_match(
		stage,
		cat.get_default_player_creatures(),
		cat.get_default_player_deck(),
		cat.build_creature_list(stage.enemy_creatures),
		cat.build_card_list(stage.enemy_deck)
	)

	var max_turns := 40
	while not engine.turn_manager.is_game_over() and engine.state.turn_number <= max_turns:
		# Simulate player using EnemyAI helper so both teams play aggressively
		var guard := 0
		while engine.turn_manager.is_player_turn() and guard < 10:
			var act := EnemyAI.choose_next_action(engine.state, GameState.TEAM_PLAYER)
			if act.is_empty():
				break
			if not engine.play_card(GameState.TEAM_PLAYER, int(act["hand_index"]), str(act["attacker_id"]), str(act["target_id"])):
				break
			guard += 1
		if engine.turn_manager.is_player_turn():
			engine.end_player_turn()
			engine.run_full_ai_turn()

	_assert_true(engine.turn_manager.is_game_over(), "Full 3v3 simulated match ends cleanly within 40 turns")
	_assert_true(engine.state.winner == GameState.TEAM_PLAYER or engine.state.winner == GameState.TEAM_ENEMY, "Winner is PLAYER or ENEMY")
	for c in engine.state.player_creatures:
		_assert_true(c.hp >= 0, "No player creature has negative HP")
	for c in engine.state.enemy_creatures:
		_assert_true(c.hp >= 0, "No enemy creature has negative HP")
