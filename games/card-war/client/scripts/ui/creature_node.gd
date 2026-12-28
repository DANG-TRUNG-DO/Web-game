class_name CreatureNode
extends Control

## Hiển thị 1 Quái vật trên ô Land (2D Cartoon, hoàn toàn Tiếng Việt).

signal creature_clicked(creature_id: String)
signal card_dropped_on_creature(hand_index: int, creature_id: String)
signal _anim_interrupted


class _AnimGate extends RefCounted:
	signal done
	var fired: bool = false

	func trigger() -> void:
		if not fired:
			fired = true
			done.emit()

var creature: CreatureInstance
var is_highlighted: bool = false
var highlight_color: Color = Color(1.0, 0.85, 0.25, 1.0)
var is_skill_ready: bool = false

var BASE_ANCHOR_POS: Vector2 = Vector2(108, 86)
var BASE_ANCHOR_SCALE: Vector2 = Vector2(1.14, 1.14)

var _skill_aura_back: _SkillReadyAuraBack
var _skill_sparks_front: _SkillReadySparksFront
var _sprite_anchor: Node2D
var _sprite: CreatureModelHost
var _highlight_panel: Panel
var _name_label: Label
var _hp_bar_bg: ColorRect
var _hp_bar_fill: ColorRect
var _hp_label: Label
var _stats_label: Label
const StatusVfxLayerScript = preload("res://scripts/ui/status_vfx_layer.gd")

var _status_label: Label
var _status_icon_bar: VBoxContainer
var _status_vfx: StatusVfxLayerScript
var _is_built: bool = false
var _is_dying: bool = false
var _is_summoning: bool = false
var _active_tween: Tween = null
var _anim_gen: int = 0
var has_3d_model_active: bool = false
var _arena_view_ref: ArenaView = null

# Trạng thái hiển thị tách biệt với CreatureInstance live để chỉ cập nhật UI sau khi animation chạy xong
var _has_display_state: bool = false
var _disp_hp: int = 0
var _disp_max_hp: int = 1
var _disp_atk: int = 0
var _disp_defense: int = 0
var _disp_shield: int = 0
var _disp_statuses: Array[Dictionary] = []
var _disp_has_attacked: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(80, 80)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not resized.is_connected(_update_responsive_layout):
		resized.connect(_update_responsive_layout)
	_build_ui()


func set_3d_model_active(active: bool, p_arena_view: ArenaView = null) -> void:
	has_3d_model_active = active
	_arena_view_ref = p_arena_view
	if _sprite_anchor != null:
		_sprite_anchor.visible = not active


func _trigger_3d_anim(anim_name: String, extra: Dictionary = {}) -> void:
	if has_3d_model_active and _arena_view_ref != null and creature != null:
		_arena_view_ref.play_creature_3d_anim(creature.team, creature.land_index, anim_name, extra)
	_update_responsive_layout()
	if creature != null:
		refresh_from_instance()


func setup(p_creature: CreatureInstance, display_snapshot: Dictionary = {}) -> void:
	creature = p_creature
	_is_dying = false
	_is_summoning = false
	is_skill_ready = false
	if not _is_built:
		_build_ui()
	if _skill_aura_back != null:
		_skill_aura_back.set_active(false, false)
	if _skill_sparks_front != null:
		_skill_sparks_front.set_active(false)
	_reset_anchor_transform()
	modulate = Color.WHITE
	_sprite.setup(
		creature.def.sprite_key,
		creature.def.faction,
		1.0 if creature.team == GameState.TEAM_PLAYER else -1.0,
		creature.def.artwork_path,
		{
			"idle": creature.def.anim_idle,
			"attack": creature.def.anim_attack,
			"hit": creature.def.anim_hit,
			"death": creature.def.anim_death,
			"skill_ready": creature.def.anim_skill_ready,
			"skill_cast": creature.def.anim_skill_cast,
			"summon": creature.def.anim_summon,
			"buff": creature.def.anim_buff,
		}
	)
	if display_snapshot.is_empty():
		refresh_from_instance()
	else:
		apply_display_snapshot(display_snapshot)
	_update_responsive_layout()


func _build_ui() -> void:
	if _is_built:
		return
	_is_built = true

	_highlight_panel = Panel.new()
	_highlight_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_panel.visible = false
	add_child(_highlight_panel)

	_skill_aura_back = _SkillReadyAuraBack.new()
	_skill_aura_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_aura_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_aura_back.visible = false
	add_child(_skill_aura_back)

	_sprite_anchor = Node2D.new()
	_sprite_anchor.position = BASE_ANCHOR_POS
	_sprite_anchor.scale = BASE_ANCHOR_SCALE
	add_child(_sprite_anchor)

	_sprite = CreatureModelHost.new()
	_sprite_anchor.add_child(_sprite)

	_skill_sparks_front = _SkillReadySparksFront.new()
	_skill_sparks_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_sparks_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_sparks_front.visible = false
	add_child(_skill_sparks_front)

	_name_label = Label.new()
	_name_label.position = Vector2(4, 156)
	_name_label.size = Vector2(208, 10)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.add_theme_font_size_override("font_size", 6)
	_name_label.add_theme_color_override("font_color", Color.WHITE)
	_name_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_name_label.add_theme_constant_override("outline_size", 2)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.z_index = 20
	add_child(_name_label)

	_hp_bar_bg = ColorRect.new()
	_hp_bar_bg.name = "HpLineBg"
	_hp_bar_bg.position = Vector2(24, 154)
	_hp_bar_bg.custom_minimum_size = Vector2(168, 2)
	_hp_bar_bg.size = Vector2(168, 2)
	_hp_bar_bg.color = Color(0.14, 0.12, 0.18, 0.95)
	_hp_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_bar_bg)

	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.name = "HpLineFill"
	_hp_bar_fill.position = Vector2.ZERO
	_hp_bar_fill.size = Vector2(168, 2)
	_hp_bar_fill.color = Color(0.24, 0.82, 0.42)
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_bg.add_child(_hp_bar_fill)

	_hp_label = Label.new()
	_hp_label.position = Vector2(14, 158)
	_hp_label.size = Vector2(188, 13)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 7)
	_hp_label.add_theme_color_override("font_color", Color.WHITE)
	_hp_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_hp_label.add_theme_constant_override("outline_size", 2)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_label)

	_stats_label = Label.new()
	_stats_label.position = Vector2(4, 171)
	_stats_label.size = Vector2(208, 13)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 6)
	_stats_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	_stats_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_stats_label.add_theme_constant_override("outline_size", 2)
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stats_label)

	_status_label = Label.new()
	_status_label.position = Vector2(4, 184)
	_status_label.size = Vector2(208, 13)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 6)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.70, 0.35))
	_status_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	_status_label.add_theme_constant_override("outline_size", 2)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_label)

	_status_icon_bar = VBoxContainer.new()
	_status_icon_bar.name = "StatusIconBar"
	_status_icon_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	_status_icon_bar.add_theme_constant_override("separation", 2)
	_status_icon_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_icon_bar.z_index = 25
	_status_icon_bar.visible = false
	add_child(_status_icon_bar)

	_status_vfx = StatusVfxLayerScript.new()
	_status_vfx.name = "StatusVfxLayer"
	_status_vfx.target_kind = StatusVfxLayerScript.TARGET_CREATURE
	_status_vfx.z_index = 18
	_status_vfx.visible = false
	add_child(_status_vfx)

	_update_responsive_layout()


