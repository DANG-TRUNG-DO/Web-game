class_name LandState
extends RefCounted

## Trạng thái hạng nhất của một Ô Đất (0..4) trên sân.
## Lưu các hiệu ứng địa hình (LAND_SEAL, LAND_HAZARD, LAND_BLESSING) độc lập với quái vật đứng trên đó.

const LAND_SEAL := "LAND_SEAL"
const LAND_HAZARD := "LAND_HAZARD"
const LAND_BLESSING := "LAND_BLESSING"

const ALL_STATUS_TYPES := [
	LAND_SEAL,
	LAND_HAZARD,
	LAND_BLESSING,
]

const AURA_SOURCE_PREFIX := "LAND_AURA:"

const DEFAULT_HAZARD_DAMAGE := 4
const DEFAULT_BLESSING_VALUE := 3

var team: String = ""
var land_index: int = 0
## Danh sách hiệu ứng ô đất: {"type": String, "turns": int, "value": int, "stat": String}
var statuses: Array[Dictionary] = []


func _init(p_team: String = "", p_land_index: int = 0) -> void:
	team = p_team
	land_index = p_land_index
	statuses = []


static func is_valid_status(code: String) -> bool:
	var norm := _upper(code)
	return norm in ALL_STATUS_TYPES or StatusRegistry.is_elemental(norm)


static func get_polarity(code: String) -> String:
	var norm := _upper(code)
	if StatusRegistry.is_elemental(norm):
		return StatusRegistry.get_polarity(norm)
	if norm == LAND_BLESSING:
		return "BUFF"
	return "DEBUFF"


static func get_label(code: String) -> String:
	var norm := _upper(code)
	if StatusRegistry.is_elemental(norm):
		return StatusRegistry.get_label(norm)
	match norm:
		LAND_SEAL:
			return "PHONG ẤN"
		LAND_HAZARD:
			return "ĐẤT ĐỘC"
		LAND_BLESSING:
			return "THÁNH ĐỊA"
		_:
			return norm


static func get_color(code: String) -> Color:
	var norm := _upper(code)
	if StatusRegistry.is_elemental(norm):
		return StatusRegistry.get_color(norm)
	match norm:
		LAND_SEAL:
			return Color(0.76, 0.36, 0.96)
		LAND_HAZARD:
			return Color(0.56, 0.92, 0.28)
		LAND_BLESSING:
			return Color(1.0, 0.86, 0.26)
		_:
			return Color(0.8, 0.8, 0.8)


static func get_default_value(code: String) -> int:
	var norm := _upper(code)
	if StatusRegistry.is_elemental(norm):
		return StatusRegistry.get_default_value(norm)
	match norm:
		LAND_HAZARD:
			return DEFAULT_HAZARD_DAMAGE
		LAND_BLESSING:
			return DEFAULT_BLESSING_VALUE
		_:
			return 0


func has_status(status_type: String) -> bool:
	var norm := _upper(status_type)
	for s in statuses:
		if _upper(s.get("type", "")) == norm:
			return true
	return false


func is_sealed() -> bool:
	return has_status(LAND_SEAL)


func get_hazard_damage() -> int:
	var total := 0
	for s in statuses:
		if _upper(s.get("type", "")) == LAND_HAZARD:
			total += maxi(0, _i(s.get("value", 0)))
	return total


func get_elemental_statuses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in statuses:
		if StatusRegistry.is_elemental(_upper(s.get("type", ""))):
			out.append(s.duplicate(true))
	return out


func apply_status(status_type: String, turns: int, value: int = 0, stat: String = "") -> bool:
	var norm := _upper(status_type)
	if not is_valid_status(norm):
		return false
	var t_val := maxi(1, turns)
	var norm_stat := ""
	var eff_val := 0
	if norm == LAND_BLESSING:
		norm_stat = "DEF" if _upper(stat) == "DEF" else "ATK"
		eff_val = maxi(1, value if value > 0 else DEFAULT_BLESSING_VALUE)
	elif norm == LAND_HAZARD:
		norm_stat = ""
		eff_val = maxi(1, value if value > 0 else DEFAULT_HAZARD_DAMAGE)
	elif StatusRegistry.is_elemental(norm):
		norm_stat = ""
		var def_val := StatusRegistry.get_default_value(norm)
		if def_val > 0:
			eff_val = maxi(1, value if value > 0 else def_val)
		else:
			eff_val = 0
	else:
		norm_stat = ""
		eff_val = 0

	for i in range(statuses.size()):
		var cur: Dictionary = statuses[i]
		if _upper(cur.get("type", "")) == norm and _upper(cur.get("stat", "")) == norm_stat:
			var updated := cur.duplicate(true)
			updated["turns"] = maxi(_i(cur.get("turns", 0)), t_val)
			updated["value"] = maxi(_i(cur.get("value", 0)), eff_val)
			updated["stat"] = norm_stat
			statuses[i] = updated
			return true

	statuses.append({
		"type": norm,
		"turns": t_val,
		"value": eff_val,
		"stat": norm_stat,
	})
	return true


