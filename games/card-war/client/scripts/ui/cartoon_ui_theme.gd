class_name CartoonUITheme
extends RefCounted

## Hệ thống giao diện 2D Cartoon thống nhất sử dụng bộ tài nguyên trong res://assets/ui/
## (Margin-Pals-Free + DEMO_Cozy_UI_Pack_doboui + Free_version).

const MP_ROOT := "res://assets/ui/Margin-Pals-Free-v1.1/Margin-Pals-Free"
const COZY_ROOT := "res://assets/ui/DEMO_Cozy_UI_Pack_doboui/DEMO_Cozy_UI_Pack_doboui"
const FREE_ROOT := "res://assets/ui/Free_version/Free_version/PNG"

# Bảng màu Ink & Cartoon (đảm bảo độ tương phản cao trên nền giấy kem)
const INK_DARK := Color(0.118, 0.149, 0.267, 1.0)       # #1E2644 — Chữ chính & viền
const INK_MUTED := Color(0.32, 0.36, 0.48, 1.0)         # #525C7A — Chữ phụ / mô tả
const INK_WARM := Color(0.42, 0.25, 0.13, 1.0)          # #6B4021 — Nâu ấm
const PAPER_CREAM := Color(1.0, 0.984, 0.941, 1.0)      # #FFFBF0
const PAPER_WARM := Color(0.992, 0.957, 0.878, 1.0)     # #FDF4E0
const SUN_GOLD := Color(1.0, 0.824, 0.298, 1.0)         # #FFD24C
const ACCENT_GREEN := Color(0.11, 0.56, 0.28, 1.0)      # #1C8F47 — Thắng / Trực tuyến / Hợp lệ
const ACCENT_RED := Color(0.78, 0.18, 0.22, 1.0)        # #C72E38 — Thua / Trùm / Hủy
const ACCENT_AMBER := Color(0.76, 0.43, 0.04, 1.0)      # #C26E0A — Vàng / Thách đấu / Offline
const ACCENT_BLUE := Color(0.14, 0.44, 0.78, 1.0)       # #2470C7 — Phép / Thông tin
const ACCENT_PURPLE := Color(0.46, 0.24, 0.68, 1.0)     # #753DAD — Sử thi / Đặc biệt

static var _tex_cache: Dictionary = {}
static var _theme_cache: Theme = null


static func load_raw_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func load_scaled_texture(path: String, scale_factor: float) -> Texture2D:
	var key := "%s@%.3f" % [path, scale_factor]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var raw := load_raw_texture(path)
	if raw == null:
		return null
	var img := raw.get_image()
	if img == null:
		return raw
	if img.is_compressed():
		img.decompress()
	var tw := maxi(4, int(round(img.get_width() * scale_factor)))
	var th := maxi(4, int(round(img.get_height() * scale_factor)))
	img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
	var scaled := ImageTexture.create_from_image(img)
	_tex_cache[key] = scaled
	return scaled


