class_name CatalogData
extends RefCounted

## Dữ liệu chuẩn hoàn toàn bằng Tiếng Việt cho Card War:
## - 5 Quái vật (mỗi con có Nội tại riêng + Kĩ năng đặc biệt có điều kiện)
## - 15 Lá bài trên tay (5 lá Quái vật + 10 lá Phép, không dùng Energy)
## - 3 Màn PvE đấu với AI

const CUSTOM_CARDS_PATH := "user://custom_cards.json"
const BUNDLED_CUSTOM_CARDS_PATH := "res://assets/data/custom_cards_bundle.json"
const CUSTOM_MAPS_PATH := "user://custom_maps.json"
const BUNDLED_CUSTOM_MAPS_PATH := "res://assets/data/custom_maps_bundle.json"

var creatures: Dictionary = {} # code -> CreatureDef
var cards: Dictionary = {} # code -> CardDef
var stages: Array[StageDef] = []
var maps: Array[BattlefieldMapDef] = []
var active_map_code: String = ""
var custom_entries: Array[Dictionary] = []
var default_creature_codes: PackedStringArray = PackedStringArray()
var default_card_codes: PackedStringArray = PackedStringArray()
var remote_synced: bool = false
var remote_card_codes: Dictionary = {} # code -> true
var remote_creature_codes: Dictionary = {} # code -> true


func _init() -> void:
	load_default_catalog()


func load_default_catalog() -> void:
	creatures.clear()
	cards.clear()
	stages.clear()
	custom_entries.clear()
	default_creature_codes.clear()
	default_card_codes.clear()
	remote_synced = false
	remote_card_codes.clear()
	remote_creature_codes.clear()

	for c_dict in _default_creatures():
		var c := CreatureDef.from_dict(c_dict)
		creatures[c.code] = c
		default_creature_codes.append(c.code)

	for card_dict in _default_cards():
		var card := CardDef.from_dict(card_dict)
		cards[card.code] = card
		default_card_codes.append(card.code)

	for s_dict in _default_stages():
		stages.append(StageDef.from_dict(s_dict))

	load_custom_cards()
	load_maps()


func load_custom_cards() -> void:
	_load_custom_cards_from(BUNDLED_CUSTOM_CARDS_PATH)
	_load_custom_cards_from(CUSTOM_CARDS_PATH)


func _load_custom_cards_from(file_path: String) -> void:
	if not FileAccess.file_exists(file_path):
		return
	var text := FileAccess.get_file_as_string(file_path)
	var parsed = JSON.parse_string(text)
	if not (parsed is Array):
		return
	for item in parsed:
		if not (item is Dictionary):
			continue
		var target_code := str(item.get("card", {}).get("code", ""))
		var replaced := false
		if not target_code.is_empty():
			for i in range(custom_entries.size()):
				var existing_code := str(custom_entries[i].get("card", {}).get("code", ""))
				if existing_code == target_code:
					custom_entries[i] = item.duplicate(true)
					replaced = true
					break
		if not replaced:
			custom_entries.append(item.duplicate(true))
		register_custom_entry(item)


func register_custom_entry(entry: Dictionary) -> void:
	if entry.has("creature") and entry["creature"] is Dictionary:
		var c_def := CreatureDef.from_dict(entry["creature"])
		if not c_def.code.is_empty():
			creatures[c_def.code] = c_def
	if entry.has("card") and entry["card"] is Dictionary:
		var card_def := CardDef.from_dict(entry["card"])
		if not card_def.code.is_empty():
			cards[card_def.code] = card_def


func save_custom_entry(entry: Dictionary) -> bool:
	var card_dict: Dictionary = entry.get("card", {})
	var target_code := str(card_dict.get("code", ""))
	if target_code.is_empty():
		return false

	var replaced := false
	for i in range(custom_entries.size()):
		var existing_card: Dictionary = custom_entries[i].get("card", {})
		if str(existing_card.get("code", "")) == target_code:
			custom_entries[i] = entry.duplicate(true)
			replaced = true
			break
	if not replaced:
		custom_entries.append(entry.duplicate(true))

	register_custom_entry(entry)
	return _write_custom_cards_file()


