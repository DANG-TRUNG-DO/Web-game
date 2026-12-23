class_name PvpClient
extends Node

## WebSocket client for Server-Authoritative PvP (/ws/pvp).
## Compatible with both Godot Desktop (F5) and Single-Threaded HTML5 Web Export.

signal auth_ok(my_team: String, room_code: String)
signal room_state_updated(room: Dictionary)
signal match_started(data: Dictionary)
signal action_result(data: Dictionary)
signal state_snapshot(data: Dictionary)
signal match_ended(data: Dictionary)
signal player_disconnected(team: String, grace_seconds: int)
signal player_reconnected(team: String)
signal ws_error(code: String, message: String)
signal ws_error_detail(code: String, message: String, cmd_id: String)
signal seq_gap_detected(expected_seq: int, actual_seq: int)
signal connection_closed()
signal reconnecting(attempt: int, delay_sec: float)
signal reconnected()

const PING_INTERVAL_SEC := 15.0
const PONG_TIMEOUT_SEC := 35.0
const MAX_RECONNECT_ATTEMPTS := 10
const RECONNECT_BASE_DELAY_SEC := 1.0
const RECONNECT_MAX_DELAY_SEC := 12.0

var _ws: WebSocketPeer = WebSocketPeer.new()
var _base_url: String = ""
var _token: String = ""
var _room_code: String = ""
var _connected: bool = false
var _auth_sent: bool = false
var _ping_timer: float = 0.0
var _last_pong_msec: int = 0
var _auto_reconnect: bool = false
var _reconnect_attempt: int = 0
var _reconnect_wait: float = 0.0
var _dispatch_paused: bool = false
var _buffered_messages: Array[Dictionary] = []
var _cmd_seq: int = 0
var _last_combat_payload: Dictionary = {}
var last_sent_cmd_id: String = ""
var token_refresh_callback: Callable
var last_server_seq: int = 0
var my_team: String = ""


func connect_to_room(base_url: String, access_token: String, room_code: String) -> Error:
	close_connection()
	_base_url = base_url.trim_suffix("/")
	_token = access_token
	_room_code = room_code.strip_edges().to_upper()
	_auth_sent = false
	_connected = false
	_ping_timer = 0.0
	_auto_reconnect = true
	_reconnect_attempt = 0
	_reconnect_wait = 0.0
	_buffered_messages.clear()

	var ws_url := _build_ws_url(_base_url, _room_code)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(ws_url)
	if err != OK:
		ws_error.emit("WS_CONNECT_FAILED", "Không thể kết nối WebSocket tới %s" % ws_url)
	return err


func close_connection() -> void:
	_auto_reconnect = false
	_reconnect_attempt = 0
	_reconnect_wait = 0.0
	_buffered_messages.clear()
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_connected = false
	_auth_sent = false


func pause_dispatch() -> void:
	_dispatch_paused = true


func resume_dispatch() -> void:
	_dispatch_paused = false
	while not _dispatch_paused and not _buffered_messages.is_empty():
		var msg: Dictionary = _buffered_messages.pop_front()
		_dispatch_packet(msg)


func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _auth_sent:
			_auth_sent = true
			_connected = true
			_last_pong_msec = Time.get_ticks_msec()
			if _reconnect_attempt > 0 and token_refresh_callback.is_valid():
				var refreshed := str(token_refresh_callback.call())
				if not refreshed.is_empty():
					_token = refreshed
			_send_dict({
				"type": "AUTH",
				"token": _token,
				"roomCode": _room_code,
			})

		while _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			_handle_packet(raw)

		_ping_timer += delta
		if _ping_timer >= PING_INTERVAL_SEC:
			_ping_timer = 0.0
			_send_dict({"type": "PING"})

		if _last_pong_msec > 0 and (Time.get_ticks_msec() - _last_pong_msec) > int(PONG_TIMEOUT_SEC * 1000.0):
			_last_pong_msec = 0
			_ws.close()

	elif state == WebSocketPeer.STATE_CLOSED:
		if _connected:
			_connected = false
			connection_closed.emit()
		if _auto_reconnect and not _base_url.is_empty() and not _room_code.is_empty():
			_handle_reconnect_tick(delta)


func _handle_reconnect_tick(delta: float) -> void:
	if _reconnect_wait > 0.0:
		_reconnect_wait -= delta
		if _reconnect_wait > 0.0:
			return
	if _reconnect_attempt >= MAX_RECONNECT_ATTEMPTS:
		_auto_reconnect = false
		ws_error.emit("RECONNECT_EXHAUSTED", "Mất kết nối máy chủ PvP (đã thử kết nối lại %d lần)." % MAX_RECONNECT_ATTEMPTS)
		return
	_reconnect_attempt += 1
	var exp_delay := minf(RECONNECT_MAX_DELAY_SEC, RECONNECT_BASE_DELAY_SEC * pow(1.6, float(_reconnect_attempt - 1)))
	var delay := exp_delay + randf_range(0.0, 0.8)
	reconnecting.emit(_reconnect_attempt, delay)
	_auth_sent = false
	_ping_timer = 0.0
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(_build_ws_url(_base_url, _room_code))
	if err != OK:
		_reconnect_wait = delay
	else:
		_reconnect_wait = delay


func _handle_packet(raw: String) -> void:
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	if _dispatch_paused:
		var t := str(data.get("type", ""))
		if t != "PONG":
			_buffered_messages.append(data)
		return
	_dispatch_packet(data)


