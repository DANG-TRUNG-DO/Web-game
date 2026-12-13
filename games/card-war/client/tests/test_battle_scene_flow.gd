extends SceneTree

## Test tích hợp thực tế BattleScene UI (SceneTree):
## Kiểm tra vào trận -> bấm Kết Thúc Lượt ngay ở Lượt 1 -> chờ AI xong -> Lượt 2 không bị đóng băng và vẫn đặt được quái vật!

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/battle/battle_scene.tscn")
	var scene := packed.instantiate()
	root.add_child(scene)

	await process_frame
	await process_frame

	# 1. Bấm Kết Thúc Lượt ngay ở Lượt 1
	scene._on_end_turn_pressed()

	# Chờ tối đa 6 giây cho AI đánh xong toàn bộ animation
	var elapsed := 0.0
	while (scene._ai_running or scene._is_animating) and elapsed < 6.0:
		await create_timer(0.1).timeout
		elapsed += 0.1

	var ok := true
	if scene._ai_running:
		printerr("[LỖI] _ai_running vẫn bị kẹt true sau khi hết lượt AI!")
		ok = false
	if scene._is_animating:
		printerr("[LỖI] _is_animating vẫn bị kẹt true sau khi hết lượt AI!")
		ok = false
	if not scene._engine.turn_manager.is_player_active():
		printerr("[LỖI] Không quay về lượt người chơi!")
		ok = false
	if scene._engine.state.turn_number != 2:
		printerr("[LỖI] Turn không tăng lên 2 (hiện tại: %d)" % scene._engine.state.turn_number)
		ok = false
	if scene._end_turn_btn.disabled:
		printerr("[LỖI] Nút Kết Thúc Lượt vẫn bị khóa ở Lượt 2!")
		ok = false

	# 2. Thử thả tất cả quái vật trên tay xuống các Land trống ở Lượt 2
	var placed := 0
	for land_idx in range(GameState.LAND_COUNT):
		var hand: Array[CardDef] = scene._engine.state.player_deck.hand
		var m_idx := -1
		for i in range(hand.size()):
			if hand[i].is_creature_card():
				m_idx = i
				break
		if m_idx < 0:
			break
		scene._on_creature_card_dropped_on_land(m_idx, land_idx)
		placed += 1

	if placed == 0:
		printerr("[LỖI] Không thả được quái vật nào xuống sân ở Lượt 2!")
		ok = false
	if scene._is_animating:
		printerr("[LỖI] Thả quái vật bị bật _is_animating gây chặn thao tác!")
		ok = false

	print("=== BattleScene End-Turn & Multi-Summon Test: %s (đặt %d quái ở Lượt 2, sau %.1fs) ===" % [
		"ĐẠT" if ok else "THẤT BẠI", placed, elapsed
	])
	quit(0 if ok else 1)