func clear_statuses(filter_str: String = "") -> PackedStringArray:
	var norm := _upper(filter_str)
	var removed := PackedStringArray()
	if statuses.is_empty():
		return removed
	var kept: Array[Dictionary] = []
	for s in statuses:
		var st_type := _upper(s.get("type", ""))
		var match_rm := false
		if norm.is_empty():
			match_rm = true
		elif norm == "DEBUFF":
			match_rm = (st_type == LAND_SEAL or st_type == LAND_HAZARD or StatusRegistry.is_elemental(st_type) and StatusRegistry.is_debuff(st_type))
		elif norm == "BUFF":
			match_rm = (st_type == LAND_BLESSING or StatusRegistry.is_elemental(st_type) and StatusRegistry.is_buff(st_type))
		elif norm == "ELEMENTAL":
			match_rm = StatusRegistry.is_elemental(st_type)
		else:
			match_rm = (st_type == norm)
		if match_rm:
			removed.append(st_type)
		else:
			kept.append(s)
	statuses = kept
	return removed


func tick_turn_start() -> Dictionary:
	var hazard_damage := 0
	var changed := false
	var kept: Array[Dictionary] = []
	for s in statuses:
		var st_type := _upper(s.get("type", ""))
		if st_type == LAND_HAZARD:
			hazard_damage += maxi(0, _i(s.get("value", 0)))
			var left := _i(s.get("turns", 0)) - 1
			changed = true
			if left <= 0:
				continue
			var updated := s.duplicate(true)
			updated["turns"] = left
			kept.append(updated)
		elif StatusRegistry.is_elemental(st_type) and StatusRegistry.get_tick_timing(st_type) == StatusRegistry.TICK_TURN_START:
			var left_e := _i(s.get("turns", 0)) - 1
			changed = true
			if left_e <= 0:
				continue
			var updated_e := s.duplicate(true)
			updated_e["turns"] = left_e
			kept.append(updated_e)
		else:
			kept.append(s)
	statuses = kept
	return {"hazard_damage": hazard_damage, "expired": changed}


func tick_turn_end() -> bool:
	if statuses.is_empty():
		return false
	var changed := false
	var kept: Array[Dictionary] = []
	for s in statuses:
		var st_type := _upper(s.get("type", ""))
		if st_type == LAND_SEAL or st_type == LAND_BLESSING or (StatusRegistry.is_elemental(st_type) and StatusRegistry.get_tick_timing(st_type) == StatusRegistry.TICK_TURN_END):
			var left := _i(s.get("turns", 0)) - 1
			changed = true
			if left <= 0:
				continue
			var updated := s.duplicate(true)
			updated["turns"] = left
			kept.append(updated)
		else:
			kept.append(s)
	statuses = kept
	return changed


func clear_all() -> void:
	statuses.clear()


func to_statuses_copy() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in statuses:
		var c: Dictionary = s.duplicate(true)
		out.append(c)
	return out


func hydrate_from_array(raw_statuses: Variant) -> void:
	statuses.clear()
	if not (raw_statuses is Array):
		return
	for item in raw_statuses as Array:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var st_type := _upper(d.get("type", ""))
		if not is_valid_status(st_type):
			continue
		var t_val := maxi(1, _i(d.get("turns", 1), 1))
		var eff_val := maxi(0, _i(d.get("value", 0)))
		var norm_stat := _upper(d.get("stat", ""))
		if st_type == LAND_BLESSING:
			norm_stat = "DEF" if norm_stat == "DEF" else "ATK"
			if eff_val <= 0:
				eff_val = DEFAULT_BLESSING_VALUE
		elif st_type == LAND_HAZARD:
			norm_stat = ""
			if eff_val <= 0:
				eff_val = DEFAULT_HAZARD_DAMAGE
		elif StatusRegistry.is_elemental(st_type):
			norm_stat = ""
			if eff_val <= 0:
				eff_val = StatusRegistry.get_default_value(st_type)
		else:
			norm_stat = ""
			eff_val = 0
		statuses.append({
			"type": st_type,
			"turns": t_val,
			"value": eff_val,
			"stat": norm_stat,
		})


func to_hash_token() -> String:
	if statuses.is_empty():
		return "_"
	var tokens := PackedStringArray()
	var pairs: Array[Dictionary] = []
	for s in statuses:
		var st_type := _upper(s.get("type", ""))
		var norm_stat := _upper(s.get("stat", ""))
		pairs.append({
			"key": "%s:%s" % [st_type, norm_stat],
			"tok": "%s:%d:%d:%s" % [st_type, _i(s.get("turns", 0)), _i(s.get("value", 0)), norm_stat],
		})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["key"]) < str(b["key"]))
	for p in pairs:
		tokens.append(str(p["tok"]))
	return ",".join(tokens)


static func _s(v: Variant, fallback: String = "") -> String:
	return fallback if v == null else str(v)


static func _upper(v: Variant, fallback: String = "") -> String:
	var s := _s(v, "").strip_edges()
	return fallback if s.is_empty() else s.to_upper()


static func _i(v: Variant, fallback: int = 0) -> int:
	if v is int or v is float:
		return int(v)
	return fallback