func _update_responsive_layout() -> void:
	if not _is_built or size.x <= 1.0 or size.y <= 1.0:
		return
	var w := size.x
	var h := size.y

	const STATUS_RAIL_W := 26.0
	if _status_icon_bar != null:
		_status_icon_bar.position = Vector2(maxf(0.0, w - STATUS_RAIL_W), 4.0)
		_status_icon_bar.size = Vector2(STATUS_RAIL_W, maxf(24.0, h - 56.0))

	var bar_w := maxf(40.0, w * 0.78)
	_hp_bar_bg.position = Vector2((w - bar_w) * 0.5, maxf(18.0, h - 50.0))
	_hp_bar_bg.custom_minimum_size = Vector2(bar_w, 3.0)
	_hp_bar_bg.size = Vector2(bar_w, 3.0)
	if _has_display_state or creature != null:
		var ratio := clampf(_get_display_hp_ratio(), 0.0, 1.0)
		_hp_bar_fill.size = Vector2(bar_w * ratio, 3.0)
	else:
		_hp_bar_fill.size = Vector2(bar_w, 3.0)

	_name_label.position = Vector2(4.0, maxf(21.0, h - 46.0))
	_name_label.size = Vector2(maxf(20.0, w - 8.0), 10.0)

	_hp_label.position = Vector2(4.0, maxf(31.0, h - 36.0))
	_hp_label.size = Vector2(maxf(20.0, w - 8.0), 11.0)

	_stats_label.position = Vector2(4.0, maxf(42.0, h - 25.0))
	_stats_label.size = Vector2(maxf(20.0, w - 8.0), 11.0)

	_status_label.position = Vector2(4.0, maxf(53.0, h - 14.0))
	_status_label.size = Vector2(maxf(20.0, w - 8.0), 11.0)

	# Vùng an toàn cho model: từ trên (14px) đến phía trên thanh HP (h - 54px), không đè lên HP bar và tên bên dưới.
	# Kích thước max (100%) bị giới hạn chặt bởi kích thước ô đặt thẻ; đáy (chân) model luôn cố định tại bottom_y.
	const MODEL_REF_SPAN := 112.0
	const MODEL_HALF_H := 56.0
	var top_y := 6.0
	var bottom_y := maxf(top_y + 24.0, h - 54.0)
	var avail_h := maxf(24.0, bottom_y - top_y)
	var avail_w := maxf(24.0, w - STATUS_RAIL_W - 8.0)
	var max_scale := minf(avail_w / MODEL_REF_SPAN, avail_h / MODEL_REF_SPAN)
	var model_factor := creature.def.get_model_scale_factor() if (creature != null and creature.def != null) else 1.0
	var final_scale := maxf(0.18, max_scale * model_factor)
	BASE_ANCHOR_POS = Vector2(w * 0.5, bottom_y - MODEL_HALF_H * final_scale)
	BASE_ANCHOR_SCALE = Vector2(final_scale, final_scale)

	if _sprite_anchor != null and (_active_tween == null or not _active_tween.is_valid()):
		_sprite_anchor.position = BASE_ANCHOR_POS
		_sprite_anchor.scale = BASE_ANCHOR_SCALE
	if _status_vfx != null:
		_status_vfx.position = BASE_ANCHOR_POS
		_status_vfx.set_area(Vector2(avail_w, avail_h))


static func capture_snapshot(inst: CreatureInstance) -> Dictionary:
	if inst == null:
		return {}
	var cloned_statuses: Array[Dictionary] = []
	for s in inst.statuses:
		cloned_statuses.append(s.duplicate(true))
	return {
		"hp": inst.hp,
		"max_hp": inst.max_hp,
		"atk": inst.get_effective_atk(),
		"defense": inst.get_effective_defense(),
		"shield": inst.shield,
		"statuses": cloned_statuses,
		"has_attacked": inst.has_attacked_this_turn,
	}


func _get_display_hp_ratio() -> float:
	if _has_display_state:
		if _disp_max_hp <= 0:
			return 0.0
		return float(_disp_hp) / float(_disp_max_hp)
	return creature.hp_ratio() if creature != null else 1.0


func refresh_from_instance() -> void:
	if creature == null or not _is_built:
		return
	apply_display_snapshot(capture_snapshot(creature))


func apply_display_snapshot(snap: Dictionary) -> void:
	if creature == null or not _is_built:
		return
	if not _has_display_state:
		_disp_hp = creature.hp
		_disp_max_hp = creature.max_hp
		_disp_atk = creature.get_effective_atk()
		_disp_defense = creature.get_effective_defense()
		_disp_shield = creature.shield
		_disp_statuses = []
		for s in creature.statuses:
			_disp_statuses.append(s.duplicate(true))
		_disp_has_attacked = creature.has_attacked_this_turn
		_has_display_state = true

	if snap.has("max_hp"):
		_disp_max_hp = int(snap["max_hp"])
	if snap.has("hp"):
		_disp_hp = maxi(0, int(snap["hp"]))
	if snap.has("atk"):
		_disp_atk = int(snap["atk"])
	if snap.has("defense"):
		_disp_defense = int(snap["defense"])
	if snap.has("shield"):
		_disp_shield = maxi(0, int(snap["shield"]))
	if snap.has("statuses"):
		var raw_statuses: Array = snap["statuses"]
		_disp_statuses = []
		for s in raw_statuses:
			if s is Dictionary:
				_disp_statuses.append(s.duplicate(true))
	if snap.has("has_attacked"):
		_disp_has_attacked = bool(snap["has_attacked"])

	_apply_display_ui()


