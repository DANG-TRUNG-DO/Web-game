extends SceneTree

## Unit test Phase 2: Spell Engine v2 (SpellSpec, multi-step, SpellContext, COST, ON_KILL/ON_HIT,
## DISPEL vs SPELL_IMMUNE, 2-target T0/T1, EXECUTE, HEAL_HERO, BOUNCE, MODIFY_COOLDOWN, castCondition,
## deferred win condition, and Vietnamese auto-description length <= 255).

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


func _make_creature_def(
	code: String,
	faction: String,
	hp: int,
	atk: int,
	def_val: int,
	passive_code: String = "NONE",
	skill_spec: Dictionary = {},
	passive_spec: Dictionary = {}
) -> CreatureDef:
	var d := CreatureDef.new()
	d.code = code
	d.display_name = code
	d.faction = faction
	d.base_hp = hp
	d.base_atk = atk
	d.base_def = def_val
	d.passive_code = passive_code
	d.passive_name = passive_code if passive_code != "NONE" else ""
	d.passive_spec = passive_spec
	d.skill_code = "CUSTOM_SKILL" if not skill_spec.is_empty() else "NONE"
	d.skill_name = "Skill_" + code
	d.skill_condition = "ALWAYS"
	d.skill_spec = skill_spec
	return d


func _make_monster_card(code: String, creature_code: String) -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "CREATURE"
	c.creature_code = creature_code
	c.effect = {"target": "EMPTY_LAND", "creatureCode": creature_code}
	return c


func _make_spell_card(code: String, power: int, eff: Dictionary) -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "SPELL"
	c.power = power
	c.effect = eff.duplicate(true)
	return c


func _make_engine(p_deck: Array[CardDef], e_deck: Array[CardDef]) -> CombatEngine:
	_events.clear()
	var stage := StageDef.new()
	stage.code = "test"
	stage.display_name = "Test"
	stage.reward_exp = 10
	stage.reward_gold = 10
	var engine := CombatEngine.new(42)
	engine.hero_healed.connect(func(team: String, amount: int, rem: int): _events.append({"event": "HERO_HEALED", "team": team, "amount": amount, "remaining": rem}))
	engine.creature_status_removed.connect(func(cid: String, sts: PackedStringArray, kind: String): _events.append({"event": "CREATURE_STATUS_REMOVED", "cid": cid, "statuses": sts, "kind": kind}))
	engine.creature_bounced.connect(func(team: String, land_idx: int, cid: String, code: String, to_discard: bool): _events.append({"event": "CREATURE_BOUNCED", "team": team, "land_idx": land_idx, "cid": cid, "code": code, "to_discard": to_discard}))
	engine.creature_immune.connect(func(cid: String, st: String): _events.append({"event": "CREATURE_IMMUNE", "cid": cid, "status": st}))
	engine.match_ended.connect(func(winner: String, _sum: Dictionary): _events.append({"event": "MATCH_ENDED", "winner": winner}))
	engine.start_match(stage, p_deck, e_deck)
	return engine


func _put_spell(engine: CombatEngine, team: String, spell: CardDef) -> int:
	var deck := engine.state.get_deck(team)
	deck.hand.append(spell)
	return deck.hand.size() - 1


func _run() -> void:
	_test_legacy_v1_spells_and_dead_cast()
	_test_dispel_pierces_and_single_charge_spell_immune()
	_test_silence_then_poison_and_adjacent_after_kill()
	_test_two_target_distinct_and_cost_steps()
	_test_execute_heal_hero_timed_debuff_cleanse_cooldown_bounce()
	_test_conditions_deferred_win_and_description_limit()
	_test_review_fix_regressions()
	print("=== Phase 2 Spell System Test (GDScript): ĐẠT ===")
	quit(0)


