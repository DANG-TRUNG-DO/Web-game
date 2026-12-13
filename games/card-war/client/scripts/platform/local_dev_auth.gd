extends AuthProvider

## Local development auth provider used when running directly in Godot Editor (F5).
## Allows 100% offline/standalone iteration without Web Platform or browser iframe.
func authenticate() -> void:
	var session := {
		"mode": "LOCAL_DEV",
		"playerId": "11111111-2222-3333-4444-555555555555",
		"displayName": "LocalDevPlayer",
		"accessToken": ""
	}
	call_deferred("emit_signal", "authenticated", session)
