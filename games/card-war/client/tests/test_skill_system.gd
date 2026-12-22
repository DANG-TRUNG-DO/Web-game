extends SceneTree

## Test toàn diện Hệ thống Kĩ năng Chủ động & Bị động (Active & Passive Skill System v2):
## - Đã bỏ Khiên ảo: BUFF tăng Hồi HP + Max HP + ATK + DEF
## - ON_SUMMON trì hoãn tới khi khóa bước Đặt Quái (chống exploit thu hồi spam)
## - SKILL_LOCK giảm ở CUỐI lượt của đơn vị bị khóa (khóa đúng 1 lượt)
## - Điều kiện linh hoạt HP_BELOW_PCT & usageMode ONCE_PER_MATCH
## - DAMAGE_DEBUFF kèm status BURN/POISON + MANUAL_ENEMY
## - ON_HIT với TARGET_OF_EVENT phản độc kẻ tấn công
## - DAMAGE_IMMUNE (N lần) & SPELL_IMMUNE (N lần)

func _init() -> void:
	call_deferred("_run")


func _make_creature(code: String, hp: int, atk: int, def_val: int, skill_spec: Dictionary = {}, passive_spec: Dictionary = {}) -> CreatureDef:
	var d := CreatureDef.new()
	d.code = code
	d.display_name = code
	d.base_hp = hp
	d.base_atk = atk
	d.base_def = def_val
	d.skill_code = "CUSTOM_SKILL" if not skill_spec.is_empty() else "NONE"
	d.skill_name = "Skill_" + code
	d.skill_condition = "ALWAYS"
	d.skill_spec = skill_spec
	d.passive_code = "CUSTOM_PASSIVE" if not passive_spec.is_empty() else "NONE"
	d.passive_name = "Passive_" + code
	d.passive_spec = passive_spec
	return d


func _make_card(code: String, c_code: String) -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "CREATURE"
	c.creature_code = c_code
	c.effect = {"target": "EMPTY_LAND", "creatureCode": c_code}
	return c


func _make_spell(code: String, power: int, target_mode: String = "SINGLE_ENEMY") -> CardDef:
	var c := CardDef.new()
	c.code = code
	c.display_name = code
	c.card_type = "SPELL"
	c.power = power
	c.effect = {"target": target_mode, "armor_pierce": true}
	return c


func _fail(msg: String) -> void:
	push_error("FAIL: " + msg)
	quit(1)