static func load_icon(icon_name: String, pixel_size: int = 20) -> Texture2D:
	var path := "%s/icons/64/%s.png" % [MP_ROOT, icon_name]
	var key := "icon:%s@%d" % [icon_name, pixel_size]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var raw := load_raw_texture(path)
	if raw == null:
		return null
	var img := raw.get_image()
	if img == null:
		return raw
	if img.is_compressed():
		img.decompress()
	img.resize(pixel_size, pixel_size, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func make_nine_slice(
	path: String,
	scale_factor: float,
	m_left: float,
	m_top: float,
	m_right: float,
	m_bottom: float,
	pad_h: float = 12.0,
	pad_v: float = 8.0,
	tint: Color = Color.WHITE
) -> StyleBox:
	var tex := load_scaled_texture(path, scale_factor)
	if tex == null:
		var fb := StyleBoxFlat.new()
		fb.bg_color = PAPER_CREAM * tint
		fb.border_color = INK_DARK
		fb.set_border_width_all(2)
		fb.set_corner_radius_all(10)
		fb.content_margin_left = pad_h
		fb.content_margin_right = pad_h
		fb.content_margin_top = pad_v
		fb.content_margin_bottom = pad_v
		return fb
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = m_left
	sb.texture_margin_top = m_top
	sb.texture_margin_right = m_right
	sb.texture_margin_bottom = m_bottom
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.modulate_color = tint
	return sb


static func make_card_panel_style(pad_h: float = 16.0, pad_v: float = 14.0, tint: Color = Color.WHITE) -> StyleBox:
	return make_nine_slice(
		"%s/ui/panels/card.png" % MP_ROOT,
		0.32, 22, 22, 24, 26, pad_h, pad_v, tint
	)


static func make_notebook_panel_style(pad_left: float = 34.0, pad_right: float = 16.0, pad_v: float = 14.0, tint: Color = Color.WHITE) -> StyleBox:
	var sb := make_nine_slice(
		"%s/ui/panels/notebook.png" % MP_ROOT,
		0.32, 38, 22, 24, 26, pad_right, pad_v, tint
	)
	sb.content_margin_left = pad_left
	return sb


static func make_wood_panel_style(pad_h: float = 18.0, pad_v: float = 10.0) -> StyleBox:
	return make_nine_slice(
		"%s/Containers/Containers/WoodenContainer1.png" % COZY_ROOT,
		0.25, 24, 16, 24, 16, pad_h, pad_v, Color.WHITE
	)


static func make_pill_style(bg_color: Color, border_color: Color = INK_DARK, pad_h: float = 12.0, pad_v: float = 5.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_button_style(variant: String, state: String, pad_h: float = 14.0, pad_v: float = 6.0) -> StyleBox:
	# Sử dụng bộ nút từ DEMO_Cozy_UI_Pack_doboui/Buttons/Square/
	var base_file := "SquareButton2_white.png"
	var base_tint := Color.WHITE
	match variant:
		"sun":
			base_file = "SquareButton2_white.png"
			base_tint = Color(1.0, 0.85, 0.36, 1.0)   # Vàng nắng ấm
		"wood":
			base_file = "SquareButton2_wood.png"
			base_tint = Color.WHITE
		"red":
			base_file = "SquareButton2_red.png"
			base_tint = Color.WHITE
		"green":
			base_file = "SquareButton2_white.png"
			base_tint = Color(0.62, 0.90, 0.56, 1.0)  # Xanh lá tươi
		"blue":
			base_file = "SquareButton2_white.png"
			base_tint = Color(0.64, 0.85, 1.0, 1.0)   # Xanh dương sáng
		"purple":
			base_file = "SquareButton2_white.png"
			base_tint = Color(0.84, 0.72, 1.0, 1.0)
		_: # "paper"
			base_file = "SquareButton2_white.png"
			base_tint = Color(1.0, 0.98, 0.93, 1.0)

	var state_tint := base_tint
	var top_pad := pad_v
	var bot_pad := pad_v + 4.0
	match state:
		"hover", "focus":
			state_tint = Color(
				minf(1.0, base_tint.r * 1.08 + 0.03),
				minf(1.0, base_tint.g * 1.08 + 0.03),
				minf(1.0, base_tint.b * 1.08 + 0.03),
				base_tint.a
			)
		"pressed":
			state_tint = Color(base_tint.r * 0.86, base_tint.g * 0.86, base_tint.b * 0.86, base_tint.a)
			top_pad = pad_v + 2.0
			bot_pad = maxf(2.0, pad_v + 2.0)
		"disabled":
			state_tint = Color(base_tint.r * 0.78, base_tint.g * 0.78, base_tint.b * 0.78, 0.65)

	var path := "%s/Buttons/Square/%s" % [COZY_ROOT, base_file]
	var sb := make_nine_slice(path, 0.26, 26, 10, 18, 16, pad_h, top_pad, state_tint)
	sb.content_margin_bottom = bot_pad
	return sb


static func style_button(btn: Button, variant: String = "paper", icon_name: String = "", icon_px: int = 18) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(variant, "normal"))
	btn.add_theme_stylebox_override("hover", make_button_style(variant, "hover"))
	btn.add_theme_stylebox_override("pressed", make_button_style(variant, "pressed"))
	btn.add_theme_stylebox_override("disabled", make_button_style(variant, "disabled"))
	btn.add_theme_stylebox_override("focus", make_button_style(variant, "hover"))

	var text_col := INK_WARM
	match variant:
		"red":
			text_col = Color(1.0, 0.97, 0.94, 1.0)
		"wood":
			text_col = Color(1.0, 0.97, 0.92, 1.0)
		"green":
			text_col = Color(0.08, 0.30, 0.12, 1.0)
		"blue":
			text_col = Color(0.08, 0.22, 0.42, 1.0)
		"sun":
			text_col = Color(0.32, 0.17, 0.05, 1.0)
		_:
			text_col = INK_WARM

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.38, 0.78))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if not icon_name.is_empty():
		var ico := load_icon(icon_name, icon_px)
		if ico != null:
			btn.icon = ico
			btn.add_theme_constant_override("h_separation", 7)