func _test_legacy_v1_spells_and_dead_cast() -> void:
	var cat := CatalogData.new()
	var spell_codes := [
		"spl_fireball", "spl_meteor_rain", "spl_toxic_cloud", "spl_zap_bolt", "spl_acid_splash",
		"buf_honey_heal", "buf_bark_shield", "buf_battle_cry", "buf_team_bloom", "buf_tactical_prep",
	]
	for sc in spell_codes:
		var card := cat.get_card(sc)
		_assert_true(card != null, "Seed spell exists: " + sc)
		var spec := card.get_spell_spec()
		_assert_eq(int(spec.get("schemaVersion", 0)), 2, "Normalized v2 schemaVersion for " + sc)
		_assert_true((spec.get("steps", []) as Array).size() >= 1, "Has steps for " + sc)

	var p_deck: Array[CardDef] = [cat.get_card("mon_corn_knight"), cat.get_card("mon_corn_knight")]
	var e_deck: Array[CardDef] = [cat.get_card("mon_flame_imp"), cat.get_card("mon_flame_imp")]
	var engine := _make_engine(p_deck, e_deck)
	var m_idx := _put_spell(engine, GameState.TEAM_PLAYER, cat.get_card("spl_meteor_rain"))
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, m_idx)["ok"]), "Meteor rain rejected on empty enemy board")
	var b_idx := _put_spell(engine, GameState.TEAM_PLAYER, cat.get_card("buf_team_bloom"))
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, b_idx)["ok"]), "Team bloom rejected on empty ally board")


func _test_dispel_pierces_and_single_charge_spell_immune() -> void:
	var cat := CatalogData.new()
	var p_deck: Array[CardDef] = [cat.get_card("mon_corn_knight")]
	var e_deck: Array[CardDef] = [cat.get_card("mon_flame_imp")]
	var engine := _make_engine(p_deck, e_deck)
	engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat)
	engine.end_player_turn()
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 0, cat)
	engine.end_ai_turn()

	var enemy := engine.state.get_creature_at(GameState.TEAM_ENEMY, 0)
	var hp0 := enemy.hp
	EffectResolver.apply_status(enemy, StatusRegistry.SPELL_IMMUNE, 0, 0, 2)

	var multi := _make_spell_card("spl_multi", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 12, "armorPierce": true},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "BURN", "turns": 2, "value": 4},
		],
	})
	var m_idx := _put_spell(engine, GameState.TEAM_PLAYER, multi)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, m_idx, enemy.id), "Cast multi-hostile")
	_assert_eq(enemy.hp, hp0, "Both hostile steps blocked by single SPELL_IMMUNE charge")
	_assert_true(not enemy.has_status(StatusRegistry.BURN), "BURN blocked")
	_assert_eq(int(enemy.get_status_entry(StatusRegistry.SPELL_IMMUNE).get("charges", 0)), 1, "Only 1 SPELL_IMMUNE charge consumed")

	EffectResolver.apply_status(enemy, StatusRegistry.DAMAGE_IMMUNE, 0, 0, 1)
	var dispel_nuke := _make_spell_card("spl_dn", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DISPEL", "targetMode": "T0"},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 15, "armorPierce": true},
		],
	})
	var d_idx := _put_spell(engine, GameState.TEAM_PLAYER, dispel_nuke)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, d_idx, enemy.id), "Cast DISPEL -> DAMAGE")
	_assert_true(not enemy.has_status(StatusRegistry.SPELL_IMMUNE), "SPELL_IMMUNE dispelled")
	_assert_true(not enemy.has_status(StatusRegistry.DAMAGE_IMMUNE), "DAMAGE_IMMUNE dispelled")
	_assert_eq(enemy.hp, hp0 - 15, "Damage pierced after DISPEL")