func apply_display_delta(delta: Dictionary) -> void:
	if creature == null or not _is_built:
		return
	if not _has_display_state:
		apply_display_snapshot(capture_snapshot(creature))
	if delta.has("hp_dmg"):
		_disp_hp = maxi(0, _disp_hp - int(delta["hp_dmg"]))
	if delta.has("shield_abs"):
		_disp_shield = maxi(0, _disp_shield - int(delta["shield_abs"]))
	if delta.has("heal"):
		_disp_hp = mini(_disp_max_hp, _disp_hp + int(delta["heal"]))
	if delta.has("shield"):
		_disp_shield = maxi(0, _disp_shield + int(delta["shield"]))
	if delta.has("stat_name"):
		var st_name := str(delta["stat_name"]).to_upper()
		var amt := int(delta.get("amount", 0))
		if st_name == "ATK":
			_disp_atk = maxi(1, _disp_atk + amt)
		elif st_name == "DEF":
			_disp_defense = maxi(0, _disp_defense + amt)
		elif st_name == "MAX_HP":
			_disp_max_hp = maxi(1, _disp_max_hp + amt)
			_disp_hp = mini(_disp_max_hp, _disp_hp + amt)
	if delta.has("add_status"):
		var st_info: Dictionary = delta["add_status"]
		var st_type := str(st_info.get("type", ""))
		var st_turns := int(st_info.get("turns", 0))
		var st_charges := int(st_info.get("charges", 0))
		var updated := false
		for i in range(_disp_statuses.size()):
			if str(_disp_statuses[i].get("type", "")) == st_type:
				_disp_statuses[i]["turns"] = maxi(int(_disp_statuses[i].get("turns", 0)), st_turns)
				_disp_statuses[i]["charges"] = maxi(int(_disp_statuses[i].get("charges", 0)), st_charges)
				updated = true
				break
		if not updated and not st_type.is_empty():
			_disp_statuses.append({"type": st_type, "turns": st_turns, "charges": st_charges})
	if delta.has("remove_statuses"):
		var raw_rm: Variant = delta["remove_statuses"]
		if raw_rm is Array:
			var rm_set: Dictionary = {}
			for rm in raw_rm as Array:
				rm_set[str(rm).to_upper()] = true
			var kept: Array[Dictionary] = []
			for s in _disp_statuses:
				if not rm_set.has(str(s.get("type", "")).to_upper()):
					kept.append(s)
			_disp_statuses = kept
	_apply_display_ui()


func _apply_display_ui() -> void:
	if creature == null or not _is_built:
		return

	_name_label.text = creature.def.display_name
	var ratio := clampf(_get_display_hp_ratio(), 0.0, 1.0)
	_hp_bar_fill.size = Vector2(_hp_bar_bg.size.x * ratio, _hp_bar_bg.size.y)
	if ratio > 0.5:
		_hp_bar_fill.color = Color(0.24, 0.82, 0.42)
	elif ratio > 0.25:
		_hp_bar_fill.color = Color(0.96, 0.72, 0.20)
	else:
		_hp_bar_fill.color = Color(0.92, 0.26, 0.26)

	var shield_part := " [+%d GIÁP]" % _disp_shield if _disp_shield > 0 else ""
	_hp_label.text = "HP %d/%d%s" % [_disp_hp, _disp_max_hp, shield_part]
	_stats_label.text = "ATK %d | DEF %d | %s" % [_disp_atk, _disp_defense, creature.def.faction]

	if _status_icon_bar != null:
		for ch in _status_icon_bar.get_children():
			ch.queue_free()

	var vfx_codes: Array[String] = []
	if _disp_statuses.is_empty():
		_status_label.text = "Đã đánh" if _disp_has_attacked else ""
		if _status_icon_bar != null:
			_status_icon_bar.visible = false
	else:
		var chips := PackedStringArray()
		for s in _disp_statuses:
			var st_type := str(s.get("type", "")).to_upper()
			var st_turns := int(s.get("turns", 0))
			var st_charges := int(s.get("charges", 0))
			var st_val := int(s.get("value", 0))
			if not st_type.is_empty():
				vfx_codes.append(st_type)
			var suffix := "(%d)" % st_turns if st_turns > 0 else ("(%d lần)" % st_charges if st_charges > 0 else "")
			var label := StatusRegistry.get_label(st_type)
			chips.append("%s%s" % [label, suffix])
			if _status_icon_bar != null:
				_status_icon_bar.add_child(_make_status_icon_badge(st_type, st_turns, st_charges, st_val))
		_status_label.text = "Đã đánh" if _disp_has_attacked else ""
		if _status_icon_bar != null:
			_status_icon_bar.visible = not vfx_codes.is_empty()
	if _status_vfx != null:
		_status_vfx.set_statuses(vfx_codes)

	tooltip_text = "%s [%s]\nHP: %d/%d  |  ATK: %d  |  DEF: %d\n• Nội tại (%s): %s\n• Kĩ năng (%s): %s" % [
		creature.def.display_name, creature.def.faction,
		_disp_hp, _disp_max_hp, _disp_atk, _disp_defense,
		creature.def.passive_name, creature.def.passive_description,
		creature.def.skill_name, creature.def.skill_description
	]

	if not _is_dying:
		modulate = Color.WHITE


func _make_custom_tooltip(for_text: String) -> Object:
	var is_ally := creature != null and creature.team == GameState.TEAM_PLAYER
	var ico := "heart" if is_ally else "trophy"
	var accent := CartoonUITheme.ACCENT_GREEN if is_ally else CartoonUITheme.ACCENT_RED
	return CartoonUITheme.make_rich_tooltip(for_text, ico, accent)


func _make_status_icon_badge(st_type: String, turns: int, charges: int, val: int) -> PanelContainer:
	var col := StatusVfxLayerScript.get_effect_color(st_type)
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.88)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = col
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 2
	sb.content_margin_right = 3
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 2)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.add_child(hb)

	var tex := StatusVfxLayerScript.get_icon_texture(st_type)
	if tex != null:
		var ico := TextureRect.new()
		ico.texture = tex
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.custom_minimum_size = Vector2(8, 8)
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ico)

	var count_txt := "%d" % turns if turns > 0 else ("%d×" % charges if charges > 0 else "")
	if not count_txt.is_empty() or tex == null:
		var lbl := Label.new()
		lbl.text = count_txt if tex != null else ("%s %s" % [StatusRegistry.get_label(st_type), count_txt]).strip_edges()
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", col.lightened(0.22))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lbl)

	var desc_extra := ""
	if val > 0:
		if st_type == StatusRegistry.CHILL:
			desc_extra = " (-%d ATK)" % val
		elif st_type == StatusRegistry.VULNERABLE or st_type == StatusRegistry.FORTIFY:
			desc_extra = " (%d%%)" % val
		else:
			desc_extra = " (%d/lượt)" % val
	var turn_tip := "(%d lượt)" % turns if turns > 0 else ("(%d lần)" % charges if charges > 0 else "")
	badge.tooltip_text = ("%s%s %s" % [StatusRegistry.get_label(st_type), desc_extra, turn_tip]).strip_edges()
	return badge