func _run() -> void:
	var catalog := CatalogData.new()
	var c_nuker := _make_creature("nuker", 40, 10, 2, {
		"usageMode": "COOLDOWN",
		"condition": "NONE",
		"effectType": "DAMAGE_DEBUFF",
		"targetMode": "MANUAL_ENEMY",
		"hpValue": 10,
		"atkValue": 3,
		"defValue": 2,
		"armorPierce": true,
		"cooldown": 1,
		"status": "BURN",
		"statusTurns": 2,
		"statusValue": 4,
	})
	var c_buffer := _make_creature("buffer", 35, 6, 3, {
		"usageMode": "ONCE_PER_MATCH",
		"condition": "HP_BELOW_PCT",
		"conditionValue": 60,
		"effectType": "BUFF",
		"targetMode": "LOWEST_ATK_ALLY",
		"hpValue": 5,
		"maxHpValue": 8,
		"atkValue": 4,
		"defValue": 2,
	}, {
		"trigger": "ON_SUMMON",
		"effectType": "BUFF",
		"targetMode": "LEFT_ALLY",
		"atkValue": 3,
	})
	var c_tank := _make_creature("tank", 40, 5, 2, {
		"usageMode": "COOLDOWN",
		"condition": "NONE",
		"effectType": "DAMAGE_IMMUNE",
		"targetMode": "SELF",
		"charges": 2,
	}, {
		"trigger": "ON_HIT",
		"effectType": "DAMAGE_DEBUFF",
		"targetMode": "TARGET_OF_EVENT",
		"status": "POISON",
		"statusTurns": 2,
		"statusValue": 3,
	})
	var c_mage := _make_creature("mage", 40, 8, 2, {
		"usageMode": "COOLDOWN",
		"condition": "NONE",
		"effectType": "SPELL_IMMUNE",
		"targetMode": "SELF",
		"durationMode": "HITS",
		"charges": 2,
	})
	var c_locker := _make_creature("locker", 40, 8, 2, {
		"usageMode": "COOLDOWN",
		"condition": "NONE",
		"effectType": "SKILL_LOCK",
		"targetMode": "MANUAL_ENEMY",
		"turns": 1,
	})
	for d in [c_nuker, c_buffer, c_tank, c_mage, c_locker]:
		catalog.creatures[d.code] = d

	var p_deck: Array[CardDef] = [
		_make_card("c1", "nuker"),
		_make_card("c2", "buffer"),
		_make_card("c3", "tank"),
		_make_card("c4", "locker"),
		_make_spell("sp_fire", 12, "SINGLE_ENEMY"),
		_make_card("c5", "nuker"),
	]
	var e_deck: Array[CardDef] = [
		_make_card("e1", "mage"),
		_make_card("e2", "tank"),
		_make_card("e3", "nuker"),
		_make_card("e4", "buffer"),
		_make_card("e5", "locker"),
	]

	var stage := StageDef.new()
	stage.code = "test_stage"
	stage.display_name = "Test"
	var engine := CombatEngine.new(42)
	engine.start_match(stage, p_deck, e_deck)

	var p0 := CreatureInstance.new("P_1", GameState.TEAM_PLAYER, 0, c_tank)
	var p1 := CreatureInstance.new("P_2", GameState.TEAM_PLAYER, 1, c_buffer)
	var p2 := CreatureInstance.new("P_3", GameState.TEAM_PLAYER, 2, c_nuker)
	var p3 := CreatureInstance.new("P_4", GameState.TEAM_PLAYER, 3, c_locker)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 0, p0)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 1, p1)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 2, p2)
	engine.state.set_creature_at(GameState.TEAM_PLAYER, 3, p3)

	var e0 := CreatureInstance.new("E_1", GameState.TEAM_ENEMY, 0, c_mage)
	var e1 := CreatureInstance.new("E_2", GameState.TEAM_ENEMY, 1, c_nuker)
	engine.state.set_creature_at(GameState.TEAM_ENEMY, 0, e0)
	engine.state.set_creature_at(GameState.TEAM_ENEMY, 1, e1)

	# 1. ON_SUMMON custom passive is deferred until summon lock (prevents recall spam!)
	engine._apply_passive_on_summon(p1)
	if p0.atk != 5:
		_fail("ON_SUMMON passive fired too early before lock! p0.atk=%d" % p0.atk)
	engine._lock_summoned_creatures(GameState.TEAM_PLAYER)
	if p0.atk != 8:
		_fail("Expected p0.atk=8 after summon lock triggers LEFT_ALLY passive, got %d" % p0.atk)

	# 2. Parameterized condition HP_BELOW_PCT (60%) & BUFF (max_hp + heal + atk + def, zero shield)
	if bool(engine.can_activate_skill(GameState.TEAM_PLAYER, p1.id)["ok"]):
		_fail("Buffer skill should be blocked when HP is 100% (>= 60%)")
	p1.hp = 15 # 15/35 = 42.8% < 60%
	if not engine.activate_skill(GameState.TEAM_PLAYER, p1.id):
		_fail("Buffer skill failed when HP < 60%")
	if p1.max_hp != 43 or p1.hp != 28 or p1.atk != 10 or p1.defense != 5 or p1.shield != 0:
		_fail("BUFF mismatch: hp=%d/%d atk=%d def=%d sh=%d" % [p1.hp, p1.max_hp, p1.atk, p1.defense, p1.shield])
	# ONCE_PER_MATCH prevents second activation even if cooldown = 0
	p1.skill_used_this_turn = false
	p1.hp = 10
	if bool(engine.can_activate_skill(GameState.TEAM_PLAYER, p1.id)["ok"]):
		_fail("ONCE_PER_MATCH should prevent reuse")

	# 3. DAMAGE_DEBUFF with MANUAL_ENEMY + BURN status on e1 (hp 40->30, atk 10->7, def 2->0)
	if not engine.activate_skill(GameState.TEAM_PLAYER, p2.id, e1.id):
		_fail("Nuker manual skill failed")
	if e1.hp != 30 or e1.atk != 7 or e1.defense != 0 or not e1.has_status("BURN"):
		_fail("DAMAGE_DEBUFF+BURN mismatch: hp=%d atk=%d def=%d burn=%s" % [e1.hp, e1.atk, e1.defense, e1.has_status("BURN")])

	# 4. SKILL_LOCK (1 turn) survives Enemy start-of-turn and actually blocks e1 on Enemy turn!
	if not engine.activate_skill(GameState.TEAM_PLAYER, p3.id, e1.id):
		_fail("Locker manual skill failed")
	engine.end_player_turn()
	var lock_chk := engine.can_activate_skill(GameState.TEAM_ENEMY, e1.id)
	if bool(lock_chk["ok"]):
		_fail("SKILL_LOCK (1 turn) expired before Enemy skill phase!")
	# End enemy turn -> SKILL_LOCK ticks 1->0 and is cleared
	engine.end_ai_turn()
	if e1.has_status("SKILL_LOCK"):
		_fail("SKILL_LOCK (1 turn) should expire at end of Enemy turn!")

	# 5. DAMAGE_IMMUNE (2 charges) on p0
	if not engine.activate_skill(GameState.TEAM_PLAYER, p0.id):
		_fail("Tank DAMAGE_IMMUNE skill failed")
	var r1 := EffectResolver.apply_damage(p0, 15, true)
	var r2 := EffectResolver.apply_damage(p0, 15, true)
	var r3 := EffectResolver.apply_damage(p0, 15, true)
	if not bool(r1.get("immune", false)) or not bool(r2.get("immune", false)) or bool(r3.get("immune", false)):
		_fail("Expected 2 immune hits then 3rd hit deals damage")
	if p0.hp != 25:
		_fail("Expected p0.hp=25 after 3rd hit (15 dmg), got %d" % p0.hp)

	# 6. SPELL_IMMUNE (HITS=2) on e0: blocks enemy spell AND enemy damaging skill
	EffectResolver.apply_status(e0, "SPELL_IMMUNE", 0, 0, 2)
	engine.turn_manager.transition_to(TurnManager.Step.SUMMON)
	engine.state.player_deck.hand.clear()
	engine.state.player_deck.hand.append(_make_spell("sp_fire", 12, "SINGLE_ENEMY"))
	if not engine.cast_spell(GameState.TEAM_PLAYER, 0, e0.id):
		_fail("Cast spell failed")
	if e0.hp != 40:
		_fail("SPELL_IMMUNE failed to block enemy spell! hp=%d" % e0.hp)
	p2.skill_used_this_turn = false
	p2.skill_cooldown_left = 0
	if not engine.activate_skill(GameState.TEAM_PLAYER, p2.id, e0.id):
		_fail("Second nuker cast failed")
	if e0.hp != 40:
		_fail("SPELL_IMMUNE failed to block enemy skill! hp=%d" % e0.hp)
	p2.skill_used_this_turn = false
	p2.skill_cooldown_left = 0
	engine.activate_skill(GameState.TEAM_PLAYER, p2.id, e0.id)
	if e0.hp != 30:
		_fail("Expected SPELL_IMMUNE to expire after 2 hits, got hp=%d" % e0.hp)

	# 7. ON_HIT passive with TARGET_OF_EVENT applies POISON to attacker
	var e_att := CreatureInstance.new("E_3", GameState.TEAM_ENEMY, 0, c_nuker)
	engine.state.set_creature_at(GameState.TEAM_ENEMY, 0, e_att)
	engine._trigger_passive_event(p0, "ON_HIT", e_att.id)
	if not e_att.has_status("POISON"):
		_fail("ON_HIT TARGET_OF_EVENT failed to poison attacker!")

	# 8. Legacy TOUGH_HUSK grants +8 MAX_HP (zero shield)
	var knight_def := CatalogData.new().get_creature("corn_knight")
	var k_inst := CreatureInstance.new("P_K", GameState.TEAM_PLAYER, 4, knight_def)
	engine._apply_passive_on_summon(k_inst)
	if k_inst.shield != 0 or k_inst.max_hp != knight_def.base_hp + 8 or k_inst.hp != knight_def.base_hp + 8:
		_fail("TOUGH_HUSK should grant +8 max_hp and 0 shield, got hp=%d/%d sh=%d" % [k_inst.hp, k_inst.max_hp, k_inst.shield])

	print("=== Active & Passive Skill System v2 Test (PvE): ĐẠT ===")
	quit(0)
