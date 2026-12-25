class_name SpellSpec
extends RefCounted

## Đặc tả chuẩn hóa Spell Engine v2 (dùng chung cho CombatEngine, CardDef, CardCreator, AI, UI).
## Đồng bộ 100% logic với PvpSpellSpec.java phía backend.

const SCHEMA_VERSION: int = 2
const MAX_STEPS: int = 4
const MAX_TARGET_SLOTS: int = 2
const MAX_DESC_LENGTH: int = 248

const CATEGORY_INSTANT := "INSTANT"

const ROLE_EFFECT := "EFFECT"
const ROLE_COST := "COST"

const RUN_ALWAYS := "ALWAYS"
const RUN_ON_HIT := "ON_HIT"
const RUN_ON_KILL := "ON_KILL"

const VFX_STYLES := [
	"ARCANE",
	"FIRE",
	"POISON",
	"LIGHTNING",
	"HOLY",
	"SHADOW",
	"ICE",
]

const CAST_CONDITION_TYPES := [
	"NONE",
	"FROM_TURN",
	"MIN_ALLIES",
	"HAS_FACTION",
	"HERO_HP_BELOW_PCT",
]

const SLOT_FILTERS := [
	"ENEMY_CREATURE",
	"ALLY_CREATURE",
	"ANY_CREATURE",
	"ENEMY_LAND",
	"ALLY_LAND",
	"ANY_LAND",
]

const COST_EFFECT_TYPES := [
	"PAY_HERO_HP",
	"SACRIFICE_ALLY",
]

const MAIN_EFFECT_TYPES := [
	"DAMAGE",
	"DAMAGE_HERO",
	"EXECUTE",
	"HEAL",
	"HEAL_HERO",
	"STAT_BUFF",
	"STAT_DEBUFF",
	"APPLY_STATUS",
	"CLEANSE",
	"DISPEL",
	"MODIFY_COOLDOWN",
	"BOUNCE",
	"DRAW",
	"APPLY_LAND_STATUS",
	"CLEAR_LAND_STATUS",
	"SWAP_LAND",
	"REVIVE",
	"REVEAL_ZONE",
	"PEEK_AND_DISCARD",
	"SEARCH_DECK",
]

const ALL_EFFECT_TYPES := [
	"PAY_HERO_HP",
	"SACRIFICE_ALLY",
	"DAMAGE",
	"DAMAGE_HERO",
	"EXECUTE",
	"HEAL",
	"HEAL_HERO",
	"STAT_BUFF",
	"STAT_DEBUFF",
	"APPLY_STATUS",
	"CLEANSE",
	"DISPEL",
	"MODIFY_COOLDOWN",
	"BOUNCE",
	"DRAW",
	"APPLY_LAND_STATUS",
	"CLEAR_LAND_STATUS",
	"SWAP_LAND",
	"REVIVE",
	"REVEAL_ZONE",
	"PEEK_AND_DISCARD",
	"SEARCH_DECK",
]

const TARGET_MODES := [
	"T0",
	"T1",
	"ADJACENT_TO_T0",
	"ALL_ENEMIES",
	"ALL_ALLIES",
	"ALL_CREATURES",
	"FACTION_ALLIES",
	"FACTION_ENEMIES",
	"LOWEST_HP_ALLY",
	"LOWEST_ATK_ALLY",
	"LOWEST_DEF_ALLY",
	"HIGHEST_ATK_ALLY",
	"LOWEST_HP_ENEMY",
	"HIGHEST_ATK_ENEMY",
	"LOWEST_DEF_ENEMY",
	"ENEMY_HERO",
	"SELF_HERO",
	"SELF_PLAYER",
	"ALL_ENEMY_LANDS",
	"ALL_ALLY_LANDS",
	"ALL_LANDS",
]


static func normalize_faction(raw: String) -> String:
	var s := raw.strip_edges().to_upper()
	match s:
		"NGÔ", "CORN":
			return "CORN"
		"LỬA", "FLAME":
			return "FLAME"
		"ĐẦM LẦY", "SWAMP":
			return "SWAMP"
		"ĐỒNG BẰNG", "PLAINS":
			return "PLAINS"
		"NƯỚC", "WATER":
			return "WATER"
		"KẸO", "CANDY":
			return "CANDY"
		_:
			return s


static func faction_label(raw: String) -> String:
	match normalize_faction(raw):
		"CORN":
			return "NGÔ"
		"FLAME":
			return "LỬA"
		"SWAMP":
			return "ĐẦM LẦY"
		"PLAINS":
			return "ĐỒNG BẰNG"
		"WATER":
			return "NƯỚC"
		"CANDY":
			return "KẸO"
		_:
			return raw.strip_edges()


