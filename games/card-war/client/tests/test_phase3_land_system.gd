extends SceneTree

## Unit test Phase 3: LandState, LAND_SEAL, LAND_HAZARD, LAND_BLESSING aura lifecycle,
## SWAP_LAND validation, Creature+Land combo, EnemyAI sealed-land avoidance, and description length <= 255.

var _events: Array[Dictionary] = []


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


func _make_creature_def(code: String, faction: String, hp: int, atk: int, def_val: int) -> CreatureDef:
	var d := CreatureDef.new()
	d.code = code
	d.display_name = code
	d.faction = faction
	d.base_hp = hp
	d.base_atk = atk
	d.base_def = def_val
	d.passive_code = "NONE"
	d.passive_name = ""
	d.passive_spec = {}
	d.skill_code = "NONE"
	d.skill_name = ""
	d.skill_condition = "ALWAYS"
	d.skill_spec = {}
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
	c.power = 0
	c.effect = eff.duplicate(true)
	return c


func _make_catalog(defs: Array[CreatureDef]) -> CatalogData:
	var cat := CatalogData.new()
	for d in defs:
		cat.creatures[d.code] = d
	return cat


func _make_engine(p_deck: Array[CardDef], e_deck: Array[CardDef]) -> CombatEngine:
	_events.clear()
	var stage := StageDef.new()
	stage.code = "test_p3"
	stage.display_name = "Test Phase 3"
	stage.reward_exp = 10
	stage.reward_gold = 10
	var engine := CombatEngine.new(42)
	engine.land_status_changed.connect(func(team: String, land_idx: int, sts: Array):
		_events.append({"event": "LAND_STATUS_CHANGED", "team": team, "land_index": land_idx, "statuses": sts})
	)
	engine.lands_swapped.connect(func(team: String, a: int, b: int):
		_events.append({"event": "LANDS_SWAPPED", "team": team, "land_a": a, "land_b": b})
	)
	engine.creature_damaged.connect(func(cid: String, hp_dmg: int, shield_abs: int, src: String):
		_events.append({"event": "CREATURE_DAMAGED", "cid": cid, "hp_dmg": hp_dmg, "shield_abs": shield_abs, "source": src})
	)
	engine.start_match(stage, p_deck, e_deck)
	return engine


func _put_card(engine: CombatEngine, team: String, card: CardDef) -> int:
	var deck := engine.state.get_deck(team)
	deck.hand.append(card)
	return deck.hand.size() - 1


func _run() -> void:
	_test_land_seal_and_ai_avoidance()
	_test_land_hazard_turn_start_pierce_and_immune()
	_test_land_blessing_aura_swap_bounce_recall_clear()
	_test_swap_land_validation()
	_test_combo_kill_and_curse_adjacent_lands()
	_test_land_preset_descriptions_under_255()
	print("=== Phase 3 Land System Test (GDScript): ĐẠT ===")
	quit(0)


func _test_land_seal_and_ai_avoidance() -> void:
	var u := _make_creature_def("unit", "NGÔ", 30, 8, 2)
	var c_u := _make_monster_card("c_u", "unit")
	var cat := _make_catalog([u])
	var seal := _make_spell_card("spl_seal", {
		"schemaVersion": 2,
		"vfxStyle": "SHADOW",
		"targetSlots": [{"id": "T0", "filter": "ENEMY_LAND", "label": "1 Ô Đất Địch", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_SEAL", "turns": 1}],
	})
	var deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u]
	var eng := _make_engine(deck, deck)
	var s_idx := _put_card(eng, GameState.TEAM_PLAYER, seal)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, s_idx, "LAND:ENEMY:1", PackedStringArray(["LAND:ENEMY:1"])), "cast LAND_SEAL")
	_assert_true(eng.state.get_land_state(GameState.TEAM_ENEMY, 1).is_sealed(), "enemy land 1 sealed")

	eng.end_player_turn()
	var g_idx := _put_card(eng, GameState.TEAM_ENEMY, c_u)
	_assert_true(not bool(eng.can_summon_creature(GameState.TEAM_ENEMY, g_idx, 1)["ok"]), "cannot summon on sealed land")
	var ai_pick := EnemyAI.pick_next_monster_summon(eng.state, GameState.TEAM_ENEMY, cat)
	_assert_true(not ai_pick.is_empty(), "AI finds unsealed land")
	_assert_true(int(ai_pick["land_index"]) != 1, "AI avoids sealed land 1")


