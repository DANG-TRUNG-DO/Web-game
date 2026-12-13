class_name AuthProvider
extends Node

signal authenticated(session_data: Dictionary)
signal auth_failed(code: String, message: String)


func authenticate() -> void:
	push_error("AuthProvider.authenticate() must be overridden by a subclass.")