static func is_land_slot_filter(flt: String) -> bool:
	var norm := flt.strip_edges().to_upper()
	return norm == "ENEMY_LAND" or norm == "ALLY_LAND" or norm == "ANY_LAND"


static func slot_filter_label(flt: String) -> String:
	match flt.strip_edges().to_upper():
		"ENEMY_CREATURE":
			return "1 Quái Địch"
		"ALLY_CREATURE":
			return "1 Đồng Minh"
		"ANY_CREATURE":
			return "1 Quái Bất Kỳ"
		"ENEMY_LAND":
			return "1 Ô Đất Địch"
		"ALLY_LAND":
			return "1 Ô Đất Ta"
		"ANY_LAND":
			return "1 Ô Đất Bất Kỳ"
		_:
			return "1 Mục Tiêu"


static func is_valid_vfx_style(raw: String) -> bool:
	return raw.strip_edges().to_upper() in VFX_STYLES


static func is_step_hostile(step: Dictionary) -> bool:
	var role := _upper(step.get("role", ROLE_EFFECT), ROLE_EFFECT)
	if role == ROLE_COST:
		return false
	var eff_type := _upper(step.get("effectType", ""), "")
	match eff_type:
		"DAMAGE", "EXECUTE", "STAT_DEBUFF", "BOUNCE":
			return true
		"APPLY_STATUS":
			var st := _upper(step.get("status", ""), "")
			return (not st.is_empty()) and StatusRegistry.is_debuff(st)
		"MODIFY_COOLDOWN":
			var mode := _upper(step.get("mode", "DELTA"), "DELTA")
			return mode == "DELTA" and _i(step.get("delta", 0)) > 0
		_:
			# DISPEL và các phép địa hình cố ý không bị chặn bởi SPELL_IMMUNE của quái vật
			return false


static func _is_step_offensive_for_ui(step: Dictionary) -> bool:
	if is_step_hostile(step):
		return true
	var eff_type := _upper(step.get("effectType", ""), "")
	if eff_type == "DAMAGE_HERO":
		return true
	if eff_type == "APPLY_LAND_STATUS":
		var lst := _upper(step.get("landStatus", LandState.LAND_HAZARD), LandState.LAND_HAZARD)
		return lst == LandState.LAND_SEAL or lst == LandState.LAND_HAZARD or (StatusRegistry.is_elemental(lst) and StatusRegistry.is_debuff(lst))
	if eff_type == "CLEAR_LAND_STATUS":
		var cl := _upper(step.get("landStatus", ""), "")
		return cl == "BUFF" or cl == LandState.LAND_BLESSING
	return false


static func normalize(raw_effect: Dictionary, card_power: int = 0) -> Dictionary:
	var eff: Dictionary = raw_effect if raw_effect is Dictionary else {}
	var schema_ver := _i(eff.get("schemaVersion", 1), 1)
	var raw_steps: Variant = eff.get("steps", null)
	if schema_ver >= 2 and raw_steps is Array and not (raw_steps as Array).is_empty():
		return _normalize_v2(eff, raw_steps as Array)
	return _normalize_v1(eff, card_power)