func _test_land_hazard_turn_start_pierce_and_immune() -> void:
	var tank := _make_creature_def("tank", "ĐỒNG BẰNG", 40, 6, 10)
	var c_t := _make_monster_card("c_t", "tank")
	var cat := _make_catalog([tank])
	var hazard := _make_spell_card("spl_haz", {
		"schemaVersion": 2,
		"vfxStyle": "POISON",
		"targetSlots": [{"id": "T0", "filter": "ENEMY_LAND", "label": "1 Ô Đất Địch", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_HAZARD", "turns": 2, "value": 6}],
	})
	var deck: Array[CardDef] = [c_t, c_t, c_t, c_t, c_t, c_t, c_t, c_t]
	var eng := _make_engine(deck, deck)
	var p_idx := _put_card(eng, GameState.TEAM_PLAYER, c_t)
	_assert_true(eng.summon_creature(GameState.TEAM_PLAYER, p_idx, 2, cat), "summon player tank on land 2")
	var p_tank := eng.state.get_creature_at(GameState.TEAM_PLAYER, 2)
	EffectResolver.apply_status(p_tank, StatusRegistry.DAMAGE_IMMUNE, 0, 0, 1)
	eng.state.get_land_state(GameState.TEAM_PLAYER, 2).apply_status(LandState.LAND_HAZARD, 2, 6, "")
	eng.turn_manager.begin_turn(GameState.TEAM_PLAYER)
	eng.apply_turn_start_effects(GameState.TEAM_PLAYER)
	_assert_eq(p_tank.hp, 34, "LAND_HAZARD pierces DEF and bypasses DAMAGE_IMMUNE")
	_assert_true(p_tank.has_status(StatusRegistry.DAMAGE_IMMUNE), "DAMAGE_IMMUNE preserved")


func _test_land_blessing_aura_swap_bounce_recall_clear() -> void:
	var u := _make_creature_def("u", "LỬA", 30, 10, 2)
	var c_u := _make_monster_card("c_u", "u")
	var cat := _make_catalog([u])
	var bless := _make_spell_card("spl_b", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_BLESSING", "turns": 2, "value": 5, "stat": "ATK"}],
	})
	var swap := _make_spell_card("spl_sw", {
		"schemaVersion": 2,
		"targetSlots": [
			{"id": "T0", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": false},
			{"id": "T1", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": true},
		],
		"steps": [{"role": "EFFECT", "effectType": "SWAP_LAND", "targetMode": "T0"}],
	})
	var clr := _make_spell_card("spl_cl", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": false}],
		"steps": [{"role": "EFFECT", "effectType": "CLEAR_LAND_STATUS", "targetMode": "T0", "landStatus": "BUFF"}],
	})
	var deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u]
	var eng := _make_engine(deck, deck)
	var i0 := _put_card(eng, GameState.TEAM_PLAYER, c_u)
	_assert_true(eng.summon_creature(GameState.TEAM_PLAYER, i0, 0, cat), "summon c0")
	var i1 := _put_card(eng, GameState.TEAM_PLAYER, c_u)
	_assert_true(eng.summon_creature(GameState.TEAM_PLAYER, i1, 1, cat), "summon c1")
	var c0 := eng.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	var c1 := eng.state.get_creature_at(GameState.TEAM_PLAYER, 1)

	var b_idx := _put_card(eng, GameState.TEAM_PLAYER, bless)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, b_idx, "LAND:ALLY:0", PackedStringArray(["LAND:ALLY:0"])), "apply blessing")
	_assert_eq(c0.get_effective_atk(), 15, "c0 gains +5 aura")
	_assert_eq(c1.get_effective_atk(), 10, "c1 unaffected")

	var sw_idx := _put_card(eng, GameState.TEAM_PLAYER, swap)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, sw_idx, "LAND:ALLY:0", PackedStringArray(["LAND:ALLY:0", "LAND:ALLY:1"])), "swap lands 0 and 1")
	_assert_eq(c1.get_effective_atk(), 15, "c1 gains +5 aura after swap")
	_assert_eq(c0.get_effective_atk(), 10, "c0 loses aura after swap")

	var cl_idx := _put_card(eng, GameState.TEAM_PLAYER, clr)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, cl_idx, "LAND:ALLY:0", PackedStringArray(["LAND:ALLY:0"])), "clear blessing")
	_assert_eq(c1.get_effective_atk(), 10, "c1 loses aura after clear")


