extends Control

const LocalDevAuth = preload("res://scripts/platform/local_dev_auth.gd")
const WebBridgeAuth = preload("res://scripts/platform/web_bridge_auth.gd")

@onready var status_label: Label = $CenterContainer/VBox/StatusLabel

var _auth_provider: AuthProvider


func _ready() -> void:
	if OS.has_feature("web"):
		status_label.text = "Web Portal Mode: waiting for Platform LAUNCH_TICKET..."
		_auth_provider = WebBridgeAuth.new()
	else:
		status_label.text = "Editor LocalDevMode: signing in locally..."
		_auth_provider = LocalDevAuth.new()

	add_child(_auth_provider)
	_auth_provider.authenticated.connect(_on_authenticated)
	_auth_provider.auth_failed.connect(_on_auth_failed)
	_auth_provider.authenticate()


func _on_authenticated(session_data: Dictionary) -> void:
	var name_str: String = str(session_data.get("displayName", "Player"))
	var mode_str: String = "Web" if OS.has_feature("web") else "LocalDevMode"
	status_label.text = "Ready (%s) — Welcome, %s!" % [mode_str, name_str]
	Engine.set_meta("arcadia_session", session_data)
	call_deferred("_enter_battle_scene")


func _enter_battle_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/battle/battle_scene.tscn")


func _on_auth_failed(code: String, message: String) -> void:
	status_label.text = "Auth failed [%s]: %s" % [code, message]
