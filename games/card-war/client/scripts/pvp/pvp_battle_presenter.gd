class_name PvpBattlePresenter
extends RefCounted

## Handles PvP WebSocket lifecycle, snapshot hydration, event-to-animation mapping,
## in-flight command locking/retry, and turn countdown for BattleScene.

const PvpClientScript = preload("res://scripts/platform/pvp_client.gd")

var _scene: Node
var _session: GameSession
var _catalog: CatalogData
var _engine: CombatEngine
var client: PvpClientScript

var pending_cmd: bool = false
var _cmd_sent_msec: int = 0
var _cmd_retried: bool = false
var _turn_deadline_local_msec: int = 0
var _last_timer_sec: int = -1
var _last_attack_land_index: int = 2
var _pending_snapshot: Dictionary = {}
var _pending_match_end: Dictionary = {}
var _hand_instance_ids: Array[String] = []


func _init(scene: Node, session: GameSession, catalog: CatalogData, engine: CombatEngine) -> void:
	_scene = scene
	_session = session
	_catalog = catalog
	_engine = engine


func setup(initial_data: Dictionary) -> void:
	pending_cmd = false
	_cmd_retried = false
	_pending_snapshot = {}
	_pending_match_end = {}
	_last_timer_sec = -1
	update_turn_deadline(initial_data)

	client = _session.pvp_client as PvpClientScript
	client.action_result.connect(_on_action_result)
	client.state_snapshot.connect(_on_state_snapshot)
	client.match_ended.connect(_on_match_ended)
	client.ws_error.connect(_on_ws_error)
	client.player_disconnected.connect(func(_t, grace):
		_scene._set_banner("Đối thủ mất kết nối — chờ %d giây để kết nối lại..." % grace)
	)
	client.player_reconnected.connect(func(_t):
		_scene._set_banner("Đối thủ đã kết nối lại!")
	)
	client.connection_closed.connect(func():
		pending_cmd = false
		_scene._on_pvp_ui_state_changed()
		_scene._set_banner("Mất kết nối máy chủ PvP — đang tự động kết nối lại...")
	)
	client.reconnecting.connect(func(attempt: int, delay_sec: float):
		_scene._set_banner("Đang kết nối lại PvP (lần %d, sau %.0fs)..." % [attempt, delay_sec])
	)
	client.reconnected.connect(func():
		pending_cmd = false
		_scene._on_pvp_ui_state_changed()
		_scene._set_banner("Đã kết nối lại phòng đấu!")
	)

	apply_snapshot(initial_data.get("snapshot", {}))
	client.resume_dispatch()


func cleanup() -> void:
	if client != null and is_instance_valid(client):
		client.close_connection()
		client.queue_free()
	client = null
	if _session != null:
		_session.pvp_client = null
		_session.battle_mode = "PVE"


func send_command(send_fn: Callable) -> void:
	pending_cmd = true
	_cmd_retried = false
	_cmd_sent_msec = Time.get_ticks_msec()
	send_fn.call()


func hand_instance_id(hand_index: int) -> String:
	if hand_index >= 0 and hand_index < _hand_instance_ids.size():
		return _hand_instance_ids[hand_index]
	return ""


func tick() -> void:
	if pending_cmd:
		var elapsed := Time.get_ticks_msec() - _cmd_sent_msec
		if not _cmd_retried and elapsed > 5000:
			_cmd_retried = true
			if client != null:
				client.retry_last_command()
		elif elapsed > 10000:
			pending_cmd = false
			_cmd_retried = false
			if client != null:
				client.request_snapshot()
			_scene._on_pvp_ui_state_changed()
	if _turn_deadline_local_msec > 0 and _engine != null and _engine.state != null and not _engine.turn_manager.is_game_over():
		var rem_sec := get_remaining_seconds()
		if rem_sec != _last_timer_sec:
			_last_timer_sec = rem_sec
			_scene._set_turn_text("LƯỢT %d • %ds" % [_engine.state.turn_number, rem_sec])


func get_remaining_seconds() -> int:
	if _turn_deadline_local_msec <= 0:
		return -1
	return maxi(0, int(ceil(float(_turn_deadline_local_msec - Time.get_ticks_msec()) / 1000.0)))


func update_turn_deadline(data: Dictionary) -> void:
	if data.has("turnRemainingMs"):
		_turn_deadline_local_msec = Time.get_ticks_msec() + maxi(0, int(data.get("turnRemainingMs", 0)))
		_last_timer_sec = -1
	elif data.has("turnDeadlineEpochMs"):
		var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
		var rem := maxi(0, int(data.get("turnDeadlineEpochMs", 0)) - now_ms)
		_turn_deadline_local_msec = Time.get_ticks_msec() + rem
		_last_timer_sec = -1


func flush_pending_after_anim() -> bool:
	var applied := false
	if not _pending_snapshot.is_empty():
		var snap := _pending_snapshot
		_pending_snapshot = {}
		apply_snapshot(snap)
		applied = true
	if not _pending_match_end.is_empty():
		var end_data := _pending_match_end
		_pending_match_end = {}
		_scene._show_pvp_result_overlay(end_data)
	return applied


