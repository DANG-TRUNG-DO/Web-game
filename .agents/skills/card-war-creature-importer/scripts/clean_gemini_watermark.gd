extends SceneTree

## Headless Godot tool: Phát hiện & xóa logo Gemini ở góc dưới bên phải ảnh model (*_x.*)
## sử dụng trực tiếp ImageBgRemover chế độ 3 (MODE_HYBRID_WAND: viền + Magic Wand).
##
## Cách chạy:
##   Godot_v4.8-stable_win64_console.exe --headless --path games/card-war/client \
##     --script <abs_path_to_this_script> -- <input_dir> [--dry-run] [--tolerance 0.24]

const IMAGE_EXTS := ["png", "webp", "jpg", "jpeg"]
const CORNER_START_RATIO := 0.76
const MAX_WATERMARK_AREA_RATIO := 0.045
const MIN_WATERMARK_PIXELS := 1
const ALPHA_THRESHOLD := 0.015


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var user_args := OS.get_cmdline_user_args()
	if user_args.is_empty():
		printerr("[ERROR] Missing <input_dir>. Usage: -- <input_dir> [--dry-run] [--tolerance 0.24]")
		quit(1)
		return

	var input_dir := ""
	var dry_run := false
	var tolerance := 0.24
	var i := 0
	while i < user_args.size():
		var a := str(user_args[i])
		if a == "--dry-run":
			dry_run = true
		elif a == "--tolerance" and i + 1 < user_args.size():
			tolerance = clampf(float(user_args[i + 1]), 0.05, 0.45)
			i += 1
		elif input_dir.is_empty():
			input_dir = a
		i += 1

	if input_dir.is_empty() or not DirAccess.dir_exists_absolute(input_dir):
		printerr("[ERROR] Directory not found: %s" % input_dir)
		quit(1)
		return

	var files: Array[String] = []
	_collect_model_files(input_dir, files)
	files.sort()

	var detected := 0
	var cleaned := 0
	for path in files:
		var img := Image.load_from_file(path)
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGBA8)

		# Chạy thử tách nền viền (không lưu) để kiểm tra thành phần liên thông ở góc dưới bên phải
		var probe_res := ImageBgRemover.process_image_with_meta(img, 0.16, true, ImageBgRemover.MODE_EDGE_FLOOD, [])
		var probe_img: Image = probe_res.get("image", img)
		var comps := _detect_bottom_right_watermark_components(probe_img)
		if comps.is_empty():
			continue

		detected += 1
		if dry_run:
			print("[DETECTED] %s (%d corner component(s))" % [path, comps.size()])
			continue

		# Áp dụng chính ImageBgRemover chế độ 3 (MODE_HYBRID_WAND) với các điểm Magic Wand tại logo Gemini
		var current := probe_img
		var total_erased := 0
		for _pass in range(3):
			var pass_comps := _detect_bottom_right_watermark_components(current)
			if pass_comps.is_empty():
				break
			var pass_seeds: Array[Vector2] = []
			for c: Dictionary in pass_comps:
				pass_seeds.append(c["center"] as Vector2)
			var res := ImageBgRemover.process_image_with_meta(
				current, tolerance, true, ImageBgRemover.MODE_HYBRID_WAND, pass_seeds
			)
			current = res.get("image", current)
			total_erased += int(res.get("wand_erased_count", 0))
			# Quét sạch phần viền mờ anti-aliasing còn sót lại trong cụm tách biệt ở góc dưới-phải
			var residual_comps := _detect_bottom_right_watermark_components(current)
			if not residual_comps.is_empty():
				_erase_component_rects(current, residual_comps)
				var recrop := ImageBgRemover.process_image_with_meta(
					current, 0.16, true, ImageBgRemover.MODE_HYBRID_WAND, []
				)
				current = recrop.get("image", current)

		var saved_ok := _save_image_same_format(current, path)
		if saved_ok:
			cleaned += 1
			print("[CLEANED] %s (Hybrid+Wand passes erased=%d)" % [path, total_erased])
		else:
			printerr("[ERROR] Failed to save cleaned image: %s" % path)

	print("=== Gemini Watermark Cleaner (%s): scanned=%d, detected=%d, cleaned=%d ===" % [
		"DRY-RUN" if dry_run else "APPLY", files.size(), detected, cleaned
	])
	quit(0)