func set_highlight(active: bool, color: Color = Color(1.0, 0.85, 0.25, 1.0)) -> void:
	is_highlighted = active
	highlight_color = color
	_highlight_panel.visible = active
	if not active:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, 0.16)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = color
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	_highlight_panel.add_theme_stylebox_override("panel", style)


func set_skill_ready(ready: bool) -> void:
	var prev_ready := is_skill_ready
	var effective := ready and not _is_dying and creature != null and creature.is_alive()
	is_skill_ready = effective
	# Không chạy hào quang đứng yên vĩnh viễn — chỉ chạy 1 nhịp animation Reload Kĩ Năng khi vừa chuyển sang sẵn sàng
	if _skill_aura_back != null:
		_skill_aura_back.set_active(false, false)
	if _skill_sparks_front != null:
		_skill_sparks_front.set_active(false)
	if effective and not prev_ready and is_inside_tree():
		call_deferred("_trigger_skill_ready_anim_if_idle")


func _trigger_skill_ready_anim_if_idle() -> void:
	if not is_instance_valid(self) or not is_inside_tree() or _is_dying or _is_summoning or not is_skill_ready:
		return
	play_skill_ready_anim()


func play_skill_ready_anim() -> void:
	if not is_inside_tree() or _sprite == null or _is_dying or _is_summoning:
		return
	if _active_tween != null and _active_tween.is_valid():
		return
	_reset_anchor_transform()
	var my_gen := _anim_gen
	_sprite.set_anim_state("SkillReady")
	var style := creature.def.anim_skill_ready if (creature != null and creature.def != null) else 1
	var tw := create_tween()
	_active_tween = tw
	match style:
		2: # Xoay năng lượng bùng nổ
			_sprite_anchor.modulate = Color(0.85, 1.80, 2.25, 1.0)
			tw.tween_property(_sprite_anchor, "rotation", TAU, 0.30).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.16, 0.15)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.14)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.16)
		3: # Gầm gừ gồng khí thế
			_sprite_anchor.modulate = Color(2.0, 1.25, 0.72, 1.0)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.18, 0.84), 0.11).set_ease(Tween.EASE_OUT)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.22, 0.13).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -10.0), 0.13)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.14)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.14)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.14)
		_: # 1: Bừng sáng tụ năng (mặc định)
			_sprite_anchor.modulate = Color(1.85, 1.65, 0.88, 1.0)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -14.0), 0.12).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.15, 0.12)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.16).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.16)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.16)
	if not await _await_tween(tw, my_gen):
		return
	await _finish_anim_to_idle(my_gen)


func play_skill_cast_anim(skill_name: String, fx_layer: Node) -> void:
	if not is_inside_tree() or _sprite == null:
		return
	set_skill_ready(false)
	_reset_anchor_transform()
	var my_gen := _anim_gen
	_sprite.set_anim_state("SkillCast")
	_trigger_3d_anim("Skill")
	var fx_pos := get_fx_center()
	CombatVfx.spawn_skill_cast_burst(fx_layer, fx_pos)
	FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -32), "✦ %s!" % skill_name, Color(1.0, 0.90, 0.26))

	var style := creature.def.anim_skill_cast if (creature != null and creature.def != null) else 1
	var tw := create_tween()
	_active_tween = tw
	match style:
		2: # Triệu hồi pháp trận xoay
			_sprite_anchor.modulate = Color(0.90, 1.65, 2.35, 1.0)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -24.0), 0.13).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "rotation", -0.18, 0.13)
			tw.tween_property(_sprite_anchor, "rotation", 0.18, 0.13)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.22, 0.13)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.14).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.14)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.14)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.14)
		3: # Nộ khí xung thiên
			_sprite_anchor.modulate = Color(2.35, 0.92, 0.72, 1.0)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.24, 0.78), 0.11).set_ease(Tween.EASE_OUT)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.36, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -18.0), 0.14)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.16).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.16)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.16)
		_: # 1: Bùng nổ hào quang (mặc định)
			_sprite_anchor.modulate = Color(1.95, 1.75, 0.85, 1.0)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -20.0), 0.12).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.22, 1.22), 0.12).set_ease(Tween.EASE_OUT)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.16).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.16).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.16)
	if not await _await_tween(tw, my_gen):
		return
	await _finish_anim_to_idle(my_gen)


func get_fx_center() -> Vector2:
	return _sprite_anchor.global_position


func _kill_active_tween() -> void:
	_anim_gen += 1
	_is_summoning = false
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	_anim_interrupted.emit()


func _snap_anchor_to_rest() -> void:
	if _sprite_anchor != null:
		_sprite_anchor.position = BASE_ANCHOR_POS
		_sprite_anchor.scale = BASE_ANCHOR_SCALE
		_sprite_anchor.rotation = 0.0
		_sprite_anchor.modulate = Color.WHITE


func _reset_anchor_transform() -> void:
	_kill_active_tween()
	_snap_anchor_to_rest()


func _await_tween(tw: Tween, gen: int) -> bool:
	if tw == null or not tw.is_valid() or not is_inside_tree() or gen != _anim_gen:
		return false
	var gate := _AnimGate.new()
	tw.finished.connect(gate.trigger, CONNECT_ONE_SHOT)
	_anim_interrupted.connect(gate.trigger, CONNECT_ONE_SHOT)
	tree_exiting.connect(gate.trigger, CONNECT_ONE_SHOT)
	await gate.done
	if is_instance_valid(tw) and tw.finished.is_connected(gate.trigger):
		tw.finished.disconnect(gate.trigger)
	if _anim_interrupted.is_connected(gate.trigger):
		_anim_interrupted.disconnect(gate.trigger)
	if tree_exiting.is_connected(gate.trigger):
		tree_exiting.disconnect(gate.trigger)
	return is_instance_valid(self) and is_inside_tree() and gen == _anim_gen


func _finish_anim_to_idle(gen: int) -> void:
	if not is_instance_valid(self) or not is_inside_tree() or gen != _anim_gen:
		return
	if _sprite != null:
		await _sprite.wait_current_anim_finished()
	if not is_instance_valid(self) or not is_inside_tree() or gen != _anim_gen:
		return
	_active_tween = null
	_snap_anchor_to_rest()
	if creature != null and creature.is_alive() and not _is_dying and _sprite != null:
		_sprite.set_anim_state("Idle")


