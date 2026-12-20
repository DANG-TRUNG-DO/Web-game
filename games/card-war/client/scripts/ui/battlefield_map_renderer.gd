class_name BattlefieldMapRenderer
extends RefCounted

## Bộ dựng hiển thị dùng chung cho Bản Đồ Chiến Trường (dùng ở cả BattleScene và MapCreator)
## để bản xem trước trong Trình Tạo Bản Đồ giống hệt 100% khi vào trận đấu thật.

static var _custom_bg_cache: Dictionary = {}


static func load_custom_image_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _custom_bg_cache.has(path):
		return _custom_bg_cache[path]
	if path.begins_with("res://"):
		var t := CartoonUITheme.load_raw_texture(path)
		if t == null:
			var abs_p := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					t = ImageTexture.create_from_image(img)
		if t != null:
			_custom_bg_cache[path] = t
		return t
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_custom_bg_cache[path] = tex
			return tex
	return null


static func parse_hex_color(hex_str: String, fallback: Color) -> Color:
	if hex_str.is_empty():
		return fallback
	if Color.html_is_valid(hex_str):
		return Color.html(hex_str)
	return fallback


static func _draw_texture_cover(canvas: Control, tex: Texture2D, dest_rect: Rect2) -> void:
	if tex == null or dest_rect.size.x <= 1.0 or dest_rect.size.y <= 1.0:
		return
	var tex_size := tex.get_size()
	if tex_size.x <= 1.0 or tex_size.y <= 1.0:
		return
	var tex_aspect := tex_size.x / tex_size.y
	var dst_aspect := dest_rect.size.x / dest_rect.size.y
	var src_rect := Rect2(Vector2.ZERO, tex_size)
	if tex_aspect > dst_aspect:
		var new_w := tex_size.y * dst_aspect
		src_rect = Rect2((tex_size.x - new_w) * 0.5, 0.0, new_w, tex_size.y)
	elif tex_aspect < dst_aspect:
		var new_h := tex_size.x / dst_aspect
		src_rect = Rect2(0.0, (tex_size.y - new_h) * 0.5, tex_size.x, new_h)
	canvas.draw_texture_rect_region(tex, dest_rect, src_rect)


