extends AuthProvider

## Local development auth provider used when running directly in Godot Editor (F5).
## Set env CARDWAR_DEV_ROLE=ADMIN to launch as the Dev Admin account.
func authenticate() -> void:
	var dev_role := OS.get_environment("CARDWAR_DEV_ROLE").strip_edges().to_upper()
	var is_admin_dev := dev_role == "ADMIN"
	var session := {
		"mode": "LOCAL_DEV",
		"playerId": "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee" if is_admin_dev else "11111111-2222-3333-4444-555555555555",
		"displayName": "Admin" if is_admin_dev else "LocalDevPlayer",
		"roles": ["PLAYER", "ADMIN"] if is_admin_dev else ["PLAYER"],
		"accessToken": ""
	}
	call_deferred("emit_signal", "authenticated", session)