func delete_custom_entry(card_code: String) -> bool:
	for i in range(custom_entries.size() - 1, -1, -1):
		var c_dict: Dictionary = custom_entries[i].get("card", {})
		if str(c_dict.get("code", "")) == card_code:
			custom_entries.remove_at(i)
	_write_custom_cards_file()
	load_default_catalog()
	return true


func _write_custom_cards_file() -> bool:
	var file := FileAccess.open(CUSTOM_CARDS_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(custom_entries, "\t"))
	file.close()
	return true


func get_creature(code: String) -> CreatureDef:
	return creatures.get(code, null)


func get_card(code: String) -> CardDef:
	return cards.get(code, null)


func is_default_card(card_code: String) -> bool:
	return default_card_codes.has(card_code)


func has_custom_override(card_code: String) -> bool:
	for entry in custom_entries:
		var c_dict: Dictionary = entry.get("card", {})
		if str(c_dict.get("code", "")) == card_code:
			return true
	return false


func get_editable_entry(card_code: String) -> Dictionary:
	var card := get_card(card_code)
	if card == null:
		return {}
	var out: Dictionary = {
		"card": card.to_dict(),
	}
	if card.is_creature_card():
		var cr := get_creature(card.creature_code)
		if cr != null:
			out["creature"] = cr.to_dict()
	return out


func get_all_card_codes() -> PackedStringArray:
	var out := PackedStringArray()
	for code in default_card_codes:
		if cards.has(code):
			out.append(code)
	for code in cards.keys():
		var s := str(code)
		if not out.has(s):
			out.append(s)
	return out


func get_stage(code: String) -> StageDef:
	for s in stages:
		if s.code == code:
			return s
	return stages[0] if not stages.is_empty() else null


func apply_remote_catalog(remote_dict: Dictionary) -> void:
	if remote_dict.is_empty():
		return
	var remote_creatures = remote_dict.get("creatures", [])
	if remote_creatures is Array:
		remote_creature_codes.clear()
		for cr in remote_creatures:
			if not (cr is Dictionary):
				continue
			var code := str(cr.get("code", ""))
			if code.is_empty():
				continue
			remote_creature_codes[code] = true
			if bool(cr.get("isCustom", false)) or not creatures.has(code):
				creatures[code] = CreatureDef.from_dict(cr)

	var remote_cards = remote_dict.get("cards", [])
	if remote_cards is Array:
		remote_card_codes.clear()
		for c in remote_cards:
			if not (c is Dictionary):
				continue
			var code := str(c.get("code", ""))
			if code.is_empty():
				continue
			remote_card_codes[code] = true
			if bool(c.get("isCustom", false)) or not cards.has(code):
				cards[code] = CardDef.from_dict(c)

	if not remote_card_codes.is_empty() or not remote_creature_codes.is_empty():
		remote_synced = true

	var remote_maps = remote_dict.get("maps", [])
	if remote_maps is Array:
		for m in remote_maps:
			if m is Dictionary:
				upsert_remote_map(m)


func is_server_synced_card(card_code: String) -> bool:
	if not remote_synced:
		return true
	return remote_card_codes.has(card_code)


func is_server_synced_creature(creature_code: String) -> bool:
	if not remote_synced:
		return true
	return remote_creature_codes.has(creature_code)


func load_maps() -> void:
	maps = BattlefieldMapDef.create_default_maps()
	_load_custom_maps_from(BUNDLED_CUSTOM_MAPS_PATH)
	_load_custom_maps_from(CUSTOM_MAPS_PATH)
	_sync_active_map_code()


func _load_custom_maps_from(file_path: String) -> void:
	if not FileAccess.file_exists(file_path):
		return
	var text := FileAccess.get_file_as_string(file_path)
	var parsed = JSON.parse_string(text)
	if not (parsed is Array):
		return
	for item in parsed:
		if item is Dictionary:
			var m := BattlefieldMapDef.from_dict(item)
			m.is_builtin = false
			_upsert_map_in_memory(m)


