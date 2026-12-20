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

	# 1. Tỷ lệ 16:9
	if not is_equal_approx(BattlefieldMapDef.ARENA_REF_ASPECT, 16.0 / 9.0):
		printerr("[LỖI] ARENA_REF_ASPECT không phải 16:9: %f" % BattlefieldMapDef.ARENA_REF_ASPECT)
		ok = false

	# 2. Phép chiếu & nghịch đảo hình thang có chiều cao < 1.0
	var tilt := 0.25
	var p_height := 0.65
	var top_p := BattlefieldMapDef.project_normalized(0.5, 0.0, tilt, p_height)
	var bot_p := BattlefieldMapDef.project_normalized(0.5, 1.0, tilt, p_height)
	if not is_equal_approx(top_p.y, 0.35):
		printerr("[LỖI] Đỉnh hình thang phải ở y=0.35 khi height=0.65, thực tế=%f" % top_p.y)
		ok = false
	if not is_equal_approx(bot_p.y, 1.0):
		printerr("[LỖI] Đáy hình thang phải ở y=1.0, thực tế=%f" % bot_p.y)
		ok = false

	var sample_uv := Vector2(0.30, 0.40)
	var projected := BattlefieldMapDef.project_normalized(sample_uv.x, sample_uv.y, tilt, p_height)
	var unproj := BattlefieldMapDef.unproject_normalized(projected.x, projected.y, tilt, p_height)
	if sample_uv.distance_to(unproj) > 0.001:
		printerr("[LỖI] unproject_normalized không khớp ngược với project_normalized! in=%s out=%s" % [str(sample_uv), str(unproj)])
		ok = false

	# 3. Lưu / đọc perspectiveHeight
	var m := BattlefieldMapDef.new()
	m.perspective_tilt = 0.22
	m.perspective_height = 0.68
	var restored := BattlefieldMapDef.from_dict(m.to_dict())
	if not is_equal_approx(restored.perspective_height, 0.68):
		printerr("[LỖI] perspectiveHeight không được bảo toàn qua to_dict/from_dict: %f" % restored.perspective_height)
		ok = false

	# 4. Kiểm tra MapCreator khởi tạo với Admin & có _trap_height_slider
	var session := GameSession.get_or_create()
	session.set_roles(["ADMIN"])
	var mc_packed: PackedScene = load("res://scenes/map_creator/map_creator.tscn")
	var mc := mc_packed.instantiate()
	root.add_child(mc)
	await process_frame
	if mc._trap_height_slider == null:
		printerr("[LỖI] MapCreator không có _trap_height_slider!")
		ok = false
	else:
		mc._trap_height_slider.value = 0.70
		await process_frame
		if not is_equal_approx(mc._draft.perspective_height, 0.70):
			printerr("[LỖI] Kéo slider chiều cao hình thang không cập nhật _draft.perspective_height!")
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