func _collect_model_files(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var name := da.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if da.current_is_dir():
				_collect_model_files(full, out)
			else:
				var ext := name.get_extension().to_lower()
				var stem := name.get_basename()
				if ext in IMAGE_EXTS and stem.ends_with("_x"):
					out.append(full)
		name = da.get_next()
	da.list_dir_end()


func _detect_bottom_right_watermark_components(img: Image) -> Array[Dictionary]:
	var w := img.get_width()
	var h := img.get_height()
	if w < 16 or h < 16:
		return []

	var total_px := float(w * h)
	var roi_x0 := int(floor(float(w) * CORNER_START_RATIO))
	var roi_y0 := int(floor(float(h) * CORNER_START_RATIO))

	var visited := PackedByteArray()
	visited.resize(w * h)
	var comps: Array[Dictionary] = []

	for y in range(roi_y0, h):
		for x in range(roi_x0, w):
			var idx := y * w + x
			if visited[idx] != 0:
				continue
			if img.get_pixel(x, y).a < ALPHA_THRESHOLD:
				continue

			# BFS tìm thành phần liên thông của cụm pixel này trên toàn ảnh
			var queue := PackedInt32Array([idx])
			visited[idx] = 1
			var head := 0
			var min_x := x
			var max_x := x
			var min_y := y
			var max_y := y
			var sum_x := 0.0
			var sum_y := 0.0
			var count := 0

			while head < queue.size():
				var cur := queue[head]
				head += 1
				var px := cur % w
				var py := cur / w
				count += 1
				sum_x += float(px)
				sum_y += float(py)
				if px < min_x: min_x = px
				if px > max_x: max_x = px
				if py < min_y: min_y = py
				if py > max_y: max_y = py

				for d: Vector2i in [
					Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
					Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
				]:
					var nx: int = px + d.x
					var ny: int = py + d.y
					if nx < 0 or nx >= w or ny < 0 or ny >= h:
						continue
					var nidx: int = ny * w + nx
					if visited[nidx] != 0:
						continue
					if img.get_pixel(nx, ny).a >= ALPHA_THRESHOLD:
						visited[nidx] = 1
						queue.append(nidx)

			# Chỉ chọn cụm NHỎ, TÁCH RỜI hoàn toàn khỏi nhân vật chính và nằm trọn góc dưới bên phải
			var area_ratio := float(count) / total_px
			if count >= MIN_WATERMARK_PIXELS and area_ratio <= MAX_WATERMARK_AREA_RATIO \
				and min_x >= roi_x0 and min_y >= roi_y0:
				var cx := clampf((sum_x / float(count)) / float(w), 0.0, 0.999)
				var cy := clampf((sum_y / float(count)) / float(h), 0.0, 0.999)
				comps.append({
					"center": Vector2(cx, cy),
					"rect": Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1),
				})

	return comps


func _erase_component_rects(img: Image, comps: Array[Dictionary]) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for c: Dictionary in comps:
		var r: Rect2i = c["rect"]
		var x0 := maxi(0, r.position.x - 2)
		var y0 := maxi(0, r.position.y - 2)
		var x1 := mini(w - 1, r.position.x + r.size.x + 1)
		var y1 := mini(h - 1, r.position.y + r.size.y + 1)
		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				img.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))


func _save_image_same_format(img: Image, path: String) -> bool:
	var ext := path.get_extension().to_lower()
	if ext == "webp":
		return img.save_webp(path, false, 1.0) == OK
	return img.save_png(path) == OK