static func draw_map_backdrop(
	canvas: Control,
	map_def: BattlefieldMapDef,
	split_y: float,
	arena_rect: Rect2 = Rect2(),
	show_trapezoid_guide: bool = false
) -> void:
	var w := canvas.size.x
	var h := canvas.size.y
	var enemy_col := parse_hex_color(map_def.enemy_bg_color, Color(0.32, 0.56, 0.72)) if map_def != null else Color(0.32, 0.56, 0.72)
	var player_col := parse_hex_color(map_def.player_bg_color, Color(0.35, 0.62, 0.36)) if map_def != null else Color(0.35, 0.62, 0.36)
	var div_col := parse_hex_color(map_def.divider_color, Color(0.98, 0.90, 0.58)) if map_def != null else Color(0.98, 0.90, 0.58)
	var div_thick := map_def.divider_thickness if map_def != null else 4.0
	var tilt := map_def.perspective_tilt if map_def != null else 0.0
	var p_height := map_def.perspective_height if map_def != null else 1.0
	var p_bottom := map_def.perspective_bottom if map_def != null else 1.0

	# Nếu bản đồ có ảnh nền tùy chỉnh (Import Background): vẽ phủ toàn bộ khung 16:9, KHÔNG che 2 dải xanh lam / xanh lục
	if map_def != null and not map_def.background_image_path.is_empty():
		var bg_tex := load_custom_image_texture(map_def.background_image_path)
		if bg_tex != null:
			_draw_texture_cover(canvas, bg_tex, Rect2(Vector2.ZERO, Vector2(w, h)))
			return

	var r := arena_rect if arena_rect.size.x > 4.0 and arena_rect.size.y > 4.0 else Rect2(Vector2.ZERO, canvas.size)
	var mid_y := split_y
	if tilt > 0.001 or p_height < 0.999 or p_bottom < 0.999:
		mid_y = r.position.y + BattlefieldMapDef.project_normalized(0.5, 0.5, tilt, p_height, p_bottom).y * r.size.y

	# Trong trận đấu thực tế (show_trapezoid_guide = false): KHÔNG vẽ thanh chia đôi 2 phe và KHÔNG cắt hình thang
	if not show_trapezoid_guide:
		canvas.draw_rect(Rect2(0.0, 0.0, w, mid_y), enemy_col)
		canvas.draw_rect(Rect2(0.0, mid_y, w, maxf(0.0, h - mid_y)), player_col)
		return

	# Trong Trình Tạo Bản Đồ (show_trapezoid_guide = true) với nền 2 màu phẳng đầy khung:
	if tilt <= 0.001 and p_height >= 0.999 and p_bottom >= 0.999:
		canvas.draw_rect(Rect2(0.0, 0.0, w, mid_y), enemy_col)
		canvas.draw_rect(Rect2(0.0, mid_y, w, maxf(0.0, h - mid_y)), player_col)
		if div_thick > 0.1:
			canvas.draw_line(
				Vector2(18.0, mid_y),
				Vector2(maxf(18.0, w - 18.0), mid_y),
				Color(div_col.r, div_col.g, div_col.b, 0.88),
				div_thick
			)
			canvas.draw_line(
				Vector2(18.0, mid_y - div_thick * 0.65),
				Vector2(maxf(18.0, w - 18.0), mid_y - div_thick * 0.65),
				Color(0.20, 0.12, 0.06, 0.32),
				maxf(1.5, div_thick * 0.45)
			)
		return

	# Chỉ trong Trình Tạo Bản Đồ: vẽ hình thang cân (theo độ nghiêng, chiều cao & vị trí đáy) + vùng tối ngoài để căn chỉnh
	var outer_top := enemy_col.darkened(0.45)
	var outer_bot := player_col.darkened(0.42)
	canvas.draw_rect(Rect2(0.0, 0.0, w, mid_y), outer_top)
	canvas.draw_rect(Rect2(0.0, mid_y, w, maxf(0.0, h - mid_y)), outer_bot)

	var tl := r.position + BattlefieldMapDef.project_to_px(0.0, 0.0, tilt, r.size, p_height, p_bottom)
	var tr := r.position + BattlefieldMapDef.project_to_px(1.0, 0.0, tilt, r.size, p_height, p_bottom)
	var ml := r.position + BattlefieldMapDef.project_to_px(0.0, 0.5, tilt, r.size, p_height, p_bottom)
	var mr := r.position + BattlefieldMapDef.project_to_px(1.0, 0.5, tilt, r.size, p_height, p_bottom)
	var bl := r.position + BattlefieldMapDef.project_to_px(0.0, 1.0, tilt, r.size, p_height, p_bottom)
	var br := r.position + BattlefieldMapDef.project_to_px(1.0, 1.0, tilt, r.size, p_height, p_bottom)

	canvas.draw_colored_polygon(PackedVector2Array([tl, tr, mr, ml]), enemy_col)
	canvas.draw_colored_polygon(PackedVector2Array([ml, mr, br, bl]), player_col)

	var edge_col := Color(div_col.r, div_col.g, div_col.b, 0.65)
	canvas.draw_polyline(PackedVector2Array([bl, tl, tr, br, bl]), edge_col, 3.0, true)

	if div_thick > 0.1:
		canvas.draw_line(ml, mr, Color(div_col.r, div_col.g, div_col.b, 0.90), div_thick)
		canvas.draw_line(
			ml + Vector2(0.0, -div_thick * 0.65),
			mr + Vector2(0.0, -div_thick * 0.65),
			Color(0.20, 0.12, 0.06, 0.35),
			maxf(1.5, div_thick * 0.45)
		)


