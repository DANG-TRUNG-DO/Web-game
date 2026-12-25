class_name GameSession
extends RefCounted

## Shared in-memory session & player state holder stored in Engine metadata
## so Boot, MainMenu, and BattleScene stay cleanly coordinated without autoload coupling.

const META_KEY := "arcadia_game_session"
const LOCAL_CUSTOM_DECK_PATH := "user://custom_deck.json"

var base_url: String = ApiClient.DEFAULT_BASE_URL
var online_mode: bool = false
var access_token: String = ""
var token_expires_at_unix: float = 0.0
var player_id: String = "11111111-2222-3333-4444-555555555555"
var display_name: String = "LocalDevPlayer"
var roles: Array[String] = ["PLAYER"]

var catalog: CatalogData
var level: int = 1
var exp: int = 0
var gold: int = 50

## Owned creatures: Array[String] of creature codes
var owned_creatures: Array[String] = []
## Owned cards: Dictionary card_code -> int quantity
var owned_cards: Dictionary = {}
## Decks: Array[Dictionary] {id, name, creatureCodes, cardCodes, active, version}
var decks: Array[Dictionary] = []

var selected_stage_index: int = 0
var pending_edit_card_code: String = ""

## PvP Online Room state
var pending_room_code: String = ""
var battle_mode: String = "PVE" # "PVE" or "PVP"
var pvp_room_code: String = ""
var pvp_my_team: String = ""
var pvp_initial_match_data: Dictionary = {}
var pvp_client: Node = null


func _init() -> void:
	catalog = CatalogData.new()
	_init_offline_defaults()


func set_token_expiry(expires_in_sec: int) -> void:
	var ttl := maxi(60, expires_in_sec)
	token_expires_at_unix = Time.get_unix_time_from_system() + float(ttl)


func needs_token_refresh(margin_sec: float = 600.0) -> bool:
	if access_token.is_empty():
		return false
	if token_expires_at_unix <= 0.0:
		return false
	return Time.get_unix_time_from_system() >= (token_expires_at_unix - margin_sec)


func apply_refreshed_session(data: Dictionary) -> void:
	var new_token := str(data.get("accessToken", ""))
	if not new_token.is_empty():
		access_token = new_token
		set_token_expiry(int(data.get("expiresIn", 3600)))


static func get_or_create() -> GameSession:
	if Engine.has_meta(META_KEY):
		var existing = Engine.get_meta(META_KEY)
		if existing is GameSession:
			return existing
	var fresh := GameSession.new()
	Engine.set_meta(META_KEY, fresh)
	return fresh


func _init_offline_defaults() -> void:
	level = 1
	exp = 0
	gold = 50
	owned_creatures = ["corn_knight", "flame_imp", "plains_pup"]
	owned_cards.clear()
	for code in catalog.cards.keys():
		owned_cards[code] = 3
	var starter_cards: Array[String] = []
	for c in catalog.get_default_player_deck():
		starter_cards.append(c.code)
	decks = [{
		"id": "00000000-0000-0000-0000-000000000001",
		"name": "Đội Hình Khởi Đầu",
		"creatureCodes": ["corn_knight", "flame_imp", "plains_pup"],
		"cardCodes": starter_cards,
		"active": true,
		"version": 0,
	}]


func set_roles(raw_roles: Variant) -> void:
	roles.clear()
	if raw_roles is Array:
		for r in raw_roles:
			var upper := str(r).strip_edges().to_upper()
			if not upper.is_empty() and not roles.has(upper):
				roles.append(upper)
	if roles.is_empty():
		roles.append("PLAYER")


func is_admin() -> bool:
	return roles.has("ADMIN")


func apply_player_state(state_dict: Dictionary) -> void:
	if state_dict.is_empty():
		return
	display_name = str(state_dict.get("displayName", display_name))
	if state_dict.has("roles"):
		set_roles(state_dict.get("roles"))
	level = int(state_dict.get("level", level))
	exp = int(state_dict.get("exp", exp))
	gold = int(state_dict.get("gold", gold))

	owned_creatures.clear()
	for c in state_dict.get("creatures", []):
		if c is Dictionary and c.has("creatureCode"):
			owned_creatures.append(str(c["creatureCode"]))

	owned_cards.clear()
	for c in state_dict.get("cards", []):
		if c is Dictionary and c.has("cardCode"):
			owned_cards[str(c["cardCode"])] = int(c.get("quantity", 3))

	decks.clear()
	for d in state_dict.get("decks", []):
		if d is Dictionary:
			decks.append(d.duplicate(true))
	# Clear any legacy shared local deck file so online accounts always use their own server deck
	clear_local_custom_deck()