static func _normalize_v2(eff: Dictionary, raw_steps: Array) -> Dictionary:
	var category := _upper(eff.get("category", CATEGORY_INSTANT), CATEGORY_INSTANT)
	var vfx_style := _upper(eff.get("vfxStyle", "ARCANE"), "ARCANE")
	if not is_valid_vfx_style(vfx_style):
		vfx_style = "ARCANE"

	var raw_cond: Variant = eff.get("castCondition", null)
	var cond_dict: Dictionary = raw_cond if raw_cond is Dictionary else {}
	var cond_type := _upper(cond_dict.get("type", "NONE"), "NONE")
	if not (cond_type in CAST_CONDITION_TYPES):
		cond_type = "NONE"
	var cast_condition := {
		"type": cond_type,
		"value": _i(cond_dict.get("value", 0)),
		"faction": normalize_faction(_s(cond_dict.get("faction", ""))),
	}

	var cost_steps: Array = []
	var effect_steps: Array = []
	var total_parsed := 0
	for item in raw_steps:
		if not (item is Dictionary):
			continue
		if total_parsed >= MAX_STEPS:
			break
		var norm_step := _normalize_step(item as Dictionary)
		if _s(norm_step.get("role", ROLE_EFFECT)) == ROLE_COST:
			cost_steps.append(norm_step)
		else:
			effect_steps.append(norm_step)
		total_parsed += 1
	var steps: Array = []
	steps.append_array(cost_steps)
	steps.append_array(effect_steps)

	var target_slots: Array = []
	var seen_slot_ids: Dictionary = {}
	var raw_slots: Variant = eff.get("targetSlots", null)
	if raw_slots is Array:
		for s_item in raw_slots:
			if not (s_item is Dictionary):
				continue
			if target_slots.size() >= MAX_TARGET_SLOTS:
				break
			var sd: Dictionary = s_item
			var sid := _upper(sd.get("id", "T%d" % target_slots.size()), "T%d" % target_slots.size())
			if sid != "T0" and sid != "T1":
				sid = "T%d" % target_slots.size()
			if seen_slot_ids.has(sid):
				var alt := "T1" if sid == "T0" else "T0"
				if seen_slot_ids.has(alt):
					continue
				sid = alt
			seen_slot_ids[sid] = true
			var flt := _upper(sd.get("filter", "ENEMY_CREATURE"), "ENEMY_CREATURE")
			if not (flt in SLOT_FILTERS):
				flt = "ENEMY_CREATURE"
			var lbl := _s(sd.get("label", "")).strip_edges()
			if lbl.is_empty():
				lbl = slot_filter_label(flt)
			target_slots.append({
				"id": sid,
				"filter": flt,
				"label": lbl,
				"distinct": _b(sd.get("distinct", false)),
			})

	# Tự suy luận targetSlots nếu bị thiếu nhưng steps có dùng T0 / T1 / SWAP_LAND
	if target_slots.is_empty():
		var has_swap := false
		var uses_t0 := false
		var uses_t1 := false
		var t0_hostile := false
		var t1_hostile := false
		var t0_land_only := true
		var t1_land_only := true
		var t0_land_hostile := false
		var t1_land_hostile := false
		for st in steps:
			var eff_t := _s(st.get("effectType", ""))
			if eff_t == "SWAP_LAND":
				has_swap = true
			var is_land_step := (eff_t == "APPLY_LAND_STATUS" or eff_t == "CLEAR_LAND_STATUS")
			var land_host := _is_step_offensive_for_ui(st)
			var tm := _s(st.get("targetMode", ""))
			var host := is_step_hostile(st) or eff_t == "DISPEL"
			if tm == "T0" or tm == "ADJACENT_TO_T0":
				uses_t0 = true
				if host:
					t0_hostile = true
				if is_land_step:
					if land_host:
						t0_land_hostile = true
				else:
					t0_land_only = false
			elif tm == "T1":
				uses_t1 = true
				if host:
					t1_hostile = true
				if is_land_step:
					if land_host:
						t1_land_hostile = true
				else:
					t1_land_only = false
		if has_swap:
			target_slots.append({
				"id": "T0",
				"filter": "ALLY_LAND",
				"label": slot_filter_label("ALLY_LAND"),
				"distinct": false,
			})
			target_slots.append({
				"id": "T1",
				"filter": "ALLY_LAND",
				"label": slot_filter_label("ALLY_LAND"),
				"distinct": true,
			})
		else:
			if uses_t0:
				var f0 := ("ENEMY_LAND" if t0_land_hostile else "ALLY_LAND") if t0_land_only else ("ENEMY_CREATURE" if t0_hostile else "ALLY_CREATURE")
				target_slots.append({
					"id": "T0",
					"filter": f0,
					"label": slot_filter_label(f0),
					"distinct": false,
				})
			if uses_t1:
				var f1 := ("ENEMY_LAND" if t1_land_hostile else "ALLY_LAND") if t1_land_only else ("ENEMY_CREATURE" if t1_hostile else "ALLY_CREATURE")
				target_slots.append({
					"id": "T1",
					"filter": f1,
					"label": slot_filter_label(f1),
					"distinct": false,
				})

	return {
		"schemaVersion": SCHEMA_VERSION,
		"category": category,
		"vfxStyle": vfx_style,
		"castCondition": cast_condition,
		"targetSlots": target_slots,
		"steps": steps,
	}


