class_name ImageBgRemover
extends RefCounted

## Bộ tách nền tự động với 3 thuật toán tùy chọn:
## 1) MODE_EDGE_FLOOD: Flood-Fill BFS từ 4 cạnh viền (bảo toàn mắt trắng / chi tiết sáng bên trong).
## 2) MODE_GLOBAL_KEY: Chroma Key toàn ảnh (xóa cả lỗ nền kín bên trong + khử ám màu viền).
## 3) MODE_HYBRID_WAND: Hybrid = Flood-Fill viền + Magic Wand (click xóa lỗ kín có hoàn tác).

const MAX_DIM := 384

const MODE_EDGE_FLOOD := "EDGE_FLOOD"
const MODE_GLOBAL_KEY := "GLOBAL_KEY"
const MODE_HYBRID_WAND := "HYBRID_WAND"

const BG_MODES := [
	{"code": MODE_EDGE_FLOOD, "label": "1. Flood-Fill viền (Giữ chi tiết trắng)"},
	{"code": MODE_GLOBAL_KEY, "label": "2. Chroma Key toàn ảnh (Xóa cả lỗ kín)"},
	{"code": MODE_HYBRID_WAND, "label": "3. Hybrid: Viền + Magic Wand (Click xóa lỗ)"},
]


static func process_image(
	src: Image,
	tolerance: float = 0.16,
	enabled: bool = true,
	mode: String = MODE_EDGE_FLOOD,
	wand_points: Array = []
) -> Image:
	var res := process_image_with_meta(src, tolerance, enabled, mode, wand_points)
	return res.get("image", src) as Image


static func process_image_with_meta(
	src: Image,
	tolerance: float = 0.16,
	enabled: bool = true,
	mode: String = MODE_EDGE_FLOOD,
	wand_points: Array = []
) -> Dictionary:
	if src == null or src.is_empty():
		return {
			"image": src,
			"crop_rect": Rect2i(),
			"base_size": Vector2i.ZERO,
			"bg_color": Color.WHITE,
			"wand_erased_count": 0,
		}

	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)

	# Thu gọn ảnh quá lớn về tối đa 384px để tách nền nhanh (<15ms) và sắc nét cho game 2D
	var w := img.get_width()
	var h := img.get_height()
	if w > MAX_DIM or h > MAX_DIM:
		var ratio := minf(float(MAX_DIM) / float(w), float(MAX_DIM) / float(h))
		img.resize(maxi(1, int(round(w * ratio))), maxi(1, int(round(h * ratio))), Image.INTERPOLATE_LANCZOS)
		w = img.get_width()
		h = img.get_height()

	var base_size := Vector2i(w, h)
	if not enabled:
		return {
			"image": img,
			"crop_rect": Rect2i(0, 0, w, h),
			"base_size": base_size,
			"bg_color": Color.WHITE,
			"wand_erased_count": 0,
		}

	var corners := [
		img.get_pixel(0, 0),
		img.get_pixel(w - 1, 0),
		img.get_pixel(0, h - 1),
		img.get_pixel(w - 1, h - 1),
	]
	var transparent_corners := 0
	for c in corners:
		if c.a < 0.1:
			transparent_corners += 1

	var bg_color := _estimate_bg_color(corners)
	var wand_erased_count := 0

	if mode == MODE_GLOBAL_KEY:
		if transparent_corners < 3:
			var bg_mask := _global_color_key(img, w, h, bg_color, tolerance)
			_soften_edges(img, bg_mask, w, h, bg_color, tolerance * 1.50, true)
	elif mode == MODE_HYBRID_WAND:
		var outer_mask := PackedByteArray()
		outer_mask.resize(w * h)
		var ran_outer := false
		if transparent_corners < 3:
			outer_mask = _flood_fill_edges(img, w, h, bg_color, tolerance)
			ran_outer = true
		else:
			for y in range(h):
				for x in range(w):
					if img.get_pixel(x, y).a < 0.08:
						outer_mask[y * w + x] = 1

		var combined_mask := outer_mask.duplicate()
		var hole_passes: Array[Dictionary] = []
		for pt in wand_points:
			var seed_px := _resolve_seed_pixel(pt, w, h)
			if seed_px.x < 0:
				continue
			var seed_idx := seed_px.y * w + seed_px.x
			if combined_mask[seed_idx] != 0:
				continue
			var seed_col := img.get_pixel(seed_px.x, seed_px.y)
			if seed_col.a < 0.08:
				combined_mask[seed_idx] = 1
				continue
			var hole_mask := _flood_fill_from_point(img, seed_px.x, seed_px.y, w, h, seed_col, tolerance, combined_mask)
			hole_passes.append({"mask": hole_mask, "color": seed_col})
			wand_erased_count += 1

		if ran_outer:
			_soften_edges(img, outer_mask, w, h, bg_color, tolerance * 1.45, false)
		for hp in hole_passes:
			_soften_edges(img, hp["mask"], w, h, hp["color"], tolerance * 1.45, true)
	else:
		# Mặc định: MODE_EDGE_FLOOD
		if transparent_corners < 3:
			var bg_mask := _flood_fill_edges(img, w, h, bg_color, tolerance)
			_soften_edges(img, bg_mask, w, h, bg_color, tolerance * 1.45, false)

	var cropped := _crop_to_content_with_rect(img)
	return {
		"image": cropped["image"],
		"crop_rect": cropped["crop_rect"],
		"base_size": base_size,
		"bg_color": bg_color,
		"wand_erased_count": wand_erased_count,
	}