func play_attack_anim(target_global_pos: Vector2) -> void:
	if _sprite == null or not is_inside_tree():
		return
	_reset_anchor_transform()
	var my_gen := _anim_gen
	_sprite.set_anim_state("Attack")
	_trigger_3d_anim("Attack")

	var dir := (target_global_pos - _sprite_anchor.global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2(0.0, -1.0 if (creature != null and creature.team == GameState.TEAM_PLAYER) else 1.0)
	var tilt_sign := 1.0 if (creature == null or creature.team == GameState.TEAM_PLAYER) else -1.0

	var atk_style := creature.def.anim_attack if (creature != null and creature.def != null) else 1
	var strike_tw := create_tween()
	_active_tween = strike_tw
	match atk_style:
		2: # Nhảy bổ đập xuống
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 18.0 + Vector2(0.0, -48.0), 0.13).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.86, 1.18), 0.13)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", -0.14 * tilt_sign, 0.13)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 70.0 + Vector2(0.0, 6.0), 0.11).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.26, 0.78), 0.11)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", 0.20 * tilt_sign, 0.11)
		3: # Xoay lốc 360°
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - dir * 10.0, 0.06).set_ease(Tween.EASE_OUT)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 74.0, 0.20).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", TAU * tilt_sign, 0.20)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.14, 1.14), 0.20)
		4: # Liên hoàn 2 nhịp (Cận chiến)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 56.0 + Vector2(-10.0, 0.0), 0.09).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", -0.18 * tilt_sign, 0.09)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 14.0, 0.07)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 72.0 + Vector2(10.0, 0.0), 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.20, 0.86), 0.10)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", 0.22 * tilt_sign, 0.10)
		5: # Bổ nhào từ trên cao (Quái bay)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - dir * 16.0 + Vector2(0.0, -52.0), 0.13).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", -0.24 * tilt_sign, 0.13)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 76.0 + Vector2(0.0, 8.0), 0.12).set_ease(Tween.EASE_IN)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", 0.32 * tilt_sign, 0.12)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.20, 0.85), 0.12)
		6: # Sóng cuộn lao tới (Thủy quái)
			var perp := Vector2(-dir.y, dir.x)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 24.0 + perp * 16.0, 0.08)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 50.0 - perp * 16.0, 0.08)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 70.0, 0.09).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.22, 0.84), 0.09)
		7: # Giáng búa rung chấn (Khổng lồ / Sức mạnh)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - dir * 12.0 + Vector2(0.0, -28.0), 0.16).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.18, 1.24), 0.16)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 64.0 + Vector2(0.0, 12.0), 0.11).set_ease(Tween.EASE_IN)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.38, 0.70), 0.11)
		8: # Bắn chưởng tầm xa (Đánh xa / Phép)
			strike_tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.16, 0.12)
			strike_tw.parallel().tween_property(_sprite_anchor, "modulate", Color(1.5, 1.8, 2.3, 1.0), 0.12)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - dir * 22.0, 0.09).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.90, 1.12), 0.09)
			strike_tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.12)
		9: # Chớp nhoáng tốc biến (Tốc độ nhanh)
			strike_tw.tween_property(_sprite_anchor, "modulate:a", 0.20, 0.05)
			strike_tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 78.0, 0.07)
			strike_tw.tween_property(_sprite_anchor, "modulate:a", 1.0, 0.05)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.24, 0.84), 0.05)
		_: # 1: Lao tới húc (mặc định)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - dir * 14.0, 0.08).set_ease(Tween.EASE_OUT)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.90, 1.10), 0.08)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", -0.10 * tilt_sign, 0.08)
			strike_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + dir * 66.0, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			strike_tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.16, 0.88), 0.11)
			strike_tw.parallel().tween_property(_sprite_anchor, "rotation", 0.16 * tilt_sign, 0.11)
	if not await _await_tween(strike_tw, my_gen):
		return

	# 3) Hồi về vị trí cũ và chờ toàn bộ animation tấn công kết thúc hoàn toàn trước khi mục tiêu nhận sát thương
	if is_instance_valid(self) and is_inside_tree():
		if atk_style == 3:
			_sprite_anchor.rotation = 0.0
		var recover_tw := create_tween()
		_active_tween = recover_tw
		recover_tw.set_parallel(true)
		recover_tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.17).set_ease(Tween.EASE_IN_OUT)
		recover_tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.17).set_ease(Tween.EASE_IN_OUT)
		recover_tw.tween_property(_sprite_anchor, "rotation", 0.0, 0.17).set_ease(Tween.EASE_IN_OUT)
		recover_tw.tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.17).set_ease(Tween.EASE_IN_OUT)
		if not await _await_tween(recover_tw, my_gen):
			return
		await _finish_anim_to_idle(my_gen)


