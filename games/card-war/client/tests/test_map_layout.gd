extends SceneTree

## Kiểm thử các tính năng Bản Đồ Chiến Trường:
## 1. ARENA_REF_ASPECT = 16:9 khớp màn hình BattleScene, không cắt ảnh nền 16:9.
## 2. Chiều cao hình thang (perspective_height) thay đổi được cạnh trên (không còn bị dính mép trên y=0) & unproject khớp ngược 100%.
## 3. Lưu/đọc perspectiveHeight qua to_dict / from_dict.
## 4. BattleScene không tạo thanh chia đôi (ColorRect) trong _map_back_layer và MapCreator khởi tạo thành công với slider Chiều cao hình thang.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true

	# 1. Tỷ lệ 16:9 & 20 mức cỡ ô đặt thẻ (min = 0.5, max = 2.0)
	if not is_equal_approx(BattlefieldMapDef.ARENA_REF_ASPECT, 16.0 / 9.0):
		printerr("[LỖI] ARENA_REF_ASPECT không phải 16:9: %f" % BattlefieldMapDef.ARENA_REF_ASPECT)
		ok = false
	if BattlefieldMapDef.SLOT_SIZE_STEPS != 20:
		printerr("[LỖI] SLOT_SIZE_STEPS phải là 20, thực tế=%d" % BattlefieldMapDef.SLOT_SIZE_STEPS)
		ok = false
	if not is_equal_approx(BattlefieldMapDef.slot_level_to_factor(1), 0.5):
		printerr("[LỖI] Mức 1 phải giữ nguyên min=0.5, thực tế=%f" % BattlefieldMapDef.slot_level_to_factor(1))
		ok = false
	if not is_equal_approx(BattlefieldMapDef.slot_level_to_factor(20), 2.0):
		printerr("[LỖI] Mức 20 phải là 2.0 (gấp đôi max cũ), thực tế=%f" % BattlefieldMapDef.slot_level_to_factor(20))
		ok = false

	# 2. Phép chiếu & nghịch đảo hình thang (tilt max = 0.70 -> đỉnh 30%, height < 1.0, bottom < 1.0)
	if not is_equal_approx(BattlefieldMapDef.MAX_PERSPECTIVE_TILT, 0.70):
		printerr("[LỖI] MAX_PERSPECTIVE_TILT phải là 0.70 (Đỉnh 30%%), thực tế=%f" % BattlefieldMapDef.MAX_PERSPECTIVE_TILT)
		ok = false
	var top_w_at_max := BattlefieldMapDef.perspective_scale(0.0, 0.70)
	if not is_equal_approx(top_w_at_max, 0.30):
		printerr("[LỖI] Bề rộng đỉnh tại tilt=0.70 phải là 0.30 (30%%), thực tế=%f" % top_w_at_max)
		ok = false

	var tilt := 0.70
	var p_height := 0.55
	var p_bottom := 0.84
	var top_p := BattlefieldMapDef.project_normalized(0.5, 0.0, tilt, p_height, p_bottom)
	var bot_p := BattlefieldMapDef.project_normalized(0.5, 1.0, tilt, p_height, p_bottom)
	if not is_equal_approx(top_p.y, 0.29):
		printerr("[LỖI] Đỉnh hình thang phải ở y=0.29 (0.84 - 0.55), thực tế=%f" % top_p.y)
		ok = false
	if not is_equal_approx(bot_p.y, 0.84):
		printerr("[LỖI] Đáy hình thang phải ở y=0.84, thực tế=%f" % bot_p.y)
		ok = false

	var sample_uv := Vector2(0.30, 0.40)
	var projected := BattlefieldMapDef.project_normalized(sample_uv.x, sample_uv.y, tilt, p_height, p_bottom)
	var unproj := BattlefieldMapDef.unproject_normalized(projected.x, projected.y, tilt, p_height, p_bottom)
	if sample_uv.distance_to(unproj) > 0.001:
		printerr("[LỖI] unproject_normalized không khớp ngược với project_normalized! in=%s out=%s" % [str(sample_uv), str(unproj)])
		ok = false

	# 3. Lưu / đọc perspectiveHeight & perspectiveBottom
	var m := BattlefieldMapDef.new()
	m.perspective_tilt = 0.65
	m.perspective_height = 0.60
	m.perspective_bottom = 0.82
	var restored := BattlefieldMapDef.from_dict(m.to_dict())
	if not is_equal_approx(restored.perspective_tilt, 0.65):
		printerr("[LỖI] perspectiveTilt không được bảo toàn: %f" % restored.perspective_tilt)
		ok = false
	if not is_equal_approx(restored.perspective_height, 0.60):
		printerr("[LỖI] perspectiveHeight không được bảo toàn qua to_dict/from_dict: %f" % restored.perspective_height)
		ok = false
	if not is_equal_approx(restored.perspective_bottom, 0.82):
		printerr("[LỖI] perspectiveBottom không được bảo toàn qua to_dict/from_dict: %f" % restored.perspective_bottom)
		ok = false

	# 4. Kiểm tra MapCreator khởi tạo với Admin & có _trap_height_slider
	var session := GameSession.get_or_create()
	session.set_roles(["ADMIN"])
	var mc_packed: PackedScene = load("res://scenes/map_creator/map_creator.tscn")
	var mc := mc_packed.instantiate()
	root.add_child(mc)
	await process_frame
	if mc._trap_height_slider == null or mc._trap_bottom_slider == null:
		printerr("[LỖI] MapCreator thiếu slider chiều cao hoặc vị trí đáy hình thang!")
		ok = false
	else:
		mc._trap_height_slider.value = 0.70
		mc._trap_bottom_slider.value = 0.85
		await process_frame
		if not is_equal_approx(mc._draft.perspective_height, 0.70):
			printerr("[LỖI] Kéo slider chiều cao hình thang không cập nhật _draft.perspective_height!")
			ok = false
		if not is_equal_approx(mc._draft.perspective_bottom, 0.85):
			printerr("[LỖI] Kéo slider đáy hình thang không cập nhật _draft.perspective_bottom!")
			ok = false

	# 4b. Kiểm tra mở hộp chọn ảnh Background khóa từ res://assets/lane trở đi (không cho lên thư mục cha)
	mc._on_import_bg_pressed()
	await process_frame
	if not mc._bg_picker_overlay.visible or mc._bg_picker_current_dir != "res://assets/lane":
		printerr("[LỖI] Bấm Import Background phải mở tại res://assets/lane! Thực tế=%s" % mc._bg_picker_current_dir)
		ok = false
	if not mc._bg_picker_up_btn.disabled:
		printerr("[LỖI] Nút Lên phải bị khóa tại thư mục gốc res://assets/lane!")
		ok = false
	mc._open_bg_picker("res://assets")
	if mc._bg_picker_current_dir != "res://assets/lane":
		printerr("[LỖI] Không được phép truy cập thư mục cha res://assets! Thực tế=%s" % mc._bg_picker_current_dir)
		ok = false
	mc._open_bg_picker("res://assets/lane/candy")
	await process_frame
	if mc._bg_picker_grid.get_child_count() < 7:
		printerr("[LỖI] Thư mục res://assets/lane/candy không hiển thị đủ 7 ảnh candy! Thực tế=%d" % mc._bg_picker_grid.get_child_count())
		ok = false
	mc._select_asset_bg("res://assets/lane/candy/candy1.png", "candy1.png")
	await process_frame
	if mc._draft.background_image_path != "res://assets/lane/candy/candy1.png" or mc._bg_picker_overlay.visible:
		printerr("[LỖI] Chọn ảnh nền từ tab assets không gán đúng background_image_path hoặc không đóng tab!")
		ok = false
	var loaded_tex := BattlefieldMapRenderer.load_custom_image_texture("res://assets/lane/candy/candy1.png")
	if loaded_tex == null:
		printerr("[LỖI] Không nạp được texture res://assets/lane/candy/candy1.png!")
		ok = false
	mc.queue_free()
	await process_frame

	# 5. Kiểm tra BattleScene không vẽ ColorRect thanh chia đôi trong _map_back_layer
	var bs_packed: PackedScene = load("res://scenes/battle/battle_scene.tscn")
	var bs := bs_packed.instantiate()
	root.add_child(bs)
	await process_frame
	await process_frame
	for ch in bs._map_back_layer.get_children():
		if ch is ColorRect:
			printerr("[LỖI] BattleScene vẫn còn thanh chia đôi ColorRect trong _map_back_layer!")
			ok = false
	bs.queue_free()

	print("=== Map Creator & Battlefield Layout Test: %s ===" % ("ĐẠT" if ok else "THẤT BẠI"))
	quit(0 if ok else 1)
