class_name PvpBattlePresenter
extends RefCounted

## Handles PvP WebSocket lifecycle, snapshot hydration, event-to-animation mapping,
## in-flight command locking/retry, stateHash verification, and turn countdown.
## Communicates with BattleScene exclusively via signals (no private scene calls).

const PvpClientScript = preload("res://scripts/platform/pvp_client.gd")

signal banner_changed(text: String)
signal turn_text_changed(text: String)
signal ui_state_changed()
signal snapshot_applied(is_my_turn: bool)
signal anim_enqueued(ev: Dictionary)
signal match_result_ready(data: Dictionary)

var _session: GameSession
var _catalog: CatalogData
var _engine: CombatEngine
var _is_animating_fn: Callable
var _has_queued_anims_fn: Callable
var client: PvpClientScript

var pending_cmd: bool = false
var _pending_cmd_id: String = ""
var _cmd_sent_msec: int = 0
var _cmd_retried: bool = false
var _turn_deadline_local_msec: int = 0
var _last_timer_sec: int = -1
var _last_attack_land_index: int = 2
var _enemy_hand_count: int = 0
const MAX_SNAPSHOT_RETRIES := 2
const SNAPSHOT_RETRY_COOLDOWN_MS := 2500

var _pending_snapshot: Dictionary = {}
var _pending_match_end: Dictionary = {}
var _hand_instance_ids: Array[String] = []
var enemy_hand_revealed: Array[String] = []
var _snapshot_retry_count: int = 0
var _last_snapshot_req_msec: int = 0
var _missing_catalog_detected: bool = false
var _catalog_refresh_attempted: bool = false
var _token_refresh_in_flight: bool = false


func _init(
	session: GameSession,
	catalog: CatalogData,
	engine: CombatEngine,
	is_animating_fn: Callable,
	has_queued_anims_fn: Callable
) -> void:
	_session = session
	_catalog = catalog
	_engine = engine
	_is_animating_fn = is_animating_fn
	_has_queued_anims_fn = has_queued_anims_fn


