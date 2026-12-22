extends SceneTree

## Unit test Phase 1: StatusRegistry, DamageChannel, StatModifiers,
## STUN / DISARM / ROOT / SILENCE / ANTI_HEAL / VULNERABLE / FORTIFY / REGEN, cleanse & dispel.

func _init() -> void:
	call_deferred("_run")


func _make_creature(code: String, hp: int, atk: int, def_val: int, passive_code: String = "NONE", skill_spec: Dictionary = {}, passive_spec: Dictionary = {}) -> CreatureDef:
	var d := CreatureDef.new()
	d.code = code
	d.display_name = code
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


func _make_card(code: String, c_code: String) -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "CREATURE"
	c.creature_code = c_code
	c.effect = {"target": "EMPTY_LAND", "creatureCode": c_code}
	return c


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	quit(1)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual != expected:
		_fail("%s (actual=%s, expected=%s)" % [msg, str(actual), str(expected)])


func _run() -> void:
	_test_dot_does_not_consume_damage_immune()
	_test_stun_blocks_actions_and_expires_end_of_turn()
	_test_disarm_and_root_scopes()
	_test_silence_disables_immunities_venom_and_on_death()
	_test_anti_heal_blocks_heal_and_regen()
	_test_vulnerable_and_fortify_math_and_timing()
	_test_stat_modifiers_and_aura()
	_test_cleanse_and_dispel()
	_test_replacement_summon_and_on_consume_regression()
	print("=== Phase 1 Effect Foundation Test (GDScript): ĐẠT ===")
	quit(0)


func _test_dot_does_not_consume_damage_immune() -> void:
	var c := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, _make_creature("unit", 40, 10, 2))
	EffectResolver.apply_status(c, StatusRegistry.DAMAGE_IMMUNE, 0, 0, 1)
	EffectResolver.apply_status(c, StatusRegistry.BURN, 2, 4)
	EffectResolver.apply_status(c, StatusRegistry.POISON, 2, 3)

	var ticks := EffectResolver.tick_statuses(c)
	_assert_eq(ticks.size(), 2, "DOT ticks emit 2 events")
	_assert_eq(c.hp, 33, "DOT deals 4+3 damage through DAMAGE_IMMUNE")
	_assert_true(c.has_status(StatusRegistry.DAMAGE_IMMUNE), "DOT must not consume DAMAGE_IMMUNE")

	_assert_true(bool(EffectResolver.apply_damage(c, 10, true, EffectResolver.CHANNEL_COMBAT_ATTACK).get("immune", false)), "COMBAT_ATTACK consumes DAMAGE_IMMUNE")
	_assert_true(not c.has_status(StatusRegistry.DAMAGE_IMMUNE), "DAMAGE_IMMUNE removed after 1 hit")

	EffectResolver.apply_status(c, StatusRegistry.DAMAGE_IMMUNE, 0, 0, 1)
	_assert_true(bool(EffectResolver.apply_damage(c, 10, true, EffectResolver.CHANNEL_ACTIVE_SKILL).get("immune", false)), "ACTIVE_SKILL consumes DAMAGE_IMMUNE")
	EffectResolver.apply_status(c, StatusRegistry.DAMAGE_IMMUNE, 0, 0, 1)
	_assert_true(bool(EffectResolver.apply_damage(c, 10, true, EffectResolver.CHANNEL_SPELL).get("immune", false)), "SPELL consumes DAMAGE_IMMUNE")
	var hit := EffectResolver.apply_damage(c, 10, true, EffectResolver.CHANNEL_SPELL)
	_assert_true(not bool(hit.get("immune", false)), "Next hit after immune expires deals damage")
	_assert_eq(c.hp, 23, "HP updated after non-immune hit")


