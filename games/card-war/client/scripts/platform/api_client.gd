class_name ApiClient
extends Node

## Async HTTPRequest wrapper for Card War Backend (Java 21 Spring Boot, port 8081).
## Automatically attaches Bearer Game-Scoped JWT when present.

const DEFAULT_BASE_URL := "http://localhost:8081"
const MEDIA_CACHE_DIR := "user://media_cache"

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


func refresh_session() -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/api/v1/sessions/refresh", {})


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


static func is_remote_media_path(path: String) -> bool:
	return path.begins_with("/api/v1/media/")


static func media_cache_path(media_url: String) -> String:
	var media_id := media_url.get_file().strip_edges()
	if media_id.is_empty():
		return ""
	return "%s/%s.bin" % [MEDIA_CACHE_DIR, media_id]


static func write_media_cache(media_url: String, bytes: PackedByteArray) -> String:
	if bytes.is_empty():
		return ""
	var c_path := media_cache_path(media_url)
	if c_path.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MEDIA_CACHE_DIR))
	var f := FileAccess.open(ProjectSettings.globalize_path(c_path), FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(bytes)
	f.close()
	return c_path


func upload_admin_media(file_name: String, content_type: String, raw_bytes: PackedByteArray) -> Dictionary:
	if raw_bytes.is_empty():
		return {"ok": false, "status": 0, "data": null, "error": "Empty media bytes"}
	var prev_timeout := request_timeout
	request_timeout = maxf(request_timeout, 12.0)
	var res := await _request_json(HTTPClient.METHOD_POST, "/api/v1/admin/media", {
		"fileName": file_name,
		"contentType": content_type,
		"base64Data": Marshalls.raw_to_base64(raw_bytes),
	})
	request_timeout = prev_timeout
	if res.get("ok", false) and res.get("data", null) is Dictionary:
		var url := str(res["data"].get("url", ""))
		if not url.is_empty():
			write_media_cache(url, raw_bytes)
	return res


func download_media_to_cache(media_url: String) -> String:
	if not is_remote_media_path(media_url):
		return ""
	var c_path := media_cache_path(media_url)
	if not c_path.is_empty() and FileAccess.file_exists(ProjectSettings.globalize_path(c_path)):
		return c_path
	var http := HTTPRequest.new()
	http.timeout = maxf(request_timeout, 8.0)
	add_child(http)
	var err := http.request(base_url + media_url, PackedStringArray(), HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return ""
	var result: Array = await http.request_completed
	http.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return ""
	var status := int(result[1])
	var bytes: PackedByteArray = result[3]
	if status >= 200 and status < 300 and not bytes.is_empty():
		return write_media_cache(media_url, bytes)
	return ""


func prefetch_catalog_media(catalog: CatalogData) -> void:
	if catalog == null:
		return
	var urls: Dictionary = {}
	for code in catalog.cards.keys():
		var card: CardDef = catalog.cards[code]
		if card != null and is_remote_media_path(card.artwork_path):
			urls[card.artwork_path] = true
	for code in catalog.creatures.keys():
		var cr: CreatureDef = catalog.creatures[code]
		if cr != null and is_remote_media_path(cr.artwork_path):
			urls[cr.artwork_path] = true
	for media_url in urls.keys():
		await download_media_to_cache(str(media_url))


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


func start_match(stage_code: String, deck_id: String) -> Dictionary:
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/api/v1/matches/start",
		{
			"stageCode": stage_code,
			"deckId": deck_id,
		}
	)


func complete_match(
	idempotency_key: String,
	stage_code: String,
	deck_id: String,
	result: String,
	duration_seconds: int,
	match_session_id: String = ""
) -> Dictionary:
	var extra_headers := PackedStringArray(["Idempotency-Key: " + idempotency_key])
	var body := {
		"stageCode": stage_code,
		"deckId": deck_id,
		"result": result,
		"durationSeconds": maxi(1, duration_seconds),
	}
	if not match_session_id.is_empty():
		body["matchSessionId"] = match_session_id
	return await _request_json(
		HTTPClient.METHOD_POST,
		"/api/v1/matches/complete",
		body,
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