func play_hit_anim(hp_dmg: int, shield_abs: int, source_type: String, fx_layer: Node) -> void:
	if _sprite == null or not is_inside_tree():
		return
	_reset_anchor_transform()
	var my_gen := _anim_gen
	_sprite.set_anim_state("Hit")
	_sprite.trigger_hit_flash()
	_trigger_3d_anim("Hit")

	var blocked: bool = shield_abs > 0 and hp_dmg == 0
	var fx_pos := get_fx_center()
	CombatVfx.spawn_hit_impact(fx_layer, fx_pos, source_type, blocked)

	if blocked:
		FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -28), "CHẶN %d" % shield_abs, Color(0.45, 0.88, 1.0))
	elif hp_dmg > 0:
		var prefix := ""
		var col := Color(1.0, 0.32, 0.28)
		if source_type == "BURN":
			prefix = "CHÁY "
			col = Color(1.0, 0.56, 0.16)
		elif source_type == "POISON":
			prefix = "ĐỘC "
			col = Color(0.68, 0.38, 1.0)
		elif source_type == "SHOCK":
			prefix = "ĐIỆN "
			col = Color(0.98, 0.90, 0.30)
		FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -28), "%s-%d" % [prefix, hp_dmg], col)

	var knock_y := -15.0 if (creature != null and creature.team == GameState.TEAM_ENEMY) else 15.0
	var knock_vec := Vector2(0.0, knock_y)
	_sprite_anchor.modulate = Color(0.65, 1.75, 2.2, 1.0) if blocked else Color(2.15, 0.52, 0.48, 1.0)

	var hit_style := creature.def.anim_hit if (creature != null and creature.def != null) else 1
	var tw := create_tween()
	_active_tween = tw
	match hit_style:
		2: # Hất tung lên cao
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-8.0, -30.0) + knock_vec * 0.5, 0.09).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "rotation", -0.28, 0.09)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.90, 1.15), 0.09)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, 5.0), 0.09).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.16, 0.84), 0.09)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.09).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.09)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.09)
		3: # Choáng váng lảo đảo
			tw.tween_property(_sprite_anchor, "rotation", -0.32, 0.07)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-12.0, 0.0), 0.07)
			tw.tween_property(_sprite_anchor, "rotation", 0.28, 0.08)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(12.0, 0.0), 0.08)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)
			tw.tween_property(_sprite_anchor, "rotation", -0.14, 0.07)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-6.0, 0.0), 0.07)
			tw.tween_property(_sprite_anchor, "rotation", 0.0, 0.08)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.08)
		4: # Ép bẹp chịu lực
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.38, 0.60), 0.07).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, 16.0), 0.07)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.86, 1.16), 0.09).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -6.0), 0.09)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.09).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.09)
		5: # Chệch cánh chao đảo (Quái bay)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec + Vector2(-12.0, -18.0), 0.09)
			tw.parallel().tween_property(_sprite_anchor, "rotation", -0.34, 0.09)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(10.0, -10.0), 0.09)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.22, 0.09)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.10)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.10)
		6: # Dạt sóng lắc mềm (Thủy quái)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec * 1.2 + Vector2(-10.0, 6.0), 0.10).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.84, 1.18), 0.10)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(6.0, -4.0), 0.09)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.10)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.10)
		7: # Đứng vững rung nhẹ (Khổng lồ / Sức mạnh)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-4.0, 2.0), 0.05)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(4.0, 2.0), 0.05)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.09)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.09)
		8: # Lệch pha chớp nhòe (Phép / Tốc độ)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-14.0, 0.0), 0.06)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(0.7, 1.4, 2.2, 0.35), 0.06)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(14.0, 0.0), 0.07)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(1.5, 0.8, 2.0, 0.85), 0.07)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.09)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.09)
		9: # Lộn ngược bật dậy (Cận chiến / Nhanh)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec + Vector2(-14.0, -12.0), 0.10)
			tw.parallel().tween_property(_sprite_anchor, "rotation", -0.52, 0.10)
			tw.tween_property(_sprite_anchor, "rotation", 0.12, 0.09)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.09)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.09)
		_: # 1: Giật lùi + bẹp nhẹ + lắc ngang mạnh (mặc định)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec + Vector2(-12.0, 0.0), 0.05).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.20, 0.80), 0.05)
			tw.parallel().tween_property(_sprite_anchor, "rotation", -0.17, 0.05)

			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec * 0.65 + Vector2(11.0, 0.0), 0.05)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.90, 1.10), 0.05)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.14, 0.05)

			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + knock_vec * 0.30 + Vector2(-7.0, 0.0), 0.05)
			tw.parallel().tween_property(_sprite_anchor, "rotation", -0.08, 0.05)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.10)

			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.10).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.10).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.10).set_ease(Tween.EASE_OUT)
	if not await _await_tween(tw, my_gen):
		return
	await _finish_anim_to_idle(my_gen)


func play_summon_anim() -> void:
	if not is_inside_tree() or _sprite == null or _is_dying:
		return
	_reset_anchor_transform()
	_is_summoning = true
	var my_gen := _anim_gen
	_sprite.set_anim_state("Summon")
	_trigger_3d_anim("Summon")
	var style := creature.def.anim_summon if (creature != null and creature.def != null) else 1
	var dir_x := -1.0 if (creature != null and creature.team == GameState.TEAM_PLAYER) else 1.0
	var tw := create_tween()
	_active_tween = tw
	match style:
		2: # Sà cánh đáp xuống (Quái bay)
			_sprite_anchor.position = BASE_ANCHOR_POS + Vector2(36.0 * dir_x, -76.0)
			_sprite_anchor.rotation = -0.30 * dir_x
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-6.0 * dir_x, -6.0), 0.24).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.10 * dir_x, 0.24)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.16).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.0, 0.16)
		3: # Trồi lên từ mặt nước (Thủy quái)
			_sprite_anchor.position = BASE_ANCHOR_POS + Vector2(0.0, 42.0)
			_sprite_anchor.scale = BASE_ANCHOR_SCALE * Vector2(0.70, 0.25)
			_sprite_anchor.modulate = Color(0.55, 0.90, 1.35, 0.30)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -10.0), 0.24).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.92, 1.16), 0.24)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.24)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.16).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.16)
		4: # Giáng xuống rung đất (Khổng lồ / Sức mạnh)
			_sprite_anchor.position = BASE_ANCHOR_POS + Vector2(0.0, -88.0)
			_sprite_anchor.scale = BASE_ANCHOR_SCALE * Vector2(0.86, 1.24)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, 14.0), 0.18).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.40, 0.58), 0.18)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-6.0, 4.0), 0.07)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(6.0, 2.0), 0.07)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.12).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.12)
		5: # Dịch chuyển pháp trận (Phép thuật)
			_sprite_anchor.scale = BASE_ANCHOR_SCALE * Vector2(0.14, 1.75)
			_sprite_anchor.modulate = Color(0.75, 1.85, 2.5, 0.0)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.16, 0.90), 0.22).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(1.2, 1.8, 2.4, 1.0), 0.22)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.18).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.18)
		6: # Lao tới tia chớp (Tốc độ nhanh)
			_sprite_anchor.position = BASE_ANCHOR_POS + Vector2(72.0 * dir_x, 0.0)
			_sprite_anchor.scale = BASE_ANCHOR_SCALE * Vector2(1.65, 0.58)
			_sprite_anchor.modulate = Color(1.3, 1.6, 2.2, 0.25)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS - Vector2(10.0 * dir_x, 0.0), 0.13).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.86, 1.16), 0.13)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.13)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.14).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.14)
		_: # 1: Rơi đáp nảy nhẹ (Mặc định)
			_sprite_anchor.position = BASE_ANCHOR_POS + Vector2(0.0, -38.0)
			_sprite_anchor.scale = BASE_ANCHOR_SCALE * Vector2(0.84, 1.20)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, 6.0), 0.16).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.22, 0.78), 0.16)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.14)
	if not await _await_tween(tw, my_gen):
		return
	_is_summoning = false
	await _finish_anim_to_idle(my_gen)
	if is_instance_valid(self) and is_inside_tree() and my_gen == _anim_gen and is_skill_ready and creature != null and creature.is_alive() and not _is_dying:
		play_skill_ready_anim()