static func build_slot_style(slot_style_code: String, is_player: bool) -> StyleBox:
	match slot_style_code:
		"cozy_slot":
			var tint := Color(0.92, 1.0, 0.92, 0.58) if is_player else Color(1.0, 0.92, 0.90, 0.58)
			return CartoonUITheme.make_nine_slice(
				"%s/Inventory/ItemSlots/ItemSlotsDefault/ItemSlot1.png" % BattlefieldMapDef.COZY_ROOT,
				0.45, 16, 16, 16, 16, 4, 4, tint
			)
		"cozy_wood":
			var tint := Color(1.0, 1.0, 1.0, 0.72) if is_player else Color(0.95, 0.88, 0.84, 0.72)
			return CartoonUITheme.make_nine_slice(
				"%s/Cards/CardRegular/CardRegular1_wood.png" % BattlefieldMapDef.COZY_ROOT,
				0.32, 18, 18, 18, 18, 4, 4, tint
			)
		"cozy_red":
			var tint := Color(0.86, 0.96, 0.86, 0.68) if is_player else Color(1.0, 0.96, 0.96, 0.74)
			return CartoonUITheme.make_nine_slice(
				"%s/Cards/CardRegular/CardRegular1_red.png" % BattlefieldMapDef.COZY_ROOT,
				0.32, 18, 18, 18, 18, 4, 4, tint
			)
		"mp_card":
			var tint := Color(0.96, 1.0, 0.94, 0.52) if is_player else Color(1.0, 0.95, 0.94, 0.52)
			return CartoonUITheme.make_card_panel_style(4, 4, tint)
		"glow_outline":
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.18, 0.42, 0.24, 0.20) if is_player else Color(0.42, 0.20, 0.24, 0.20)
			st.border_color = Color(0.74, 0.98, 0.76, 0.55) if is_player else Color(1.0, 0.74, 0.70, 0.55)
			st.set_border_width_all(2)
			st.set_corner_radius_all(12)
			return st
		_: # "none"
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			st.set_border_width_all(0)
			return st


