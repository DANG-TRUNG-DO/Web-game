extends AuthProvider

## Local development auth provider used when running directly in Godot Editor (F5).
## Set env CARDWAR_DEV_ROLE=ADMIN to launch as the Dev Admin account.
func authenticate() -> void:
	var dev_role := OS.get_environment("CARDWAR_DEV_ROLE").strip_edges().to_upper()
	var is_admin_dev := dev_role == "ADMIN"
	var custom_id := OS.get_environment("CARDWAR_DEV_PLAYER_ID").strip_edges()
	var custom_name := OS.get_environment("CARDWAR_DEV_PLAYER_NAME").strip_edges()
	var default_id := "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee" if is_admin_dev else "11111111-2222-3333-4444-555555555555"
	var default_name := "Admin" if is_admin_dev else "LocalDevPlayer"
	var session := {
		"mode": "LOCAL_DEV",
		"playerId": custom_id if not custom_id.is_empty() else default_id,
		"displayName": custom_name if not custom_name.is_empty() else default_name,
		"roles": ["PLAYER", "ADMIN"] if is_admin_dev else ["PLAYER"],
		"accessToken": ""
	}
	call_deferred("emit_signal", "authenticated", session)
