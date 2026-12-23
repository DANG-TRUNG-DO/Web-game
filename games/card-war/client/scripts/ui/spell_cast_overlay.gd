class_name SpellCastOverlay
extends CanvasLayer

const SpellSpecScript = preload("res://scripts/core/spell_spec.gd")
const CardUIScript = preload("res://scripts/ui/card_ui.gd")

## Hiệu ứng "Hô Chiêu Bài Phép" (Spell Cut-In) + Nhật ký 3 lá phép vừa dùng.
## Dùng chung cho cả PvE (battle_scene.gd) và PvP (pvp_battle_presenter.gd).

const MAX_HISTORY := 3

var _cutin_root: Control
var _dimmer: ColorRect
var _ribbon: _SpeedLineRibbon
var _reticles: _TargetReticleLayer
var _card_holder: Control
var _shout_box: PanelContainer
var _who_label: Label
var _name_label: Label
var _desc_label: Label
var _hint_label: Label

var _history_panel: VBoxContainer
var _history_items_box: VBoxContainer
var _hover_preview_holder: Control
var _history_entries: Array[Dictionary] = []

var _is_playing: bool = false
var _skip_requested: bool = false


func _ready() -> void:
	layer = 75
	_build_ui()


func _build_ui() -> void:
	# ── NHẬT KÝ 3 LÁ PHÉP VỪA DÙNG (MÉP TRÁI MÀN HÌNH) ──────────────────────
	_history_panel = VBoxContainer.new()
	_history_panel.name = "LastSpellHistory"
	_history_panel.position = Vector2(10, 170)
	_history_panel.custom_minimum_size = Vector2(126, 0)
	_history_panel.add_theme_constant_override("separation", 5)
	_history_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_panel.visible = false
	add_child(_history_panel)

	var h_title := Label.new()
	h_title.text = "PHÉP VỪA DÙNG"
	h_title.add_theme_font_size_override("font_size", 10)
	h_title.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62, 0.92))
	h_title.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.10))
	h_title.add_theme_constant_override("outline_size", 2)
	h_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_panel.add_child(h_title)

	_history_items_box = VBoxContainer.new()
	_history_items_box.add_theme_constant_override("separation", 4)
	_history_items_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_panel.add_child(_history_items_box)

	_hover_preview_holder = Control.new()
	_hover_preview_holder.name = "SpellHistoryHoverPreview"
	_hover_preview_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_preview_holder.z_index = 90
	_hover_preview_holder.visible = false
	add_child(_hover_preview_holder)

	# ── LỚP CUT-IN HÔ CHIÊU ──────────────────────────────────────────────────
	_cutin_root = Control.new()
	_cutin_root.name = "SpellCutinRoot"
	_cutin_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_root.visible = false
	add_child(_cutin_root)

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.03, 0.04, 0.09, 0.0)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dimmer.gui_input.connect(_on_dimmer_gui_input)
	_cutin_root.add_child(_dimmer)

	_reticles = _TargetReticleLayer.new()
	_reticles.z_index = 4
	_cutin_root.add_child(_reticles)

	_ribbon = _SpeedLineRibbon.new()
	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon.z_index = 6
	_cutin_root.add_child(_ribbon)

	_card_holder = Control.new()
	_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.z_index = 10
	_cutin_root.add_child(_card_holder)

	_shout_box = PanelContainer.new()
	_shout_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shout_box.z_index = 10
	_cutin_root.add_child(_shout_box)

	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 5)
	sb_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shout_box.add_child(sb_vb)

	_who_label = Label.new()
	_who_label.add_theme_font_size_override("font_size", 13)
	_who_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_who_label.add_theme_constant_override("outline_size", 3)
	_who_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vb.add_child(_who_label)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_name_label.add_theme_color_override("font_outline_color", Color(0.07, 0.05, 0.12))
	_name_label.add_theme_constant_override("outline_size", 5)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vb.add_child(_name_label)

	_desc_label = Label.new()
	_desc_label.add_theme_font_size_override("font_size", 13)
	_desc_label.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	_desc_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.10))
	_desc_label.add_theme_constant_override("outline_size", 2)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vb.add_child(_desc_label)

	_hint_label = Label.new()
	_hint_label.text = "(Bấm chuột hoặc Space để bỏ qua)"
	_hint_label.add_theme_font_size_override("font_size", 10)
	_hint_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.90, 0.85))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_vb.add_child(_hint_label)