static func rebuild_overlay_and_decorations(
	back_layer: Control,
	front_layer: Control,
	map_def: BattlefieldMapDef,
	arena_size: Vector2
) -> void:
	if back_layer != null:
		for ch in back_layer.get_children():
			ch.queue_free()
	if front_layer != null:
		for ch in front_layer.get_children():
			ch.queue_free()
	if map_def == null or arena_size.x <= 1.0 or arena_size.y <= 1.0:
		return

	# 1. Phủ hoa văn nền (Overlay) — Ảnh nền tùy chỉnh đã được vẽ full 16:9 trực tiếp trong draw_map_backdrop()
	if back_layer != null and map_def.bg_overlay_asset != "none" and map_def.bg_overlay_alpha > 0.01:
		match map_def.bg_overlay_asset:
			"grid":
				var grid_tex := CartoonUITheme.load_scaled_texture("%s/ui/paper/grid.png" % BattlefieldMapDef.MP_ROOT, 0.45)
				if grid_tex != null:
					var tr := TextureRect.new()
					tr.set_anchors_preset(Control.PRESET_FULL_RECT)
					tr.texture = grid_tex
					tr.stretch_mode = TextureRect.STRETCH_TILE
					tr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
					tr.modulate = Color(1.0, 1.0, 1.0, map_def.bg_overlay_alpha)
					tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
					back_layer.add_child(tr)
			"rays":
				var rays_tex := CartoonUITheme.load_raw_texture("%s/ui/decor/rays.png" % BattlefieldMapDef.MP_ROOT)
				if rays_tex != null:
					var tr := TextureRect.new()
					tr.set_anchors_preset(Control.PRESET_FULL_RECT)
					tr.texture = rays_tex
					tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
					tr.modulate = Color(1.0, 0.96, 0.78, map_def.bg_overlay_alpha)
					tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
					back_layer.add_child(tr)
			"wood_frame":
				var frame := Panel.new()
				frame.set_anchors_preset(Control.PRESET_FULL_RECT)
				frame.add_theme_stylebox_override("panel", CartoonUITheme.make_nine_slice(
					"%s/PNG/Brown Main Panel Rectangle.png" % "res://assets/ui/Free_version/Free_version",
					0.35, 24, 24, 24, 24, 0, 0, Color(1.0, 1.0, 1.0, map_def.bg_overlay_alpha)
				))
				frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
				back_layer.add_child(frame)

	# 2. Vật trang trí UI trên bản đồ (BACK & FRONT)
	for dec in map_def.decorations:
		if not (dec is Dictionary):
			continue
		var asset_path := BattlefieldMapDef.resolve_decor_path(dec)
		var tex := CartoonUITheme.load_raw_texture(asset_path)
		if tex == null:
			continue

		var layer_name := str(dec.get("layer", "BACK")).to_upper()
		var target_layer := front_layer if (layer_name == "FRONT" and front_layer != null) else back_layer
		if target_layer == null:
			continue

		var u := clampf(float(dec.get("x", 0.5)), 0.0, 1.0)
		var v := clampf(float(dec.get("y", 0.5)), 0.0, 1.0)
		var p_scale := BattlefieldMapDef.perspective_scale(v, map_def.perspective_tilt)
		var eff_h := BattlefieldMapDef.effective_perspective_height(map_def.perspective_height, map_def.perspective_bottom)
		var center := BattlefieldMapDef.project_to_px(u, v, map_def.perspective_tilt, arena_size, map_def.perspective_height, map_def.perspective_bottom)
		var dw := maxf(12.0, float(dec.get("w", 0.10)) * arena_size.x * p_scale)
		var dh := maxf(12.0, float(dec.get("h", 0.12)) * arena_size.y * eff_h * p_scale)

		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(dw, dh)
		tr.position = Vector2(center.x - dw * 0.5, center.y - dh * 0.5)
		tr.pivot_offset = Vector2(dw * 0.5, dh * 0.5)
		tr.rotation_degrees = float(dec.get("rotation_deg", dec.get("rotationDeg", 0.0)))
		var tint := parse_hex_color(str(dec.get("tint", "#ffffff")), Color.WHITE)
		tint.a = clampf(float(dec.get("alpha", 1.0)), 0.05, 1.0)
		tr.modulate = tint
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		target_layer.add_child(tr)


static func compute_slot_rect(slot_pos: Dictionary, map_def: BattlefieldMapDef, arena_size: Vector2) -> Rect2:
	var factor := map_def.get_slot_scale_factor() if map_def != null else 1.0
	var tilt := map_def.perspective_tilt if map_def != null else 0.0
	var p_height := map_def.perspective_height if map_def != null else 1.0
	var p_bottom := map_def.perspective_bottom if map_def != null else 1.0
	var eff_h := BattlefieldMapDef.effective_perspective_height(p_height, p_bottom)
	var u := clampf(float(slot_pos.get("x", 0.5)), 0.04, 0.96)
	var v := clampf(float(slot_pos.get("y", 0.5)), 0.04, 0.96)
	var p_scale := BattlefieldMapDef.perspective_scale(v, tilt)
	var center := BattlefieldMapDef.project_to_px(u, v, tilt, arena_size, p_height, p_bottom)

	var max_h := minf(
		BattlefieldMapDef.BASE_SLOT_H_RATIO * arena_size.y * eff_h,
		(0.185 * arena_size.x) / BattlefieldMapDef.SLOT_ASPECT_W_OVER_H
	)
	var sh := maxf(40.0, max_h * factor * p_scale)
	var sw := sh * BattlefieldMapDef.SLOT_ASPECT_W_OVER_H
	var x := clampf(center.x - sw * 0.5, 4.0, maxf(4.0, arena_size.x - sw - 4.0))
	var y := clampf(center.y - sh * 0.5, 4.0, maxf(4.0, arena_size.y - sh - 4.0))
	return Rect2(Vector2(x, y), Vector2(sw, sh))
