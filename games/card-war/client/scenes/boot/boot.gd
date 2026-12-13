extends Control

const LocalDevAuth = preload("res://scripts/platform/local_dev_auth.gd")
const WebBridgeAuth = preload("res://scripts/platform/web_bridge_auth.gd")

@onready var status_label: Label = $CenterContainer/VBox/StatusLabel

var _auth_provider: AuthProvider


func _ready() -> void:
	if OS.has_feature("web"):
		status_label.text = "Chế độ Cổng Web: đang chờ vé từ Nền tảng..."
		_auth_provider = WebBridgeAuth.new()
	else:
		status_label.text = "Chế độ LocalDev: đang đăng nhập..."
		_auth_provider = LocalDevAuth.new()

	add_child(_auth_provider)
	_auth_provider.authenticated.connect(_on_authenticated)
	_auth_provider.auth_failed.connect(_on_auth_failed)
	_auth_provider.authenticate()


func _on_authenticated(session_data: Dictionary) -> void:
	var session := GameSession.get_or_create()
	if session_data.has("baseUrl"):
		session.base_url = str(session_data["baseUrl"])
	session.player_id = str(session_data.get("playerId", session.player_id))
	session.display_name = str(session_data.get("displayName", session.display_name))
	if session.display_name == "LocalDevPlayer":
		session.display_name = "Người Chơi"
	session.access_token = str(session_data.get("accessToken", ""))

	var api := ApiClient.new(session.base_url, session.access_token)
	api.request_timeout = 2.0
	add_child(api)

	if not OS.has_feature("web") and session.access_token.is_empty():
		status_label.text = "Đang kết nối Máy chủ Card War (localhost:8081)..."
		var login_res := await api.dev_login(session.player_id, session.display_name)
		if login_res["ok"] and login_res["data"] is Dictionary:
			session.access_token = str(login_res["data"].get("accessToken", ""))
			session.display_name = str(login_res["data"].get("displayName", session.display_name))
			api.access_token = session.access_token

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


func _on_auth_failed(code: String, message: String) -> void:
	status_label.text = "Đăng nhập thất bại [%s]: %s" % [code, message]
