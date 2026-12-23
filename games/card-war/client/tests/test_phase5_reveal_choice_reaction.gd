extends SceneTree

## Unit test Phase 5: REVEAL_ZONE, PEEK_AND_DISCARD, SEARCH_DECK PendingChoice + auto-resolve,
## ReactionSystem FIFO queue (VENOM_EXPLOSION / THERMAL_SHOCK), and description length <= 255.


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	quit(1)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual != expected:
		_fail("%s (actual=%s, expected=%s)" % [msg, str(actual), str(expected)])


func _make_creature_def(code: String, hp: int, atk: int, def_val: int) -> CreatureDef:
	var d := CreatureDef.new()
	d.code = code
	d.display_name = code
	d.faction = "NGÔ"
	d.base_hp = hp
	d.base_atk = atk
	d.base_def = def_val
	d.passive_code = "NONE"
	d.skill_code = "NONE"
	d.skill_condition = "ALWAYS"
	return d


func _make_monster_card(code: String, creature_code: String) -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "CREATURE"
	c.creature_code = creature_code
	c.effect = {"target": "EMPTY_LAND", "creatureCode": creature_code}
	return c


func _make_spell_card(code: String, eff: Dictionary) -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "SPELL"
	c.effect = eff.duplicate(true)
	return c


func _make_catalog(defs: Array[CreatureDef]) -> CatalogData:
	var cat := CatalogData.new()
	for d in defs:
		cat.creatures[d.code] = d
	return cat


func _make_engine(p_deck: Array[CardDef], e_deck: Array[CardDef]) -> CombatEngine:
	var stage := StageDef.new()
	stage.code = "test_p5"
	stage.display_name = "Test Phase 5"
	stage.reward_exp = 10
	stage.reward_gold = 10
	var engine := CombatEngine.new(42)
	engine.start_match(stage, p_deck, e_deck)
	return engine


func _run() -> void:
	_test_reveal_and_pending_choice()
	_test_reactions_and_descriptions()
	print("=== Phase 5 Reveal, Choice & Reaction Test (GDScript): ĐẠT ===")
	quit(0)


func _test_reveal_and_pending_choice() -> void:
	var u := _make_creature_def("hero", 30, 8, 2)
	var c_u := _make_monster_card("c_u", "hero")
	var reveal := _make_spell_card("spl_rv", {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "effectType": "REVEAL_ZONE", "targetMode": "SELF_PLAYER", "turns": 2}],
	})
	var peek := _make_spell_card("spl_pk", {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "effectType": "PEEK_AND_DISCARD", "targetMode": "SELF_PLAYER"}],
	})
	var search := _make_spell_card("spl_sd", {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "effectType": "SEARCH_DECK", "targetMode": "SELF_PLAYER"}],
	})
	var deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u]
	var eng := _make_engine(deck, deck)

	var rv_emitted := []
	eng.private_reveal.connect(func(vt: String, cards: PackedStringArray, until_t: int):
		rv_emitted.append({"vt": vt, "count": cards.size(), "until": until_t})
	)
	eng.state.player_deck.hand.append(reveal)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1), "cast reveal")
	_assert_eq(rv_emitted.size(), 1, "private_reveal emitted")
	_assert_eq(eng.state.player_enemy_hand_revealed_until_turn, 2, "reveal lasts until turn 2")
	_assert_eq(eng.state.enemy_enemy_hand_revealed_until_turn, 0, "enemy reveal untouched")

	var e_hand_before := eng.state.enemy_deck.hand.size()
	eng.state.player_deck.hand.append(peek)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1), "cast peek")
	_assert_eq(eng.turn_manager.current_step, TurnManager.Step.AWAITING_CHOICE, "enters AWAITING_CHOICE")
	_assert_true(not bool(eng.resolve_choice(GameState.TEAM_ENEMY, "0")["ok"]), "wrong team rejected")
	_assert_true(bool(eng.resolve_choice(GameState.TEAM_PLAYER, "0")["ok"]), "valid choice resolves")
	_assert_eq(eng.state.enemy_deck.hand.size(), e_hand_before - 1, "opponent hand discarded 1")

	var draw_before := eng.state.player_deck.draw_pile.size()
	eng.state.player_deck.hand.append(search)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1), "cast search")
	_assert_eq(eng.turn_manager.current_step, TurnManager.Step.AWAITING_CHOICE, "search awaits choice")
	eng.end_player_turn()
	_assert_eq(eng.state.player_deck.draw_pile.size(), draw_before - 1, "end_player_turn auto-resolves search")
	_assert_true(eng.pending_choice.is_empty(), "pending_choice cleared")


func _test_reactions_and_descriptions() -> void:
	var tank := _make_creature_def("tank", 60, 5, 10)
	var c_t := _make_monster_card("c_t", "tank")
	var cat := _make_catalog([tank])
	var poison := _make_spell_card("spl_p", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ANY_CREATURE", "label": "1 Quái", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "POISON", "turns": 2, "value": 3}],
	})
	var burn := _make_spell_card("spl_b", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ANY_CREATURE", "label": "1 Quái", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "BURN", "turns": 2, "value": 3}],
	})
	var stun := _make_spell_card("spl_s", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ANY_CREATURE", "label": "1 Quái", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "STUN", "turns": 1, "value": 0}],
	})
	var deck: Array[CardDef] = [c_t, c_t, c_t, c_t, c_t, c_t, c_t, c_t]
	var eng := _make_engine(deck, deck)
	eng.state.player_deck.hand.append(c_t)
	_assert_true(eng.summon_creature(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1, 0, cat), "summon tank")
	var target := eng.state.get_creature_at(GameState.TEAM_PLAYER, 0)

	var triggered := []
	eng.reaction_triggered.connect(func(_cid: String, rid: String, _lbl: String, dmg: int):
		triggered.append({"id": rid, "dmg": dmg})
	)
	eng.state.player_deck.hand.append(poison)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1, target.id, PackedStringArray([target.id])), "apply poison")
	var hp_before := target.hp
	eng.state.player_deck.hand.append(burn)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1, target.id, PackedStringArray([target.id])), "apply burn")
	_assert_eq(target.hp, hp_before - 8, "VENOM_EXPLOSION dealt 8 armor-piercing dmg")
	_assert_true(not target.has_status("POISON"), "POISON consumed")

	var hp_before_stun := target.hp
	eng.state.player_deck.hand.append(stun)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1, target.id, PackedStringArray([target.id])), "apply stun")
	_assert_eq(target.hp, hp_before_stun - 6, "THERMAL_SHOCK dealt 6 dmg")
	_assert_true(target.has_status("VULNERABLE"), "THERMAL_SHOCK applied VULNERABLE")
	_assert_true(triggered.size() >= 2, "reactions emitted")

	var spec_rv := SpellSpec.normalize({
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "effectType": "REVEAL_ZONE", "targetMode": "SELF_PLAYER", "turns": 2}],
	}, 0)
	_assert_true(SpellSpec.describe_vietnamese(spec_rv).length() <= 255, "desc <= 255")
