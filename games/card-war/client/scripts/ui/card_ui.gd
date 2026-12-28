class_name CardUI
extends Control

## Thẻ bài 2D Cartoon theo chuẩn Card Wars Template:
## - Khung ảnh chiếm đúng 1/2 chiều cao thẻ (98 / 196 px).
## - Góc trên bên trái: Huy hiệu tròn hiển thị HP (Quái Vật) / Hiệu lực (Phép).
## - Góc trên bên phải: Huy hiệu thuộc tính (Ngô, Lửa, Đầm Lầy, Đồng Bằng, Nước, Kẹo, Phép).
## - Giữa thẻ: Dải băng tên thẻ; Nửa dưới: Mô tả Nội tại & Kĩ năng chữ nhỏ vừa khung.
## - Góc dưới bên trái: ATK + Kiếm đỏ; Góc dưới bên phải: Khiên xanh + DEF.
## - Dưới cùng ở giữa: Số sao thể hiện độ hiếm (Thường/Normal 1★ -> Thần Thoại 5★).

signal card_clicked(hand_index: int)
signal card_press_started(hand_index: int, card_global_rect: Rect2)
signal card_inspected(card: CardDef)

const CARD_W := 138.0
const CARD_H := 196.0
const ART_H := 98.0 # Đúng 1/2 chiều cao card (196 / 2 = 98)

const ELEMENT_ICON_PATHS := {
	"NGÔ": "res://assets/art/icons/corn.png",
	"CORN": "res://assets/art/icons/corn.png",
	"LỬA": "res://assets/art/icons/fire.png",
	"FLAME": "res://assets/art/icons/fire.png",
	"ĐẦM LẦY": "res://assets/art/icons/damlay.png",
	"SWAMP": "res://assets/art/icons/damlay.png",
	"ĐỒNG BẰNG": "res://assets/art/icons/dongbang.png",
	"PLAINS": "res://assets/art/icons/dongbang.png",
	"NƯỚC": "res://assets/art/icons/water.svg",
	"WATER": "res://assets/art/icons/water.svg",
	"KẸO": "res://assets/art/icons/candy.svg",
	"CANDY": "res://assets/art/icons/candy.svg",
}
const ATK_ICON_PATH := "res://assets/art/icons/atk_icon.svg"
const DEF_ICON_PATH := "res://assets/art/icons/def_icon.svg"
const STAR_ICON_PATH := "res://assets/art/icons/star.png"

var hand_index: int = -1
var card_def: CardDef
var catalog: CatalogData
var is_playable: bool = false
var is_selected: bool = false
var base_scale: Vector2 = Vector2.ONE
var hover_zoom_enabled: bool = true
var hover_zoom_mult: float = 1.08

var _is_hovered: bool = false
var _is_dragging: bool = false
var _hover_tween: Tween = null
var _bg_canvas: _CardBaseCanvas = null

static var _asset_tex_cache: Dictionary = {}
static var _custom_tex_cache: Dictionary = {}


func update_state(p_index: int, p_playable: bool, p_selected: bool) -> void:
	hand_index = p_index
	var changed_visual := (is_playable != p_playable) or (is_selected != p_selected)
	is_playable = p_playable
	is_selected = p_selected
	if changed_visual:
		if _bg_canvas != null and is_instance_valid(_bg_canvas):
			_bg_canvas.is_selected = is_selected
			_bg_canvas.is_playable = is_playable
			_bg_canvas.queue_redraw()
		if not _is_dragging:
			modulate = Color.WHITE if is_playable else Color(0.68, 0.70, 0.76, 0.90)
			_apply_hover_transform()