static func style_small_button(btn: Button, variant: String = "paper", icon_name: String = "", icon_px: int = 14) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(variant, "normal", 8, 3))
	btn.add_theme_stylebox_override("hover", make_button_style(variant, "hover", 8, 3))
	btn.add_theme_stylebox_override("pressed", make_button_style(variant, "pressed", 8, 3))
	btn.add_theme_stylebox_override("disabled", make_button_style(variant, "disabled", 8, 3))
	btn.add_theme_stylebox_override("focus", make_button_style(variant, "hover", 8, 3))

	var text_col := INK_WARM
	match variant:
		"red":
			text_col = Color(1.0, 0.97, 0.94, 1.0)
		"wood":
			text_col = Color(1.0, 0.97, 0.92, 1.0)
		"green":
			text_col = Color(0.08, 0.30, 0.12, 1.0)
		"blue":
			text_col = Color(0.08, 0.22, 0.42, 1.0)
		"sun":
			text_col = Color(0.32, 0.17, 0.05, 1.0)
		_:
			text_col = INK_WARM

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.38, 0.78))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if not icon_name.is_empty():
		var ico := load_icon(icon_name, icon_px)
		if ico != null:
			btn.icon = ico
			btn.add_theme_constant_override("h_separation", 4)


static func create_paper_backdrop() -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var base_fill := ColorRect.new()
	base_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_fill.color = Color(0.996, 0.976, 0.922, 1.0)
	base_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(base_fill)

	var grid_tex := load_scaled_texture("%s/ui/paper/grid.png" % MP_ROOT, 0.45)
	if grid_tex != null:
		var grid := TextureRect.new()
		grid.set_anchors_preset(Control.PRESET_FULL_RECT)
		grid.texture = grid_tex
		grid.stretch_mode = TextureRect.STRETCH_TILE
		grid.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		grid.modulate = Color(1.0, 1.0, 1.0, 0.85)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(grid)

	# Tia nắng nhẹ góc trên tạo chiều sâu sinh động
	var rays_tex := load_raw_texture("%s/ui/decor/rays.png" % MP_ROOT)
	if rays_tex != null:
		var rays := TextureRect.new()
		rays.set_anchors_preset(Control.PRESET_FULL_RECT)
		rays.texture = rays_tex
		rays.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rays.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		rays.modulate = Color(1.0, 0.90, 0.55, 0.14)
		rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(rays)

	return holder


static func create_ribbon_banner(text: String, min_size: Vector2 = Vector2(310, 56), font_size: int = 18) -> Control:
	var wrapper := Control.new()
	wrapper.custom_minimum_size = min_size
	wrapper.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var banner_tex := load_raw_texture("%s/ui/decor/banner.png" % MP_ROOT)
	if banner_tex != null:
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.texture = banner_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrapper.add_child(tr)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.offset_bottom = -6
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", INK_DARK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(lbl)

	return wrapper


static func create_exp_meter(current_val: float, max_val: float, size_vec: Vector2 = Vector2(128, 22)) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = size_vec
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var ratio := clampf(current_val / maxf(1.0, max_val), 0.0, 1.0)

	var empty_tex := load_raw_texture("%s/ui/meters/meter-empty.png" % MP_ROOT)
	var fill_tex := load_raw_texture("%s/ui/meters/fill-life.png" % MP_ROOT)

	if empty_tex != null and fill_tex != null:
		var bar := TextureProgressBar.new()
		bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		bar.nine_patch_stretch = true
		bar.stretch_margin_left = 12
		bar.stretch_margin_right = 12
		bar.stretch_margin_top = 4
		bar.stretch_margin_bottom = 4
		bar.texture_under = empty_tex
		bar.texture_progress = fill_tex
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = ratio * 100.0
		bar.tint_progress = Color(0.32, 0.86, 0.48, 1.0)
		holder.add_child(bar)
	else:
		var pb := ProgressBar.new()
		pb.set_anchors_preset(Control.PRESET_FULL_RECT)
		pb.show_percentage = false
		pb.value = ratio * 100.0
		holder.add_child(pb)

	return holder


