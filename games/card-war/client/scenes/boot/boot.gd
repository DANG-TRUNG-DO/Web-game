extends Control

const LocalDevAuth = preload("res://scripts/platform/local_dev_auth.gd")
const WebBridgeAuth = preload("res://scripts/platform/web_bridge_auth.gd")

@onready var _bg_rect: ColorRect = $Background
@onready var _center: CenterContainer = $CenterContainer
@onready var _vbox: VBoxContainer = $CenterContainer/VBox
@onready var _title_label: Label = $CenterContainer/VBox/Title
@onready var status_label: Label = $CenterContainer/VBox/StatusLabel
@onready var guest_button: Button = $CenterContainer/VBox/GuestButton

var _auth_provider: AuthProvider


func _ready() -> void:
	_apply_cartoon_boot_ui()
	guest_button.pressed.connect(_on_guest_login_pressed)

	if OS.has_feature("web"):
		var raw_room := str(JavaScriptBridge.eval("(new URLSearchParams(window.location.search)).get('room') || ''"))
		var clean_room := raw_room.strip_edges().to_upper()
		if not clean_room.is_empty():
			GameSession.get_or_create().pending_room_code = clean_room
		status_label.text = "Chế độ Cổng Web: đang chờ vé từ Nền tảng..."
		guest_button.visible = true
		_auth_provider = WebBridgeAuth.new()
	else:
		status_label.text = "Chế độ LocalDev: đang đăng nhập..."
		guest_button.visible = false
		_auth_provider = LocalDevAuth.new()

	add_child(_auth_provider)
	_auth_provider.authenticated.connect(_on_authenticated)
	_auth_provider.auth_failed.connect(_on_auth_failed)
	_auth_provider.authenticate()


func _on_authenticated(session_data: Dictionary) -> void:
	var session := GameSession.get_or_create()
	if session_data.has("baseUrl"):
		session.base_url = str(session_data["baseUrl"])
	elif OS.has_feature("web"):
		session.base_url = WebBridgeAuth._resolve_backend_base_url()
	session.player_id = str(session_data.get("playerId", session.player_id))
	session.display_name = str(session_data.get("displayName", session.display_name))
	if session.display_name == "LocalDevPlayer":
		session.display_name = "Người Chơi"
	if session_data.has("roles"):
		session.set_roles(session_data.get("roles"))
	else:
		session.set_roles(["PLAYER"])
	session.access_token = str(session_data.get("accessToken", ""))
	if not session.access_token.is_empty():
		session.set_token_expiry(int(session_data.get("expiresIn", 3600)))

	await _connect_backend_and_enter_menu(session)


func _on_auth_failed(code: String, message: String) -> void:
	status_label.text = "Đăng nhập cổng thất bại [%s]: %s\nBạn có thể bấm nút bên dưới để vào bằng Tài Khoản Tạm!" % [code, message]
	guest_button.visible = true


func _on_guest_login_pressed() -> void:
	guest_button.disabled = true
	status_label.text = "Đang đăng nhập Tài Khoản Tạm..."
	var session := GameSession.get_or_create()
	var rand_id := GameSession.generate_uuid_v4()
	session.player_id = rand_id
	session.display_name = "Khách_" + rand_id.substr(0, 4).to_upper()
	session.set_roles(["PLAYER"])
	session.access_token = ""
	if OS.has_feature("web"):
		session.base_url = WebBridgeAuth._resolve_backend_base_url()
	await _connect_backend_and_enter_menu(session)


func _connect_backend_and_enter_menu(session: GameSession) -> void:
	var api := ApiClient.new(session.base_url, session.access_token)
	api.request_timeout = 2.5
	add_child(api)

	if session.access_token.is_empty():
		status_label.text = "Đang kết nối Máy chủ Card War (%s)..." % session.base_url
		var login_res := await api.dev_login(session.player_id, session.display_name, session.roles)
		if login_res["ok"] and login_res["data"] is Dictionary:
			session.access_token = str(login_res["data"].get("accessToken", ""))
			session.set_token_expiry(int(login_res["data"].get("expiresIn", 3600)))
			session.display_name = str(login_res["data"].get("displayName", session.display_name))
			if login_res["data"].has("roles"):
				session.set_roles(login_res["data"].get("roles"))
			api.access_token = session.access_token

	var cat_res := await api.fetch_catalog()
	if cat_res["ok"] and cat_res["data"] is Dictionary:
		session.catalog.apply_remote_catalog(cat_res["data"])
		await api.prefetch_catalog_media(session.catalog)

	if not session.access_token.is_empty():
		var state_res := await api.fetch_player_state()
		if state_res["ok"] and state_res["data"] is Dictionary:
			session.apply_player_state(state_res["data"])
			session.online_mode = true
			status_label.text = "Đã kết nối! Xin chào, %s (Cấp %d)" % [session.display_name, session.level]
		else:
			session.online_mode = false
			status_label.text = "Chế độ Offline — Xin chào, %s!" % session.display_name
	else:
		session.online_mode = false
		status_label.text = "Chế độ Offline — Xin chào, %s!" % session.display_name

	api.queue_free()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")


func _apply_cartoon_boot_ui() -> void:
	theme = CartoonUITheme.get_theme()
	if _bg_rect != null:
		_bg_rect.visible = false

	var backdrop := CartoonUITheme.create_paper_backdrop()
	add_child(backdrop)
	move_child(backdrop, 0)

	# Bọc VBox trong Panel card.png + ruy-băng tiêu đề + thỏ ló đầu dễ thương
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -14)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER

	var peek_tex := CartoonUITheme.load_raw_texture("%s/ui/decor/peek.png" % CartoonUITheme.MP_ROOT)
	if peek_tex != null:
		var peek := TextureRect.new()
		peek.texture = peek_tex
		peek.custom_minimum_size = Vector2(96, 86)
		peek.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		peek.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		peek.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(peek)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(490, 210)
	card.add_theme_stylebox_override("panel", CartoonUITheme.make_card_panel_style(28, 24))
	stack.add_child(card)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 14)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(inner)

	var banner := CartoonUITheme.create_ribbon_banner("ARCADIA: ĐẠI CHIẾN THẺ BÀI", Vector2(400, 62), 18)
	inner.add_child(banner)

	if _title_label != null:
		_title_label.visible = false

	if _vbox != null:
		_vbox.visible = false
	if _center != null:
		_center.add_child(stack)

	if status_label != null:
		status_label.reparent(inner, false)
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_label.add_theme_font_size_override("font_size", 15)
		status_label.add_theme_color_override("font_color", CartoonUITheme.INK_DARK)

	if guest_button != null:
		guest_button.reparent(inner, false)
		guest_button.custom_minimum_size = Vector2(280, 48)
		guest_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		CartoonUITheme.style_button(guest_button, "sun", "play", 20)