func setup(p_index: int, p_card: CardDef, p_playable: bool, p_selected: bool, p_catalog: CatalogData = null) -> void:
	hand_index = p_index
	card_def = p_card
	is_playable = p_playable
	is_selected = p_selected
	catalog = p_catalog
	custom_minimum_size = Vector2(CARD_W, CARD_H)
	size = Vector2(CARD_W, CARD_H)
	pivot_offset = Vector2(CARD_W * 0.5, CARD_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rebuild_visuals()


func set_display_scale(p_scale: float, p_hover_zoom: bool = true, center_pivot: bool = false, p_hover_mult: float = 1.08) -> void:
	_kill_hover_tween()
	base_scale = Vector2(p_scale, p_scale)
	hover_zoom_enabled = p_hover_zoom
	hover_zoom_mult = p_hover_mult
	pivot_offset = Vector2(CARD_W * 0.5, CARD_H * 0.5) if center_pivot else Vector2.ZERO
	var lifted := (_is_hovered and hover_zoom_enabled) or is_selected
	scale = base_scale * (hover_zoom_mult if lifted else 1.0)


func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _rebuild_visuals() -> void:
	for child in get_children():
		child.queue_free()

	if card_def == null:
		return

	var cdef: CreatureDef = null
	if card_def.is_creature_card() and catalog != null:
		cdef = catalog.get_creature(card_def.creature_code)

	var faction_key := _resolve_attribute_key(card_def, cdef)
	var palette := _palette_for_attribute(faction_key)

	# 1. Nền thẻ & khung viền đậm phong cách hoạt hình
	var bg_canvas := _CardBaseCanvas.new()
	bg_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_canvas.palette = palette
	bg_canvas.is_selected = is_selected
	bg_canvas.is_playable = is_playable
	_bg_canvas = bg_canvas
	add_child(bg_canvas)

	# 2. Khung Ảnh Minh Họa (chiều cao 98px = đúng 1/2 chiều cao card 196px)
	var art_clip := Control.new()
	art_clip.name = "ArtworkBox"
	art_clip.position = Vector2(5, 5)
	art_clip.size = Vector2(128, ART_H) # 128 x 98
	art_clip.clip_contents = true
	art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_clip)

	var art_backdrop := _CardArtBackdrop.new()
	art_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_backdrop.attribute_key = faction_key
	art_backdrop.palette = palette
	art_clip.add_child(art_backdrop)

	_populate_artwork(art_clip, card_def, cdef, faction_key)

	# 3. Dải băng Tên Thẻ ngay dưới khung ảnh (y = 103..117, cao 14px, căn giữa chính xác cả ngang & dọc)
	var name_clip := Control.new()
	name_clip.name = "NameClip"
	name_clip.position = Vector2(6, 103)
	name_clip.size = Vector2(126, 14)
	name_clip.clip_contents = true
	name_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_clip)

	var name_lbl := Label.new()
	name_lbl.name = "NameLabel"
	name_lbl.text = card_def.display_name
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var name_fs := 8 if card_def.display_name.length() <= 18 else 7
	name_lbl.add_theme_font_size_override("font_size", name_fs)
	name_lbl.add_theme_constant_override("line_spacing", 0)
	name_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	name_lbl.add_theme_color_override("font_color", Color(0.09, 0.06, 0.05))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_lbl.offset_left = 2
	name_lbl.offset_right = -2
	name_lbl.offset_top = -2
	name_lbl.offset_bottom = 2
	name_clip.add_child(name_lbl)

	# 4. Nửa không gian bên dưới: Mô tả Kĩ năng & Nội tại (font chữ nhỏ gọn vừa khung)
	var desc_rtl := RichTextLabel.new()
	desc_rtl.name = "SkillPassiveBox"
	desc_rtl.position = Vector2(7, 118)
	desc_rtl.size = Vector2(124, 54)
	desc_rtl.bbcode_enabled = true
	desc_rtl.scroll_active = false
	desc_rtl.fit_content = false
	desc_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var body_info := _build_card_body_bbcode(card_def, cdef)
	var plain_len := int(body_info["plain_len"])
	var body_fs := 8
	if plain_len > 145:
		body_fs = 6
	elif plain_len > 90:
		body_fs = 7
	desc_rtl.add_theme_font_size_override("normal_font_size", body_fs)
	desc_rtl.add_theme_font_size_override("bold_font_size", body_fs)
	desc_rtl.add_theme_constant_override("line_separation", -1)
	desc_rtl.add_theme_color_override("default_color", Color(0.10, 0.07, 0.05))
	desc_rtl.text = str(body_info["bbcode"])
	add_child(desc_rtl)

	# 6. Lớp Overlay trên cùng:
	#    - Góc trên trái: Huy hiệu HP
	#    - Góc trên phải: Huy hiệu Thuộc tính
	#    - Góc dưới trái: Vòm ATK + Kiếm đỏ
	#    - Góc dưới phải: Vòm Khiên xanh + DEF
	#    - Chính giữa dưới cùng: Ngôi sao Độ Hiếm (1★..5★)
	var hp_val := -1
	var atk_val := 0
	var def_val := 0
	var show_combat_stats := card_def.is_creature_card()
	if card_def.is_creature_card():
		if cdef != null:
			hp_val = cdef.base_hp
			atk_val = cdef.base_atk
			def_val = cdef.base_def
		else:
			hp_val = 35
			atk_val = maxi(1, card_def.power)
			def_val = 2
	else:
		hp_val = _primary_spell_number(card_def)

	var overlay := _CardBadgesOverlay.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.palette = palette
	overlay.attribute_key = faction_key
	overlay.is_creature = show_combat_stats
	overlay.star_count = rarity_to_stars(card_def.rarity)
	add_child(overlay)

	if show_combat_stats:
		# Nhãn số HP ở góc trên bên trái (chỉ hiển thị cho thẻ Quái Vật)
		var hp_lbl := Label.new()
		hp_lbl.name = "HpLabel"
		hp_lbl.position = Vector2(3, 5)
		hp_lbl.size = Vector2(32, 24)
		hp_lbl.text = str(hp_val)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hp_lbl.add_theme_font_size_override("font_size", 12 if hp_lbl.text.length() <= 2 else 10)
		hp_lbl.add_theme_color_override("font_color", Color.WHITE)
		hp_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.12))
		hp_lbl.add_theme_constant_override("outline_size", 3)
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hp_lbl)

		var hp_tag := Label.new()
		hp_tag.position = Vector2(5, 25)
		hp_tag.size = Vector2(28, 9)
		hp_tag.text = "HP"
		hp_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp_tag.add_theme_font_size_override("font_size", 6)
		hp_tag.add_theme_color_override("font_color", Color(1.0, 0.92, 0.85))
		hp_tag.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.08))
		hp_tag.add_theme_constant_override("outline_size", 2)
		hp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hp_tag)

		# Góc trên bên phải: Icon Thuộc tính
		var elem_tex := _load_asset_texture(str(ELEMENT_ICON_PATHS.get(faction_key, "")))
		if elem_tex != null:
			var elem_rect := TextureRect.new()
			elem_rect.name = "ElementIcon"
			elem_rect.position = Vector2(CARD_W - 22.5, 6.5)
			elem_rect.size = Vector2(15, 15)
			elem_rect.texture = elem_tex
			elem_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			elem_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			elem_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(elem_rect)

		# Góc dưới bên trái: ATK + icon
		var atk_lbl := Label.new()
		atk_lbl.name = "AtkLabel"
		atk_lbl.position = Vector2(6, 175)
		atk_lbl.size = Vector2(15, 15)
		atk_lbl.text = str(atk_val)
		atk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		atk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		atk_lbl.add_theme_font_size_override("font_size", 9)
		atk_lbl.add_theme_color_override("font_color", Color(0.08, 0.05, 0.04))
		atk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(atk_lbl)

		var atk_tex := _load_asset_texture(ATK_ICON_PATH)
		if atk_tex != null:
			var atk_rect := TextureRect.new()
			atk_rect.name = "AtkIcon"
			atk_rect.position = Vector2(20, 176)
			atk_rect.size = Vector2(12, 12)
			atk_rect.texture = atk_tex
			atk_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			atk_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			atk_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(atk_rect)

		# Góc dưới bên phải: icon + DEF
		var def_tex := _load_asset_texture(DEF_ICON_PATH)
		if def_tex != null:
			var def_rect := TextureRect.new()
			def_rect.name = "DefIcon"
			def_rect.position = Vector2(CARD_W - 32, 176)
			def_rect.size = Vector2(12, 12)
			def_rect.texture = def_tex
			def_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			def_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			def_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(def_rect)

		var def_lbl := Label.new()
		def_lbl.name = "DefLabel"
		def_lbl.position = Vector2(117, 175)
		def_lbl.size = Vector2(15, 15)
		def_lbl.text = str(def_val)
		def_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		def_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		def_lbl.add_theme_font_size_override("font_size", 9)
		def_lbl.add_theme_color_override("font_color", Color(0.08, 0.05, 0.04))
		def_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(def_lbl)

	# Tooltip đầy đủ thông tin khi rê chuột
	tooltip_text = _build_tooltip_text(card_def, cdef, faction_key)

	# Hàng sao độ hiếm dưới cùng chính giữa dùng star.svg
	var star_count := clampi(rarity_to_stars(card_def.rarity), 1, 5)
	var star_tex := _load_asset_texture(STAR_ICON_PATH)
	if star_tex != null:
		var star_sz := 9.0 if star_count <= 3 else (8.0 if star_count == 4 else 7.2)
		var step_x := star_sz + 1.4
		var start_x := CARD_W * 0.5 - (float(star_count) * step_x - 1.4) * 0.5
		var sy := CARD_H - 10.5 - star_sz * 0.5
		for i in range(star_count):
			var st_rect := TextureRect.new()
			st_rect.name = "StarIcon_%d" % i
			st_rect.position = Vector2(start_x + float(i) * step_x, sy)
			st_rect.size = Vector2(star_sz, star_sz)
			st_rect.texture = star_tex
			st_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			st_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			st_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(st_rect)

	modulate = Color.WHITE if is_playable else Color(0.68, 0.70, 0.76, 0.90)
	_apply_hover_transform()