func _dispatch_packet(data: Dictionary) -> void:
	var msg_type := str(data.get("type", ""))
	if data.has("seq"):
		var s := int(data.get("seq", 0))
		if msg_type == "STATE_SNAPSHOT" or msg_type == "MATCH_STARTED":
			last_server_seq = s
		elif msg_type == "ACTION_RESULT":
			if s > 0 and s <= last_server_seq:
				return
			if last_server_seq > 0 and s > last_server_seq + 1:
				seq_gap_detected.emit(last_server_seq + 1, s)
				request_snapshot()
			if s > last_server_seq:
				last_server_seq = s
		elif s > last_server_seq:
			last_server_seq = s
	match msg_type:
		"AUTH_OK":
			var was_reconnect := _reconnect_attempt > 0
			_reconnect_attempt = 0
			_reconnect_wait = 0.0
			_last_pong_msec = Time.get_ticks_msec()
			my_team = str(data.get("myTeam", ""))
			auth_ok.emit(my_team, str(data.get("roomCode", "")))
			if was_reconnect:
				reconnected.emit()
		"ROOM_STATE":
			room_state_updated.emit(data.get("room", {}))
		"MATCH_STARTED":
			match_started.emit(data)
		"ACTION_RESULT":
			action_result.emit(data)
		"STATE_SNAPSHOT":
			state_snapshot.emit(data)
		"MATCH_ENDED":
			_auto_reconnect = false
			match_ended.emit(data)
		"PLAYER_DISCONNECTED":
			player_disconnected.emit(str(data.get("team", "")), int(data.get("graceSeconds", 45)))
		"PLAYER_RECONNECTED":
			player_reconnected.emit(str(data.get("team", "")))
		"ERROR":
			var err_code := str(data.get("code", "ERR"))
			var err_msg := str(data.get("message", "Lỗi WebSocket"))
			var err_cmd_id := str(data.get("cmdId", ""))
			ws_error.emit(err_code, err_msg)
			ws_error_detail.emit(err_code, err_msg, err_cmd_id)
		"PONG":
			_last_pong_msec = Time.get_ticks_msec()


func send_select_deck(deck_id: String) -> void:
	_send_dict({"type": "SELECT_DECK", "deckId": deck_id})


func send_set_ready(ready: bool) -> void:
	_send_dict({"type": "SET_READY", "ready": ready})


func _next_cmd_id() -> String:
	_cmd_seq += 1
	return "cmd_%d_%d" % [Time.get_ticks_msec(), _cmd_seq]


func send_summon(
	hand_index: int,
	land_index: int,
	card_instance_id: String = "",
	tribute_land_indices: Array = []
) -> void:
	var payload := {"type": "SUMMON_CREATURE", "cmdId": _next_cmd_id(), "handIndex": hand_index, "landIndex": land_index}
	if not card_instance_id.is_empty():
		payload["cardInstanceId"] = card_instance_id
	if not tribute_land_indices.is_empty():
		var t_list: Array = []
		for idx in tribute_land_indices:
			t_list.append(int(idx))
		payload["tributeLandIndices"] = t_list
	_send_combat_dict(payload)


func send_recall(land_index: int) -> void:
	_send_combat_dict({"type": "RECALL_CREATURE", "cmdId": _next_cmd_id(), "landIndex": land_index})


func send_cast_spell(
	hand_index: int,
	target_id: String = "",
	card_instance_id: String = "",
	target_ids: PackedStringArray = PackedStringArray()
) -> void:
	var primary := target_ids[0] if target_ids.size() > 0 else target_id
	var payload := {"type": "CAST_SPELL", "cmdId": _next_cmd_id(), "handIndex": hand_index, "targetId": primary}
	if not card_instance_id.is_empty():
		payload["cardInstanceId"] = card_instance_id
	if target_ids.size() > 0:
		var id_list: Array = []
		for tid in target_ids:
			if not str(tid).strip_edges().is_empty():
				id_list.append(str(tid).strip_edges())
		if not id_list.is_empty():
			payload["targetIds"] = id_list
	_send_combat_dict(payload)


func send_activate_skill(creature_id: String, target_id: String = "") -> void:
	var payload := {"type": "ACTIVATE_SKILL", "cmdId": _next_cmd_id(), "creatureId": creature_id}
	if not target_id.is_empty():
		payload["targetId"] = target_id
	_send_combat_dict(payload)


func send_attack(creature_id: String) -> void:
	_send_combat_dict({"type": "ATTACK", "cmdId": _next_cmd_id(), "creatureId": creature_id})


func send_attack_all() -> void:
	_send_combat_dict({"type": "ATTACK_ALL", "cmdId": _next_cmd_id()})


func send_end_turn() -> void:
	_send_combat_dict({"type": "END_TURN", "cmdId": _next_cmd_id()})


func retry_last_command() -> bool:
	if _last_combat_payload.is_empty():
		return false
	_send_dict(_last_combat_payload)
	return true


func request_snapshot() -> void:
	_send_dict({"type": "REQUEST_SNAPSHOT"})


func _send_combat_dict(payload: Dictionary) -> void:
	_last_combat_payload = payload
	last_sent_cmd_id = str(payload.get("cmdId", ""))
	_send_dict(payload)


func send_surrender() -> void:
	_send_dict({"type": "SURRENDER"})


func _send_dict(payload: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(payload))


static func _build_ws_url(http_base: String, room_code: String = "") -> String:
	var base := ""
	if http_base.begins_with("https://"):
		base = "wss://" + http_base.substr(8) + "/ws/pvp"
	elif http_base.begins_with("http://"):
		base = "ws://" + http_base.substr(7) + "/ws/pvp"
	else:
		base = "ws://" + http_base + "/ws/pvp"
	if not room_code.is_empty():
		return base + "?room=" + room_code.uri_encode()
	return base