func _upsert_map_in_memory(map_def: BattlefieldMapDef) -> void:
	if map_def.is_default:
		for existing in maps:
			existing.is_default = false
	for i in range(maps.size()):
		if maps[i].code == map_def.code:
			map_def.is_builtin = maps[i].is_builtin
			maps[i] = map_def
			_sync_active_map_code()
			return
	maps.append(map_def)
	_sync_active_map_code()


func upsert_remote_map(map_dict: Dictionary) -> void:
	if map_dict.is_empty():
		return
	var m := BattlefieldMapDef.from_dict(map_dict)
	m.is_builtin = false
	_upsert_map_in_memory(m)


func save_custom_map(map_def: BattlefieldMapDef) -> bool:
	if map_def == null or map_def.code.is_empty():
		return false
	_upsert_map_in_memory(map_def)
	return _write_custom_maps_file()


func delete_custom_map(map_code: String) -> bool:
	for i in range(maps.size() - 1, -1, -1):
		if maps[i].code == map_code and not maps[i].is_builtin:
			maps.remove_at(i)
	if active_map_code == map_code:
		active_map_code = ""
	_sync_active_map_code()
	return _write_custom_maps_file()


func _write_custom_maps_file() -> bool:
	var out: Array[Dictionary] = []
	for m in maps:
		if not m.is_builtin:
			out.append(m.to_dict())
	var file := FileAccess.open(CUSTOM_MAPS_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(out, "\t"))
	file.close()
	return true


func get_map(map_code: String) -> BattlefieldMapDef:
	for m in maps:
		if m.code == map_code:
			return m
	return null


func get_active_map() -> BattlefieldMapDef:
	if not active_map_code.is_empty():
		var found := get_map(active_map_code)
		if found != null:
			return found
	for m in maps:
		if m.is_default:
			return m
	return maps[0] if not maps.is_empty() else BattlefieldMapDef.new()


func _sync_active_map_code() -> void:
	if not active_map_code.is_empty() and get_map(active_map_code) != null:
		return
	for m in maps:
		if m.is_default:
			active_map_code = m.code
			return
	if not maps.is_empty():
		active_map_code = maps[0].code


func upsert_remote_entry(card_dict: Dictionary, creature_dict: Variant = null) -> void:
	if creature_dict is Dictionary and not creature_dict.is_empty():
		var c_def := CreatureDef.from_dict(creature_dict)
		if not c_def.code.is_empty():
			creatures[c_def.code] = c_def
			if remote_synced:
				remote_creature_codes[c_def.code] = true
	if not card_dict.is_empty():
		var card_def := CardDef.from_dict(card_dict)
		if not card_def.code.is_empty():
			cards[card_def.code] = card_def
			if remote_synced:
				remote_card_codes[card_def.code] = true


func get_default_player_creatures() -> Array[CreatureDef]:
	return [
		get_creature("corn_knight"),
		get_creature("flame_imp"),
		get_creature("plains_pup"),
	]


func get_default_player_deck() -> Array[CardDef]:
	# Bộ bài 15 lá gồm cả Quái vật (8 lá) và Phép (7 lá) để đặt lên 5 Land và phối hợp chiến thuật
	var codes := [
		"mon_corn_knight", "mon_corn_knight",
		"mon_flame_imp", "mon_flame_imp",
		"mon_plains_pup", "mon_plains_pup",
		"mon_swamp_toad",
		"mon_flame_drake",
		"spl_fireball", "spl_fireball",
		"spl_meteor_rain",
		"spl_zap_bolt",
		"buf_honey_heal", "buf_honey_heal",
		"buf_bark_shield",
	]
	return build_card_list(codes)


func build_creature_list(codes: PackedStringArray) -> Array[CreatureDef]:
	var out: Array[CreatureDef] = []
	for code in codes:
		var def := get_creature(code)
		if def != null:
			out.append(def)
	return out


func build_card_list(codes: Array) -> Array[CardDef]:
	var out: Array[CardDef] = []
	for code in codes:
		var def := get_card(str(code))
		if def != null:
			out.append(def)
	return out