static func create_art_thumbnail(card: CardDef, cdef: CreatureDef, thumb_size: Vector2 = Vector2(64, 64)) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = thumb_size
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var faction_key := _resolve_attribute_key(card, cdef) if card != null else "ĐỒNG BẰNG"
	var palette := _palette_for_attribute(faction_key)

	var sb := StyleBoxFlat.new()
	sb.bg_color = palette.get("sky", Color(0.95, 0.93, 0.85))
	sb.border_color = palette.get("frame", Color(0.32, 0.25, 0.20))
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", sb)

	var inner_size := Vector2(maxf(16.0, thumb_size.x - 4.0), maxf(16.0, thumb_size.y - 4.0))
	var art_clip := Control.new()
	art_clip.custom_minimum_size = inner_size
	art_clip.size = inner_size
	art_clip.clip_contents = true
	art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art_clip)

	if card == null:
		return frame

	var bg_layer := Control.new()
	bg_layer.size = Vector2(128.0, ART_H)
	bg_layer.scale = Vector2(inner_size.x / 128.0, inner_size.y / ART_H)
	bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_clip.add_child(bg_layer)

	var art_backdrop := _CardArtBackdrop.new()
	art_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_backdrop.attribute_key = faction_key
	art_backdrop.palette = palette
	bg_layer.add_child(art_backdrop)

	_populate_artwork_into(art_clip, card, cdef, faction_key, inner_size)
	return frame


func _populate_artwork(art_clip: Control, card: CardDef, cdef: CreatureDef, faction_key: String) -> void:
	_populate_artwork_into(art_clip, card, cdef, faction_key, Vector2(128.0, ART_H))


static func _populate_artwork_into(art_clip: Control, card: CardDef, cdef: CreatureDef, faction_key: String, target_size: Vector2) -> void:
	var art_path := card.artwork_path
	if art_path.is_empty() and cdef != null and not cdef.artwork_path.is_empty():
		art_path = cdef.artwork_path
	if art_path.is_empty() and cdef != null and not cdef.sprite_key.is_empty():
		var candidate := "res://assets/art/creatures/%s.png" % cdef.sprite_key
		if ResourceLoader.exists(candidate):
			var imported_tex := load(candidate) as Texture2D
			if imported_tex != null:
				var tr := TextureRect.new()
				tr.set_anchors_preset(Control.PRESET_FULL_RECT)
				tr.texture = imported_tex
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				art_clip.add_child(tr)
				return

	var tex_info := _load_custom_texture_with_meta(art_path)
	var tex: Texture2D = tex_info.get("texture", null)
	if tex != null:
		var tex_rect := TextureRect.new()
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.texture = tex
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var is_cutout := bool(tex_info.get("is_cutout", false))
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if is_cutout else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_clip.add_child(tex_rect)
		return

	# Fallback minh họa lớn sắc nét cho tất cả thẻ khởi tạo (Quái Vật & Phép)
	var host_parent: Control = art_clip
	if not target_size.is_equal_approx(Vector2(128.0, ART_H)):
		var uni_scale := minf(target_size.x / 128.0, target_size.y / ART_H)
		var scaled_layer := Control.new()
		scaled_layer.size = Vector2(128.0, ART_H)
		scaled_layer.scale = Vector2(uni_scale, uni_scale)
		scaled_layer.position = (target_size - Vector2(128.0, ART_H) * uni_scale) * 0.5
		scaled_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_clip.add_child(scaled_layer)
		host_parent = scaled_layer

	if card.is_creature_card():
		var sk := cdef.sprite_key if cdef != null and not cdef.sprite_key.is_empty() else card.creature_code
		var scene_path := "res://scenes/creatures/%s.tscn" % sk
		if not sk.is_empty() and ResourceLoader.exists(scene_path):
			var host := CreatureModelHost.new()
			host.position = Vector2(64, 62)
			host.scale = Vector2(0.82, 0.82)
			host_parent.add_child(host)
			host.setup(sk, faction_key, 1.0, "")
			return

		var sprite := CartoonCreatureSprite.new()
		sprite.position = Vector2(64, 58)
		sprite.setup(sk if not sk.is_empty() else "corn_knight", faction_key, 1.0)
		sprite.set_process(false)
		sprite.scale = Vector2(0.88, 0.88)
		host_parent.add_child(sprite)
	else:
		var spell_art := _SpellArtCanvas.new()
		spell_art.set_anchors_preset(Control.PRESET_FULL_RECT)
		spell_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spell_art.card_def = card
		host_parent.add_child(spell_art)