func _test_stun_blocks_actions_and_expires_end_of_turn() -> void:
	var cat := CatalogData.new()
	var active := _make_creature("active", 40, 10, 2, "NONE", {"effectType": "BUFF", "targetMode": "SELF", "hpValue": 5})
	cat.creatures[active.code] = active
	var deck: Array[CardDef] = []
	for _i in range(6):
		deck.append(_make_card("c_active", "active"))
	var stage := StageDef.new()
	stage.code = "t"
	var engine := CombatEngine.new(1)
	engine.start_match(stage, deck, deck)
	engine.state.turn_number = 2
	var p0 := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, active)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 0, p0)

	EffectResolver.apply_status(p0, StatusRegistry.STUN, 1, 0)
	_assert_true(not engine.can_recall_creature(GameState.TEAM_PLAYER, 0), "STUN blocks recall")
	_assert_true(not bool(engine.can_activate_skill(GameState.TEAM_PLAYER, p0.id)["ok"]), "STUN blocks skill")
	_assert_true(not bool(engine.can_attack_with_creature(GameState.TEAM_PLAYER, p0.id)["ok"]), "STUN blocks attack")

	engine.end_player_turn()
	_assert_true(not p0.has_status(StatusRegistry.STUN), "STUN expires at end of stunned unit's turn")

	EffectResolver.apply_status(p0, StatusRegistry.STUN, 1, 0)
	engine.end_ai_turn() # start of Player turn -> STUN must remain active
	_assert_true(p0.has_status(StatusRegistry.STUN), "STUN survives start of turn")
	_assert_true(not bool(engine.can_attack_with_creature(GameState.TEAM_PLAYER, p0.id)["ok"]), "STUN blocks attack on turn")


func _test_disarm_and_root_scopes() -> void:
	var cat := CatalogData.new()
	var active := _make_creature("active", 40, 10, 2, "NONE", {"effectType": "BUFF", "targetMode": "SELF", "atkValue": 2})
	cat.creatures[active.code] = active
	var deck: Array[CardDef] = [_make_card("c", "active"), _make_card("c", "active"), _make_card("c", "active"), _make_card("c", "active"), _make_card("c", "active")]
	var stage := StageDef.new()
	stage.code = "t"
	var engine := CombatEngine.new(2)
	engine.start_match(stage, deck, deck)
	engine.state.turn_number = 2
	var p0 := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, active)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 0, p0)

	EffectResolver.apply_status(p0, StatusRegistry.ROOT, 1, 0)
	_assert_true(not engine.can_recall_creature(GameState.TEAM_PLAYER, 0), "ROOT blocks recall")
	_assert_true(bool(engine.can_activate_skill(GameState.TEAM_PLAYER, p0.id)["ok"]), "ROOT allows skill")
	_assert_true(bool(engine.can_attack_with_creature(GameState.TEAM_PLAYER, p0.id)["ok"]), "ROOT allows attack")

	EffectResolver.apply_status(p0, StatusRegistry.DISARM, 1, 0)
	_assert_true(not bool(engine.can_attack_with_creature(GameState.TEAM_PLAYER, p0.id)["ok"]), "DISARM blocks attack")
	_assert_true(bool(engine.can_activate_skill(GameState.TEAM_PLAYER, p0.id)["ok"]), "DISARM allows skill")


func _test_silence_disables_immunities_venom_and_on_death() -> void:
	var cat := CatalogData.new()
	var pyro := _make_creature("pyro", 30, 8, 2, "PYRO_SCALE")
	var toad := _make_creature("toad", 30, 8, 1, "VENOM_SKIN")
	var bomber := _make_creature("bomber", 10, 10, 0, "CUSTOM_PASSIVE", {}, {
		"trigger": "ON_DEATH",
		"effectType": "DAMAGE_DEBUFF",
		"targetMode": "ENEMY_HERO",
		"hpValue": 15,
	})
	cat.creatures["pyro"] = pyro
	cat.creatures["toad"] = toad
	cat.creatures["bomber"] = bomber
	var deck: Array[CardDef] = [_make_card("c", "pyro"), _make_card("c", "pyro"), _make_card("c", "pyro"), _make_card("c", "pyro"), _make_card("c", "pyro")]
	var stage := StageDef.new()
	stage.code = "t"
	var engine := CombatEngine.new(3)
	engine.start_match(stage, deck, deck)
	engine.state.turn_number = 2

	var p_pyro := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, pyro)
	var e_toad := CreatureInstance.new("E_1", GameState.TEAM_ENEMY, 0, toad)
	var e_bomber := CreatureInstance.new("E_2", GameState.TEAM_ENEMY, 1, bomber)
	var p_killer := CreatureInstance.new("P_2", GameState.TEAM_PLAYER, 1, pyro)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 0, p_pyro)
	engine.state.set_creature_at(GameState.TEAM_ENEMY, 0, e_toad)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 1, p_killer)
	engine.state.set_creature_at(GameState.TEAM_ENEMY, 1, e_bomber)

	_assert_true(bool(EffectResolver.apply_status(p_pyro, StatusRegistry.POISON, 2, 3)["immune"]), "PYRO_SCALE blocks POISON when not silenced")
	EffectResolver.apply_status(p_pyro, StatusRegistry.SILENCE, 1, 0)
	_assert_true(bool(EffectResolver.apply_status(p_pyro, StatusRegistry.POISON, 2, 3)["applied"]), "SILENCE disables PYRO_SCALE immunity")
	EffectResolver.cleanse_debuffs(p_pyro, "", 0)

	EffectResolver.apply_status(e_toad, StatusRegistry.SILENCE, 1, 0)
	_assert_true(engine.attack_opposite_land(GameState.TEAM_PLAYER, p_pyro.id), "Attack silenced toad")
	_assert_true(not p_pyro.has_status(StatusRegistry.POISON), "Silenced VENOM_SKIN must not counter-poison")

	EffectResolver.apply_status(e_bomber, StatusRegistry.SILENCE, 1, 0)
	p_killer.atk = 20
	_assert_true(engine.attack_opposite_land(GameState.TEAM_PLAYER, p_killer.id), "Kill silenced bomber")
	_assert_eq(engine.state.player_hero_hp, 100, "Silenced ON_DEATH passive must not damage hero")