func _test_silence_then_poison_and_adjacent_after_kill() -> void:
	var cat := CatalogData.new()
	var p_deck: Array[CardDef] = [cat.get_card("mon_plains_pup")]
	var e_deck: Array[CardDef] = [cat.get_card("mon_swamp_toad"), cat.get_card("mon_swamp_toad"), cat.get_card("mon_swamp_toad")]
	var engine := _make_engine(p_deck, e_deck)
	engine.end_player_turn()
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 0, cat)
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 1, cat)
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 2, cat)
	engine.end_ai_turn()

	var center := engine.state.get_creature_at(GameState.TEAM_ENEMY, 1)
	var left := engine.state.get_creature_at(GameState.TEAM_ENEMY, 0)
	var left_hp := left.hp
	var sil_poi := _make_spell_card("spl_sp", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "SILENCE", "turns": 2},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "APPLY_STATUS", "targetMode": "T0", "status": "POISON", "turns": 2, "value": 5},
		],
	})
	var sp_idx := _put_spell(engine, GameState.TEAM_PLAYER, sil_poi)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, sp_idx, center.id), "Cast SILENCE -> POISON")
	_assert_true(center.has_status(StatusRegistry.POISON), "POISON applied through VENOM_SKIN after SILENCE")

	var splash := _make_spell_card("spl_splash", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 99, "armorPierce": true},
			{"role": "EFFECT", "runIf": "ON_HIT", "effectType": "DAMAGE", "targetMode": "ADJACENT_TO_T0", "amount": 7, "armorPierce": true},
		],
	})
	var s_idx := _put_spell(engine, GameState.TEAM_PLAYER, splash)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, s_idx, center.id), "Cast splash kill")
	_assert_true(engine.state.get_creature_at(GameState.TEAM_ENEMY, 1) == null, "Center killed")
	_assert_eq(left.hp, left_hp - 7, "ADJACENT_TO_T0 still splashed after T0 died")


func _test_two_target_distinct_and_cost_steps() -> void:
	var cat := CatalogData.new()
	var p_deck: Array[CardDef] = [cat.get_card("mon_flame_imp")]
	var e_deck: Array[CardDef] = [cat.get_card("mon_flame_imp")]
	var engine := _make_engine(p_deck, e_deck)
	engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat)
	engine.end_player_turn()
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 0, cat)
	engine.end_ai_turn()

	var ally := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	var enemy := engine.state.get_creature_at(GameState.TEAM_ENEMY, 0)
	var enemy_hp := enemy.hp

	var any_dist := _make_spell_card("spl_dist", 0, {
		"schemaVersion": 2,
		"targetSlots": [
			{"id": "T0", "filter": "ANY_CREATURE", "distinct": false},
			{"id": "T1", "filter": "ANY_CREATURE", "distinct": true},
		],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "HEAL", "targetMode": "T0", "amount": 4},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T1", "amount": 4, "armorPierce": true},
		],
	})
	var d_idx := _put_spell(engine, GameState.TEAM_PLAYER, any_dist)
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, d_idx, "", PackedStringArray([ally.id, ally.id]))["ok"]), "Distinct rejects duplicate T0/T1")

	var two_t := _make_spell_card("spl_two", 0, {
		"schemaVersion": 2,
		"targetSlots": [
			{"id": "T0", "filter": "ALLY_CREATURE"},
			{"id": "T1", "filter": "ENEMY_CREATURE", "distinct": true},
		],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "STAT_BUFF", "targetMode": "T0", "stat": "ATK", "amount": 5, "turns": 0},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T1", "amount": 9, "armorPierce": true},
		],
	})
	var t_idx := _put_spell(engine, GameState.TEAM_PLAYER, two_t)
	var atk_before := ally.atk
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, t_idx, "", PackedStringArray([ally.id, enemy.id])), "2-target spell cast succeeds")
	_assert_eq(ally.atk, atk_before + 5, "T0 ally buffed")
	_assert_eq(enemy.hp, enemy_hp - 9, "T1 enemy damaged")

	var pay_hp := _make_spell_card("spl_pay", 0, {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [
			{"role": "COST", "runIf": "ALWAYS", "effectType": "PAY_HERO_HP", "targetMode": "SELF_HERO", "amount": 95},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE_HERO", "targetMode": "ENEMY_HERO", "amount": 5},
		],
	})
	var p1 := _put_spell(engine, GameState.TEAM_PLAYER, pay_hp)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, p1, ""), "PAY_HERO_HP succeeds when HP > cost")
	_assert_eq(engine.state.player_hero_hp, 5, "Player HP reduced by cost")
	var p2 := _put_spell(engine, GameState.TEAM_PLAYER, pay_hp)
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, p2, "")["ok"]), "PAY_HERO_HP rejected when HP <= cost")


