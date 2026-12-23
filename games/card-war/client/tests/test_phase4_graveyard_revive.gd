extends SceneTree

## Unit test Phase 4: Graveyard zone separate from discardPile, REVIVE spell,
## LAND_SEAL/pool validation, LAND_BLESSING aura sync, EnemyAI REVIVE selection, and description length <= 255.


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
	stage.code = "test_p4"
	stage.display_name = "Test Phase 4"
	stage.reward_exp = 10
	stage.reward_gold = 10
	var engine := CombatEngine.new(42)
	engine.start_match(stage, p_deck, e_deck)
	return engine


func _run() -> void:
	_test_graveyard_and_revive_with_aura_and_seal()
	_test_ai_revive_and_description()
	print("=== Phase 4 Graveyard & Revive Test (GDScript): ĐẠT ===")
	quit(0)


func _test_graveyard_and_revive_with_aura_and_seal() -> void:
	var u := _make_creature_def("hero", 20, 10, 2)
	var c_u := _make_monster_card("c_u", "hero")
	var cat := _make_catalog([u])
	var nuke := _make_spell_card("spl_nuke", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ANY_CREATURE", "label": "1 Quái", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "DAMAGE", "targetMode": "T0", "amount": 50, "armorPierce": true}],
	})
	var revive := _make_spell_card("spl_rev", {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "effectType": "REVIVE", "targetMode": "SELF_PLAYER", "revivePool": "SELF", "hpPct": 60, "atkBonus": 3, "defBonus": 1}],
	})
	var deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u]
	var eng := _make_engine(deck, deck)
	eng.state.player_deck.hand.append(c_u)
	_assert_true(eng.summon_creature(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1, 1, cat), "summon")
	var ally := eng.state.get_creature_at(GameState.TEAM_PLAYER, 1)

	var disc_before := eng.state.player_deck.discard_pile.size()
	eng.state.player_deck.hand.append(nuke)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, eng.state.player_deck.hand.size() - 1, ally.id, PackedStringArray([ally.id])), "nuke ally")
	_assert_eq(eng.state.player_deck.discard_pile.size(), disc_before + 1, "only spell in discard")
	_assert_eq(eng.state.player_deck.graveyard.size(), 1, "dead creature in graveyard")

	eng.state.get_land_state(GameState.TEAM_PLAYER, 0).apply_status(LandState.LAND_SEAL, 2, 0, "")
	eng.state.get_land_state(GameState.TEAM_PLAYER, 2).apply_status(LandState.LAND_BLESSING, 2, 4, "ATK")
	var gid := str(eng.state.player_deck.graveyard[0]["graveId"])
	eng.state.player_deck.hand.append(revive)
	var r_idx := eng.state.player_deck.hand.size() - 1
	_assert_true(not bool(eng.can_cast_spell(GameState.TEAM_PLAYER, r_idx, "GRAVE:%s:0" % gid)["ok"]), "revive blocked by LAND_SEAL")
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, r_idx, "GRAVE:%s:2" % gid, PackedStringArray(["GRAVE:%s:2" % gid])), "revive on blessed land 2")
	var rev := eng.state.get_creature_at(GameState.TEAM_PLAYER, 2)
	_assert_true(rev != null, "revived creature present")
	_assert_eq(rev.hp, 12, "60% hp")
	_assert_eq(rev.defense, 3, "+1 def bonus")
	_assert_eq(rev.get_effective_atk(), 17, "+3 atk bonus +4 land blessing")


func _test_ai_revive_and_description() -> void:
	var u := _make_creature_def("hero", 20, 10, 2)
	var c_u := _make_monster_card("c_u", "hero")
	var revive := _make_spell_card("spl_rev", {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "effectType": "REVIVE", "targetMode": "SELF_PLAYER", "revivePool": "SELF", "hpPct": 80, "atkBonus": 2, "defBonus": 0}],
	})
	var norm := SpellSpec.normalize(revive.effect, 0)
	var desc := SpellSpec.describe_vietnamese(norm)
	_assert_true(not desc.is_empty() and desc.length() <= 255, "revive desc length ok")

	var deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u]
	var eng := _make_engine(deck, deck)
	eng.state.enemy_deck.add_to_graveyard("c_u", "hero", GameState.TEAM_ENEMY, 1)
	eng.state.enemy_deck.hand.append(revive)
	var pick := EnemyAI.pick_next_spell(eng.state, GameState.TEAM_ENEMY)
	_assert_true(not pick.is_empty(), "AI picks revive spell")
	_assert_true(str(pick["target_id"]).begins_with("GRAVE:"), "AI encodes GRAVE token")