func _test_anti_heal_blocks_heal_and_regen() -> void:
	var c := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, _make_creature("unit", 40, 10, 2))
	c.hp = 20
	EffectResolver.apply_status(c, StatusRegistry.REGEN, 2, 5)
	EffectResolver.apply_status(c, StatusRegistry.ANTI_HEAL, 1, 0)

	_assert_eq(EffectResolver.apply_heal(c, 8), 0, "ANTI_HEAL blocks direct heal")
	_assert_eq(EffectResolver.tick_statuses(c).size(), 0, "ANTI_HEAL blocks REGEN tick")
	_assert_eq(c.hp, 20, "HP unchanged under ANTI_HEAL")

	EffectResolver.tick_end_of_turn_statuses(c)
	_assert_true(not c.has_status(StatusRegistry.ANTI_HEAL), "ANTI_HEAL expires at TURN_END")
	var ticks := EffectResolver.tick_statuses(c)
	_assert_eq(ticks.size(), 1, "REGEN heals after ANTI_HEAL expires")
	_assert_eq(str(ticks[0]["kind"]), "HEAL", "REGEN tick kind is HEAL")
	_assert_eq(c.hp, 25, "HP healed by REGEN")


func _test_vulnerable_and_fortify_math_and_timing() -> void:
	var c := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, _make_creature("unit", 60, 10, 2))
	EffectResolver.apply_status(c, StatusRegistry.VULNERABLE, 1, 0)
	_assert_eq(EffectResolver.calculate_damage(10, c, true, EffectResolver.CHANNEL_COMBAT_ATTACK), 13, "VULNERABLE 10->13")
	_assert_eq(EffectResolver.calculate_damage(5, c, true, EffectResolver.CHANNEL_COMBAT_ATTACK), 7, "VULNERABLE 5->7")
	_assert_eq(EffectResolver.calculate_damage(5, c, true, EffectResolver.CHANNEL_STATUS_DOT), 5, "DOT ignores VULNERABLE")

	EffectResolver.apply_status(c, StatusRegistry.FORTIFY, 1, 0)
	_assert_eq(EffectResolver.calculate_damage(10, c, true, EffectResolver.CHANNEL_SPELL), 10, "VULNERABLE+FORTIFY cancel to 100%")

	EffectResolver.tick_end_of_turn_statuses(c)
	_assert_true(not c.has_status(StatusRegistry.VULNERABLE), "VULNERABLE expires at TURN_END")
	_assert_true(c.has_status(StatusRegistry.FORTIFY), "FORTIFY survives TURN_END")
	_assert_eq(EffectResolver.calculate_damage(10, c, true, EffectResolver.CHANNEL_COMBAT_ATTACK), 7, "FORTIFY 10->7")

	EffectResolver.tick_statuses(c)
	_assert_true(not c.has_status(StatusRegistry.FORTIFY), "FORTIFY expires at TURN_START")


