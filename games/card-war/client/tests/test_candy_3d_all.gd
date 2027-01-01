extends SceneTree

## Kiểm thử toàn bộ 53 quái thú hệ Kẹo + khung xem Model 3D trong Từ Điển Thẻ Bài.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[LỖI] %s" % msg)


func _run() -> void:
	var sess := GameSession.get_or_create()
	var cat := sess.catalog

	var candy_creatures: Array[CreatureDef] = []
	for code in cat.creatures:
		var cdef: CreatureDef = cat.creatures[code]
		if cdef != null and cdef.faction.strip_edges().to_upper() in ["KẸO", "CANDY"]:
			candy_creatures.append(cdef)

	_assert_true(candy_creatures.size() == 53, "Hệ Kẹo phải có đủ 53 quái thú (thực tế: %d)" % candy_creatures.size())

	var loaded_count := 0
	for cdef in candy_creatures:
		var path := cdef.resolve_model_3d_path()
		var ok_path := not path.is_empty() and ResourceLoader.exists(path)
		_assert_true(ok_path, "%s resolve đúng GLB (%s)" % [cdef.code, path])
		_assert_true(cdef.code in Creature3DHost.RELEASED_CODES, "%s nằm trong RELEASED_CODES" % cdef.code)
		if not ok_path:
			continue
		var host := Creature3DHost.new()
		root.add_child(host)
		var inst := CreatureInstance.new("CHECK_" + cdef.code, GameState.TEAM_PLAYER, 0, cdef)
		var ok := host.setup(inst, path, true)
		_assert_true(ok and host.has_model(), "%s nạp thành công vào Creature3DHost" % cdef.code)
		if ok and host.has_model():
			loaded_count += 1
		host.queue_free()

	await process_frame

	# Kiểm tra CardDictionary mở chế độ Model 3D cho lá hệ Kẹo
	var dict := CardDictionary.new()
	root.add_child(dict)
	await process_frame
	dict._selected_card_code = "custom_candy_t_rex"
	dict._detail_mode = "MODEL"
	dict._prefer_2d_model = false
	dict._refresh_detail_panel()
	await process_frame

	var pv3d: Creature3DPreview = null
	for ch in dict._detail_preview_holder.get_children():
		if ch is Creature3DPreview:
			pv3d = ch
			break
	_assert_true(pv3d != null and pv3d.has_loaded_model(), "CardDictionary hiển thị Creature3DPreview cho custom_candy_t_rex")
	_assert_true(dict._detail_mode_model_btn.text == "Model 3D", "Nút chế độ model hiển thị 'Model 3D' khi lá có GLB")

	# Kiểm tra fallback 2D khi người chơi bấm nút 2D
	dict._prefer_2d_model = true
	dict._refresh_detail_panel()
	await process_frame
	var found_3d_after_toggle := false
	for ch in dict._detail_preview_holder.get_children():
		if ch is Creature3DPreview:
			found_3d_after_toggle = true
	_assert_true(not found_3d_after_toggle, "CardDictionary chuyển về 2D khi bật _prefer_2d_model")

	dict.queue_free()
	await process_frame

	print("TỔNG KẾT: %d/53 quái Kẹo nạp GLB thành công | PASSED=%d | FAILED=%d" % [loaded_count, _passed, _failed])
	quit(0 if _failed == 0 else 1)