static func _build_card_body_bbcode(card: CardDef, cdef: CreatureDef) -> Dictionary:
	if card.is_creature_card() and cdef != null:
		var lines: PackedStringArray = PackedStringArray()
		var plain_parts: PackedStringArray = PackedStringArray()
		if not cdef.passive_name.is_empty() or not cdef.passive_description.is_empty():
			var p_title := cdef.passive_name if not cdef.passive_name.is_empty() else "Nội tại"
			lines.append("[b]NT•%s:[/b] %s" % [p_title, cdef.passive_description])
			plain_parts.append("NT•%s: %s" % [p_title, cdef.passive_description])
		if not cdef.skill_name.is_empty() or not cdef.skill_description.is_empty():
			var s_title := cdef.skill_name if not cdef.skill_name.is_empty() else "Kĩ năng"
			lines.append("[b]KN•%s:[/b] %s" % [s_title, cdef.skill_description])
			plain_parts.append("KN•%s: %s" % [s_title, cdef.skill_description])
		if not lines.is_empty():
			var joined_plain := "\n".join(plain_parts)
			return {
				"bbcode": "\n".join(lines),
				"plain_len": joined_plain.length(),
			}

	var target_tag := _spell_target_short(card)
	var desc := card.description.strip_edges()
	if card.is_spell_card() and not target_tag.is_empty():
		var full_plain := "[%s] %s" % [target_tag, desc]
		return {
			"bbcode": "[center][b][%s][/b]\n%s[/center]" % [target_tag, desc],
			"plain_len": full_plain.length(),
		}
	return {
		"bbcode": "[center]%s[/center]" % desc,
		"plain_len": desc.length(),
	}


static func _spell_target_short(card: CardDef) -> String:
	if not card.is_spell_card():
		return ""
	match card.get_target_mode():
		"SINGLE_ENEMY":
			return "1 Quái Địch"
		"ALL_ENEMIES":
			return "Toàn Bộ Địch"
		"SINGLE_ALLY":
			return "1 Đồng Minh"
		"ALL_ALLIES":
			return "Toàn Đồng Minh"
		"SINGLE_ANY":
			return "1 Quái Bất Kỳ"
		"TWO_TARGETS":
			return "2 Mục Tiêu"
		"ALL_CREATURES":
			return "Toàn Sân"
		"ENEMY_HERO":
			return "Tướng Địch"
		"SELF_HERO":
			return "Tướng Ta"
		"FACTION_ALLIES":
			return "Đồng Minh Hệ"
		"FACTION_ENEMIES":
			return "Địch Hệ"
		"SINGLE_ENEMY_LAND":
			return "1 Ô Đất Địch"
		"SINGLE_ALLY_LAND":
			return "1 Ô Đất Ta"
		"SINGLE_ANY_LAND":
			return "1 Ô Đất Bất Kỳ"
		"ALL_ENEMY_LANDS":
			return "5 Ô Đất Địch"
		"ALL_ALLY_LANDS":
			return "5 Ô Đất Ta"
		"ALL_LANDS":
			return "Toàn Bộ Ô Đất"
		_:
			return "Tức Thì"


static func _primary_spell_number(card: CardDef) -> int:
	if card.power > 0:
		return card.power
	var spec := card.get_spell_spec()
	var p := SpellSpec.extract_primary_power(spec)
	if p > 0:
		return p
	var raw_steps: Variant = spec.get("steps", [])
	if raw_steps is Array:
		for item in raw_steps as Array:
			if item is Dictionary and str((item as Dictionary).get("role", "EFFECT")) == SpellSpec.ROLE_EFFECT:
				var amt := int((item as Dictionary).get("amount", 0))
				if amt > 0:
					return amt
	var eff := card.effect
	for k in ["heal", "shield", "max_hp_buff", "atk_buff", "draw"]:
		if int(eff.get(k, 0)) > 0:
			return int(eff.get(k, 0))
	return 0


static func rarity_to_stars(rarity: String) -> int:
	return CardDef.rarity_to_stars(rarity)


static func rarity_stars_text(rarity: String) -> String:
	var n := rarity_to_stars(rarity)
	return "★".repeat(n)


static func _resolve_attribute_key(card: CardDef, cdef: CreatureDef) -> String:
	if card.is_creature_card():
		if cdef != null and not cdef.faction.is_empty():
			return cdef.faction.to_upper()
		return "ĐỒNG BẰNG"
	if SpellSpec.is_offensive(card.get_spell_spec()):
		return "PHÉP CÔNG"
	return "PHÉP HỖ TRỢ"