func _on_dimmer_gui_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_skip_requested = true


func _input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_ESCAPE:
			_skip_requested = true


static func vfx_style_color(vfx_style: String) -> Color:
	match vfx_style.strip_edges().to_upper():
		"FIRE":
			return Color(1.0, 0.48, 0.16)
		"POISON":
			return Color(0.48, 0.92, 0.30)
		"ICE":
			return Color(0.44, 0.88, 1.0)
		"LIGHTNING":
			return Color(1.0, 0.90, 0.28)
		"HOLY":
			return Color(1.0, 0.86, 0.42)
		"SHADOW":
			return Color(0.72, 0.38, 0.98)
		_:
			return Color(0.50, 0.68, 1.0)


func play_cutin(
	team: String,
	card: CardDef,
	card_name: String,
	vfx_style: String,
	target_positions: Array[Vector2],
	catalog: CatalogData = null
) -> void:
	if not is_inside_tree():
		return

	_is_playing = true
	_skip_requested = false
	_hover_preview_holder.visible = false

	var is_enemy := (team != GameState.TEAM_PLAYER)
	var accent := vfx_style_color(vfx_style)
	var team_col := Color(1.0, 0.42, 0.38) if is_enemy else Color(0.45, 0.92, 0.68)
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		vp = Vector2(1280.0, 720.0)

	# Chuẩn bị text hô chiêu
	_who_label.text = "⚡ ĐỐI THỦ KÍCH HOẠT!" if is_enemy else "✦ BẠN KÍCH HOẠT!"
	_who_label.add_theme_color_override("font_color", team_col)
	var display_title := card.display_name if (card != null and not card.display_name.is_empty()) else card_name
	_name_label.text = "« %s »" % display_title.to_upper()

	var desc_txt := ""
	if card != null:
		desc_txt = card.description.strip_edges()
		if desc_txt.is_empty() and card.is_spell_card():
			desc_txt = SpellSpecScript.describe_vietnamese(card.get_spell_spec())
	_desc_label.text = desc_txt
	_desc_label.visible = not desc_txt.is_empty()
	_hint_label.visible = is_enemy

	# Style hộp hô chiêu theo màu vfx_style
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.14, 0.92)
	sb.border_color = accent
	sb.border_width_left = 4
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	_shout_box.add_theme_stylebox_override("panel", sb)

	# Dựng CardUI thật để phóng to
	for ch in _card_holder.get_children():
		ch.queue_free()
	var card_scale := 1.24 if is_enemy else 1.08
	if card != null:
		var cui := CardUIScript.new()
		cui.setup(-1, card, true, false, catalog)
		cui.set_display_scale(card_scale, false, false, 1.0)
		cui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cui.position = Vector2(-CardUIScript.CARD_W * 0.5, -CardUIScript.CARD_H * 0.5)
		cui.pivot_offset = Vector2(CardUIScript.CARD_W * 0.5, CardUIScript.CARD_H * 0.5)
		_card_holder.add_child(cui)

	# Bố cục vị trí trung tâm
	var center_y := vp.y * (0.43 if is_enemy else 0.52)
	var card_target_pos := Vector2(vp.x * 0.34, center_y)
	var card_start_pos := card_target_pos + Vector2(-90.0 if is_enemy else 90.0, -210.0 if is_enemy else 210.0)
	var shout_w := clampf(vp.x * 0.38, 280.0, 440.0)
	_shout_box.custom_minimum_size = Vector2(shout_w, 0)
	_shout_box.size = Vector2(shout_w, 120.0)
	var shout_target_pos := Vector2(vp.x * 0.45, center_y - 62.0)
	var shout_start_pos := shout_target_pos + Vector2(220.0, 0.0)

	# Dải băng speed-line ngang
	var ribbon_h := 168.0 if is_enemy else 132.0
	_ribbon.position = Vector2(0.0, center_y - ribbon_h * 0.5)
	_ribbon.size = Vector2(vp.x, ribbon_h)
	_ribbon.setup(accent, team_col, is_enemy)

	# Vòng khóa mục tiêu trên bàn đấu
	_reticles.setup(target_positions, accent)

	_card_holder.position = card_start_pos
	_card_holder.scale = Vector2(0.55, 0.55)
	_card_holder.modulate = Color(1, 1, 1, 0)
	_shout_box.position = shout_start_pos
	_shout_box.modulate = Color(1, 1, 1, 0)
	_ribbon.modulate = Color(1, 1, 1, 0)
	_dimmer.color = Color(0.03, 0.04, 0.09, 0.0)
	_cutin_root.visible = true

	# Nhịp 1: Enter (Xuất chiêu)
	var enter_dur := 0.20 if is_enemy else 0.15
	var tw_in := create_tween()
	tw_in.set_parallel(true)
	tw_in.tween_property(_dimmer, "color:a", 0.36 if is_enemy else 0.20, enter_dur)
	tw_in.tween_property(_ribbon, "modulate:a", 1.0, enter_dur)
	tw_in.tween_property(_card_holder, "position", card_target_pos, enter_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_card_holder, "scale", Vector2.ONE, enter_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_card_holder, "modulate:a", 1.0, enter_dur * 0.7)
	tw_in.tween_property(_shout_box, "position", shout_target_pos, enter_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_shout_box, "modulate:a", 1.0, enter_dur * 0.8)
	await tw_in.finished

	# Nhịp 2: Hold & Read (có thể bấm chuột / Space để bỏ qua)
	var hold_dur := 0.88 if is_enemy else 0.36
	var elapsed := 0.0
	while elapsed < hold_dur and not _skip_requested and is_inside_tree():
		await get_tree().process_frame
		elapsed += get_process_delta_time()

	# Nhịp 3: Release (Lá bài lao về phía mục tiêu)
	var release_target := target_positions[0] if not target_positions.is_empty() else (vp * 0.5)
	var rel_dur := 0.20 if is_enemy else 0.16
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_property(_dimmer, "color:a", 0.0, rel_dur)
	tw_out.tween_property(_ribbon, "modulate:a", 0.0, rel_dur)
	tw_out.tween_property(_shout_box, "modulate:a", 0.0, rel_dur * 0.8)
	tw_out.tween_property(_card_holder, "position", release_target, rel_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_out.tween_property(_card_holder, "scale", Vector2(0.24, 0.24), rel_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_out.tween_property(_card_holder, "modulate:a", 0.0, rel_dur)
	await tw_out.finished

	_reticles.clear_targets()
	_cutin_root.visible = false
	_is_playing = false

	# Ghi vào Nhật ký bài phép vừa dùng
	if card != null:
		record_spell(team, card, vfx_style, catalog)


func record_spell(team: String, card: CardDef, vfx_style: String, catalog: CatalogData = null) -> void:
	if card == null:
		return
	_history_entries.push_front({
		"team": team,
		"card": card,
		"vfx_style": vfx_style,
		"catalog": catalog,
	})
	while _history_entries.size() > MAX_HISTORY:
		_history_entries.pop_back()
	_rebuild_history_ui()


func clear_history() -> void:
	_history_entries.clear()
	_hover_preview_holder.visible = false
	_rebuild_history_ui()


func _rebuild_history_ui() -> void:
	if _history_items_box == null:
		return
	for ch in _history_items_box.get_children():
		ch.queue_free()
	_history_panel.visible = not _history_entries.is_empty()
	for entry in _history_entries:
		var card: CardDef = entry["card"]
		var is_enemy := str(entry["team"]) != GameState.TEAM_PLAYER
		var accent := vfx_style_color(str(entry["vfx_style"]))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.custom_minimum_size = Vector2(124, 30)
		btn.text = "%s %s" % ["[Địch]" if is_enemy else "[Ta]", card.display_name]
		btn.add_theme_font_size_override("font_size", 10)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.10, 0.17, 0.88)
		sb.border_color = Color(1.0, 0.42, 0.38, 0.95) if is_enemy else accent
		sb.border_width_left = 3
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		var e_copy := entry
		btn.mouse_entered.connect(func(): _show_history_hover(e_copy, btn.get_global_rect()))
		btn.mouse_exited.connect(_hide_history_hover)
		_history_items_box.add_child(btn)


func _show_history_hover(entry: Dictionary, anchor_rect: Rect2) -> void:
	if _is_playing:
		return
	for ch in _hover_preview_holder.get_children():
		ch.queue_free()
	var card: CardDef = entry["card"]
	if card == null:
		return
	var cui := CardUIScript.new()
	cui.setup(-1, card, true, false, entry.get("catalog", null))
	cui.set_display_scale(1.12, false, false, 1.0)
	cui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_preview_holder.add_child(cui)
	_hover_preview_holder.position = Vector2(anchor_rect.end.x + 12.0, maxf(24.0, anchor_rect.position.y - 40.0))
	_hover_preview_holder.visible = true


func _hide_history_hover() -> void:
	_hover_preview_holder.visible = false


# ── INNER CLASS: DẢI BĂNG SPEED-LINE ANIME ───────────────────────────────────
class _SpeedLineRibbon extends Control:
	var _accent: Color = Color(0.5, 0.7, 1.0)
	var _team_col: Color = Color(1.0, 0.42, 0.38)
	var _dir: float = 1.0
	var _t: float = 0.0

	func setup(accent: Color, team_col: Color, from_top: bool) -> void:
		_accent = accent
		_team_col = team_col
		_dir = -1.0 if from_top else 1.0
		_t = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		# Nền dải băng tối pha màu nguyên tố
		draw_rect(Rect2(Vector2.ZERO, size), Color(_accent.r * 0.18, _accent.g * 0.18, _accent.b * 0.22, 0.84))
		# Viền sáng trên / dưới
		draw_line(Vector2(0, 2), Vector2(w, 2), Color(_team_col.r, _team_col.g, _team_col.b, 0.92), 3.0)
		draw_line(Vector2(0, h - 2), Vector2(w, h - 2), Color(_accent.r, _accent.g, _accent.b, 0.92), 3.0)
		# Các vệt speed-line lao ngang
		for i in range(14):
			var frac_y := (float(i) + 0.5) / 14.0
			var y := frac_y * h
			var speed := 950.0 + float((i * 173) % 520)
			var seg_len := 120.0 + float((i * 97) % 180)
			var x := fposmod(_t * speed * _dir + float(i * 211), w + seg_len) - seg_len
			var a := 0.18 + 0.22 * float(i % 3) * 0.5
			draw_line(Vector2(x, y), Vector2(x + seg_len, y), Color(_accent.r, _accent.g, _accent.b, a), 2.2)


# ── INNER CLASS: VÒNG KHÓA MỤC TIÊU NHẤP NHÁY ───────────────────────────────
class _TargetReticleLayer extends Node2D:
	var _targets: Array[Vector2] = []
	var _col: Color = Color(1.0, 0.7, 0.2)
	var _t: float = 0.0

	func setup(targets: Array[Vector2], col: Color) -> void:
		_targets = targets.duplicate()
		_col = col
		_t = 0.0
		visible = not _targets.is_empty()
		set_process(visible)
		queue_redraw()

	func clear_targets() -> void:
		_targets.clear()
		visible = false
		set_process(false)
		queue_redraw()

	func _process(delta: float) -> void:
		if _targets.is_empty():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.86 + 0.14 * sin(_t * 10.0)
		var rad := 44.0 * pulse
		for pos in _targets:
			draw_arc(pos, rad, 0.0, TAU, 28, Color(_col.r, _col.g, _col.b, 0.92), 3.2)
			draw_arc(pos, rad * 0.68, _t * 3.0, _t * 3.0 + PI * 1.4, 20, Color(1, 1, 1, 0.8), 2.0)
			for i in range(4):
				var ang := _t * 1.8 + float(i) * PI * 0.5
				var p1 := pos + Vector2(cos(ang), sin(ang)) * (rad - 7.0)
				var p2 := pos + Vector2(cos(ang), sin(ang)) * (rad + 9.0)
				draw_line(p1, p2, Color(_col.r, _col.g, _col.b, 0.95), 2.8)