func _test_execute_heal_hero_timed_debuff_cleanse_cooldown_bounce() -> void:
	var unit := _make_creature_def("u", "LỬA", 50, 12, 6, "NONE", {
		"usageMode": "ONCE_PER_MATCH",
		"condition": "NONE",
		"effectType": "BUFF",
		"targetMode": "SELF",
		"hpValue": 2,
	}, {
		"trigger": "ON_DEATH",
		"effectType": "DAMAGE_DEBUFF",
		"targetMode": "ENEMY_HERO",
		"hpValue": 20,
	})
	var cat := CatalogData.new()
	cat.creatures["u"] = unit
	var c_u := _make_monster_card("c_u", "u")
	cat.cards["c_u"] = c_u
	var p_deck: Array[CardDef] = [c_u, c_u, c_u]
	var e_deck: Array[CardDef] = [c_u, c_u, c_u]
	var engine := _make_engine(p_deck, e_deck)
	engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat)
	engine.end_player_turn()
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 0, cat)
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 1, cat)
	engine.end_ai_turn()

	var ally := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	var e1 := engine.state.get_creature_at(GameState.TEAM_ENEMY, 0)
	var e2 := engine.state.get_creature_at(GameState.TEAM_ENEMY, 1)

	var exec_sp := _make_spell_card("spl_ex", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "EXECUTE", "targetMode": "T0", "thresholdPct": 30, "fallbackDamage": 6, "armorPierce": true}],
	})
	var ex1 := _put_spell(engine, GameState.TEAM_PLAYER, exec_sp)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, ex1, e1.id), "EXECUTE fallback")
	_assert_eq(e1.hp, 44, "Fallback damage applied")
	e1.hp = 15
	EffectResolver.apply_status(e1, StatusRegistry.DAMAGE_IMMUNE, 0, 0, 1)
	var ex2 := _put_spell(engine, GameState.TEAM_PLAYER, exec_sp)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, ex2, e1.id), "EXECUTE lethal")
	_assert_true(engine.state.get_creature_at(GameState.TEAM_ENEMY, 0) == null, "Target executed through DAMAGE_IMMUNE")
	_assert_eq(engine.state.player_hero_hp, 80, "ON_DEATH dealt 20 dmg to player hero")

	var bounce := _make_spell_card("spl_b", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "BOUNCE", "targetMode": "T0"}],
	})
	var b_idx := _put_spell(engine, GameState.TEAM_PLAYER, bounce)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, b_idx, e2.id), "BOUNCE enemy")
	_assert_true(engine.state.get_creature_at(GameState.TEAM_ENEMY, 1) == null, "Bounced creature removed")
	_assert_eq(engine.state.player_hero_hp, 80, "BOUNCE must not trigger ON_DEATH")

	ally.skill_cooldown_left = 2
	ally.skill_used_in_match = true
	var reset_sp := _make_spell_card("spl_cd", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ALLY_CREATURE"}],
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "MODIFY_COOLDOWN", "targetMode": "T0", "mode": "RESET", "restoreOncePerMatch": true}],
	})
	var r_idx := _put_spell(engine, GameState.TEAM_PLAYER, reset_sp)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, r_idx, ally.id), "RESET cooldown")
	_assert_eq(ally.skill_cooldown_left, 0, "Cooldown reset to 0")
	_assert_true(not ally.skill_used_in_match, "Once per match restored")


