extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[LỖI] %s" % label)


func _initialize() -> void:
	print("=== Kiểm thử Phòng Tập 3D (TrainingRoom) ===")
	var packed := load("res://scenes/training_room/training_room.tscn") as PackedScene
	_check(packed != null, "Tải được scene training_room.tscn")
	if packed == null:
		quit(1)
		return

	var room := packed.instantiate()
	root.add_child(room)
	room.size = Vector2(1280, 720)
	await process_frame
	await process_frame

	_check(room._arena_view != null, "TrainingRoom khởi tạo ArenaView")
	_check(room._arena_view is Arena3DView, "Mặc định chọn bản đồ 3D cho Phòng Tập")
	if room._arena_view is Arena3DView:
		var view3d := room._arena_view as Arena3DView
		_check(view3d.enable_pilot_creatures, "Bật enable_pilot_creatures để test mọi mẫu 3D")
		_check(view3d.free_camera_enabled, "Bật free_camera_enabled để di chuyển tự do trên toàn bộ map")
		var arena_scene: Arena3DSceneBase = view3d._arena_scene
		_check(arena_scene != null and arena_scene.free_camera_enabled, "Arena3DSceneBase nhận cờ free_camera_enabled")
		if arena_scene != null:
			# Test di chuyển tự do (pan), xoay không tự bật lại, và zoom rộng
			arena_scene.pan_free_camera(Vector3(12.0, 5.0, -8.0))
			_check(arena_scene._target_pan_offset.length() > 10.0, "Di chuyển camera tự do trên map thành công")
			arena_scene.orbit_drag(Vector2(100.0, 40.0))
			arena_scene.end_orbit_drag()
			_check(not arena_scene._spring_returning, "Xoay góc nhìn trong Phòng Tập giữ nguyên góc (không tự bật về mặc định)")
			arena_scene.adjust_zoom(-0.6)
			_check(arena_scene._target_zoom < Arena3DSceneBase.MIN_ZOOM, "Zoom cận cảnh sâu hơn giới hạn trận thường")
			arena_scene.reset_camera()
			_check(arena_scene._target_pan_offset == Vector3.ZERO, "Reset camera đưa vị trí về tâm sân")

	var catalog: CatalogData = room._catalog
	var all_count := catalog.get_all_card_codes().size()
	_check(room._filtered_cards.size() == all_count, "Kho bài hiển thị đủ toàn bộ %d lá bài (thực tế=%d)" % [all_count, room._filtered_cards.size()])

	# Tìm 1 lá 4★ (yêu cầu hi sinh 3★ trong trận thường) có model 3D
	var high_star_3d: CardDef = null
	var any_high_star: CardDef = null
	for code in catalog.get_all_card_codes():
		var c := catalog.get_card(code)
		if c != null and c.is_creature_card() and c.get_required_tribute_stars() >= 2:
			if any_high_star == null:
				any_high_star = c
			var cdef := catalog.get_creature(c.creature_code)
			if cdef != null and not cdef.resolve_model_3d_path().is_empty():
				high_star_3d = c
				break
	var test_card := high_star_3d if high_star_3d != null else any_high_star
	_check(test_card != null, "Tìm được lá bài cấp cao (>=3★) để test thả không hi sinh")

	if test_card != null:
		# Thả lên sân trống Phe Ta KHÔNG cần hi sinh
		var p_inst: CreatureInstance = room.spawn_card_on_land(test_card, GameState.TEAM_PLAYER, 2, false)
		_check(p_inst != null, "Thả quái %s (%d★) lên Ô 3 Phe Ta không cần hi sinh" % [test_card.display_name, test_card.get_star_level()])
		_check(room._player_creatures[2] == p_inst, "Lưu đúng CreatureInstance tại Phe Ta ô 2")
		var p_slot: LandSlot = room._player_land_slots[2]
		_check(p_slot.creature_node != null, "LandSlot Phe Ta gắn CreatureNode thành công")
		if high_star_3d != null and p_slot.creature_node != null:
			_check(p_slot.creature_node.has_3d_model_active, "Kích hoạt mô hình 3D thật trên bệ 3D cho %s" % high_star_3d.display_name)

		# Thả lên sân trống Phe Địch KHÔNG cần hi sinh
		var e_inst: CreatureInstance = room.spawn_card_on_land(test_card, GameState.TEAM_ENEMY, 2, false)
		_check(e_inst != null, "Thả quái %s lên Ô 3 Phe Địch không cần hi sinh" % test_card.display_name)
		_check(room._enemy_creatures[2] == e_inst, "Lưu đúng CreatureInstance tại Phe Địch ô 2")

		# Kiểm tra thanh Inspector hiển thị thông tin quái đang chọn
		_check(room._inspector_panel.visible, "Thanh kiểm thử hoạt ảnh (Inspector) tự hiển thị khi có quái được chọn")

		# Kiểm tra bộ lọc Chỉ 3D
		room._active_faction_filter = "ONLY_3D"
		room._rebuild_card_tray()
		_check(room._filtered_cards.size() > 0, "Bộ lọc Chỉ 3D trả về danh sách thẻ có model 3D (%d lá)" % room._filtered_cards.size())
		var all_have_3d := true
		for fc in room._filtered_cards:
			if not room._card_has_3d_model(fc):
				all_have_3d = false
				break
		_check(all_have_3d, "Mọi thẻ trong bộ lọc Chỉ 3D đều có file .glb 3D")

		# Kiểm tra đổi bản đồ vẫn giữ nguyên quái trên sân
		if catalog.maps.size() >= 2:
			var other_map: BattlefieldMapDef = null
			for m in catalog.maps:
				if m.code != room._active_map.code:
					other_map = m
					break
			if other_map != null:
				room.switch_map(other_map)
				await process_frame
				_check(room._active_map.code == other_map.code, "Đổi bản đồ trực tiếp sang %s thành công" % other_map.name)
				_check(room._player_creatures[2] == p_inst, "Giữ nguyên quái Phe Ta sau khi đổi bản đồ")
				_check(room._enemy_creatures[2] == e_inst, "Giữ nguyên quái Phe Địch sau khi đổi bản đồ")

		# Xóa sân sạch
		room.clear_board()
		_check(room._player_creatures[2] == null and room._enemy_creatures[2] == null, "Xóa Sân dọn sạch cả 2 bên")
		_check(not room._inspector_panel.visible, "Ẩn thanh Inspector sau khi xóa sân")

	room.queue_free()
	await process_frame

	# Kiểm tra MainMenu có nút Phòng Tập 3D
	var menu_packed := load("res://scenes/main_menu/main_menu.tscn") as PackedScene
	_check(menu_packed != null, "Tải được MainMenu scene")
	if menu_packed != null:
		var menu := menu_packed.instantiate()
		root.add_child(menu)
		await process_frame
		var found_btn := _find_button_by_text(menu, "Phòng Tập 3D")
		_check(found_btn != null, "MainMenu có nút 'Phòng Tập 3D' cho người chơi")
		menu.queue_free()
		await process_frame

	print("=== Kết quả: %d đạt, %d lỗi ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _find_button_by_text(node: Node, target: String) -> Button:
	if node is Button and (node as Button).text == target:
		return node as Button
	for ch in node.get_children():
		var res := _find_button_by_text(ch, target)
		if res != null:
			return res
	return null