static func _palette_for_attribute(attr_key: String) -> Dictionary:
	match attr_key:
		"NGÔ", "CORN":
			return {
				"frame": Color(0.83, 0.65, 0.39),
				"body": Color(0.80, 0.61, 0.36),
				"cream": Color(0.95, 0.90, 0.81),
				"sky": Color(0.99, 0.96, 0.77),
				"hill": Color(0.89, 0.77, 0.45),
				"hp_fill": Color(0.35, 0.13, 0.58),
			}
		"LỬA", "FLAME":
			return {
				"frame": Color(0.82, 0.51, 0.36),
				"body": Color(0.79, 0.48, 0.34),
				"cream": Color(0.96, 0.89, 0.82),
				"sky": Color(0.99, 0.88, 0.72),
				"hill": Color(0.86, 0.46, 0.30),
				"hp_fill": Color(0.56, 0.14, 0.28),
			}
		"ĐẦM LẦY", "SWAMP":
			return {
				"frame": Color(0.61, 0.68, 0.45),
				"body": Color(0.58, 0.65, 0.43),
				"cream": Color(0.91, 0.93, 0.83),
				"sky": Color(0.84, 0.92, 0.79),
				"hill": Color(0.50, 0.64, 0.42),
				"hp_fill": Color(0.34, 0.15, 0.54),
			}
		"NƯỚC", "WATER":
			return {
				"frame": Color(0.36, 0.67, 0.86),
				"body": Color(0.33, 0.63, 0.82),
				"cream": Color(0.89, 0.96, 0.99),
				"sky": Color(0.78, 0.93, 0.99),
				"hill": Color(0.28, 0.58, 0.80),
				"hp_fill": Color(0.12, 0.34, 0.64),
			}
		"KẸO", "CANDY":
			return {
				"frame": Color(0.89, 0.54, 0.73),
				"body": Color(0.85, 0.50, 0.69),
				"cream": Color(0.99, 0.92, 0.96),
				"sky": Color(0.99, 0.87, 0.94),
				"hill": Color(0.92, 0.60, 0.78),
				"hp_fill": Color(0.62, 0.16, 0.48),
			}
		"PHÉP CÔNG":
			return {
				"frame": Color(0.70, 0.55, 0.79),
				"body": Color(0.67, 0.52, 0.76),
				"cream": Color(0.93, 0.89, 0.96),
				"sky": Color(0.91, 0.84, 0.98),
				"hill": Color(0.68, 0.48, 0.84),
				"hp_fill": Color(0.42, 0.14, 0.64),
			}
		"PHÉP HỖ TRỢ":
			return {
				"frame": Color(0.52, 0.72, 0.60),
				"body": Color(0.50, 0.69, 0.57),
				"cream": Color(0.90, 0.95, 0.91),
				"sky": Color(0.85, 0.97, 0.89),
				"hill": Color(0.52, 0.78, 0.60),
				"hp_fill": Color(0.16, 0.48, 0.44),
			}
		_:
			return {
				"frame": Color(0.77, 0.62, 0.45),
				"body": Color(0.75, 0.59, 0.42),
				"cream": Color(0.94, 0.89, 0.82),
				"sky": Color(0.88, 0.95, 0.98),
				"hill": Color(0.62, 0.80, 0.54),
				"hp_fill": Color(0.33, 0.13, 0.58),
			}


static func _build_tooltip_text(card: CardDef, cdef: CreatureDef, attr_key: String) -> String:
	var stars := rarity_stars_text(card.rarity)
	if card.is_creature_card() and cdef != null:
		var req_stars := card.get_required_tribute_stars()
		var tribute_line := "Miễn phí (1★)" if req_stars <= 0 else "Hi sinh ít nhất %d★ trên sân" % req_stars
		return "%s [%s] — %s (%s)\nTriệu hồi: %s\nHP: %d  |  ATK: %d  |  DEF: %d\n• Nội tại [%s]: %s\n• Kĩ năng [%s]: %s" % [
			card.display_name, attr_key, card.rarity, stars,
			tribute_line,
			cdef.base_hp, cdef.base_atk, cdef.base_def,
			cdef.passive_name, cdef.passive_description,
			cdef.skill_name, cdef.skill_description,
		]
	return "%s [%s] — %s (%s)\nMục tiêu: %s\n%s" % [
		card.display_name, attr_key, card.rarity, stars,
		_spell_target_short(card), card.description,
	]


func _make_custom_tooltip(for_text: String) -> Object:
	var is_creature := card_def != null and card_def.is_creature_card()
	var ico := "star" if is_creature else "gem"
	var accent := CartoonUITheme.ACCENT_AMBER if is_creature else CartoonUITheme.ACCENT_PURPLE
	return CartoonUITheme.make_rich_tooltip(for_text, ico, accent)


func _on_mouse_entered() -> void:
	_is_hovered = true
	_apply_hover_transform()


func _on_mouse_exited() -> void:
	_is_hovered = false
	_apply_hover_transform()


func set_dragging_hidden(hidden_drag: bool) -> void:
	_is_dragging = hidden_drag
	if hidden_drag:
		_kill_hover_tween()
		modulate = Color(1.0, 1.0, 1.0, 0.20)
		scale = base_scale * 0.92
	else:
		modulate = Color.WHITE if is_playable else Color(0.68, 0.70, 0.76, 0.90)
		_apply_hover_transform()


func _kill_hover_tween() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = null


func _apply_hover_transform() -> void:
	if _is_dragging:
		return
	_kill_hover_tween()
	var lifted := (_is_hovered and hover_zoom_enabled) or is_selected
	z_index = 40 if lifted else 1
	var mult := hover_zoom_mult if lifted else 1.0
	var target_scale := base_scale * mult
	if is_inside_tree():
		_hover_tween = create_tween()
		_hover_tween.tween_property(self, "scale", target_scale, 0.10).set_ease(Tween.EASE_OUT)
	else:
		scale = target_scale


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_inspected.emit(card_def)
		if is_playable:
			card_press_started.emit(hand_index, get_global_rect())


static func _load_asset_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _asset_tex_cache.has(path):
		return _asset_tex_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("user://") or path.begins_with("res://") else path
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_asset_tex_cache[path] = tex
	return tex


static func _load_custom_texture(path: String) -> Texture2D:
	var info := _load_custom_texture_with_meta(path)
	return info.get("texture", null)