func _test_conditions_deferred_win_and_description_limit() -> void:
	var cat := CatalogData.new()
	var p_deck: Array[CardDef] = [cat.get_card("mon_flame_imp")]
	var e_deck: Array[CardDef] = [cat.get_card("mon_flame_imp")]
	var engine := _make_engine(p_deck, e_deck)

	var cond_turn := _make_spell_card("spl_ct", 0, {
		"schemaVersion": 2,
		"castCondition": {"type": "FROM_TURN", "value": 3},
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 1}],
	})
	var ct_idx := _put_spell(engine, GameState.TEAM_PLAYER, cond_turn)
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, ct_idx, "")["ok"]), "FROM_TURN 3 blocks Turn 1")

	var cond_fac := _make_spell_card("spl_cf", 0, {
		"schemaVersion": 2,
		"castCondition": {"type": "HAS_FACTION", "faction": "FLAME"},
		"targetSlots": [],
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 1}],
	})
	var cf_idx := _put_spell(engine, GameState.TEAM_PLAYER, cond_fac)
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, cf_idx, "")["ok"]), "HAS_FACTION blocked without FLAME ally")
	engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat)
	var cf_now := engine.state.get_deck(GameState.TEAM_PLAYER).hand.find(cond_fac)
	_assert_true(bool(engine.can_cast_spell(GameState.TEAM_PLAYER, cf_now, "")["ok"]), "HAS_FACTION EN FLAME matches VN LỬA")

	# Deferred win condition
	engine.state.player_hero_hp = 70
	var def_win := _make_spell_card("spl_dw", 0, {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE_HERO", "targetMode": "ENEMY_HERO", "amount": 150},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "HEAL_HERO", "targetMode": "SELF_HERO", "amount": 20},
		],
	})
	var dw_idx := _put_spell(engine, GameState.TEAM_PLAYER, def_win)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, dw_idx, ""), "Deferred win spell cast")
	_assert_eq(engine.state.player_hero_hp, 90, "Step 2 healed player before win check")
	_assert_true(engine.turn_manager.is_game_over(), "Match ended after all steps")

	# Description clamping <= 255 characters even for complex 4-step spell
	var verbose_spec := {
		"schemaVersion": 2,
		"castCondition": {"type": "HERO_HP_BELOW_PCT", "value": 50, "faction": ""},
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}, {"id": "T1", "filter": "ALLY_CREATURE", "distinct": true}],
		"steps": [
			{"role": "COST", "runIf": "ALWAYS", "effectType": "PAY_HERO_HP", "targetMode": "SELF_HERO", "amount": 15},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "EXECUTE", "targetMode": "T0", "thresholdPct": 35, "fallbackDamage": 18, "armorPierce": true},
			{"role": "EFFECT", "runIf": "ON_KILL", "effectType": "APPLY_STATUS", "targetMode": "ALL_ENEMIES", "status": "VULNERABLE", "turns": 3, "value": 40},
			{"role": "EFFECT", "runIf": "ON_HIT", "effectType": "MODIFY_COOLDOWN", "targetMode": "T1", "mode": "RESET", "restoreOncePerMatch": true},
		],
	}
	var desc := SpellSpec.describe_vietnamese(verbose_spec)
	_assert_true(desc.length() <= 255 and not desc.is_empty(), "Vietnamese description clamped <= 255 chars (len=%d)" % desc.length())