static func _normalize_step(raw: Dictionary) -> Dictionary:
	var role := _upper(raw.get("role", ROLE_EFFECT), ROLE_EFFECT)
	if role != ROLE_COST:
		role = ROLE_EFFECT
	var run_if := _upper(raw.get("runIf", RUN_ALWAYS), RUN_ALWAYS)
	if role == ROLE_COST or not (run_if in [RUN_ALWAYS, RUN_ON_HIT, RUN_ON_KILL]):
		run_if = RUN_ALWAYS
	var eff_type := _upper(raw.get("effectType", ""), "")
	var target_mode := _upper(raw.get("targetMode", ""), "")
	if target_mode.is_empty():
		target_mode = _default_target_for_effect(eff_type)

	var step: Dictionary = {
		"role": role,
		"runIf": run_if,
		"effectType": eff_type,
		"targetMode": target_mode,
	}
	if raw.has("amount"):
		step["amount"] = _i(raw.get("amount", 0))
	if raw.has("armorPierce"):
		step["armorPierce"] = _b(raw.get("armorPierce", false))
	if raw.has("thresholdPct"):
		step["thresholdPct"] = _i(raw.get("thresholdPct", 0))
	if raw.has("fallbackDamage"):
		step["fallbackDamage"] = _i(raw.get("fallbackDamage", 0))
	if raw.has("stat"):
		step["stat"] = _upper(raw.get("stat", "ATK"), "ATK")
	if raw.has("op"):
		step["op"] = _upper(raw.get("op", "ADD"), "ADD")
	if raw.has("turns"):
		step["turns"] = _i(raw.get("turns", 0))
	if raw.has("status"):
		step["status"] = _upper(raw.get("status", ""), "")
	if eff_type == "APPLY_LAND_STATUS":
		var lst := _upper(raw.get("landStatus", LandState.LAND_HAZARD), LandState.LAND_HAZARD)
		if not LandState.is_valid_status(lst):
			lst = LandState.LAND_HAZARD
		step["landStatus"] = lst
	elif eff_type == "CLEAR_LAND_STATUS":
		var cls := _upper(raw.get("landStatus", ""), "")
		if not cls.is_empty() and cls != "DEBUFF" and cls != "BUFF" and cls != "ELEMENTAL" and not LandState.is_valid_status(cls):
			cls = ""
		step["landStatus"] = cls
	elif raw.has("landStatus"):
		step["landStatus"] = _upper(raw.get("landStatus", ""), "")
	if raw.has("value"):
		step["value"] = _i(raw.get("value", 0))
	if raw.has("charges"):
		step["charges"] = _i(raw.get("charges", 0))
	if raw.has("tag"):
		step["tag"] = _upper(raw.get("tag", ""), "")
	if raw.has("maxRemove"):
		step["maxRemove"] = _i(raw.get("maxRemove", 0))
	if raw.has("mode"):
		step["mode"] = _upper(raw.get("mode", "DELTA"), "DELTA")
	if raw.has("delta"):
		step["delta"] = _i(raw.get("delta", 0))
	if raw.has("restoreOncePerMatch"):
		step["restoreOncePerMatch"] = _b(raw.get("restoreOncePerMatch", false))
	if raw.has("faction"):
		step["faction"] = normalize_faction(_s(raw.get("faction", "")))
	if eff_type == "REVIVE":
		var pool := _upper(raw.get("revivePool", "SELF"), "SELF")
		if pool != "ENEMY" and pool != "ANY":
			pool = "SELF"
		step["revivePool"] = pool
		var raw_pct := _i(raw.get("hpPct", 100), 100)
		step["hpPct"] = clampi(raw_pct if raw_pct > 0 else 100, 1, 100)
		step["atkBonus"] = _i(raw.get("atkBonus", 0), 0)
		step["defBonus"] = _i(raw.get("defBonus", 0), 0)
	return step


static func _default_target_for_effect(eff_type: String) -> String:
	match eff_type:
		"DRAW", "REVIVE", "REVEAL_ZONE", "PEEK_AND_DISCARD", "SEARCH_DECK":
			return "SELF_PLAYER"
		"PAY_HERO_HP", "HEAL_HERO":
			return "SELF_HERO"
		"DAMAGE_HERO":
			return "ENEMY_HERO"
		"SACRIFICE_ALLY", "HEAL", "STAT_BUFF", "CLEANSE", "MODIFY_COOLDOWN":
			return "T0"
		_:
			return "T0"


