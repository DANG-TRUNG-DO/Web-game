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
signal connection_closed()

const PING_INTERVAL_SEC := 15.0

var _ws: WebSocketPeer = WebSocketPeer.new()
var _base_url: String = ""
var _token: String = ""
var _room_code: String = ""
var _connected: bool = false
var _auth_sent: bool = false
var _ping_timer: float = 0.0
var my_team: String = ""


func connect_to_room(base_url: String, access_token: String, room_code: String) -> Error:
	close_connection()
	_base_url = base_url.trim_suffix("/")
	_token = access_token
	_room_code = room_code.strip_edges().to_upper()
	_auth_sent = false
	_connected = false
	_ping_timer = 0.0

	var ws_url := _build_ws_url(_base_url)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(ws_url)
	if err != OK:
		ws_error.emit("WS_CONNECT_FAILED", "Không thể kết nối WebSocket tới %s" % ws_url)
	return err


func close_connection() -> void:
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_connected = false
	_auth_sent = false


func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _auth_sent:
			_auth_sent = true
			_connected = true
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

	elif state == WebSocketPeer.STATE_CLOSED:
		if _connected:
			_connected = false
			connection_closed.emit()


func _handle_packet(raw: String) -> void:
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	var msg_type := str(data.get("type", ""))
	match msg_type:
		"AUTH_OK":
			my_team = str(data.get("myTeam", ""))
			auth_ok.emit(my_team, str(data.get("roomCode", "")))
		"ROOM_STATE":
			room_state_updated.emit(data.get("room", {}))
		"MATCH_STARTED":
			match_started.emit(data)
		"ACTION_RESULT":
			action_result.emit(data)
		"STATE_SNAPSHOT":
			state_snapshot.emit(data)
		"MATCH_ENDED":
			match_ended.emit(data)
		"PLAYER_DISCONNECTED":
			player_disconnected.emit(str(data.get("team", "")), int(data.get("graceSeconds", 45)))
		"PLAYER_RECONNECTED":
			player_reconnected.emit(str(data.get("team", "")))
		"ERROR":
			ws_error.emit(str(data.get("code", "ERR")), str(data.get("message", "Lỗi WebSocket")))
		"PONG":
			pass


func send_select_deck(deck_id: String) -> void:
	_send_dict({"type": "SELECT_DECK", "deckId": deck_id})


func send_set_ready(ready: bool) -> void:
	_send_dict({"type": "SET_READY", "ready": ready})


func send_summon(hand_index: int, land_index: int) -> void:
	_send_dict({"type": "SUMMON_CREATURE", "handIndex": hand_index, "landIndex": land_index})


func send_recall(land_index: int) -> void:
	_send_dict({"type": "RECALL_CREATURE", "landIndex": land_index})


func send_cast_spell(hand_index: int, target_id: String = "") -> void:
	_send_dict({"type": "CAST_SPELL", "handIndex": hand_index, "targetId": target_id})


func send_activate_skill(creature_id: String) -> void:
	_send_dict({"type": "ACTIVATE_SKILL", "creatureId": creature_id})


func send_attack(creature_id: String) -> void:
	_send_dict({"type": "ATTACK", "creatureId": creature_id})


func send_end_turn() -> void:
	_send_dict({"type": "END_TURN"})


func send_surrender() -> void:
	_send_dict({"type": "SURRENDER"})


func _send_dict(payload: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(payload))


static func _build_ws_url(http_base: String) -> String:
	if http_base.begins_with("https://"):
		return "wss://" + http_base.substr(8) + "/ws/pvp"
	if http_base.begins_with("http://"):
		return "ws://" + http_base.substr(7) + "/ws/pvp"
	return "ws://" + http_base + "/ws/pvp"