static func _default_creatures() -> Array:
	return [
		{
			"code": "corn_knight",
			"name": "Hiệp Sĩ Bắp",
			"faction": "NGÔ",
			"baseHp": 44,
			"baseAtk": 10,
			"baseDef": 3,
			"rarity": "HIẾM",
			"spriteKey": "corn_knight",
			"passiveCode": "TOUGH_HUSK",
			"passiveName": "Vỏ Giáp Cứng",
			"passiveDescription": "Khi đặt xuống tăng +8 HP tối đa và miễn nhiễm Thiêu Đốt.",
			"skillCode": "SHIELD_BASH",
			"skillName": "Húc Giáp",
			"skillDescription": "Tăng +4 ATK trong lượt này.",
			"skillCondition": "ALWAYS",
		},
		{
			"code": "flame_imp",
			"name": "Tiểu Quỷ Lửa",
			"faction": "LỬA",
			"baseHp": 32,
			"baseAtk": 12,
			"baseDef": 1,
			"rarity": "THƯỜNG",
			"spriteKey": "flame_imp",
			"passiveCode": "BLAZING_AURA",
			"passiveName": "Hào Quang Lửa",
			"passiveDescription": "Khi đặt xuống nhận +2 ATK và kháng hiệu ứng Độc.",
			"skillCode": "EMBER_SPARK",
			"skillName": "Tia Lửa Đốt",
			"skillDescription": "Hồi chiêu 2 lượt: Gây Thiêu Đốt (4 ST/lượt, 2 lượt) lên quái vật đối diện.",
			"skillCondition": "NEED_OPPOSITE_ENEMY",
		},
		{
			"code": "swamp_toad",
			"name": "Ếch Đầm Lầy",
			"faction": "ĐẦM LẦY",
			"baseHp": 40,
			"baseAtk": 8,
			"baseDef": 2,
			"rarity": "THƯỜNG",
			"spriteKey": "swamp_toad",
			"passiveCode": "VENOM_SKIN",
			"passiveName": "Da Độc",
			"passiveDescription": "Khi đặt xuống kháng Độc; kẻ tấn công trực diện sẽ bị Trúng Độc (3 ST, 2 lượt).",
			"skillCode": "TOXIC_SPIT",
			"skillName": "Phun Độc",
			"skillDescription": "Khi HP dưới 70%: Gây 6 ST xuyên giáp và Độc lên quái vật đối diện.",
			"skillCondition": "LOW_HP_70",
		},
		{
			"code": "plains_pup",
			"name": "Cún Cỏ Ba Lá",
			"faction": "ĐỒNG BẰNG",
			"baseHp": 36,
			"baseAtk": 9,
			"baseDef": 2,
			"rarity": "THƯỜNG",
			"spriteKey": "plains_pup",
			"passiveCode": "PACK_SPIRIT",
			"passiveName": "Tinh Thần Bầy Đàn",
			"passiveDescription": "Khi đặt xuống hồi 4 HP cho bản thân và +2 ATK cho đồng minh ở Land bên cạnh.",
			"skillCode": "HOWL_HEAL",
			"skillName": "Tiếng Hú Hồi Phục",
			"skillDescription": "Cần có ít nhất 1 đồng minh khác trên sân: Hồi 6 HP cho toàn bộ đồng minh.",
			"skillCondition": "NEED_ALLY",
		},
		{
			"code": "flame_drake",
			"name": "Hỏa Long",
			"faction": "LỬA",
			"baseHp": 48,
			"baseAtk": 13,
			"baseDef": 2,
			"rarity": "SỬ THI",
			"spriteKey": "flame_drake",
			"passiveCode": "PYRO_SCALE",
			"passiveName": "Vảy Rồng Lửa",
			"passiveDescription": "Khi đặt xuống tăng +3 ATK, +2 DEF và miễn nhiễm mọi hiệu ứng bất lợi.",
			"skillCode": "DRAGON_ROAR",
			"skillName": "Long Hống",
			"skillDescription": "Dùng 1 lần mỗi trận: Tăng +5 ATK vĩnh viễn và gây 6 ST lên toàn bộ quái địch.",
			"skillCondition": "ONCE_PER_MATCH",
		},
	]