static func _resolve_seed_pixel(pt: Variant, w: int, h: int) -> Vector2i:
	if pt is Vector2i:
		return Vector2i(clampi(pt.x, 0, w - 1), clampi(pt.y, 0, h - 1))
	if pt is Vector2:
		return Vector2i(
			clampi(int(floor(pt.x * float(w))), 0, w - 1),
			clampi(int(floor(pt.y * float(h))), 0, h - 1)
		)
	return Vector2i(-1, -1)


static func _flood_fill_edges(img: Image, w: int, h: int, bg_color: Color, tolerance: float) -> PackedByteArray:
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()

	for x in range(w):
		_try_enqueue(img, x, 0, w, h, bg_color, tolerance, visited, queue)
		_try_enqueue(img, x, h - 1, w, h, bg_color, tolerance, visited, queue)
	for y in range(1, h - 1):
		_try_enqueue(img, 0, y, w, h, bg_color, tolerance, visited, queue)
		_try_enqueue(img, w - 1, y, w, h, bg_color, tolerance, visited, queue)

	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		var px := idx % w
		var py := idx / w

		var cur := img.get_pixel(px, py)
		img.set_pixel(px, py, Color(cur.r, cur.g, cur.b, 0.0))

		if px > 0:
			_try_enqueue(img, px - 1, py, w, h, bg_color, tolerance, visited, queue)
		if px + 1 < w:
			_try_enqueue(img, px + 1, py, w, h, bg_color, tolerance, visited, queue)
		if py > 0:
			_try_enqueue(img, px, py - 1, w, h, bg_color, tolerance, visited, queue)
		if py + 1 < h:
			_try_enqueue(img, px, py + 1, w, h, bg_color, tolerance, visited, queue)

	return visited


static func _global_color_key(img: Image, w: int, h: int, bg_color: Color, tolerance: float) -> PackedByteArray:
	var bg_mask := PackedByteArray()
	bg_mask.resize(w * h)
	for y in range(h):
		var row_off := y * w
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.08 or _color_dist(c, bg_color) <= tolerance:
				bg_mask[row_off + x] = 1
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	return bg_mask


static func _flood_fill_from_point(
	img: Image,
	sx: int,
	sy: int,
	w: int,
	h: int,
	seed_color: Color,
	tolerance: float,
	combined_mask: PackedByteArray
) -> PackedByteArray:
	var hole_mask := PackedByteArray()
	hole_mask.resize(w * h)
	var queue := PackedInt32Array()

	var start_idx := sy * w + sx
	combined_mask[start_idx] = 1
	hole_mask[start_idx] = 1
	queue.append(start_idx)

	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		var px := idx % w
		var py := idx / w

		var cur := img.get_pixel(px, py)
		img.set_pixel(px, py, Color(cur.r, cur.g, cur.b, 0.0))

		if px > 0:
			_try_enqueue_wand(img, px - 1, py, w, h, seed_color, tolerance, combined_mask, hole_mask, queue)
		if px + 1 < w:
			_try_enqueue_wand(img, px + 1, py, w, h, seed_color, tolerance, combined_mask, hole_mask, queue)
		if py > 0:
			_try_enqueue_wand(img, px, py - 1, w, h, seed_color, tolerance, combined_mask, hole_mask, queue)
		if py + 1 < h:
			_try_enqueue_wand(img, px, py + 1, w, h, seed_color, tolerance, combined_mask, hole_mask, queue)

	return hole_mask