func _play_buff_effect_anim(accent_color: Color) -> void:
	if not is_inside_tree() or _sprite == null or _is_dying:
		await get_tree().create_timer(0.16).timeout
		return
	_reset_anchor_transform()
	var my_gen := _anim_gen
	_sprite.set_anim_state("Buff")
	_trigger_3d_anim("Buff", {"color": accent_color})
	var style := creature.def.anim_buff if (creature != null and creature.def != null) else 1
	var tw := create_tween()
	_active_tween = tw
	match style:
		2: # Vỗ cánh vút cao (Quái bay)
			_sprite_anchor.modulate = accent_color
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -24.0), 0.15).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.18, 0.90), 0.08)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.92, 1.18), 0.09)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.15).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.15)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.15)
		3: # Sóng nước bao bọc (Thủy quái)
			_sprite_anchor.modulate = accent_color
			tw.tween_property(_sprite_anchor, "rotation", -0.16, 0.11)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.12, 0.92), 0.11)
			tw.tween_property(_sprite_anchor, "rotation", 0.16, 0.12)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.94, 1.12), 0.12)
			tw.tween_property(_sprite_anchor, "rotation", 0.0, 0.12)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.12)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.14)
		4: # Gồng cơ bắp rung đất (Khổng lồ / Sức mạnh)
			_sprite_anchor.modulate = accent_color
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.24, 0.78), 0.11)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.34, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.14)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.14)
		5: # Hấp thụ linh quang (Phép thuật)
			_sprite_anchor.modulate = accent_color
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -18.0), 0.18).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "rotation", TAU, 0.28).set_ease(Tween.EASE_OUT)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.14).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.14)
		6: # Chớp điện tăng tốc (Tốc độ nhanh)
			_sprite_anchor.modulate = accent_color
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-14.0, -4.0), 0.07)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(14.0, -6.0), 0.08)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.11)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.12)
		_: # 1: Tỏa sáng tăng lực (Mặc định)
			_sprite_anchor.modulate = accent_color
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.18, 0.13).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -10.0), 0.13)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE, 0.15).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS, 0.15)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color.WHITE, 0.15)
	if not await _await_tween(tw, my_gen):
		return
	await _finish_anim_to_idle(my_gen)


func play_heal_anim(amount: int, fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "+%d HP" % amount, Color(0.32, 0.96, 0.48))
	await _play_buff_effect_anim(Color(0.75, 1.85, 0.90, 1.0))


func play_shield_anim(amount: int, fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), "+%d GIÁP" % amount, Color(0.42, 0.80, 1.0))
	await _play_buff_effect_anim(Color(0.75, 1.55, 2.25, 1.0))


func play_buff_anim(stat_name: String, amount: int, fx_layer: Node) -> void:
	if not is_inside_tree():
		return
	var stat_lbl := "HP TỐI ĐA" if stat_name == "MAX_HP" else stat_name
	var sign_txt := "+%d %s" % [amount, stat_lbl] if amount >= 0 else "%d %s" % [amount, stat_lbl]
	var txt_col := Color(1.0, 0.86, 0.24) if amount >= 0 else Color(1.0, 0.40, 0.32)
	var mod_col := Color(2.0, 1.75, 0.72, 1.0) if amount >= 0 else Color(1.85, 0.72, 0.62, 1.0)
	FloatingText.spawn(fx_layer, get_fx_center() + Vector2(0, -24), sign_txt, txt_col)
	await _play_buff_effect_anim(mod_col)


func play_death_anim(fx_layer: Node) -> void:
	if not is_inside_tree() or _sprite == null:
		return
	_is_dying = true
	set_skill_ready(false)
	_reset_anchor_transform()
	var my_gen := _anim_gen
	_sprite.set_anim_state("Death")
	_trigger_3d_anim("Death")

	var fx_pos := get_fx_center()
	CombatVfx.spawn_ko_explosion(fx_layer, fx_pos)
	FloatingText.spawn(fx_layer, fx_pos + Vector2(0, -26), "BẠI TRẬN!", Color(1.0, 0.26, 0.22))

	var fall_dir := -1.0 if (creature == null or creature.team == GameState.TEAM_PLAYER) else 1.0
	_sprite_anchor.modulate = Color(2.2, 0.55, 0.42, 1.0)

	var death_style := creature.def.anim_death if (creature != null and creature.def != null) else 1
	var tw := create_tween()
	_active_tween = tw
	match death_style:
		2: # Xoáy lốc hút mất
			tw.tween_property(_sprite_anchor, "rotation", TAU * 2.2 * fall_dir, 0.46).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 0.05, 0.46).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -14.0), 0.46)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.44).set_ease(Tween.EASE_IN)
		3: # Nổ tung phồng vỡ
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 1.42, 0.16).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(2.6, 1.4, 0.7, 1.0), 0.16)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 0.05, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.26).set_ease(Tween.EASE_IN)
		4: # Đổ sập tan cát
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-6.0, 0.0), 0.05)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(6.0, 0.0), 0.05)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.42, 0.06), 0.36).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, 36.0), 0.36).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(0.65, 0.60, 0.55, 1.0), 0.24)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.36).set_ease(Tween.EASE_IN)
		5: # Rơi xoắn từ trên cao (Quái bay)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(12.0 * fall_dir, -12.0), 0.10)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-8.0 * fall_dir, 46.0), 0.38).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "rotation", TAU * 1.25 * fall_dir, 0.38)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 0.35, 0.38)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.36).set_ease(Tween.EASE_IN)
		6: # Chìm sâu tan bọt (Thủy quái)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(10.0, 18.0), 0.22)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(0.55, 0.85, 1.25, 1.0), 0.22)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-10.0, 44.0), 0.26)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.26)
		7: # Đổ rầm rung chuyển (Khổng lồ / Sức mạnh)
			tw.tween_property(_sprite_anchor, "rotation", 1.55 * fall_dir, 0.32).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(24.0 * fall_dir, 34.0), 0.32).set_ease(Tween.EASE_IN)
			tw.tween_property(_sprite_anchor, "rotation", 1.42 * fall_dir, 0.08)
			tw.tween_property(_sprite_anchor, "rotation", 1.57 * fall_dir, 0.12)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.22)
		8: # Tan thành linh quang (Phép thuật)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.55, 1.55), 0.20)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(0.85, 1.85, 2.5, 1.0), 0.20)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(0.08, 2.0), 0.26)
			tw.parallel().tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(0.0, -34.0), 0.26)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.26)
		9: # Biến mất tia chớp (Tốc độ nhanh)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(2.2, 0.20), 0.14)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(1.5, 1.8, 2.4, 1.0), 0.14)
			tw.tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(2.8, 0.02), 0.18)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
		_: # 1: Ngã nghiêng văng ra sau + tan biến (mặc định)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-11.0, -10.0), 0.045)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * Vector2(1.16, 0.86), 0.045)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(11.0, -12.0), 0.045)
			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(-6.0, -8.0), 0.045)

			tw.tween_property(_sprite_anchor, "position", BASE_ANCHOR_POS + Vector2(18.0 * fall_dir, 22.0), 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
			tw.parallel().tween_property(_sprite_anchor, "rotation", 0.82 * fall_dir, 0.38).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "scale", BASE_ANCHOR_SCALE * 0.20, 0.38).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_sprite_anchor, "modulate", Color(0.45, 0.42, 0.48, 1.0), 0.24)
			tw.parallel().tween_property(self, "modulate:a", 0.0, 0.36).set_ease(Tween.EASE_IN)
	await _await_tween(tw, my_gen)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if creature != null and creature.is_alive():
			creature_clicked.emit(creature.id)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "card_play" and creature != null and creature.is_alive()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary and data.get("type", "") == "card_play":
		card_dropped_on_creature.emit(int(data.get("hand_index", -1)), creature.id)