func get_active_deck() -> Dictionary:
	if decks.is_empty():
		_init_offline_defaults()
	for d in decks:
		if bool(d.get("active", false)):
			return d
	return decks[0]


func replace_deck(updated_deck: Dictionary) -> void:
	var target_id := str(updated_deck.get("id", ""))
	for i in range(decks.size()):
		if str(decks[i].get("id", "")) == target_id:
			decks[i] = updated_deck.duplicate(true)
			return
	decks.append(updated_deck.duplicate(true))


func clear_local_custom_deck() -> void:
	if FileAccess.file_exists(LOCAL_CUSTOM_DECK_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCAL_CUSTOM_DECK_PATH))


func pending_matches_path() -> String:
	var safe_id := player_id.replace("/", "_").replace("\\", "_").strip_edges()
	if safe_id.is_empty():
		safe_id = "default"
	return "user://pending_matches_%s.json" % safe_id


func load_pending_matches() -> Array:
	var p := pending_matches_path()
	if not FileAccess.file_exists(p):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed if parsed is Array else []


func enqueue_pending_match(record: Dictionary) -> void:
	var list := load_pending_matches()
	var key := str(record.get("idempotencyKey", ""))
	if key.is_empty():
		return
	for item in list:
		if item is Dictionary and str(item.get("idempotencyKey", "")) == key:
			return
	list.append(record.duplicate(true))
	_save_pending_matches(list)


func remove_pending_match(idempotency_key: String) -> void:
	var list := load_pending_matches()
	var filtered: Array = []
	for item in list:
		if item is Dictionary and str(item.get("idempotencyKey", "")) != idempotency_key:
			filtered.append(item)
	_save_pending_matches(filtered)


func _save_pending_matches(list: Array) -> void:
	var p := pending_matches_path()
	if list.is_empty():
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		return
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list, "\t"))
		f.close()


func save_local_custom_deck(deck_dict: Dictionary) -> void:
	replace_deck(deck_dict)
	var file := FileAccess.open(LOCAL_CUSTOM_DECK_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(deck_dict, "\t"))
		file.close()


func load_local_custom_deck() -> void:
	if not FileAccess.file_exists(LOCAL_CUSTOM_DECK_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LOCAL_CUSTOM_DECK_PATH))
	if not (parsed is Dictionary):
		return
	var card_codes: Array = parsed.get("cardCodes", [])
	if card_codes.size() < 15:
		return
	# Giữ id deck thật của server nếu đã đăng nhập online để completeMatch vẫn hợp lệ
	var server_deck_id := str(get_active_deck().get("id", ""))
	if not server_deck_id.is_empty():
		parsed["id"] = server_deck_id
	replace_deck(parsed)


func has_custom_content(creature_codes: Array, card_codes: Array) -> bool:
	for entry in catalog.custom_entries:
		var c_code := str(entry.get("card", {}).get("code", ""))
		var cr_code := str(entry.get("creature", {}).get("code", ""))
		if not c_code.is_empty() and card_codes.has(c_code):
			return true
		if not cr_code.is_empty() and creature_codes.has(cr_code):
			return true
	return false


func get_active_creature_defs() -> Array[CreatureDef]:
	var deck := get_active_deck()
	var codes := PackedStringArray()
	for c in deck.get("creatureCodes", []):
		codes.append(str(c))
	var defs := catalog.build_creature_list(codes)
	return defs if defs.size() == 3 else catalog.get_default_player_creatures()


func get_active_deck_card_defs() -> Array[CardDef]:
	var deck := get_active_deck()
	var defs := catalog.build_card_list(deck.get("cardCodes", []))
	var has_creature := false
	for d in defs:
		if d.is_creature_card():
			has_creature = true
			break
	if defs.size() >= 15 and has_creature:
		return defs
	return catalog.get_default_player_deck()


static func generate_uuid_v4() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var b := PackedByteArray()
	b.resize(16)
	for i in range(16):
		b[i] = rng.randi_range(0, 255)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	return "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x" % [
		b[0], b[1], b[2], b[3],
		b[4], b[5],
		b[6], b[7],
		b[8], b[9],
		b[10], b[11], b[12], b[13], b[14], b[15],
	]