static func get_theme() -> Theme:
	if _theme_cache != null:
		return _theme_cache

	var t := Theme.new()

	# Label & RichTextLabel mặc định mực đậm dễ đọc
	t.set_color("font_color", "Label", INK_DARK)
	t.set_color("default_color", "RichTextLabel", INK_DARK)

	# Button mặc định (Cozy paper style)
	t.set_stylebox("normal", "Button", make_button_style("paper", "normal"))
	t.set_stylebox("hover", "Button", make_button_style("paper", "hover"))
	t.set_stylebox("pressed", "Button", make_button_style("paper", "pressed"))
	t.set_stylebox("disabled", "Button", make_button_style("paper", "disabled"))
	t.set_stylebox("focus", "Button", make_button_style("paper", "hover"))
	t.set_color("font_color", "Button", INK_WARM)
	t.set_color("font_hover_color", "Button", INK_WARM)
	t.set_color("font_pressed_color", "Button", INK_WARM)
	t.set_color("font_focus_color", "Button", INK_WARM)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.38, 0.78))

	# OptionButton
	t.set_stylebox("normal", "OptionButton", make_button_style("paper", "normal", 12, 5))
	t.set_stylebox("hover", "OptionButton", make_button_style("paper", "hover", 12, 5))
	t.set_stylebox("pressed", "OptionButton", make_button_style("paper", "pressed", 12, 5))
	t.set_stylebox("disabled", "OptionButton", make_button_style("paper", "disabled", 12, 5))
	t.set_stylebox("focus", "OptionButton", make_button_style("paper", "hover", 12, 5))
	t.set_color("font_color", "OptionButton", INK_WARM)
	t.set_color("font_hover_color", "OptionButton", INK_WARM)
	t.set_color("font_pressed_color", "OptionButton", INK_WARM)
	t.set_color("font_focus_color", "OptionButton", INK_WARM)

	# PopupMenu (dropdown của OptionButton)
	var popup_bg := make_pill_style(PAPER_CREAM, INK_DARK, 8, 6)
	var popup_hover := make_pill_style(Color(1.0, 0.90, 0.56, 1.0), INK_DARK, 6, 4)
	t.set_stylebox("panel", "PopupMenu", popup_bg)
	t.set_stylebox("hover", "PopupMenu", popup_hover)
	t.set_color("font_color", "PopupMenu", INK_DARK)
	t.set_color("font_hover_color", "PopupMenu", INK_DARK)

	# LineEdit & TextEdit
	var input_normal := make_pill_style(Color(1.0, 1.0, 0.99, 1.0), Color(0.28, 0.34, 0.50, 1.0), 12, 6)
	var input_focus := make_pill_style(Color(1.0, 1.0, 0.99, 1.0), Color(0.95, 0.65, 0.10, 1.0), 12, 6)
	input_focus.set_border_width_all(3)
	t.set_stylebox("normal", "LineEdit", input_normal)
	t.set_stylebox("focus", "LineEdit", input_focus)
	t.set_stylebox("read_only", "LineEdit", make_pill_style(Color(0.94, 0.92, 0.87, 1.0), Color(0.45, 0.48, 0.56, 1.0), 12, 6))
	t.set_color("font_color", "LineEdit", INK_DARK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.48, 0.52, 0.62, 0.85))
	t.set_color("caret_color", "LineEdit", INK_DARK)
	t.set_color("selection_color", "LineEdit", Color(1.0, 0.84, 0.36, 0.6))

	t.set_stylebox("normal", "TextEdit", input_normal)
	t.set_stylebox("focus", "TextEdit", input_focus)
	t.set_color("font_color", "TextEdit", INK_DARK)
	t.set_color("font_placeholder_color", "TextEdit", Color(0.48, 0.52, 0.62, 0.85))
	t.set_color("caret_color", "TextEdit", INK_DARK)

	# CheckBox
	t.set_color("font_color", "CheckBox", INK_DARK)
	t.set_color("font_hover_color", "CheckBox", INK_DARK)
	t.set_color("font_pressed_color", "CheckBox", INK_DARK)
	t.set_color("font_focus_color", "CheckBox", INK_DARK)
	var chk_on := load_scaled_texture("%s/ui/controls/check-on.png" % MP_ROOT, 0.20)
	var chk_off := load_scaled_texture("%s/ui/controls/check-off.png" % MP_ROOT, 0.20)
	if chk_on != null:
		t.set_icon("checked", "CheckBox", chk_on)
	if chk_off != null:
		t.set_icon("unchecked", "CheckBox", chk_off)

	# TabContainer — Tab vàng rực khi chọn, giấy kem khi chưa chọn, thân panel card.png!
	t.set_stylebox("panel", "TabContainer", make_card_panel_style(18, 16, Color(1.0, 0.995, 0.985, 1.0)))
	t.set_stylebox("tab_selected", "TabContainer", make_button_style("sun", "normal", 18, 8))
	t.set_stylebox("tab_unselected", "TabContainer", make_button_style("paper", "normal", 16, 7))
	t.set_stylebox("tab_hovered", "TabContainer", make_button_style("paper", "hover", 16, 7))
	t.set_stylebox("tab_disabled", "TabContainer", make_button_style("paper", "disabled", 16, 7))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", INK_DARK)
	t.set_color("font_unselected_color", "TabContainer", INK_MUTED)
	t.set_color("font_hovered_color", "TabContainer", INK_DARK)
	t.set_font_size("font_size", "TabContainer", 14)

	# PanelContainer mặc định
	t.set_stylebox("panel", "PanelContainer", make_card_panel_style(14, 12))

	# ScrollBar thanh lịch hợp tông giấy
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.90, 0.87, 0.80, 0.75)
	sb_track.set_corner_radius_all(6)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.76, 0.62, 0.36, 0.90)
	sb_grab.border_color = INK_DARK
	sb_grab.set_border_width_all(1)
	sb_grab.set_corner_radius_all(6)
	var sb_grab_hl := StyleBoxFlat.new()
	sb_grab_hl.bg_color = SUN_GOLD
	sb_grab_hl.border_color = INK_DARK
	sb_grab_hl.set_border_width_all(1)
	sb_grab_hl.set_corner_radius_all(6)
	for sb_type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, sb_track)
		t.set_stylebox("grabber", sb_type, sb_grab)
		t.set_stylebox("grabber_highlight", sb_type, sb_grab_hl)
		t.set_stylebox("grabber_pressed", sb_type, sb_grab_hl)

	# TooltipPanel & TooltipLabel — Kiểu pill bo góc có viền ngoài sắc nét giống badge Offline / Tân thủ / Trùm cuối
	var tt_style := make_pill_style(Color(1.0, 0.985, 0.935, 0.98), INK_DARK, 12, 9)
	tt_style.shadow_color = Color(0.118, 0.149, 0.267, 0.16)
	tt_style.shadow_size = 4
	tt_style.shadow_offset = Vector2(0, 2)
	t.set_stylebox("panel", "TooltipPanel", tt_style)
	t.set_color("font_color", "TooltipLabel", INK_DARK)
	t.set_color("font_shadow_color", "TooltipLabel", Color(0.0, 0.0, 0.0, 0.0))
	t.set_constant("shadow_offset_x", "TooltipLabel", 0)
	t.set_constant("shadow_offset_y", "TooltipLabel", 0)
	t.set_font_size("font_size", "TooltipLabel", 13)

	_theme_cache = t
	return t