static func _load_custom_texture_with_meta(path: String) -> Dictionary:
	if path.is_empty():
		return {}
	if _custom_tex_cache.has(path):
		return _custom_tex_cache[path]
	var resolved_path := path
	if ApiClient.is_remote_media_path(resolved_path):
		var c_path := ApiClient.media_cache_path(resolved_path)
		var abs_cache := ProjectSettings.globalize_path(c_path) if not c_path.is_empty() else ""
		if not abs_cache.is_empty() and FileAccess.file_exists(abs_cache):
			var raw_bytes := FileAccess.get_file_as_bytes(abs_cache)
			var img := _decode_image_bytes(raw_bytes)
			if img != null and not img.is_empty():
				var cached_out := {
					"texture": ImageTexture.create_from_image(img),
					"is_cutout": _detect_transparent_corners(img),
				}
				_custom_tex_cache[path] = cached_out
				return cached_out
		return {}
	if resolved_path.begins_with("user://custom_art/") and not FileAccess.file_exists(ProjectSettings.globalize_path(resolved_path)):
		var fallback_res := "res://assets/art/custom_art/" + resolved_path.trim_prefix("user://custom_art/")
		if ResourceLoader.exists(fallback_res):
			resolved_path = fallback_res
	var out: Dictionary = {}
	if resolved_path.begins_with("res://") and ResourceLoader.exists(resolved_path):
		var res_tex := load(resolved_path) as Texture2D
		if res_tex != null:
			var r_img := res_tex.get_image()
			out = {"texture": res_tex, "is_cutout": _detect_transparent_corners(r_img)}
	if out.is_empty():
		var abs_path := ProjectSettings.globalize_path(resolved_path) if resolved_path.begins_with("user://") or resolved_path.begins_with("res://") else resolved_path
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				out = {
					"texture": ImageTexture.create_from_image(img),
					"is_cutout": _detect_transparent_corners(img),
				}
	_custom_tex_cache[path] = out
	return out


static func _decode_image_bytes(bytes: PackedByteArray) -> Image:
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
		return img
	if img.load_jpg_from_buffer(bytes) == OK and not img.is_empty():
		return img
	if img.load_webp_from_buffer(bytes) == OK and not img.is_empty():
		return img
	return null


