extends SceneTree

## Runs shared combat-test-vectors.json against GDScript CombatEngine to ensure parity with Java PvpCombatEngine.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var path := ProjectSettings.globalize_path("res://../../../contracts/card-war/combat-test-vectors.json")
	if not FileAccess.file_exists(path):
		printerr("[LỖI] Không tìm thấy combat-test-vectors.json tại %s" % path)
		quit(1)
		return

	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		printerr("[LỖI] JSON không hợp lệ")
		quit(1)
		return

	var cat := CatalogData.new()
	var stage := cat.get_stage("stage_novice")
	var ok := true

	for scenario in parsed.get("scenarios", []):
		var s_name := str(scenario.get("name", ""))
		var p1_deck := cat.build_card_list(scenario.get("p1Deck", []))
		var p2_deck := cat.build_card_list(scenario.get("p2Deck", []))

		var engine := CombatEngine.new(1)
		engine.start_match(stage, p1_deck, p2_deck)

		for step in scenario.get("steps", []):
			if step.has("cmd"):
				var team := GameState.TEAM_PLAYER if str(step.get("actor", "P1")) == "P1" else GameState.TEAM_ENEMY
				var cmd := str(step.get("cmd", ""))
				match cmd:
					"SUMMON":
						var card_code := str(step.get("cardCode", ""))
						var land := int(step.get("landIndex", 0))
						var idx := _find_card_idx(engine.state.get_deck(team).hand, card_code)
						if idx < 0 or not engine.summon_creature(team, idx, land, cat):
							printerr("[LỖI] [%s] SUMMON %s thất bại" % [s_name, card_code])
							ok = false
					"RECALL":
						var land := int(step.get("landIndex", 0))
						if not engine.recall_creature(team, land):
							printerr("[LỖI] [%s] RECALL %d thất bại" % [s_name, land])
							ok = false
					"SKILL":
						var land := int(step.get("landIndex", 0))
						var c := engine.state.get_creature_at(team, land)
						if c == null or not engine.activate_skill(team, c.id):
							printerr("[LỖI] [%s] SKILL %d thất bại" % [s_name, land])
							ok = false
					"ATTACK":
						var land := int(step.get("landIndex", 0))
						var c := engine.state.get_creature_at(team, land)
						if c == null or not engine.attack_opposite_land(team, c.id):
							printerr("[LỖI] [%s] ATTACK %d thất bại" % [s_name, land])
							ok = false
			elif step.has("assert"):
				var assert_type := str(step.get("assert", ""))
				var team := GameState.TEAM_PLAYER if str(step.get("team", "P1")) == "P1" else GameState.TEAM_ENEMY
				match assert_type:
					"CREATURE":
						var land := int(step.get("landIndex", 0))
						var c := engine.state.get_creature_at(team, land)
						if c == null:
							printerr("[LỖI] [%s] Không có quái ở Land %d" % [s_name, land])
							ok = false
						else:
							if step.has("shield") and c.shield != int(step["shield"]):
								printerr("[LỖI] [%s] Shield sai: %d != %d" % [s_name, c.shield, int(step["shield"])])
								ok = false
							if step.has("effectiveAtk") and c.get_effective_atk() != int(step["effectiveAtk"]):
								printerr("[LỖI] [%s] ATK sai: %d != %d" % [s_name, c.get_effective_atk(), int(step["effectiveAtk"])])
								ok = false
					"EMPTY_LAND":
						var land := int(step.get("landIndex", 0))
						if engine.state.get_creature_at(team, land) != null:
							printerr("[LỖI] [%s] Land %d phải trống" % [s_name, land])
							ok = false
					"HERO_HP":
						var actual := engine.state.player_hero_hp if team == GameState.TEAM_PLAYER else engine.state.enemy_hero_hp
						if actual != int(step["hp"]):
							printerr("[LỖI] [%s] Hero HP sai: %d != %d" % [s_name, actual, int(step["hp"])])
							ok = false

	print("=== Combat Vector Parity Test (GDScript): %s ===" % ("ĐẠT" if ok else "THẤT BẠI"))
	quit(0 if ok else 1)


static func _find_card_idx(hand: Array[CardDef], code: String) -> int:
	for i in range(hand.size()):
		if hand[i].code == code:
			return i
	return -1