static func _default_cards() -> Array:
	return [
		# --- LÁ BÀI QUÁI VẬT (5) ---
		{
			"code": "mon_corn_knight",
			"name": "Hiệp Sĩ Bắp",
			"cardType": "CREATURE",
			"creatureCode": "corn_knight",
			"power": 10,
			"rarity": "HIẾM",
			"description": "Đặt lên Land trống. Nội tại: +8 HP tối đa, kháng Thiêu Đốt.",
			"effect": {"target": "EMPTY_LAND"},
		},
		{
			"code": "mon_flame_imp",
			"name": "Tiểu Quỷ Lửa",
			"cardType": "CREATURE",
			"creatureCode": "flame_imp",
			"power": 12,
			"rarity": "THƯỜNG",
			"description": "Đặt lên Land trống. Nội tại: +2 ATK, kháng Độc.",
			"effect": {"target": "EMPTY_LAND"},
		},
		{
			"code": "mon_swamp_toad",
			"name": "Ếch Đầm Lầy",
			"cardType": "CREATURE",
			"creatureCode": "swamp_toad",
			"power": 8,
			"rarity": "THƯỜNG",
			"description": "Đặt lên Land trống. Nội tại: Phản Độc khi bị đánh.",
			"effect": {"target": "EMPTY_LAND"},
		},
		{
			"code": "mon_plains_pup",
			"name": "Cún Cỏ Ba Lá",
			"cardType": "CREATURE",
			"creatureCode": "plains_pup",
			"power": 9,
			"rarity": "THƯỜNG",
			"description": "Đặt lên Land trống. Nội tại: +2 ATK cho Land kề bên.",
			"effect": {"target": "EMPTY_LAND"},
		},
		{
			"code": "mon_flame_drake",
			"name": "Hỏa Long",
			"cardType": "CREATURE",
			"creatureCode": "flame_drake",
			"power": 13,
			"rarity": "SỬ THI",
			"description": "Đặt lên Land trống. Nội tại: +3 ATK, +2 DEF, miễn nhiễm hiệu ứng.",
			"effect": {"target": "EMPTY_LAND"},
		},
		# --- LÁ BÀI PHÉP (10) ---
		{
			"code": "spl_fireball",
			"name": "Cầu Lửa Hoạt Hình",
			"cardType": "SPELL",
			"power": 12,
			"rarity": "THƯỜNG",
			"description": "Gây 12 sát thương & Thiêu Đốt (4/lượt, 2 lượt) lên 1 quái địch.",
			"effect": {"target": "SINGLE_ENEMY", "status": "BURN", "status_turns": 2, "status_value": 4},
		},
		{
			"code": "spl_meteor_rain",
			"name": "Mưa Thiên Thạch Bắp",
			"cardType": "SPELL",
			"power": 8,
			"rarity": "SỬ THI",
			"description": "Oanh tạc 8 sát thương lên TẤT CẢ quái địch trên sân.",
			"effect": {"target": "ALL_ENEMIES"},
		},
		{
			"code": "spl_toxic_cloud",
			"name": "Sương Độc Đầm Lầy",
			"cardType": "SPELL",
			"power": 5,
			"rarity": "HIẾM",
			"description": "Gây 5 ST & Trúng Độc (3/lượt, 2 lượt) lên TẤT CẢ quái địch.",
			"effect": {"target": "ALL_ENEMIES", "status": "POISON", "status_turns": 2, "status_value": 3},
		},
		{
			"code": "spl_zap_bolt",
			"name": "Tia Sét Chớp",
			"cardType": "SPELL",
			"power": 7,
			"rarity": "THƯỜNG",
			"description": "Gây 7 ST lên 1 quái địch và rút thêm 1 lá bài.",
			"effect": {"target": "SINGLE_ENEMY", "draw": 1},
		},
		{
			"code": "spl_acid_splash",
			"name": "Axit Xuyên Giáp",
			"cardType": "SPELL",
			"power": 14,
			"rarity": "HIẾM",
			"description": "Gây 14 sát thương xuyên giáp lên 1 quái địch.",
			"effect": {"target": "SINGLE_ENEMY", "armor_pierce": true},
		},
		{
			"code": "buf_honey_heal",
			"name": "Mật Ong Thảo Nguyên",
			"cardType": "SPELL",
			"power": 0,
			"rarity": "THƯỜNG",
			"description": "Hồi phục 10 HP cho 1 đồng minh trên Land.",
			"effect": {"target": "SINGLE_ALLY", "heal": 10},
		},
		{
			"code": "buf_bark_shield",
			"name": "Sinh Lực Vỏ Cây",
			"cardType": "SPELL",
			"power": 0,
			"rarity": "THƯỜNG",
			"description": "Tăng +10 HP tối đa (và hồi 10 HP) cho 1 đồng minh trên Land.",
			"effect": {"target": "SINGLE_ALLY", "max_hp_buff": 10},
		},
		{
			"code": "buf_battle_cry",
			"name": "Tù Và Chiến Trận",
			"cardType": "SPELL",
			"power": 0,
			"rarity": "HIẾM",
			"description": "Tăng +4 ATK vĩnh viễn cho 1 đồng minh.",
			"effect": {"target": "SINGLE_ALLY", "atk_buff": 4},
		},
		{
			"code": "buf_team_bloom",
			"name": "Ánh Dương Đồng Đội",
			"cardType": "SPELL",
			"power": 0,
			"rarity": "SỬ THI",
			"description": "Hồi 12 HP cho TẤT CẢ đồng minh.",
			"effect": {"target": "ALL_ALLIES", "heal": 12},
		},
		{
			"code": "buf_tactical_prep",
			"name": "Mưu Lược Thông Minh",
			"cardType": "SPELL",
			"power": 0,
			"rarity": "THƯỜNG",
			"description": "Rút ngay 2 lá bài từ kho.",
			"effect": {"target": "NONE", "draw": 2},
		},
	]