static func _detect_transparent_corners(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	var w := img.get_width()
	var h := img.get_height()
	if w < 2 or h < 2:
		return false
	var transparent_corners := 0
	for pt in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		if img.get_pixelv(pt).a < 0.45:
			transparent_corners += 1
	return transparent_corners >= 2


# =============================================================================
# SUB-CANVASES VẼ KHUNG THẺ PHONG CÁCH CARD WARS TEMPLATE
# =============================================================================

class _CardBaseCanvas extends Control:
	const INK := Color(0.11, 0.08, 0.06, 1.0)
	var palette: Dictionary = {}
	var is_selected: bool = false
	var is_playable: bool = true

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var frame_col: Color = palette.get("frame", Color(0.78, 0.63, 0.44))
		var body_col: Color = palette.get("body", Color(0.75, 0.59, 0.41))
		var cream_col: Color = palette.get("cream", Color(0.94, 0.89, 0.82))

		# Viền phát sáng bo góc khi đang chọn thẻ
		if is_selected:
			_draw_rounded_rect_fill(Rect2(-2, -2, w + 4, h + 4), 8.5, Color(1.0, 0.90, 0.22, 0.95))

		# Khung thẻ bo góc nhẹ sạch gọn
		_draw_rounded_rect_fill(Rect2(0, 0, w, h), 7.0, frame_col)
		_draw_rounded_rect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), 7.0, INK, 1.3)

		# Vùng thân thẻ bên dưới (y = 103..191)
		draw_rect(Rect2(5, 103, w - 10, h - 108), body_col, true)

		# Dải băng kem chứa Tên Thẻ ngay dưới khung ảnh (y = 103..117, chiều cao 14px)
		draw_rect(Rect2(5, 103, w - 10, 14), cream_col, true)

		# Các đường viền mực phân tách sắc nét
		draw_rect(Rect2(5, 5, w - 10, h - 10), INK, false, 1.4)
		draw_line(Vector2(5, 103), Vector2(w - 5, 103), INK, 1.5)
		draw_line(Vector2(5, 117), Vector2(w - 5, 117), INK, 1.4)

	static func _rounded_rect_points(rect: Rect2, radius: float, segs: int = 8) -> PackedVector2Array:
		var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		var pts := PackedVector2Array()
		var corners := [
			{"c": Vector2(rect.position.x + r, rect.position.y + r), "a0": PI, "a1": PI * 1.5},
			{"c": Vector2(rect.end.x - r, rect.position.y + r), "a0": PI * 1.5, "a1": TAU},
			{"c": Vector2(rect.end.x - r, rect.end.y - r), "a0": 0.0, "a1": PI * 0.5},
			{"c": Vector2(rect.position.x + r, rect.end.y - r), "a0": PI * 0.5, "a1": PI},
		]
		for corner in corners:
			var center: Vector2 = corner["c"]
			var a0: float = float(corner["a0"])
			var a1: float = float(corner["a1"])
			for i in range(segs + 1):
				var ang := lerpf(a0, a1, float(i) / float(segs))
				pts.append(center + Vector2(cos(ang), sin(ang)) * r)
		return pts

	func _draw_rounded_rect_fill(rect: Rect2, radius: float, col: Color) -> void:
		draw_colored_polygon(_rounded_rect_points(rect, radius), col)

	func _draw_rounded_rect_stroke(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var pts := _rounded_rect_points(rect, radius)
		pts.append(pts[0])
		draw_polyline(pts, col, width, false)


class _CardArtBackdrop extends Control:
	var attribute_key: String = "ĐỒNG BẰNG"
	var palette: Dictionary = {}

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sky_col: Color = palette.get("sky", Color(0.96, 0.94, 0.78))
		var hill_col: Color = palette.get("hill", Color(0.84, 0.72, 0.45))

		draw_rect(Rect2(0, 0, w, h), sky_col, true)

		# Mây hoạt hình mềm mại như trong Card_UI_template
		var cloud_col := Color(1.0, 0.99, 0.94, 0.72)
		var cloud_line := Color(0.55, 0.48, 0.38, 0.35)
		draw_circle(Vector2(72, 22), 11, cloud_col)
		draw_circle(Vector2(83, 24), 8, cloud_col)
		draw_circle(Vector2(61, 25), 7, cloud_col)
		draw_line(Vector2(52, 30), Vector2(93, 30), cloud_line, 1.2)

		draw_circle(Vector2(22, 48), 8, cloud_col)
		draw_circle(Vector2(30, 50), 6, cloud_col)

		# Đồi nền phía chân khung ảnh
		var hill := PackedVector2Array([
			Vector2(0, h),
			Vector2(0, h - 20),
			Vector2(w * 0.32, h - 26),
			Vector2(w * 0.68, h - 18),
			Vector2(w, h - 24),
			Vector2(w, h),
		])
		draw_colored_polygon(hill, hill_col)


class _SpellArtCanvas extends Control:
	const INK := Color(0.11, 0.08, 0.06, 1.0)
	var card_def: CardDef

	func _draw() -> void:
		if card_def == null:
			return
		var c := Vector2(size.x * 0.5, size.y * 0.52)
		var eff := card_def.effect
		var st := str(eff.get("status", ""))
		var spec := card_def.get_spell_spec()
		var vfx := str(spec.get("vfxStyle", "ARCANE")).to_upper()
		var is_v2 := int(eff.get("schemaVersion", 1)) >= 2

		if vfx == "FIRE" or st == "BURN" or card_def.code.find("fire") >= 0 or card_def.code.find("meteor") >= 0:
			# Cầu lửa rực cháy hoạt hình
			_outlined_circle(c + Vector2(0, 4), 26, Color(0.96, 0.34, 0.16))
			var flame := PackedVector2Array([
				c + Vector2(-24, 6), c + Vector2(-18, -28), c + Vector2(-4, -12),
				c + Vector2(4, -36), c + Vector2(14, -14), c + Vector2(24, -24), c + Vector2(22, 8)
			])
			_outlined_poly(flame, Color(1.0, 0.78, 0.18))
			draw_circle(c + Vector2(0, 8), 13, Color(1.0, 0.94, 0.52))
		elif vfx == "POISON" or st == "POISON" or card_def.code.find("toxic") >= 0 or card_def.code.find("acid") >= 0:
			# Đám mây / giọt độc đầm lầy
			_outlined_circle(c + Vector2(-12, 4), 18, Color(0.56, 0.28, 0.82))
			_outlined_circle(c + Vector2(12, 4), 17, Color(0.42, 0.78, 0.34))
			_outlined_circle(c + Vector2(0, -8), 20, Color(0.64, 0.36, 0.88))
			_outlined_circle(c + Vector2(-18, -20), 5, Color(0.52, 0.90, 0.38))
			_outlined_circle(c + Vector2(20, -18), 6, Color(0.72, 0.46, 0.96))
		elif vfx == "ICE":
			var crystal := PackedVector2Array([
				c + Vector2(0, -34), c + Vector2(20, -8), c + Vector2(14, 24),
				c + Vector2(0, 34), c + Vector2(-14, 24), c + Vector2(-20, -8)
			])
			_outlined_poly(crystal, Color(0.45, 0.86, 1.0))
			draw_circle(c + Vector2(0, -4), 9, Color(0.88, 0.98, 1.0))
		elif vfx == "SHADOW":
			_outlined_circle(c, 26, Color(0.28, 0.14, 0.46))
			_outlined_circle(c + Vector2(8, -6), 18, Color(0.58, 0.28, 0.88))
			draw_circle(c + Vector2(-6, 4), 6, Color(0.95, 0.45, 0.72))
		elif vfx == "LIGHTNING" or (not is_v2 and card_def.power > 0):
			# Tia sét ma thuật tấn công
			var bolt := PackedVector2Array([
				c + Vector2(8, -34), c + Vector2(-18, 2), c + Vector2(-2, 2),
				c + Vector2(-12, 34), c + Vector2(20, -4), c + Vector2(3, -4)
			])
			_outlined_poly(bolt, Color(1.0, 0.88, 0.22))
		elif int(eff.get("shield", 0)) > 0:
			# Khiên hộ vệ lớn
			var sh := PackedVector2Array([
				c + Vector2(0, -30), c + Vector2(26, -18), c + Vector2(22, 12),
				c + Vector2(0, 32), c + Vector2(-22, 12), c + Vector2(-26, -18)
			])
			_outlined_poly(sh, Color(0.28, 0.66, 0.96))
			draw_circle(c + Vector2(0, -2), 9, Color(0.98, 0.86, 0.30))
		elif vfx == "HOLY" or int(eff.get("heal", 0)) > 0:
			# Trái tim / thảo dược hồi phục
			_outlined_circle(c, 25, Color(0.30, 0.84, 0.50))
			draw_rect(Rect2(c.x - 5, c.y - 15, 10, 30), Color.WHITE, true)
			draw_rect(Rect2(c.x - 15, c.y - 5, 30, 10), Color.WHITE, true)
		elif int(eff.get("atk_buff", 0)) > 0:
			# Tù và / kiếm cường hóa
			var sword := PackedVector2Array([
				c + Vector2(0, -34), c + Vector2(8, -20), c + Vector2(6, 12),
				c + Vector2(-6, 12), c + Vector2(-8, -20)
			])
			_outlined_poly(sword, Color(0.96, 0.34, 0.28))
			_outlined_poly(PackedVector2Array([
				c + Vector2(-16, 12), c + Vector2(16, 12), c + Vector2(16, 18), c + Vector2(-16, 18)
			]), Color(0.98, 0.82, 0.24))
		else:
			# Cuộn sách chiến thuật rút bài
			draw_rect(Rect2(c.x - 22, c.y - 24, 44, 48), INK, true)
			draw_rect(Rect2(c.x - 19, c.y - 21, 38, 42), Color(0.98, 0.93, 0.78), true)
			for i in range(4):
				var yy := c.y - 11 + i * 8
				draw_line(Vector2(c.x - 12, yy), Vector2(c.x + 12, yy), INK, 2.0)

	func _outlined_circle(center: Vector2, r: float, fill: Color) -> void:
		draw_circle(center, r + 2.6, INK)
		draw_circle(center, r, fill)

	func _outlined_poly(pts: PackedVector2Array, fill: Color) -> void:
		draw_colored_polygon(pts, fill)
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, INK, 2.6, true)