static func _normalize_v1(eff: Dictionary, card_power: int) -> Dictionary:
	var raw_target := _upper(eff.get("target", "SINGLE_ENEMY"), "SINGLE_ENEMY")
	var target_slots: Array = []
	var step_target := "T0"
	match raw_target:
		"SINGLE_ENEMY":
			target_slots.append({
				"id": "T0",
				"filter": "ENEMY_CREATURE",
				"label": "1 Quái Địch",
				"distinct": false,
			})
			step_target = "T0"
		"SINGLE_ALLY":
			target_slots.append({
				"id": "T0",
				"filter": "ALLY_CREATURE",
				"label": "1 Đồng Minh",
				"distinct": false,
			})
			step_target = "T0"
		"ALL_ENEMIES":
			step_target = "ALL_ENEMIES"
		"ALL_ALLIES":
			step_target = "ALL_ALLIES"
		"NONE", "":
			step_target = "SELF_PLAYER"
		_:
			step_target = raw_target

	var status_type := _upper(eff.get("status", ""), "")
	var status_turns := _i(eff.get("status_turns", 0))
	var status_value := _i(eff.get("status_value", 0))
	var armor_pierce := _b(eff.get("armor_pierce", false))
	var heal_amt := _i(eff.get("heal", 0))
	var max_hp_buff := _i(eff.get("max_hp_buff", 0)) + _i(eff.get("shield", 0))
	var atk_buff := _i(eff.get("atk_buff", 0))
	var draw_amt := _i(eff.get("draw", 0))

	var steps: Array = []
	if card_power > 0:
		steps.append({
			"role": ROLE_EFFECT,
			"runIf": RUN_ALWAYS,
			"effectType": "DAMAGE",
			"targetMode": step_target,
			"amount": card_power,
			"armorPierce": armor_pierce,
		})
		if not status_type.is_empty():
			steps.append({
				"role": ROLE_EFFECT,
				"runIf": RUN_ALWAYS,
				"effectType": "APPLY_STATUS",
				"targetMode": step_target,
				"status": status_type,
				"turns": status_turns,
				"value": status_value,
				"charges": 0,
			})
	else:
		if max_hp_buff > 0:
			steps.append({
				"role": ROLE_EFFECT,
				"runIf": RUN_ALWAYS,
				"effectType": "STAT_BUFF",
				"targetMode": step_target,
				"stat": "MAX_HP",
				"amount": max_hp_buff,
				"turns": 0,
			})
		if heal_amt > 0:
			steps.append({
				"role": ROLE_EFFECT,
				"runIf": RUN_ALWAYS,
				"effectType": "HEAL",
				"targetMode": step_target,
				"amount": heal_amt,
			})
		if atk_buff > 0:
			steps.append({
				"role": ROLE_EFFECT,
				"runIf": RUN_ALWAYS,
				"effectType": "STAT_BUFF",
				"targetMode": step_target,
				"stat": "ATK",
				"amount": atk_buff,
				"turns": 0,
			})
		elif atk_buff < 0:
			steps.append({
				"role": ROLE_EFFECT,
				"runIf": RUN_ALWAYS,
				"effectType": "STAT_DEBUFF",
				"targetMode": step_target,
				"stat": "ATK",
				"op": "ADD",
				"amount": absi(atk_buff),
				"turns": 0,
			})
		if not status_type.is_empty():
			steps.append({
				"role": ROLE_EFFECT,
				"runIf": RUN_ALWAYS,
				"effectType": "APPLY_STATUS",
				"targetMode": step_target,
				"status": status_type,
				"turns": status_turns,
				"value": status_value,
				"charges": 0,
			})

	if draw_amt > 0:
		steps.append({
			"role": ROLE_EFFECT,
			"runIf": RUN_ALWAYS,
			"effectType": "DRAW",
			"targetMode": "SELF_PLAYER",
			"amount": draw_amt,
		})

	var vfx := "ARCANE"
	if status_type == StatusRegistry.BURN:
		vfx = "FIRE"
	elif status_type == StatusRegistry.POISON:
		vfx = "POISON"
	elif status_type == StatusRegistry.CHILL or status_type == StatusRegistry.WET:
		vfx = "ICE"
	elif status_type == StatusRegistry.SHOCK:
		vfx = "LIGHTNING"
	elif card_power <= 0 and (heal_amt > 0 or max_hp_buff > 0 or atk_buff > 0):
		vfx = "HOLY"

	return {
		"schemaVersion": SCHEMA_VERSION,
		"category": CATEGORY_INSTANT,
		"vfxStyle": vfx,
		"castCondition": {"type": "NONE", "value": 0, "faction": ""},
		"targetSlots": target_slots,
		"steps": steps,
	}


static func extract_primary_power(spec: Dictionary) -> int:
	var steps: Variant = spec.get("steps", [])
	if not (steps is Array):
		return 0
	for item in steps as Array:
		if not (item is Dictionary):
			continue
		var st: Dictionary = item
		if _s(st.get("role", ROLE_EFFECT)) == ROLE_COST:
			continue
		var eff_type := _s(st.get("effectType", ""))
		if eff_type == "DAMAGE" or eff_type == "DAMAGE_HERO":
			return maxi(0, _i(st.get("amount", 0)))
		if eff_type == "EXECUTE":
			return maxi(0, _i(st.get("fallbackDamage", 0)))
	return 0