func _test_swap_land_validation() -> void:
	var u := _make_creature_def("u", "NGÔ", 30, 8, 2)
	var c_u := _make_monster_card("c_u", "u")
	var cat := _make_catalog([u])
	var swap := _make_spell_card("spl_sw", {
		"schemaVersion": 2,
		"targetSlots": [
			{"id": "T0", "filter": "ANY_LAND", "label": "1 Ô Đất Bất Kỳ", "distinct": false},
			{"id": "T1", "filter": "ANY_LAND", "label": "1 Ô Đất Bất Kỳ", "distinct": true},
		],
		"steps": [{"role": "EFFECT", "effectType": "SWAP_LAND", "targetMode": "T0"}],
	})
	var deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u, c_u, c_u]
	var eng := _make_engine(deck, deck)
	var i0 := _put_card(eng, GameState.TEAM_PLAYER, c_u)
	_assert_true(eng.summon_creature(GameState.TEAM_PLAYER, i0, 0, cat), "summon c0")
	var sw_idx := _put_card(eng, GameState.TEAM_PLAYER, swap)
	_assert_true(not bool(eng.can_cast_spell(GameState.TEAM_PLAYER, sw_idx, "LAND:ALLY:0", PackedStringArray(["LAND:ALLY:0", "LAND:ENEMY:0"]))["ok"]), "cross-team swap rejected")
	_assert_true(not bool(eng.can_cast_spell(GameState.TEAM_PLAYER, sw_idx, "LAND:ALLY:0", PackedStringArray(["LAND:ALLY:0", "LAND:ALLY:0"]))["ok"]), "same-slot swap rejected")
	_assert_true(not bool(eng.can_cast_spell(GameState.TEAM_PLAYER, sw_idx, "LAND:ALLY:2", PackedStringArray(["LAND:ALLY:2", "LAND:ALLY:3"]))["ok"]), "both-empty swap rejected")
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, sw_idx, "LAND:ALLY:0", PackedStringArray(["LAND:ALLY:0", "LAND:ALLY:3"])), "valid swap 0 <-> 3")
	_assert_true(eng.state.get_creature_at(GameState.TEAM_PLAYER, 0) == null, "land 0 empty")
	_assert_true(eng.state.get_creature_at(GameState.TEAM_PLAYER, 3) != null, "land 3 occupied")


func _test_combo_kill_and_curse_adjacent_lands() -> void:
	var f := _make_creature_def("frag", "NGÔ", 10, 5, 0)
	var c_f := _make_monster_card("c_f", "frag")
	var cat := _make_catalog([f])
	var combo := _make_spell_card("spl_combo", {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE", "label": "1 Quái Địch", "distinct": false}],
		"steps": [
			{"role": "EFFECT", "effectType": "DAMAGE", "targetMode": "T0", "amount": 20, "armorPierce": true},
			{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_HAZARD", "turns": 2, "value": 5},
			{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "ADJACENT_TO_T0", "landStatus": "LAND_SEAL", "turns": 2},
		],
	})
	var deck: Array[CardDef] = [c_f, c_f, c_f, c_f, c_f, c_f, c_f, c_f]
	var eng := _make_engine(deck, deck)
	eng.end_player_turn()
	var g0 := _put_card(eng, GameState.TEAM_ENEMY, c_f)
	_assert_true(eng.summon_creature(GameState.TEAM_ENEMY, g0, 2, cat), "enemy summon")
	var victim := eng.state.get_creature_at(GameState.TEAM_ENEMY, 2)
	eng.turn_manager.begin_turn(GameState.TEAM_PLAYER)
	eng.state.active_team = GameState.TEAM_PLAYER

	var s_idx := _put_card(eng, GameState.TEAM_PLAYER, combo)
	_assert_true(eng.cast_spell(GameState.TEAM_PLAYER, s_idx, victim.id, PackedStringArray([victim.id])), "cast combo spell")
	_assert_true(eng.state.get_creature_at(GameState.TEAM_ENEMY, 2) == null, "victim dead")
	_assert_true(eng.state.get_land_state(GameState.TEAM_ENEMY, 2).has_status(LandState.LAND_HAZARD), "T0 land hazarded")
	_assert_true(eng.state.get_land_state(GameState.TEAM_ENEMY, 1).is_sealed(), "left adj sealed")
	_assert_true(eng.state.get_land_state(GameState.TEAM_ENEMY, 3).is_sealed(), "right adj sealed")


func _test_land_preset_descriptions_under_255() -> void:
	var presets: Array[Dictionary] = [
		{
			"schemaVersion": 2,
			"targetSlots": [{"id": "T0", "filter": "ENEMY_LAND", "label": "1 Ô Đất Địch", "distinct": false}],
			"steps": [{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_SEAL", "turns": 2}],
		},
		{
			"schemaVersion": 2,
			"targetSlots": [{"id": "T0", "filter": "ENEMY_LAND", "label": "1 Ô Đất Địch", "distinct": false}],
			"steps": [
				{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_HAZARD", "turns": 3, "value": 5},
				{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "ADJACENT_TO_T0", "landStatus": "LAND_HAZARD", "turns": 2, "value": 3},
			],
		},
		{
			"schemaVersion": 2,
			"targetSlots": [
				{"id": "T0", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": false},
				{"id": "T1", "filter": "ALLY_LAND", "label": "1 Ô Đất Ta", "distinct": true},
			],
			"steps": [
				{"role": "EFFECT", "effectType": "APPLY_LAND_STATUS", "targetMode": "T0", "landStatus": "LAND_BLESSING", "turns": 3, "value": 4, "stat": "ATK"},
				{"role": "EFFECT", "effectType": "SWAP_LAND", "targetMode": "T0"},
			],
		},
	]
	for p in presets:
		var norm := SpellSpec.normalize(p, 0)
		var desc := SpellSpec.describe_vietnamese(norm)
		_assert_true(not desc.is_empty() and desc.length() <= 255, "desc length ok: %d" % desc.length())