func _test_stat_modifiers_and_aura() -> void:
	var c := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, _make_creature("unit", 40, 10, 2))
	_assert_eq(EffectResolver.apply_timed_stat_modifier(c, "ATK", "ADD", 5, 1, "", "buff_atk"), 5, "+5 ATK delta")
	_assert_eq(EffectResolver.apply_timed_stat_modifier(c, "DEF", "ADD", 3, 1, "", "buff_def"), 3, "+3 DEF delta")
	_assert_eq(c.get_effective_atk(), 15, "Effective ATK with modifier")
	_assert_eq(c.get_effective_defense(), 5, "Effective DEF with modifier")

	EffectResolver.tick_end_of_turn_statuses(c)
	_assert_eq(c.get_effective_atk(), 10, "Temp +ATK expires at TURN_END")
	_assert_eq(c.get_effective_defense(), 5, "Temp +DEF survives TURN_END")

	EffectResolver.apply_timed_stat_modifier(c, "ATK", "ADD", 4, -1, "", "land_aura")
	EffectResolver.apply_timed_stat_modifier(c, "ATK", "SET", 1, 1, StatusRegistry.TICK_TURN_END, "hex")
	_assert_eq(c.get_effective_atk(), 1, "SET ATK=1 overrides ADD")
	EffectResolver.tick_end_of_turn_statuses(c)
	_assert_eq(c.get_effective_atk(), 14, "After SET expires, aura remains (10+4)")
	_assert_eq(c.remove_stat_modifiers_by_source("land_aura"), 1, "Remove aura by source")
	_assert_eq(c.get_effective_atk(), 10, "ATK returns to base")

	EffectResolver.tick_statuses(c)
	_assert_eq(c.get_effective_defense(), 2, "Temp +DEF expires at TURN_START")


func _test_cleanse_and_dispel() -> void:
	var c := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, _make_creature("unit", 40, 10, 2))
	EffectResolver.apply_status(c, StatusRegistry.BURN, 2, 4)
	EffectResolver.apply_status(c, StatusRegistry.STUN, 1, 0)
	EffectResolver.apply_status(c, StatusRegistry.FORTIFY, 2, 30)
	EffectResolver.apply_status(c, StatusRegistry.REGEN, 2, 3)

	var cc := EffectResolver.cleanse_debuffs(c, "CROWD_CONTROL", 0)
	_assert_eq(cc.size(), 1, "Cleanse CROWD_CONTROL removes STUN")
	_assert_eq(cc[0], StatusRegistry.STUN, "Removed STUN")
	_assert_true(c.has_status(StatusRegistry.BURN), "BURN kept")
	_assert_true(c.has_status(StatusRegistry.FORTIFY), "FORTIFY kept")

	var dots := EffectResolver.cleanse_debuffs(c, "DOT", 0)
	_assert_eq(dots.size(), 1, "Cleanse DOT removes BURN")
	_assert_eq(dots[0], StatusRegistry.BURN, "Removed BURN")

	var buffs := EffectResolver.dispel_buffs(c, "", 0)
	_assert_eq(buffs.size(), 2, "Dispel removes FORTIFY and REGEN")
	_assert_true(c.statuses.is_empty(), "No statuses left")


func _test_replacement_summon_and_on_consume_regression() -> void:
	var cat := CatalogData.new()
	var unit := _make_creature("unit", 40, 10, 2)
	cat.creatures[unit.code] = unit
	var deck: Array[CardDef] = [_make_card("c", "unit"), _make_card("c", "unit"), _make_card("c", "unit"), _make_card("c", "unit"), _make_card("c", "unit")]
	var stage := StageDef.new()
	stage.code = "t"
	var engine := CombatEngine.new(11)
	engine.start_match(stage, deck, deck)
	_assert_true(engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat), "Initial summon succeeds")
	var p0 := engine.state.get_creature_at(GameState.TEAM_PLAYER, 0)

	EffectResolver.apply_status(p0, "root", 1, 0)
	_assert_true(p0.has_status(StatusRegistry.ROOT), "Case-insensitive ROOT lookup works")
	_assert_true(not bool(engine.can_summon_creature(GameState.TEAM_PLAYER, 0, 0)["ok"]), "Replacement summon blocked by ROOT")
	_assert_true(not engine.summon_creature(GameState.TEAM_PLAYER, 0, 0, cat), "Replacement summon returns false")
	_assert_eq(engine.state.get_creature_at(GameState.TEAM_PLAYER, 0).id, p0.id, "Original creature preserved")

	EffectResolver.apply_status(p0, StatusRegistry.DAMAGE_IMMUNE, 2, 0, 1)
	EffectResolver.tick_statuses(p0)
	_assert_eq(int(p0.get_status_entry(StatusRegistry.DAMAGE_IMMUNE).get("turns", 0)), 2, "DAMAGE_IMMUNE turns do not tick at TURN_START")