class _CardBadgesOverlay extends Control:
	const INK := Color(0.10, 0.07, 0.05, 1.0)
	var palette: Dictionary = {}
	var attribute_key: String = "ĐỒNG BẰNG"
	var is_creature: bool = true
	var star_count: int = 1

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var frame_col: Color = palette.get("frame", Color(0.78, 0.63, 0.44))
		var cream_col: Color = palette.get("cream", Color(0.95, 0.90, 0.82))
		var hp_fill: Color = palette.get("hp_fill", Color(0.34, 0.13, 0.58))

		# 1. Góc trên bên trái & phải + góc dưới trái & phải chỉ vẽ cho Quái Vật
		if is_creature:
			var hp_center := Vector2(19, 19)
			draw_circle(hp_center, 17.0, INK)
			draw_circle(hp_center, 15.2, frame_col)
			draw_circle(hp_center, 13.0, INK)
			draw_circle(hp_center, 11.4, hp_fill)
			draw_arc(hp_center, 9.2, -2.4, -0.9, 16, Color(1, 1, 1, 0.25), 1.5, false)

			_draw_top_right_attribute_badge(w, cream_col)
			_draw_bottom_left_atk_arch(h, cream_col)
			_draw_bottom_right_def_arch(w, h, cream_col)

	func _draw_top_right_attribute_badge(w: float, cream_col: Color) -> void:
		# Vẽ 1/4 đường tròn sắc nét ở góc trên bên phải
		var corner := Vector2(w - 5, 5)
		var r := 24.0
		var pts := PackedVector2Array([corner])
		var arc_pts := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var ang := lerpf(PI * 0.5, PI, float(i) / float(steps))
			var p := corner + Vector2(cos(ang), sin(ang)) * r
			pts.append(p)
			arc_pts.append(p)
		draw_colored_polygon(pts, cream_col)
		draw_polyline(arc_pts, INK, 1.6, false)
		draw_line(Vector2(corner.x - r, corner.y), corner, INK, 1.5)
		draw_line(corner, Vector2(corner.x, corner.y + r), INK, 1.5)

	func _draw_bottom_left_atk_arch(h: float, cream_col: Color) -> void:
		# Vẽ 1/4 đường tròn sắc nét ở góc dưới bên trái
		var corner := Vector2(5, h - 5)
		var r := 30.0
		var pts := PackedVector2Array([corner])
		var arc_pts := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var ang := lerpf(-PI * 0.5, 0.0, float(i) / float(steps))
			var p := corner + Vector2(cos(ang), sin(ang)) * r
			pts.append(p)
			arc_pts.append(p)
		draw_colored_polygon(pts, cream_col)
		draw_polyline(arc_pts, INK, 1.6, false)
		draw_line(Vector2(corner.x, corner.y - r), corner, INK, 1.5)
		draw_line(corner, Vector2(corner.x + r, corner.y), INK, 1.5)

	func _draw_bottom_right_def_arch(w: float, h: float, cream_col: Color) -> void:
		# Vẽ 1/4 đường tròn sắc nét ở góc dưới bên phải
		var corner := Vector2(w - 5, h - 5)
		var r := 30.0
		var pts := PackedVector2Array([corner])
		var arc_pts := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var ang := lerpf(-PI, -PI * 0.5, float(i) / float(steps))
			var p := corner + Vector2(cos(ang), sin(ang)) * r
			pts.append(p)
			arc_pts.append(p)
		draw_colored_polygon(pts, cream_col)
		draw_polyline(arc_pts, INK, 1.6, false)
		draw_line(Vector2(corner.x - r, corner.y), corner, INK, 1.5)
		draw_line(corner, Vector2(corner.x, corner.y - r), INK, 1.5)

	func _draw_rarity_stars(w: float, h: float) -> void:
		var count := clampi(star_count, 1, 5)
		var outer_r := 4.4 if count <= 3 else (3.9 if count == 4 else 3.4)
		var inner_r := outer_r * 0.46
		var step_x := outer_r * 2.15
		var start_x := w * 0.5 - float(count - 1) * step_x * 0.5
		var cy := h - 10.5
		for i in range(count):
			_draw_star(Vector2(start_x + float(i) * step_x, cy), outer_r, inner_r, Color(1.0, 0.84, 0.14))

	func _draw_star(center: Vector2, outer_r: float, inner_r: float, fill: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(10):
			var ang := -PI * 0.5 + float(i) * (PI / 5.0)
			var r := outer_r if (i % 2 == 0) else inner_r
			pts.append(center + Vector2(cos(ang) * r, sin(ang) * r))
		draw_colored_polygon(pts, fill)
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, INK, 1.3, true)

	func _mini_poly(pts: PackedVector2Array, fill: Color) -> void:
		draw_colored_polygon(pts, fill)
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, INK, 1.4, true)