static func _estimate_bg_color(corners: Array) -> Color:
	var opaque: Array[Color] = []
	for c in corners:
		if c.a >= 0.1:
			opaque.append(c)
	if opaque.is_empty():
		return Color.WHITE
	if opaque.size() >= 3:
		# Ưu tiên cụm góc đồng màu nhất (tránh lệch màu nếu 1 góc bị nhân vật chạm vào)
		var best_cluster: Array[Color] = []
		for i in range(opaque.size()):
			var cluster: Array[Color] = []
			for j in range(opaque.size()):
				if _color_dist(opaque[i], opaque[j]) <= 0.12:
					cluster.append(opaque[j])
			if cluster.size() > best_cluster.size():
				best_cluster = cluster
		if best_cluster.size() >= 2:
			opaque = best_cluster

	var r := 0.0
	var g := 0.0
	var b := 0.0
	for c in opaque:
		r += c.r
		g += c.g
		b += c.b
	var count := float(opaque.size())
	return Color(r / count, g / count, b / count, 1.0)


static func _color_dist(a: Color, b: Color) -> float:
	var dr := a.r - b.r
	var dg := a.g - b.g
	var db := a.b - b.b
	return sqrt(dr * dr + dg * dg + db * db) / 1.73205


static func _try_enqueue(
	img: Image,
	x: int,
	y: int,
	w: int,
	h: int,
	bg_color: Color,
	tolerance: float,
	visited: PackedByteArray,
	queue: PackedInt32Array
) -> void:
	if x < 0 or x >= w or y < 0 or y >= h:
		return
	var idx := y * w + x
	if visited[idx] != 0:
		return
	var c := img.get_pixel(x, y)
	if c.a < 0.08 or _color_dist(c, bg_color) <= tolerance:
		visited[idx] = 1
		queue.append(idx)


static func _try_enqueue_wand(
	img: Image,
	x: int,
	y: int,
	w: int,
	h: int,
	seed_color: Color,
	tolerance: float,
	combined_mask: PackedByteArray,
	hole_mask: PackedByteArray,
	queue: PackedInt32Array
) -> void:
	if x < 0 or x >= w or y < 0 or y >= h:
		return
	var idx := y * w + x
	if combined_mask[idx] != 0:
		return
	var c := img.get_pixel(x, y)
	if c.a < 0.08 or _color_dist(c, seed_color) <= tolerance:
		combined_mask[idx] = 1
		hole_mask[idx] = 1
		queue.append(idx)


static func _soften_edges(
	img: Image,
	bg_mask: PackedByteArray,
	w: int,
	h: int,
	bg_color: Color,
	soft_tol: float,
	despill: bool = false
) -> void:
	if soft_tol <= 0.0001:
		return
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var idx := y * w + x
			if bg_mask[idx] != 0:
				continue
			var c := img.get_pixel(x, y)
			if c.a <= 0.01:
				continue
			var has_bg_neighbor := (
				bg_mask[idx - 1] != 0 or bg_mask[idx + 1] != 0 or
				bg_mask[idx - w] != 0 or bg_mask[idx + w] != 0
			)
			if has_bg_neighbor:
				var d := _color_dist(c, bg_color)
				if d < soft_tol:
					var alpha_factor := clampf(d / soft_tol, 0.25, 0.9)
					var new_r := c.r
					var new_g := c.g
					var new_b := c.b
					if despill:
						# Khử nhẹ ám màu nền (green/magenta/white fringe) trên 1px viền
						var eff_a := maxf(alpha_factor, 0.35)
						var unmix_r := clampf((c.r - (1.0 - eff_a) * bg_color.r) / eff_a, 0.0, 1.0)
						var unmix_g := clampf((c.g - (1.0 - eff_a) * bg_color.g) / eff_a, 0.0, 1.0)
						var unmix_b := clampf((c.b - (1.0 - eff_a) * bg_color.b) / eff_a, 0.0, 1.0)
						new_r = lerpf(c.r, unmix_r, 0.55)
						new_g = lerpf(c.g, unmix_g, 0.55)
						new_b = lerpf(c.b, unmix_b, 0.55)
					img.set_pixel(x, y, Color(new_r, new_g, new_b, c.a * alpha_factor))


static func _crop_to_content(img: Image) -> Image:
	return _crop_to_content_with_rect(img)["image"] as Image


static func _crop_to_content_with_rect(img: Image) -> Dictionary:
	var rect := img.get_used_rect()
	if rect.size.x <= 0 or rect.size.y <= 0:
		return {"image": img, "crop_rect": Rect2i(0, 0, img.get_width(), img.get_height())}
	var pad := 4
	var x0 := maxi(0, rect.position.x - pad)
	var y0 := maxi(0, rect.position.y - pad)
	var x1 := mini(img.get_width(), rect.position.x + rect.size.x + pad)
	var y1 := mini(img.get_height(), rect.position.y + rect.size.y + pad)
	var crop_rect := Rect2i(x0, y0, x1 - x0, y1 - y0)
	return {"image": img.get_region(crop_rect), "crop_rect": crop_rect}