static func _default_stages() -> Array:
	return [
		{
			"code": "stage_novice",
			"name": "Thảo Nguyên Khởi Đầu",
			"difficulty": "TÂN THỦ",
			"subtitle": "Làm quen chiến trường 5 Land cùng đội hình thảo nguyên.",
			"enemyCreatures": ["plains_pup", "swamp_toad", "flame_imp"],
			"enemyDeck": [
				"mon_plains_pup", "mon_plains_pup", "mon_plains_pup",
				"mon_swamp_toad", "mon_swamp_toad",
				"mon_flame_imp", "mon_flame_imp",
				"mon_corn_knight",
				"spl_zap_bolt", "spl_zap_bolt",
				"spl_fireball",
				"buf_honey_heal", "buf_honey_heal",
				"buf_bark_shield", "buf_tactical_prep",
			],
			"rewardExp": 50,
			"rewardGold": 30,
		},
		{
			"code": "stage_challenger",
			"name": "Đầm Lầy Độc Địa",
			"difficulty": "THÁCH ĐẤU",
			"subtitle": "Coi chừng sương độc và hàng thủ kiên cố của Hiệp Sĩ Bắp!",
			"enemyCreatures": ["corn_knight", "swamp_toad", "flame_imp"],
			"enemyDeck": [
				"mon_corn_knight", "mon_corn_knight",
				"mon_swamp_toad", "mon_swamp_toad", "mon_swamp_toad",
				"mon_flame_imp", "mon_flame_imp",
				"mon_plains_pup",
				"spl_toxic_cloud", "spl_toxic_cloud",
				"spl_fireball", "spl_acid_splash",
				"buf_honey_heal", "buf_bark_shield", "buf_battle_cry",
			],
			"rewardExp": 90,
			"rewardGold": 60,
		},
		{
			"code": "stage_boss",
			"name": "Đỉnh Núi Lửa",
			"difficulty": "TRÙM CUỐI",
			"subtitle": "Hỏa Long dẫn đầu binh đoàn lửa càn quét cả 5 Land!",
			"enemyCreatures": ["corn_knight", "flame_drake", "swamp_toad"],
			"enemyDeck": [
				"mon_flame_drake", "mon_flame_drake",
				"mon_corn_knight", "mon_corn_knight",
				"mon_flame_imp", "mon_flame_imp",
				"mon_swamp_toad", "mon_plains_pup",
				"spl_fireball", "spl_fireball",
				"spl_meteor_rain", "spl_meteor_rain",
				"spl_acid_splash", "buf_team_bloom", "buf_battle_cry",
			],
			"rewardExp": 150,
			"rewardGold": 110,
		},
	]