func _test_review_fix_regressions() -> void:
	var unit := _make_creature_def("unit_r", "LỬA", 40, 10, 0)
	var cat := CatalogData.new()
	cat.creatures["unit_r"] = unit
	var c_u := _make_monster_card("c_unit_r", "unit_r")
	cat.cards["c_unit_r"] = c_u
	var p_deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u]
	var e_deck: Array[CardDef] = [c_u, c_u, c_u, c_u, c_u, c_u]
	var engine := _make_engine(p_deck, e_deck)

	# 1. Cumulative PAY_HERO_HP suicide guard (60 + 60 = 120 > 100 HP)
	var double_pay := _make_spell_card("spl_dp", 0, {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [
			{"role": "COST", "runIf": "ALWAYS", "effectType": "PAY_HERO_HP", "targetMode": "SELF_HERO", "amount": 60},
			{"role": "COST", "runIf": "ALWAYS", "effectType": "PAY_HERO_HP", "targetMode": "SELF_HERO", "amount": 60},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 1},
		],
	})
	var dp_idx := _put_spell(engine, GameState.TEAM_PLAYER, double_pay)
	var dp_chk := engine.can_cast_spell(GameState.TEAM_PLAYER, dp_idx, "")
	_assert_true(not bool(dp_chk["ok"]) and str(dp_chk["reason"]).contains("120 HP"), "Cumulative PAY_HERO_HP rejected")

	# 2. COST partitioned before EFFECT & COST runIf ON_KILL coerced to ALWAYS
	var reordered := _make_spell_card("spl_rc", 0, {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE_HERO", "targetMode": "SELF_HERO", "amount": 10},
			{"role": "COST", "runIf": "ON_KILL", "effectType": "PAY_HERO_HP", "targetMode": "SELF_HERO", "amount": 5},
		],
	})
	var norm_r := SpellSpec.normalize(reordered.effect, 0)
	var r_steps: Array = norm_r["steps"]
	_assert_eq(str((r_steps[0] as Dictionary)["role"]), SpellSpec.ROLE_COST, "COST sorted before EFFECT")
	_assert_eq(str((r_steps[0] as Dictionary)["runIf"]), SpellSpec.RUN_ALWAYS, "COST runIf coerced to ALWAYS")
	var rc_idx := _put_spell(engine, GameState.TEAM_PLAYER, reordered)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, rc_idx, ""), "Reordered cost spell casts")
	_assert_eq(engine.state.player_hero_hp, 85, "Paid 5 HP cost + 10 self hero damage")

	# 3. DAMAGE_HERO(SELF_HERO) does NOT trigger ON_HIT
	var self_on_hit := _make_spell_card("spl_soh", 0, {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE_HERO", "targetMode": "SELF_HERO", "amount": 10},
			{"role": "EFFECT", "runIf": "ON_HIT", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 2},
		],
	})
	var hand_before := engine.state.get_deck(GameState.TEAM_PLAYER).hand.size()
	var sh_idx := _put_spell(engine, GameState.TEAM_PLAYER, self_on_hit)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, sh_idx, ""), "SELF_HERO damage spell casts")
	_assert_eq(engine.state.player_hero_hp, 75, "Self hero took 10 dmg")
	_assert_eq(engine.state.get_deck(GameState.TEAM_PLAYER).hand.size(), hand_before, "SELF_HERO dmg did not trigger ON_HIT draw")

	# 4. Cumulative SACRIFICE_ALLY
	var dsac_t0 := _make_spell_card("spl_ds_t0", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ALLY_CREATURE"}],
		"steps": [
			{"role": "COST", "runIf": "ALWAYS", "effectType": "SACRIFICE_ALLY", "targetMode": "T0"},
			{"role": "COST", "runIf": "ALWAYS", "effectType": "SACRIFICE_ALLY", "targetMode": "T0"},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 1},
		],
	})
	var dsac_dyn := _make_spell_card("spl_ds_dyn", 0, {
		"schemaVersion": 2,
		"targetSlots": [],
		"steps": [
			{"role": "COST", "runIf": "ALWAYS", "effectType": "SACRIFICE_ALLY", "targetMode": "LOWEST_HP_ALLY"},
			{"role": "COST", "runIf": "ALWAYS", "effectType": "SACRIFICE_ALLY", "targetMode": "LOWEST_HP_ALLY"},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DRAW", "targetMode": "SELF_PLAYER", "amount": 1},
		],
	})
	# Chuyển lượt mới để mở lại bước Đặt Quái Vật sau khi đã dùng phép ở Check #2/#3
	engine.end_player_turn()
	engine.end_ai_turn()
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat), "Summon ally 1")
	var df_idx := _put_spell(engine, GameState.TEAM_PLAYER, dsac_dyn)
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, df_idx, "")["ok"]), "2x LOWEST_HP_ALLY fails with 1 ally")
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, 0, 1, cat), "Summon ally 2")
	var ally0 := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)
	var t0f_idx := _put_spell(engine, GameState.TEAM_PLAYER, dsac_t0)
	_assert_true(not bool(engine.can_cast_spell(GameState.TEAM_PLAYER, t0f_idx, ally0.id)["ok"]), "2x same T0 sacrifice fails even with 2 allies")
	var dyn_now := engine.state.get_deck(GameState.TEAM_PLAYER).hand.find(dsac_dyn)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, dyn_now, ""), "2x LOWEST_HP_ALLY succeeds with 2 allies")
	_assert_true(engine.state.get_creature_at(GameState.TEAM_PLAYER, 0) == null and engine.state.get_creature_at(GameState.TEAM_PLAYER, 1) == null, "Both allies sacrificed")

	# 5. DAMAGE -> DISPEL -> DAMAGE vs 2-charge SPELL_IMMUNE
	engine.end_player_turn()
	engine.summon_creature(GameState.TEAM_ENEMY, 0, 0, cat)
	var enemy := engine.state.get_creature_at(GameState.TEAM_ENEMY, 0)
	EffectResolver.apply_status(enemy, StatusRegistry.SPELL_IMMUNE, 0, 0, 2)
	engine.end_ai_turn()
	var break_strike := _make_spell_card("spl_bs", 0, {
		"schemaVersion": 2,
		"targetSlots": [{"id": "T0", "filter": "ENEMY_CREATURE"}],
		"steps": [
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 10, "armorPierce": true},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DISPEL", "targetMode": "T0"},
			{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 12, "armorPierce": true},
		],
	})
	var bs_idx := _put_spell(engine, GameState.TEAM_PLAYER, break_strike)
	_assert_true(engine.cast_spell(GameState.TEAM_PLAYER, bs_idx, enemy.id), "DAMAGE -> DISPEL -> DAMAGE casts")
	_assert_true(not enemy.has_status(StatusRegistry.SPELL_IMMUNE), "SPELL_IMMUNE stripped by Step 2 DISPEL")
	_assert_eq(enemy.hp, 28, "Step 3 hit after DISPEL cleared blocked_by_immune")

	# 6. Duplicate slot ID dedup, DISPEL-only omitted slot inference, and JSON null safety
	var dup_norm := SpellSpec.normalize({
		"schemaVersion": 2,
		"targetSlots": [
			{"id": "T0", "filter": "ENEMY_CREATURE"},
			{"id": "T0", "filter": "ALLY_CREATURE"},
		],
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DAMAGE", "targetMode": "T0", "amount": 5}],
	}, 0)
	var dup_slots: Array = dup_norm["targetSlots"]
	_assert_eq(dup_slots.size(), 2, "Duplicate slot IDs kept as 2 distinct slots")
	_assert_eq(str((dup_slots[0] as Dictionary)["id"]), "T0", "First slot ID T0")
	_assert_eq(str((dup_slots[1] as Dictionary)["id"]), "T1", "Second duplicate slot remapped to T1")

	var dispel_norm := SpellSpec.normalize({
		"schemaVersion": 2,
		"steps": [{"role": "EFFECT", "runIf": "ALWAYS", "effectType": "DISPEL", "targetMode": "T0"}],
	}, 0)
	var inf_slots: Array = dispel_norm["targetSlots"]
	_assert_eq(inf_slots.size(), 1, "DISPEL-only slot inferred")
	_assert_eq(str((inf_slots[0] as Dictionary)["filter"]), "ENEMY_CREATURE", "DISPEL-only infers ENEMY_CREATURE")

	var null_norm := SpellSpec.normalize({
		"schemaVersion": null,
		"status": null,
		"amount": null,
		"armorPierce": null,
	}, 0)
	var null_steps: Array = null_norm["steps"]
	_assert_true(null_steps.is_empty(), "JSON null fields produce no bogus <NULL> status step")