static func is_step_offensive(step: Dictionary) -> bool:
	return _is_step_offensive_for_ui(step)


static func is_offensive(spec: Dictionary) -> bool:
	var steps: Variant = spec.get("steps", [])
	if not (steps is Array):
		return false
	for item in steps as Array:
		if not (item is Dictionary):
			continue
		var st: Dictionary = item
		if is_step_offensive(st):
			return true
	return false


static func get_vfx_style(card: CardDef) -> String:
	if card == null or not card.is_spell_card():
		return "ARCANE"
	var spec := card.get_spell_spec()
	return _s(spec.get("vfxStyle", "ARCANE"), "ARCANE")


static func _target_short_vi(target_mode: String, faction: String = "") -> String:
	match target_mode.to_upper():
		"T0":
			return "T0"
		"T1":
			return "T1"
		"ADJACENT_TO_T0":
			return "ô kề T0"
		"ALL_ENEMIES":
			return "tất cả địch"
		"ALL_ALLIES":
			return "tất cả đồng minh"
		"ALL_CREATURES":
			return "toàn sân"
		"ALL_ENEMY_LANDS":
			return "tất cả ô đất địch"
		"ALL_ALLY_LANDS":
			return "tất cả ô đất ta"
		"ALL_LANDS":
			return "tất cả ô đất"
		"FACTION_ALLIES":
			return "đồng minh %s" % faction_label(faction)
		"FACTION_ENEMIES":
			return "địch %s" % faction_label(faction)
		"LOWEST_HP_ALLY":
			return "đồng minh HP thấp nhất"
		"LOWEST_ATK_ALLY":
			return "đồng minh ATK thấp nhất"
		"LOWEST_DEF_ALLY":
			return "đồng minh DEF thấp nhất"
		"HIGHEST_ATK_ALLY":
			return "đồng minh ATK cao nhất"
		"LOWEST_HP_ENEMY":
			return "địch HP thấp nhất"
		"HIGHEST_ATK_ENEMY":
			return "địch ATK cao nhất"
		"LOWEST_DEF_ENEMY":
			return "địch DEF thấp nhất"
		"ENEMY_HERO":
			return "Chủ Tướng địch"
		"SELF_HERO":
			return "Chủ Tướng ta"
		"SELF_PLAYER":
			return "bạn"
		_:
			return target_mode


static func describe_vietnamese(spec: Dictionary) -> String:
	var parts := PackedStringArray()
	var cond: Variant = spec.get("castCondition", {})
	if cond is Dictionary:
		var ct := _upper((cond as Dictionary).get("type", "NONE"), "NONE")
		var cv := _i((cond as Dictionary).get("value", 0))
		var cf := _s((cond as Dictionary).get("faction", ""))
		match ct:
			"FROM_TURN":
				parts.append("[Từ L%d]" % maxi(1, cv))
			"MIN_ALLIES":
				parts.append("[≥%d đồng minh]" % maxi(1, cv))
			"HAS_FACTION":
				parts.append("[Có hệ %s]" % faction_label(cf))
			"HERO_HP_BELOW_PCT":
				parts.append("[HP tướng <%d%%]" % clampi(cv if cv > 0 else 50, 1, 100))

	var raw_steps: Variant = spec.get("steps", [])
	if raw_steps is Array:
		for item in raw_steps as Array:
			if not (item is Dictionary):
				continue
			var st: Dictionary = item
			var seg := _describe_step_vi(st)
			if not seg.is_empty():
				parts.append(seg)

	var text := "; ".join(parts)
	if text.is_empty():
		text = "Lá bài phép tùy chỉnh."
	else:
		text += "."
	if text.length() > MAX_DESC_LENGTH:
		text = text.substr(0, MAX_DESC_LENGTH - 3).strip_edges() + "..."
	return text


