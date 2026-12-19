extends Node

## Quản lý con trỏ chuột tùy chỉnh từ DEMO_Cozy_UI_Pack_doboui/Cursors/Cursors_Crosshairs/Cursors_128px.
## Tự động đổi sang ảnh trạng thái nhấn (Cursor1Clicked_128px.png) khi giữ chuột trái.

const CURSOR_NORMAL_PATH := "res://assets/ui/DEMO_Cozy_UI_Pack_doboui/DEMO_Cozy_UI_Pack_doboui/Cursors/Cursors_Crosshairs/Cursors_128px/Cursor1_128px.png"
const CURSOR_CLICKED_PATH := "res://assets/ui/DEMO_Cozy_UI_Pack_doboui/DEMO_Cozy_UI_Pack_doboui/Cursors/Cursors_Crosshairs/Cursors_128px/Cursor1Clicked_128px.png"

const TARGET_HEIGHT_PX := 34
const HOTSPOT := Vector2(5, 4)

var _normal_tex: Texture2D
var _clicked_tex: Texture2D
var _is_pressed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_normal_tex = _load_cursor_texture(CURSOR_NORMAL_PATH)
	_clicked_tex = _load_cursor_texture(CURSOR_CLICKED_PATH)
	if _normal_tex != null:
		_apply_cursor(_normal_tex)


func _input(event: InputEvent) -> void:
	if _normal_tex == null or _clicked_tex == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _is_pressed:
			_is_pressed = true
			_apply_cursor(_clicked_tex)
		elif not event.pressed and _is_pressed:
			_is_pressed = false
			_apply_cursor(_normal_tex)


func _apply_cursor(tex: Texture2D) -> void:
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, HOTSPOT)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_POINTING_HAND, HOTSPOT)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_DRAG, HOTSPOT)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_CAN_DROP, HOTSPOT)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_FORBIDDEN, HOTSPOT)


static func _load_cursor_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var raw := load(path) as Texture2D
	if raw == null:
		return null
	var img := raw.get_image()
	if img == null:
		return raw
	if img.is_compressed():
		img.decompress()
	var orig_w := maxi(1, img.get_width())
	var orig_h := maxi(1, img.get_height())
	var scale := float(TARGET_HEIGHT_PX) / float(orig_h)
	var new_w := maxi(8, int(round(orig_w * scale)))
	img.resize(new_w, TARGET_HEIGHT_PX, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)