# =============================================================================
# HIỆU ỨNG KĨ NĂNG ĐẶC BIỆT ĐÃ SẴN SÀNG (SKILL READY AURA & SPARKLES)
# =============================================================================

class _SkillReadyAuraBack extends Control:
	var _active: bool = false
	var _time: float = 0.0
	var _pop_t: float = 1.0

	func set_active(p_active: bool, trigger_pop: bool = false) -> void:
		_active = p_active
		visible = p_active
		set_process(p_active)
		if trigger_pop:
			_pop_t = 0.0
		if p_active:
			queue_redraw()

	func _process(delta: float) -> void:
		if not _active:
			return
		_time += delta
		if _pop_t < 1.0:
			_pop_t = minf(1.0, _pop_t + delta / 0.42)
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return
		var pulse := 0.5 + 0.5 * sin(_time * 4.6)

		# 1. Hào quang năng lượng mềm phía sau thân quái vật
		var body_c := Vector2(108, 80)
		draw_circle(body_c, 46.0 + pulse * 5.0, Color(1.0, 0.86, 0.22, 0.13 + pulse * 0.08))
		draw_arc(body_c, 50.0 + pulse * 4.0, 0.0, TAU, 28, Color(1.0, 0.92, 0.36, 0.32 + pulse * 0.20), 2.0)

		# 2. Vòng ma trận cổ ngữ xoay dưới chân quái vật (phối cảnh elip 2D Cartoon)
		var foot_c := Vector2(108, 128)
		draw_set_transform(foot_c, 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 54.0 + pulse * 3.0, Color(1.0, 0.84, 0.18, 0.18 + pulse * 0.10))
		draw_arc(Vector2.ZERO, 48.0 + pulse * 2.5, 0.0, TAU, 28, Color(0.38, 0.95, 1.0, 0.45 + pulse * 0.25), 2.4)

		var segs := 6
		var span := (TAU / float(segs)) * 0.58
		var rot_base := _time * 1.45
		for i in range(segs):
			var a0 := rot_base + float(i) * (TAU / float(segs))
			draw_arc(Vector2.ZERO, 58.0, a0, a0 + span, 8, Color(1.0, 0.88, 0.24, 0.88), 3.4)
			var orb_ang := -rot_base * 1.2 + float(i) * (TAU / float(segs))
			var orb_pos := Vector2(cos(orb_ang), sin(orb_ang)) * 58.0
			draw_circle(orb_pos, 4.4, Color(0.10, 0.08, 0.12, 0.85))
			draw_circle(orb_pos, 3.0, Color(1.0, 0.96, 0.55, 0.96))

		# 3. Sóng xung kích bung ra ngay khoảnh khắc kĩ năng vừa chuyển sang SẴN SÀNG
		if _pop_t < 1.0:
			var ease_out := 1.0 - pow(1.0 - _pop_t, 3.0)
			var fade := 1.0 - _pop_t
			draw_arc(Vector2.ZERO, lerpf(22.0, 82.0, ease_out), 0.0, TAU, 32, Color(1.0, 0.94, 0.36, fade * 0.95), lerpf(6.0, 1.5, _pop_t))

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _SkillReadySparksFront extends Control:
	const INK := Color(0.10, 0.07, 0.08, 0.95)
	var _active: bool = false
	var _time: float = 0.0
	var _seeds: Array[Dictionary] = [
		{"x": 64.0, "phase": 0.00, "speed": 0.78, "size": 5.2},
		{"x": 82.0, "phase": 0.37, "speed": 0.92, "size": 4.2},
		{"x": 132.0, "phase": 0.19, "speed": 0.85, "size": 5.0},
		{"x": 150.0, "phase": 0.61, "speed": 0.74, "size": 4.5},
		{"x": 96.0, "phase": 0.82, "speed": 0.96, "size": 3.8},
		{"x": 120.0, "phase": 0.50, "speed": 0.88, "size": 4.4},
	]

	func set_active(p_active: bool) -> void:
		_active = p_active
		visible = p_active
		set_process(p_active)
		if p_active:
			queue_redraw()

	func _process(delta: float) -> void:
		if not _active:
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if not _active:
			return

		# 1. Các hạt sao năng lượng bay lơ lửng từ chân lên quanh người quái vật
		for s in _seeds:
			var prog := fposmod(_time * float(s["speed"]) + float(s["phase"]), 1.0)
			var alpha := sin(prog * PI)
			if alpha <= 0.06:
				continue
			var sx := float(s["x"]) + sin(_time * 3.0 + float(s["phase"]) * TAU) * 5.0
			var sy := lerpf(132.0, 28.0, prog)
			var r := float(s["size"]) * (0.65 + 0.45 * alpha)
			_draw_four_star(Vector2(sx, sy), r, Color(1.0, 0.92, 0.30, alpha * 0.95))

		# 2. Huy hiệu ngôi sao "Kĩ năng Sẵn sàng" nhấp nhô góc trên phải của quái vật
		var bob := sin(_time * 5.0) * 2.4
		var pulse := 0.5 + 0.5 * sin(_time * 6.2)
		var bc := Vector2(190.0, 34.0 + bob)

		draw_arc(bc, 13.0 + pulse * 4.5, 0.0, TAU, 20, Color(1.0, 0.88, 0.24, 0.55 - pulse * 0.30), 1.8)
		draw_circle(bc, 12.2, INK)
		draw_circle(bc, 10.4, Color(0.96, 0.62, 0.12))
		draw_circle(bc, 8.2, Color(1.0, 0.86, 0.22))
		_draw_four_star(bc, 6.8 + pulse * 1.0, Color(1.0, 0.99, 0.86))

	func _draw_four_star(center: Vector2, r: float, fill: Color) -> void:
		var inner := r * 0.34
		var pts := PackedVector2Array([
			center + Vector2(0, -r),
			center + Vector2(inner, -inner),
			center + Vector2(r, 0),
			center + Vector2(inner, inner),
			center + Vector2(0, r),
			center + Vector2(-inner, inner),
			center + Vector2(-r, 0),
			center + Vector2(-inner, -inner),
		])
		draw_colored_polygon(pts, fill)
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, Color(0.12, 0.08, 0.06, fill.a * 0.85), 1.2, true)
