class_name ApiClient
extends Node

## Async HTTPRequest wrapper for Card War Backend (Java 21 Spring Boot, port 8081).
## Automatically attaches Bearer Game-Scoped JWT when present.

const DEFAULT_BASE_URL := "http://localhost:8081"

var base_url: String = DEFAULT_BASE_URL
var access_token: String = ""
var request_timeout: float = 4.0


func _init(p_base_url: String = DEFAULT_BASE_URL, p_token: String = "") -> void:
	base_url = p_base_url.trim_suffix("/")
	access_token = p_token


func dev_login(player_id: String, display_name: String, roles: Array = []) -> Dictionary:
	var body := {
		"playerId": player_id,
		"displayName": display_name,
	}
	if not roles.is_empty():
		body["roles"] = roles
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/sessions/dev-login", body)


func exchange_ticket(ticket: String, launch_id: String) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/sessions/exchange", {
		"ticket": ticket,
		"launchId": launch_id,
	})


func fetch_catalog() -> Dictionary:
	return await _request_json(HTTPClient.METHOD_GET, "/api/v1/catalog")


func create_admin_card(payload: Dictionary) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/admin/cards", payload)


func update_admin_card(card_code: String, payload: Dictionary) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_PUT,
		"/api/v1/admin/cards/%s" % card_code.uri_encode(),
		payload
	)


func create_admin_map(payload: Dictionary) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/admin/maps", payload)


func update_admin_map(map_code: String, payload: Dictionary) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_PUT,
		"/api/v1/admin/maps/%s" % map_code.uri_encode(),
		payload
	)


func delete_admin_map(map_code: String) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_DELETE,
		"/api/v1/admin/maps/%s" % map_code.uri_encode()
	)


func fetch_player_state() -> Dictionary:
	return await _request_json(HTTPClient.METHOD_GET, "/api/v1/player/state")


func update_deck(
	deck_id: String,
	deck_name: String,
	creature_codes: Array,
	card_codes: Array,
	version: int
) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_PUT, "/api/v1/player/decks/%s" % deck_id, {
		"name": deck_name,
		"creatureCodes": creature_codes,
		"cardCodes": card_codes,
		"version": version,
	})


func complete_match(
	idempotency_key: String,
	stage_code: String,
	deck_id: String,
	result: String,
	duration_seconds: int
) -> Dictionary:
	var extra_headers := PackedStringArray(["Idempotency-Key: " + idempotency_key])
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/api/v1/matches/complete",
		{
			"stageCode": stage_code,
			"deckId": deck_id,
			"result": result,
			"durationSeconds": maxi(1, duration_seconds),
		},
		extra_headers
	)


func fetch_match_history(cursor: String = "", limit: int = 20) -> Dictionary:
	var path := "/api/v1/player/matches?limit=%d" % limit
	if not cursor.is_empty():
		path += "&cursor=" + cursor.uri_encode()
	return await _request_json(HTTPClient.METHOD_GET, path)


func create_pvp_room(deck_id: String = "") -> Dictionary:
	var body := {}
	if not deck_id.is_empty():
		body["deckId"] = deck_id
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/pvp/rooms", body)


func join_pvp_room(room_code: String, deck_id: String = "") -> Dictionary:
	var body := {"roomCode": room_code.strip_edges().to_upper()}
	if not deck_id.is_empty():
		body["deckId"] = deck_id
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/pvp/rooms/join", body)


func get_pvp_room(room_code: String) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_GET, "/api/v1/pvp/rooms/%s" % room_code.strip_edges().to_upper().uri_encode())


func cancel_pvp_room(room_code: String) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_DELETE, "/api/v1/pvp/rooms/%s" % room_code.strip_edges().to_upper().uri_encode())


func _request_json(
	method: int,
	path: String,
	body_dict: Variant = null,
	extra_headers: PackedStringArray = PackedStringArray()
) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = request_timeout
	add_child(http)

	var headers := PackedStringArray(["Accept: application/json"])
	if not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	for h in extra_headers:
		headers.append(h)

	var payload := ""
	if body_dict != null:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body_dict)

	var url := base_url + path
	var err := http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": null, "error": "Request init failed (%d)" % err}

	var result: Array = await http.request_completed
	http.queue_free()

	var req_result: int = int(result[0])
	var response_code: int = int(result[1])
	var body_bytes: PackedByteArray = result[3]

	if req_result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": null, "error": "Backend unreachable (offline mode)"}

	var text := body_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null

	if response_code >= 200 and response_code < 300:
		return {"ok": true, "status": response_code, "data": parsed, "error": ""}

	var detail := "HTTP %d" % response_code
	if parsed is Dictionary and parsed.has("detail"):
		detail = str(parsed["detail"])
	return {"ok": false, "status": response_code, "data": parsed, "error": detail}