func _on_action_result(data: Dictionary) -> void:
	pending_cmd = false
	_cmd_retried = false
	update_turn_deadline(data)

	var events: Array = data.get("events", [])
	var snap: Dictionary = data.get("snapshot", {})
	if events.is_empty():
		if _scene.is_animating():
			_pending_snapshot = snap
		else:
			apply_snapshot(snap)
		return

	_pending_snapshot = snap
	enqueue_events(events)
	if not _scene.is_animating() and not _pending_snapshot.is_empty():
		var s := _pending_snapshot
		_pending_snapshot = {}
		apply_snapshot(s)


func _on_state_snapshot(data: Dictionary) -> void:
	pending_cmd = false
	_cmd_retried = false
	update_turn_deadline(data)
	var snap: Dictionary = data.get("snapshot", {})
	if _scene.is_animating():
		_pending_snapshot = snap
	else:
		apply_snapshot(snap)


func _on_ws_error(_code: String, msg: String) -> void:
	pending_cmd = false
	_scene._on_pvp_ui_state_changed()
	_scene._set_banner(msg)


func _on_match_ended(data: Dictionary) -> void:
	pending_cmd = false
	if _scene.is_animating() or _scene.has_queued_anims():
		_pending_match_end = data
		return
	_scene._show_pvp_result_overlay(data)


func apply_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var st := _engine.state
	st.turn_number = int(snap.get("turnNumber", 1))
	var is_my_turn := bool(snap.get("isMyTurn", false))
	st.active_team = GameState.TEAM_PLAYER if is_my_turn else GameState.TEAM_ENEMY
	st.player_hero_hp = int(snap.get("myHeroHp", 100))
	st.player_hero_max_hp = int(snap.get("myHeroMaxHp", 100))
	st.enemy_hero_hp = int(snap.get("enemyHeroHp", 100))
	st.enemy_hero_max_hp = int(snap.get("enemyHeroMaxHp", 100))
	st.cards_played_count = int(snap.get("cardsPlayedCount", 0))

	var step_str := str(snap.get("step", "SUMMON"))
	if not is_my_turn:
		_engine.turn_manager.current_step = TurnManager.Step.AI_TURN
	elif step_str == "SPELL":
		_engine.turn_manager.current_step = TurnManager.Step.SPELL
	elif step_str == "SKILL":
		_engine.turn_manager.current_step = TurnManager.Step.SKILL
	elif step_str == "ATTACK":
		_engine.turn_manager.current_step = TurnManager.Step.ATTACK
	elif step_str == "GAME_OVER":
		_engine.turn_manager.current_step = TurnManager.Step.GAME_OVER
	else:
		_engine.turn_manager.current_step = TurnManager.Step.SUMMON

	st.player_deck.hand.clear()
	_hand_instance_ids.clear()
	var hand_entries: Array = snap.get("myHandEntries", [])
	if not hand_entries.is_empty():
		for entry in hand_entries:
			if entry is Dictionary:
				var card := _catalog.get_card(str(entry.get("cardCode", "")))
				if card != null:
					st.player_deck.hand.append(card)
					_hand_instance_ids.append(str(entry.get("instanceId", "")))
	else:
		for code in snap.get("myHand", []):
			var card := _catalog.get_card(str(code))
			if card != null:
				st.player_deck.hand.append(card)
				_hand_instance_ids.append("")

	var my_lands: Array = snap.get("myLands", [])
	var opp_lands: Array = snap.get("enemyLands", [])
	for i in range(GameState.LAND_COUNT):
		st.set_creature_at(GameState.TEAM_PLAYER, i, hydrate_creature(my_lands[i] if i < my_lands.size() else null, GameState.TEAM_PLAYER, i))
		st.set_creature_at(GameState.TEAM_ENEMY, i, hydrate_creature(opp_lands[i] if i < opp_lands.size() else null, GameState.TEAM_ENEMY, i))

	_scene._sync_all_after_snapshot(is_my_turn)


func hydrate_creature(raw: Variant, local_team: String, land_idx: int) -> CreatureInstance:
	if not (raw is Dictionary):
		return null
	var d: Dictionary = raw
	var c_def := _catalog.get_creature(str(d.get("creatureCode", "")))
	if c_def == null:
		return null
	var src_card := _catalog.get_card(str(d.get("sourceCardCode", "")))
	var inst := CreatureInstance.new(str(d.get("id", "")), local_team, land_idx, c_def, src_card)
	inst.max_hp = int(d.get("maxHp", c_def.base_hp))
	inst.hp = int(d.get("hp", c_def.base_hp))
	inst.atk = int(d.get("atk", c_def.base_atk))
	inst.defense = int(d.get("defense", c_def.base_def))
	inst.shield = int(d.get("shield", 0))
	inst.summoned_this_turn = bool(d.get("summonedThisTurn", false))
	inst.has_attacked_this_turn = bool(d.get("hasAttackedThisTurn", false))
	inst.skill_used_this_turn = bool(d.get("skillUsedThisTurn", false))
	inst.skill_cooldown_left = int(d.get("skillCooldownLeft", 0))
	inst.skill_used_in_match = bool(d.get("skillUsedInMatch", false))
	inst.statuses.clear()
	for s in d.get("statuses", []):
		if s is Dictionary:
			inst.statuses.append(s)
	return inst