static func _describe_step_vi(st: Dictionary) -> String:
	var role := _upper(st.get("role", ROLE_EFFECT), ROLE_EFFECT)
	var run_if := _upper(st.get("runIf", RUN_ALWAYS), RUN_ALWAYS)
	var eff_type := _upper(st.get("effectType", ""), "")
	var tm := _target_short_vi(_s(st.get("targetMode", "T0"), "T0"), _s(st.get("faction", "")))
	var prefix := ""
	if role == ROLE_COST:
		prefix = "Trả giá: "
	elif run_if == RUN_ON_KILL:
		prefix = "Nếu hạ gục: "
	elif run_if == RUN_ON_HIT:
		prefix = "Nếu trúng: "

	var body := ""
	match eff_type:
		"PAY_HERO_HP":
			body = "mất %d HP tướng" % maxi(1, _i(st.get("amount", 0)))
		"SACRIFICE_ALLY":
			body = "hiến tế %s" % tm
		"DAMAGE":
			var pierce := " xuyên giáp" if _b(st.get("armorPierce", false)) else ""
			body = "gây %d ST%s lên %s" % [_i(st.get("amount", 0)), pierce, tm]
		"DAMAGE_HERO":
			body = "gây %d ST lên %s" % [_i(st.get("amount", 0)), tm]
		"EXECUTE":
			var raw_pct := _i(st.get("thresholdPct", 30), 30)
			var pct := clampi(raw_pct if raw_pct > 0 else 30, 1, 100)
			var fb := _i(st.get("fallbackDamage", 0))
			body = "kết liễu %s (≤%d%% HP)" % [tm, pct]
			if fb > 0:
				body += ", hoặc gây %d ST" % fb
		"HEAL":
			body = "hồi %d HP cho %s" % [_i(st.get("amount", 0)), tm]
		"HEAL_HERO":
			body = "hồi %d HP cho %s" % [_i(st.get("amount", 0)), tm]
		"STAT_BUFF":
			var stat_b := _upper(st.get("stat", "ATK"), "ATK")
			var stat_b_lbl := "HP tối đa" if stat_b == "MAX_HP" else stat_b
			var turns_b := _i(st.get("turns", 0))
			var dur_b := " (%dL)" % turns_b if turns_b > 0 else ""
			body = "+%d %s%s cho %s" % [_i(st.get("amount", 0)), stat_b_lbl, dur_b, tm]
		"STAT_DEBUFF":
			var stat_d := _upper(st.get("stat", "ATK"), "ATK")
			var op_d := _upper(st.get("op", "ADD"), "ADD")
			var turns_d := _i(st.get("turns", 0))
			var dur_d := " (%dL)" % turns_d if turns_d > 0 else ""
			if op_d == "SET":
				body = "đặt %s %s = %d%s" % [stat_d, tm, _i(st.get("amount", 0)), dur_d]
			else:
				body = "-%d %s%s lên %s" % [_i(st.get("amount", 0)), stat_d, dur_d, tm]
		"APPLY_STATUS":
			var st_code := _upper(st.get("status", ""), "")
			var st_lbl := StatusRegistry.get_label(st_code)
			var ch := _i(st.get("charges", 0))
			var tn := _i(st.get("turns", 0))
			var vl := _i(st.get("value", 0))
			if st_code == StatusRegistry.DAMAGE_IMMUNE or (st_code == StatusRegistry.SPELL_IMMUNE and ch > 0):
				body = "gây %s (%d lần) lên %s" % [st_lbl, maxi(1, ch), tm]
			elif vl > 0:
				body = "gây %s (%d/%dL) lên %s" % [st_lbl, vl, maxi(1, tn), tm]
			else:
				body = "gây %s (%dL) lên %s" % [st_lbl, maxi(1, tn), tm]
		"CLEANSE":
			var c_max := _i(st.get("maxRemove", 0))
			var c_tag := _s(st.get("tag", ""))
			var c_cnt := "tối đa %d " % c_max if c_max > 0 else ""
			var c_t := "(%s) " % c_tag if not c_tag.is_empty() else ""
			body = "thanh tẩy %shiệu ứng xấu %scho %s" % [c_cnt, c_t, tm]
		"DISPEL":
			var d_max := _i(st.get("maxRemove", 0))
			var d_tag := _s(st.get("tag", ""))
			var d_cnt := "tối đa %d " % d_max if d_max > 0 else ""
			var d_t := "(%s) " % d_tag if not d_tag.is_empty() else ""
			body = "xóa %sbuff %scủa %s" % [d_cnt, d_t, tm]
		"MODIFY_COOLDOWN":
			var m_mode := _upper(st.get("mode", "DELTA"), "DELTA")
			if m_mode == "RESET":
				var extra := " & mở lại 1 lần/trận" if _b(st.get("restoreOncePerMatch", false)) else ""
				body = "đặt lại hồi chiêu %s%s" % [tm, extra]
			else:
				var d := _i(st.get("delta", 0))
				var sign_str := "+%d" % d if d >= 0 else "%d" % d
				body = "%s lượt hồi chiêu %s" % [sign_str, tm]
		"BOUNCE":
			body = "đẩy %s về tay" % tm
		"DRAW":
			body = "rút %d lá" % maxi(1, _i(st.get("amount", 1), 1))
		"APPLY_LAND_STATUS":
			var lst := _upper(st.get("landStatus", LandState.LAND_HAZARD), LandState.LAND_HAZARD)
			var l_turns := maxi(1, _i(st.get("turns", 2), 2))
			var l_val := _i(st.get("value", LandState.get_default_value(lst)), LandState.get_default_value(lst))
			if lst == LandState.LAND_SEAL:
				body = "phong ấn %s (%dL)" % [tm, l_turns]
			elif lst == LandState.LAND_HAZARD:
				body = "đặt đất độc %s (%d ST/%dL)" % [tm, maxi(1, l_val if l_val > 0 else LandState.DEFAULT_HAZARD_DAMAGE), l_turns]
			elif StatusRegistry.is_elemental(lst):
				var el_def := StatusRegistry.get_default_value(lst)
				if lst == StatusRegistry.CHILL:
					body = "nhiễm %s lên %s (-%d ATK/%dL)" % [StatusRegistry.get_label(lst), tm, maxi(1, l_val if l_val > 0 else el_def), l_turns]
				elif el_def > 0:
					body = "nhiễm %s lên %s (%d ST/%dL)" % [StatusRegistry.get_label(lst), tm, maxi(1, l_val if l_val > 0 else el_def), l_turns]
				else:
					body = "nhiễm %s lên %s (%dL)" % [StatusRegistry.get_label(lst), tm, l_turns]
			else:
				var l_stat := "DEF" if _upper(st.get("stat", "ATK"), "ATK") == "DEF" else "ATK"
				body = "ban thánh địa %s (+%d %s/%dL)" % [tm, maxi(1, l_val if l_val > 0 else LandState.DEFAULT_BLESSING_VALUE), l_stat, l_turns]
		"CLEAR_LAND_STATUS":
			var cls := _upper(st.get("landStatus", ""), "")
			if cls == "DEBUFF":
				body = "thanh tẩy hiệu ứng xấu đất trên %s" % tm
			elif cls == "BUFF":
				body = "xóa thánh địa trên %s" % tm
			elif cls == "ELEMENTAL":
				body = "xóa hiệu ứng nguyên tố trên %s" % tm
			elif not cls.is_empty():
				body = "xóa %s trên %s" % [LandState.get_label(cls).to_lower(), tm]
			else:
				body = "xóa mọi hiệu ứng đất trên %s" % tm
		"SWAP_LAND":
			body = "hoán đổi vị trí quái giữa T0 & T1"
		"REVIVE":
			var r_pool := _upper(st.get("revivePool", "SELF"), "SELF")
			var pool_lbl := "mộ ta" if r_pool == "SELF" else ("mộ địch" if r_pool == "ENEMY" else "2 mộ")
			var r_pct := clampi(_i(st.get("hpPct", 100), 100), 1, 100)
			var r_atk := _i(st.get("atkBonus", 0), 0)
			var r_def := _i(st.get("defBonus", 0), 0)
			var bonus := ""
			if r_atk != 0:
				bonus += " +%d ATK" % r_atk if r_atk > 0 else " %d ATK" % r_atk
			if r_def != 0:
				bonus += " +%d DEF" % r_def if r_def > 0 else " %d DEF" % r_def
			body = "hồi sinh 1 quái từ %s (%d%% HP%s)" % [pool_lbl, r_pct, bonus]
		"REVEAL_ZONE":
			var rv_t := maxi(1, _i(st.get("turns", 1), 1))
			body = "xem bài trên tay đối thủ (%dL)" % rv_t
		"PEEK_AND_DISCARD":
			body = "xem bài địch và chọn bỏ 1 lá"
		"SEARCH_DECK":
			body = "tìm 1 lá từ kho bài lên tay"
		_:
			return ""
	return prefix + body


static func _s(v: Variant, fallback: String = "") -> String:
	return fallback if v == null else str(v)


static func _upper(v: Variant, fallback: String = "") -> String:
	var s := _s(v, "").strip_edges()
	return fallback if s.is_empty() else s.to_upper()


static func _i(v: Variant, fallback: int = 0) -> int:
	if v is int or v is float:
		return int(v)
	return fallback


static func _b(v: Variant, fallback: bool = false) -> bool:
	if v is bool:
		return v
	return fallback