func setup(initial_data: Dictionary) -> void:
	pending_cmd = false
	_pending_cmd_id = ""
	_cmd_retried = false
	_pending_snapshot = {}
	_pending_match_end = {}
	_last_timer_sec = -1
	update_turn_deadline(initial_data)

	client = _session.pvp_client as PvpClientScript
	client.token_refresh_callback = func() -> String:
		if _session != null and _session.needs_token_refresh():
			_refresh_session_token_async()
		return _session.access_token if _session != null else ""
	client.action_result.connect(_on_action_result)
	client.state_snapshot.connect(_on_state_snapshot)
	client.match_ended.connect(_on_match_ended)
	client.ws_error.connect(_on_ws_error)
	client.ws_error_detail.connect(_on_ws_error_detail)
	client.player_disconnected.connect(func(_t, grace):
		banner_changed.emit("Đối thủ mất kết nối — chờ %d giây để kết nối lại..." % grace)
	)
	client.player_reconnected.connect(func(_t):
		banner_changed.emit("Đối thủ đã kết nối lại!")
	)
	client.connection_closed.connect(func():
		pending_cmd = false
		_pending_cmd_id = ""
		ui_state_changed.emit()
		banner_changed.emit("Mất kết nối máy chủ PvP — đang tự động kết nối lại...")
	)
	client.reconnecting.connect(func(attempt: int, delay_sec: float):
		banner_changed.emit("Đang kết nối lại PvP (lần %d, sau %.1fs)..." % [attempt, delay_sec])
	)
	client.reconnected.connect(func():
		pending_cmd = false
		_pending_cmd_id = ""
		ui_state_changed.emit()
		banner_changed.emit("Đã kết nối lại phòng đấu!")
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
	_pending_cmd_id = client.last_sent_cmd_id if client != null else ""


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
			_pending_cmd_id = ""
			_cmd_retried = false
			if client != null:
				client.request_snapshot()
			ui_state_changed.emit()
	if _turn_deadline_local_msec > 0 and _engine != null and _engine.state != null and not _engine.turn_manager.is_game_over():
		var rem_sec := get_remaining_seconds()
		if rem_sec != _last_timer_sec:
			_last_timer_sec = rem_sec
			turn_text_changed.emit("LƯỢT %d • %ds" % [_engine.state.turn_number, rem_sec])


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
		match_result_ready.emit(end_data)
	return applied


func _on_action_result(data: Dictionary) -> void:
	var ack_cmd_id := str(data.get("cmdId", ""))
	if _pending_cmd_id.is_empty() or ack_cmd_id.is_empty() or ack_cmd_id == _pending_cmd_id:
		pending_cmd = false
		_pending_cmd_id = ""
		_cmd_retried = false
	update_turn_deadline(data)

	var events: Array = data.get("events", [])
	var snap: Dictionary = data.get("snapshot", {})
	if events.is_empty():
		if _is_scene_animating():
			_pending_snapshot = snap
		else:
			apply_snapshot(snap)
		return

	_pending_snapshot = snap
	enqueue_events(events)
	if not _is_scene_animating() and not _pending_snapshot.is_empty():
		var s := _pending_snapshot
		_pending_snapshot = {}
		apply_snapshot(s)


func _on_state_snapshot(data: Dictionary) -> void:
	pending_cmd = false
	_pending_cmd_id = ""
	_cmd_retried = false
	update_turn_deadline(data)
	var snap: Dictionary = data.get("snapshot", {})
	if _is_scene_animating():
		_pending_snapshot = snap
	else:
		apply_snapshot(snap)


func _on_ws_error(_code: String, msg: String) -> void:
	# Fallback for callers emitting legacy ws_error directly (e.g. unit tests)
	if _pending_cmd_id.is_empty():
		pending_cmd = false
		ui_state_changed.emit()
	banner_changed.emit(msg)


func _on_ws_error_detail(_code: String, msg: String, cmd_id: String) -> void:
	if cmd_id.is_empty() or cmd_id == _pending_cmd_id:
		pending_cmd = false
		_pending_cmd_id = ""
		_cmd_retried = false
		ui_state_changed.emit()
	banner_changed.emit(msg)


func _on_match_ended(data: Dictionary) -> void:
	pending_cmd = false
	_pending_cmd_id = ""
	if _is_scene_animating() or _has_scene_queued_anims():
		_pending_match_end = data
		return
	match_result_ready.emit(data)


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
	_enemy_hand_count = int(snap.get("enemyHandCount", 0))

	var step_str := str(snap.get("step", "SUMMON"))
	if not is_my_turn:
		_engine.turn_manager.current_step = TurnManager.Step.AI_TURN
	elif step_str == "SPELL":
		_engine.turn_manager.current_step = TurnManager.Step.SPELL
	elif step_str == "SKILL":
		_engine.turn_manager.current_step = TurnManager.Step.SKILL
	elif step_str == "ATTACK":
		_engine.turn_manager.current_step = TurnManager.Step.ATTACK
	elif step_str == "AWAITING_CHOICE":
		_engine.turn_manager.current_step = TurnManager.Step.AWAITING_CHOICE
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
	var raw_my_ls: Variant = snap.get("myLandStates", [])
	var raw_opp_ls: Variant = snap.get("enemyLandStates", [])
	var my_ls_arr: Array = raw_my_ls as Array if raw_my_ls is Array else []
	var opp_ls_arr: Array = raw_opp_ls as Array if raw_opp_ls is Array else []
	for i in range(GameState.LAND_COUNT):
		st.set_creature_at(GameState.TEAM_PLAYER, i, hydrate_creature(my_lands[i] if i < my_lands.size() else null, GameState.TEAM_PLAYER, i))
		st.set_creature_at(GameState.TEAM_ENEMY, i, hydrate_creature(opp_lands[i] if i < opp_lands.size() else null, GameState.TEAM_ENEMY, i))
		var p_ls := st.get_land_state(GameState.TEAM_PLAYER, i)
		if p_ls != null:
			if i < my_ls_arr.size() and my_ls_arr[i] is Dictionary:
				p_ls.hydrate_from_array((my_ls_arr[i] as Dictionary).get("statuses", []))
			else:
				p_ls.clear_all()
		var e_ls := st.get_land_state(GameState.TEAM_ENEMY, i)
		if e_ls != null:
			if i < opp_ls_arr.size() and opp_ls_arr[i] is Dictionary:
				e_ls.hydrate_from_array((opp_ls_arr[i] as Dictionary).get("statuses", []))
			else:
				e_ls.clear_all()

	if st.player_deck != null:
		st.player_deck.hydrate_graveyard(snap.get("myGraveyard", []))
	if st.enemy_deck != null:
		st.enemy_deck.hydrate_graveyard(snap.get("enemyGraveyard", []))

	if snap.has("enemyHandRevealedUntilTurn"):
		st.player_enemy_hand_revealed_until_turn = int(snap.get("enemyHandRevealedUntilTurn", 0))
	else:
		st.player_enemy_hand_revealed_until_turn = 0
	var raw_rev_hand: Variant = snap.get("enemyHandRevealed", [])
	enemy_hand_revealed.clear()
	if raw_rev_hand is Array:
		for rc in raw_rev_hand as Array:
			enemy_hand_revealed.append(str(rc))
	var raw_pc: Variant = snap.get("pendingChoice", {})
	if raw_pc is Dictionary:
		_engine.pending_choice = (raw_pc as Dictionary).duplicate(true)
	else:
		_engine.pending_choice = {}

	var expected_hash := str(snap.get("stateHash", ""))
	if not expected_hash.is_empty() and not _hand_instance_ids.is_empty():
		var local_hash := compute_local_state_hash(str(snap.get("activeTeam", "")), step_str)
		if local_hash == expected_hash:
			_snapshot_retry_count = 0
			_missing_catalog_detected = false
		elif client != null:
			var now_ms := Time.get_ticks_msec()
			if _missing_catalog_detected and not _catalog_refresh_attempted:
				_catalog_refresh_attempted = true
				_reload_catalog_and_resync_async()
			elif _snapshot_retry_count < MAX_SNAPSHOT_RETRIES and (now_ms - _last_snapshot_req_msec) >= SNAPSHOT_RETRY_COOLDOWN_MS:
				_snapshot_retry_count += 1
				_last_snapshot_req_msec = now_ms
				client.request_snapshot()

	snapshot_applied.emit(is_my_turn)


func _reload_catalog_and_resync_async() -> void:
	if client == null or not is_instance_valid(client) or _session == null:
		return
	var api := ApiClient.new(_session.base_url, _session.access_token)
	client.add_child(api)
	var cat_res := await api.fetch_catalog()
	api.queue_free()
	if cat_res["ok"] and cat_res["data"] is Dictionary:
		_catalog.apply_remote_catalog(cat_res["data"])
		_missing_catalog_detected = false
		_snapshot_retry_count = 0
		if client != null and is_instance_valid(client):
			_last_snapshot_req_msec = Time.get_ticks_msec()
			client.request_snapshot()


func _refresh_session_token_async() -> void:
	if _token_refresh_in_flight or client == null or not is_instance_valid(client) or _session == null:
		return
	_token_refresh_in_flight = true
	var api := ApiClient.new(_session.base_url, _session.access_token)
	client.add_child(api)
	var r := await api.refresh_session()
	api.queue_free()
	_token_refresh_in_flight = false
	if r["ok"] and r["data"] is Dictionary:
		_session.apply_refreshed_session(r["data"])


func compute_local_state_hash(server_active_team: String, server_step: String) -> String:
	var st := _engine.state
	var parts := PackedStringArray([
		_session.pvp_my_team,
		str(st.turn_number),
		server_active_team,
		server_step,
		str(st.player_hero_hp),
		str(st.enemy_hero_hp),
		str(st.cards_played_count),
	])
	for i in range(GameState.LAND_COUNT):
		var c := st.get_creature_at(GameState.TEAM_PLAYER, i)
		parts.append("_" if c == null else "%s:%d:%d:%d:%d" % [c.id, c.hp, c.shield, c.get_effective_atk(), c.get_effective_defense()])
	for i in range(GameState.LAND_COUNT):
		var c := st.get_creature_at(GameState.TEAM_ENEMY, i)
		parts.append("_" if c == null else "%s:%d:%d:%d:%d" % [c.id, c.hp, c.shield, c.get_effective_atk(), c.get_effective_defense()])
	for i in range(GameState.LAND_COUNT):
		var ls_p := st.get_land_state(GameState.TEAM_PLAYER, i)
		parts.append("_" if ls_p == null else ls_p.to_hash_token())
	for i in range(GameState.LAND_COUNT):
		var ls_e := st.get_land_state(GameState.TEAM_ENEMY, i)
		parts.append("_" if ls_e == null else ls_e.to_hash_token())
	parts.append(",".join(st.player_deck.get_graveyard_ids()) if st.player_deck != null else "")
	parts.append(",".join(st.enemy_deck.get_graveyard_ids()) if st.enemy_deck != null else "")
	parts.append(",".join(PackedStringArray(_hand_instance_ids)))
	parts.append(str(_enemy_hand_count))
	var canonical := "|".join(parts)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	var digest := ctx.finish()
	return digest.slice(0, 8).hex_encode()


func hydrate_creature(raw: Variant, local_team: String, land_idx: int) -> CreatureInstance:
	if not (raw is Dictionary):
		return null
	var d: Dictionary = raw
	var c_def := _catalog.get_creature(str(d.get("creatureCode", "")))
	if c_def == null:
		_missing_catalog_detected = true
		return null
	var src_card := _catalog.get_card(str(d.get("sourceCardCode", "")))
	var inst := CreatureInstance.new(str(d.get("id", "")), local_team, land_idx, c_def, src_card)
	inst.max_hp = int(d.get("maxHp", c_def.base_hp))
	inst.hp = int(d.get("hp", c_def.base_hp))
	inst.atk = int(d.get("atk", c_def.base_atk))
	inst.defense = int(d.get("defense", c_def.base_def))
	inst.temp_atk_bonus_this_turn = int(d.get("tempAtkBonusThisTurn", 0))
	inst.shield = int(d.get("shield", 0))
	inst.summoned_this_turn = bool(d.get("summonedThisTurn", false))
	inst.summoned_by_tribute = bool(d.get("summonedByTribute", false))
	inst.has_attacked_this_turn = bool(d.get("hasAttackedThisTurn", false))
	inst.skill_used_this_turn = bool(d.get("skillUsedThisTurn", false))
	inst.skill_cooldown_left = int(d.get("skillCooldownLeft", 0))
	inst.skill_used_in_match = bool(d.get("skillUsedInMatch", false))
	inst.statuses.clear()
	var raw_statuses: Variant = d.get("statuses", [])
	if raw_statuses is Array:
		for s in raw_statuses:
			if s is Dictionary:
				inst.statuses.append(s.duplicate(true))
	inst.stat_modifiers.clear()
	var raw_mods: Variant = d.get("statModifiers", [])
	if raw_mods is Array:
		for m in raw_mods:
			if m is Dictionary:
				var m_stat := str(m.get("stat", "ATK")).to_upper()
				var m_op := str(m.get("op", "ADD")).to_upper()
				var m_val := int(m.get("value", 0))
				var default_timing := StatusRegistry.TICK_TURN_START if (m_stat == "DEF" and m_op == "ADD" and m_val > 0) else StatusRegistry.TICK_TURN_END
				inst.stat_modifiers.append({
					"id": str(m.get("id", "")),
					"stat": m_stat,
					"op": m_op,
					"value": m_val,
					"turns": int(m.get("turns", 0)),
					"tick_timing": str(m.get("tickTiming", m.get("tick_timing", default_timing))).to_upper(),
					"source": str(m.get("source", "")),
				})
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
			"CREATURE_SACRIFICED":
				anim_enqueued.emit({
					"type": "sacrifice",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
					"creature_id": str(ev.get("creatureId", "")),
					"stars": int(ev.get("stars", 1)),
				})
			"CREATURE_SUMMONED":
				anim_enqueued.emit({
					"type": "pvp_summon",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
					"creature": ev.get("creature", {}),
				})
			"CREATURE_RECALLED":
				anim_enqueued.emit({
					"type": "pvp_recall",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
				})
			"SPELL_CAST":
				var local_team := team_to_local(str(ev.get("team", "")))
				var who := "Bạn" if local_team == GameState.TEAM_PLAYER else "Đối thủ"
				var card := _catalog.get_card(str(ev.get("cardCode", "")))
				var card_name := card.display_name if card != null else str(ev.get("cardCode", "Phép"))
				var t_ids: Array = []
				var raw_t_ids: Variant = ev.get("targetIds", [])
				if raw_t_ids is Array:
					t_ids = (raw_t_ids as Array).duplicate()
				anim_enqueued.emit({
					"type": "spell_cutin",
					"team": local_team,
					"card": card,
					"card_name": card_name,
					"text": "%s dùng phép: %s!" % [who, card_name],
					"spell_vfx": SpellSpec.get_vfx_style(card),
					"target_ids": t_ids,
				})
			"SKILL_ACTIVATED":
				var local_team := team_to_local(str(ev.get("team", "")))
				var who := "Bạn" if local_team == GameState.TEAM_PLAYER else "Đối thủ"
				var s_name := str(ev.get("skillName", "Kĩ năng"))
				anim_enqueued.emit({
					"type": "skill_cast",
					"team": local_team,
					"creature_id": str(ev.get("creatureId", "")),
					"skill_name": s_name,
					"banner": "%s kích hoạt kĩ năng đặc biệt: %s!" % [who, s_name],
				})
			"ATTACK_EXECUTED":
				var target_land := int(ev.get("targetLand", 2))
				_last_attack_land_index = target_land
				anim_enqueued.emit({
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
				anim_enqueued.emit(dmg_ev)
			"HERO_DAMAGED":
				var hero_ev := {
					"type": "hero_hit",
					"team": team_to_local(str(ev.get("team", ""))),
					"damage": int(ev.get("damage", 0)),
					"land_index": _last_attack_land_index,
				}
				if ev.has("remainingHp"):
					hero_ev["remaining_hp"] = int(ev["remainingHp"])
				anim_enqueued.emit(hero_ev)
			"HERO_HEALED":
				var hh_ev := {
					"type": "hero_heal",
					"team": team_to_local(str(ev.get("team", ""))),
					"amount": int(ev.get("amount", 0)),
				}
				if ev.has("remainingHp"):
					hh_ev["remaining_hp"] = int(ev["remainingHp"])
				anim_enqueued.emit(hh_ev)
			"CREATURE_HEALED":
				anim_enqueued.emit({"type": "heal", "creature_id": str(ev.get("creatureId", "")), "amount": int(ev.get("amount", 0))})
			"CREATURE_SHIELDED":
				anim_enqueued.emit({"type": "shield", "creature_id": str(ev.get("creatureId", "")), "amount": int(ev.get("amount", 0))})
			"CREATURE_BUFFED":
				anim_enqueued.emit({
					"type": "buff",
					"creature_id": str(ev.get("creatureId", "")),
					"stat_name": str(ev.get("stat", "ATK")),
					"amount": int(ev.get("amount", 0)),
				})
			"CREATURE_STATUS_APPLIED":
				anim_enqueued.emit({
					"type": "status",
					"creature_id": str(ev.get("creatureId", "")),
					"status_type": str(ev.get("statusType", "")),
					"turns": int(ev.get("turns", 0)),
					"value": int(ev.get("value", 0)),
				})
			"CREATURE_STATUS_REMOVED":
				var rm_list: Array = []
				var raw_rm: Variant = ev.get("statuses", [])
				if raw_rm is Array:
					rm_list = (raw_rm as Array).duplicate()
				anim_enqueued.emit({
					"type": "status_removed",
					"creature_id": str(ev.get("creatureId", "")),
					"statuses": rm_list,
					"kind": str(ev.get("kind", "CLEANSE")),
				})
			"CREATURE_BOUNCED":
				anim_enqueued.emit({
					"type": "bounce",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
					"creature_id": str(ev.get("creatureId", "")),
					"to_discard": bool(ev.get("toDiscard", false)),
				})
			"CREATURE_COOLDOWN_CHANGED":
				anim_enqueued.emit({
					"type": "cooldown_changed",
					"creature_id": str(ev.get("creatureId", "")),
					"cooldown_left": int(ev.get("cooldownLeft", 0)),
					"delta": int(ev.get("delta", 0)),
				})
			"CREATURE_IMMUNE":
				anim_enqueued.emit({
					"type": "immune",
					"creature_id": str(ev.get("creatureId", "")),
					"status_type": str(ev.get("statusType", "")),
				})
			"LAND_STATUS_CHANGED":
				var raw_l_st: Variant = ev.get("statuses", [])
				var l_st_arr: Array = (raw_l_st as Array).duplicate(true) if raw_l_st is Array else []
				anim_enqueued.emit({
					"type": "land_status_changed",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
					"statuses": l_st_arr,
				})
			"LANDS_SWAPPED":
				anim_enqueued.emit({
					"type": "lands_swapped",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_a": int(ev.get("landA", 0)),
					"land_b": int(ev.get("landB", 0)),
				})
			"CREATURE_REVIVED":
				anim_enqueued.emit({
					"type": "pvp_revive",
					"team": team_to_local(str(ev.get("team", ""))),
					"land_index": int(ev.get("landIndex", 0)),
					"grave_id": str(ev.get("graveId", "")),
					"creature": ev.get("creature", {}),
				})
			"REACTION_TRIGGERED":
				anim_enqueued.emit({
					"type": "reaction_triggered",
					"creature_id": str(ev.get("creatureId", "")),
					"reaction_id": str(ev.get("reactionId", "")),
					"label_vi": str(ev.get("labelVi", "Phản ứng")),
					"bonus_damage": int(ev.get("bonusDamage", 0)),
				})
			"PRIVATE_REVEAL":
				var rv_cards: Array = []
				var raw_rv: Variant = ev.get("cards", [])
				if raw_rv is Array:
					rv_cards = (raw_rv as Array).duplicate()
				anim_enqueued.emit({
					"type": "private_reveal",
					"viewer_team": team_to_local(str(ev.get("viewerTeam", ""))),
					"cards": rv_cards,
					"until_turn": int(ev.get("untilTurn", 0)),
				})
			"CHOICE_REQUIRED":
				var ch_opts: Array = []
				var raw_opts: Variant = ev.get("options", [])
				if raw_opts is Array:
					ch_opts = (raw_opts as Array).duplicate(true)
				anim_enqueued.emit({
					"type": "choice_required",
					"viewer_team": team_to_local(str(ev.get("viewerTeam", ""))),
					"choice_id": str(ev.get("choiceId", "")),
					"kind": str(ev.get("kind", "")),
					"options": ch_opts,
				})
			"CHOICE_RESOLVED":
				anim_enqueued.emit({
					"type": "choice_resolved",
					"team": team_to_local(str(ev.get("team", ""))),
					"choice_id": str(ev.get("choiceId", "")),
					"kind": str(ev.get("kind", "")),
					"option_id": str(ev.get("optionId", "")),
				})
			"CREATURE_DIED":
				anim_enqueued.emit({"type": "death", "creature_id": str(ev.get("creatureId", ""))})
			"TURN_CHANGED":
				var local_team := team_to_local(str(ev.get("activeTeam", "")))
				var turn_num := int(ev.get("turnNumber", 1))
				var msg := "LƯỢT CỦA BẠN (Lượt %d) — Tự động rút 1 lá!" % turn_num if local_team == GameState.TEAM_PLAYER else "LƯỢT ĐỐI THỦ (Lượt %d)" % turn_num
				anim_enqueued.emit({"type": "banner", "text": msg})


func _is_scene_animating() -> bool:
	return _is_animating_fn.is_valid() and bool(_is_animating_fn.call())


func _has_scene_queued_anims() -> bool:
	return _has_queued_anims_fn.is_valid() and bool(_has_queued_anims_fn.call())