static func make_rich_tooltip(for_text: String, icon_name: String = "info", accent_color: Color = ACCENT_AMBER) -> Control:
	## Nội dung tooltip gọn gàng (không lồng viền kép) nằm trong khung viền ngoài của TooltipPanel.
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(230, 0)
	box.add_theme_constant_override("separation", 6)

	var lines := for_text.split("\n", false)
	if lines.is_empty():
		return box

	# Dòng tiêu đề kèm icon + màu nhấn
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	box.add_child(head_row)

	var ico_tex := load_icon(icon_name, 17)
	if ico_tex != null:
		var ico := TextureRect.new()
		ico.texture = ico_tex
		ico.custom_minimum_size = Vector2(17, 17)
		ico.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head_row.add_child(ico)

	var title_lbl := Label.new()
	title_lbl.text = lines[0]
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", accent_color)
	head_row.add_child(title_lbl)

	# Đường kẻ ngăn cách mảnh
	if lines.size() > 1:
		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(0, 2)
		sep.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.30)
		box.add_child(sep)

		var body_lines := PackedStringArray()
		for i in range(1, lines.size()):
			var ln := lines[i]
			if ln.begins_with("HP:") or ln.begins_with("ATK:"):
				body_lines.append("[color=#c26e0a][b]%s[/b][/color]" % ln)
			elif ln.contains("Nội tại"):
				body_lines.append("[color=#1c8f47]%s[/color]" % ln)
			elif ln.contains("Kĩ năng"):
				body_lines.append("[color=#b84a00]%s[/color]" % ln)
			elif ln.begins_with("Mục tiêu:"):
				body_lines.append("[color=#2470c7][b]%s[/b][/color]" % ln)
			else:
				body_lines.append(ln)

		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.scroll_active = false
		rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rtl.custom_minimum_size = Vector2(276, 0)
		rtl.add_theme_font_size_override("normal_font_size", 12)
		rtl.add_theme_font_size_override("bold_font_size", 12)
		rtl.add_theme_color_override("default_color", INK_DARK)
		rtl.text = "\n".join(body_lines)
		box.add_child(rtl)

	return box
