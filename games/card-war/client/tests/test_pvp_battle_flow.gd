extends SceneTree

## Integration test for PvP BattleScene fixes:
## 1. LandSlot.bind_creature() updates existing CreatureNode's creature reference & stats.
## 2. PvP ACTION_RESULT events play through _anim_queue before applying snapshot.
## 3. PvP MATCH_ENDED waits for animation queue before showing _result_overlay.
## 4. In-flight command lock (_pvp_pending_cmd) & turnDeadlineEpochMs countdown.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var session := GameSession.get_or_create()
	var pvp := PvpClient.new()
	pvp.my_team = "HOST"
	root.add_child(pvp)

	session.battle_mode = "PVP"
	session.pvp_my_team = "HOST"
	session.pvp_room_code = "TEST01"
	session.pvp_client = pvp

	session.pvp_initial_match_data = {
		"turnRemainingMs": 35000,
		"snapshot": {
			"viewerTeam": "HOST",
			"activeTeam": "HOST",
			"isMyTurn": true,
			"turnNumber": 1,
			"step": "SUMMON",
			"myHeroHp": 100,
			"myHeroMaxHp": 100,
			"enemyHeroHp": 100,
			"enemyHeroMaxHp": 100,
			"myHand": ["mon_corn_knight", "spl_fireball"],
			"myLands": [
				{
					"id": "H_1",
					"creatureCode": "corn_knight",
					"sourceCardCode": "mon_corn_knight",
					"hp": 35,
					"maxHp": 35,
					"atk": 8,
					"defense": 3,
					"shield": 8,
					"summonedThisTurn": false,
					"hasAttackedThisTurn": false,
					"skillUsedThisTurn": false,
					"skillCooldownLeft": 0,
					"skillUsedInMatch": false,
					"statuses": [],
				},
				null, null, null, null
			],
			"enemyLands": [
				{
					"id": "G_1",
					"creatureCode": "flame_imp",
					"sourceCardCode": "mon_flame_imp",
					"hp": 20,
					"maxHp": 20,
					"atk": 9,
					"defense": 1,
					"shield": 0,
					"summonedThisTurn": false,
					"hasAttackedThisTurn": false,
					"skillUsedThisTurn": false,
					"skillCooldownLeft": 0,
					"skillUsedInMatch": false,
					"statuses": [],
				},
				null, null, null, null
			],
			"cardsPlayedCount": 0,
		},
	}

	var packed: PackedScene = load("res://scenes/battle/battle_scene.tscn")
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame

	var ok := true

	# 1. Verify turnDeadlineEpochMs countdown is shown in _turn_label
	if scene._turn_label.text.find("LƯỢT 1 •") < 0:
		printerr("[LỖI] _turn_label chưa hiển thị đồng hồ đếm ngược: %s" % scene._turn_label.text)
		ok = false

	# 2. Verify LandSlot.bind_creature rebinds new CreatureInstance on same id
	var updated_snap: Dictionary = session.pvp_initial_match_data["snapshot"].duplicate(true)
	updated_snap["myLands"][0]["hp"] = 17
	updated_snap["myLands"][0]["shield"] = 0
	scene._pvp_presenter.apply_snapshot(updated_snap)
	var p_node: CreatureNode = scene._player_land_slots[0].creature_node
	if p_node == null or p_node.creature == null or p_node.creature.hp != 17 or p_node.creature.shield != 0:
		printerr("[LỖI] LandSlot.bind_creature không cập nhật CreatureInstance mới cho node!")
		ok = false
	if p_node._hp_label.text.find("17/35") < 0:
		printerr("[LỖI] UI HP label không cập nhật sau snapshot: %s" % p_node._hp_label.text)
		ok = false

	# 3. Verify in-flight lock activates on command, ignores unrelated cmdId error, and unlocks on matching cmdId
	scene._on_attack_pressed("H_1")
	if not scene._pvp_presenter.pending_cmd:
		printerr("[LỖI] pending_cmd không khóa sau khi gửi lệnh PvP!")
		ok = false
	pvp.ws_error_detail.emit("ACTION_REJECTED", "Other cmd", "other_cmd_999")
	if not scene._pvp_presenter.pending_cmd:
		printerr("[LỖI] pending_cmd bị mở khóa nhầm bởi ERROR khác cmdId!")
		ok = false
	pvp.ws_error_detail.emit("ACTION_REJECTED", "Matching cmd", pvp.last_sent_cmd_id)
	if scene._pvp_presenter.pending_cmd:
		printerr("[LỖI] pending_cmd không mở khóa khi nhận ws_error_detail đúng cmdId!")
		ok = false

	# 3b. Verify STATE_SNAPSHOT resets last_server_seq after server recovery
	pvp.last_server_seq = 12
	pvp._dispatch_packet({"type": "STATE_SNAPSHOT", "seq": 1, "snapshot": updated_snap})
	if pvp.last_server_seq != 1:
		printerr("[LỖI] STATE_SNAPSHOT không đặt lại last_server_seq!")
		ok = false

	# 4. Verify PvP events animate and MATCH_ENDED waits until animation queue drains
	var post_death_snap: Dictionary = updated_snap.duplicate(true)
	post_death_snap["enemyLands"][0] = null
	post_death_snap["enemyHeroHp"] = 0
	pvp.action_result.emit({
		"action": "ATTACK",
		"turnRemainingMs": 35000,
		"events": [
			{"event": "ATTACK_EXECUTED", "attackerId": "H_1", "targetId": "G_1", "targetLand": 0, "hitHero": false},
			{"event": "CREATURE_DAMAGED", "creatureId": "G_1", "hpDamage": 20, "shieldAbsorbed": 0, "hpAfter": 0, "shieldAfter": 0, "sourceType": "ATTACK"},
			{"event": "CREATURE_DIED", "team": "GUEST", "landIndex": 0, "creatureId": "G_1"},
		],
		"snapshot": post_death_snap,
	})
	pvp.match_ended.emit({
		"winnerTeam": "HOST",
		"reason": "COMBAT",
		"reward": {"expGained": 120, "goldGained": 80, "newLevel": 1, "newExp": 120, "newGold": 130},
	})

	if not scene._is_animating:
		printerr("[LỖI] ACTION_RESULT với events không kích hoạt _is_animating!")
		ok = false
	if scene._result_overlay.visible:
		printerr("[LỖI] _result_overlay hiện trước khi animation kết thúc!")
		ok = false

	var wait_sec := 0.0
	while scene._is_animating and wait_sec < 6.0:
		await create_timer(0.1).timeout
		wait_sec += 0.1

	if scene._is_animating:
		printerr("[LỖI] Animation queue bị kẹt!")
		ok = false
	if not scene._result_overlay.visible:
		printerr("[LỖI] _result_overlay chưa hiện sau khi animation kết thúc!")
		ok = false
	if scene._enemy_land_slots[0].creature_node != null:
		printerr("[LỖI] Quái địch chưa bị dọn sau khi animation chết + snapshot kết thúc!")
		ok = false

	print("=== PvP BattleScene Flow Test: %s (%.1fs) ===" % ["ĐẠT" if ok else "THẤT BẠI", wait_sec])
	quit(0 if ok else 1)