func team_to_local(server_team: String) -> String:
	return GameState.TEAM_PLAYER if server_team == _session.pvp_my_team else GameState.TEAM_ENEMY


func enqueue_events(events: Array) -> void:
	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev
		var ev_type := str(ev.get("event", ""))
		match ev_type:
			"CREATURE_SUMMONED":
				_scene._enqueue_anim({
					"type": "pvp_summon",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
					"creature": ev.get("creature", {}),
				})
			"CREATURE_RECALLED":
				_scene._enqueue_anim({
					"type": "pvp_recall",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
				})
			"SPELL_CAST":
				var local_team := team_to_local(str(ev.get("team", "")))
				var who := "Bạn" if local_team == GameState.TEAM_PLAYER else "Đối thủ"
				var card := _catalog.get_card(str(ev.get("cardCode", "")))
				var card_name := card.display_name if card != null else str(ev.get("cardCode", "Phép"))
				_scene._enqueue_anim({"type": "banner", "text": "%s dùng phép: %s!" % [who, card_name]})
			"SKILL_ACTIVATED":
				var local_team := team_to_local(str(ev.get("team", "")))
				var who := "Bạn" if local_team == GameState.TEAM_PLAYER else "Đối thủ"
				var s_name := str(ev.get("skillName", "Kĩ năng"))
				_scene._enqueue_anim({
					"type": "skill_cast",
					"team": local_team,
					"creature_id": str(ev.get("creatureId", "")),
					"skill_name": s_name,
					"banner": "%s kích hoạt kĩ năng đặc biệt: %s!" % [who, s_name],
				})
			"ATTACK_EXECUTED":
				var target_land := int(ev.get("targetLand", 2))
				_last_attack_land_index = target_land
				_scene._enqueue_anim({
					"type": "attack",
					"attacker_id": str(ev.get("attackerId", "")),
					"target_id": str(ev.get("targetId", "")),
					"target_land": target_land,
					"hit_hero": bool(ev.get("hitHero", false)),
				})
			"CREATURE_DAMAGED":
				var dmg_ev := {
					"type": "hit",
					"creature_id": str(ev.get("creatureId", "")),
					"hp_dmg": int(ev.get("hpDamage", 0)),
					"shield_abs": int(ev.get("shieldAbsorbed", 0)),
					"source_type": str(ev.get("sourceType", "ATTACK")),
				}
				if ev.has("hpAfter"):
					dmg_ev["hp_after"] = int(ev["hpAfter"])
				if ev.has("shieldAfter"):
					dmg_ev["shield_after"] = int(ev["shieldAfter"])
				_scene._enqueue_anim(dmg_ev)
			"HERO_DAMAGED":
				_scene._enqueue_anim({
					"type": "hero_hit",
					"team": team_to_local(str(ev.get("team", ""))),
					"damage": int(ev.get("damage", 0)),
					"land_index": _last_attack_land_index,
				})
			"CREATURE_HEALED":
				_scene._enqueue_anim({"type": "heal", "creature_id": str(ev.get("creatureId", "")), "amount": int(ev.get("amount", 0))})
			"CREATURE_SHIELDED":
				_scene._enqueue_anim({"type": "shield", "creature_id": str(ev.get("creatureId", "")), "amount": int(ev.get("amount", 0))})
			"CREATURE_BUFFED":
				_scene._enqueue_anim({
					"type": "buff",
					"creature_id": str(ev.get("creatureId", "")),
					"stat_name": str(ev.get("stat", "ATK")),
					"amount": int(ev.get("amount", 0)),
				})
			"CREATURE_STATUS_APPLIED":
				_scene._enqueue_anim({
					"type": "status",
					"creature_id": str(ev.get("creatureId", "")),
					"status_type": str(ev.get("statusType", "")),
				})
			"CREATURE_IMMUNE":
				_scene._enqueue_anim({"type": "immune", "creature_id": str(ev.get("creatureId", ""))})
			"CREATURE_DIED":
				_scene._enqueue_anim({"type": "death", "creature_id": str(ev.get("creatureId", ""))})
			"TURN_CHANGED":
				var local_team := team_to_local(str(ev.get("activeTeam", "")))
				var turn_num := int(ev.get("turnNumber", 1))
				var msg := "LƯỢT CỦA BẠN (Lượt %d) — Tự động rút 1 lá!" % turn_num if local_team == GameState.TEAM_PLAYER else "LƯỢT ĐỐI THỦ (Lượt %d)" % turn_num
				_scene._enqueue_anim({"type": "banner", "text": msg})
