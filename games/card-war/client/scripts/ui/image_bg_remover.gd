class_name ImageBgRemover
extends RefCounted

## Bộ tách nền tự động (Flood-Fill BFS từ 4 cạnh viền + làm mềm viền + cắt gọn).
## Bảo toàn các chi tiết sáng màu (mắt trắng, giáp, răng) nằm bên trong nhân vật.

const MAX_DIM := 384


static func process_image(src: Image, tolerance: float = 0.16, enabled: bool = true) -> Image:
	if src == null or src.is_empty():
		return src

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

	if not enabled:
		return img

	# Nếu ảnh đã có nhiều pixel trong suốt ở 4 góc sẵn -> giữ nguyên hoặc chỉ crop gọn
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
	if transparent_corners >= 3:
		return _crop_to_content(img)

	# Lấy màu nền đại diện (trung bình các góc mờ đục)
	var bg_color := _estimate_bg_color(corners)

	# Flood-fill BFS từ toàn bộ 4 cạnh viền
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

	# Làm mềm nhẹ 1px rìa tiếp giáp nền để giảm răng cưa
	_soften_edges(img, visited, w, h, bg_color, tolerance * 1.45)

	return _crop_to_content(img)


static func _estimate_bg_color(corners: Array) -> Color:
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var count := 0
	for c in corners:
		if c.a >= 0.1:
			r += c.r
			g += c.g
			b += c.b
			count += 1
	if count == 0:
		return Color.WHITE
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


static func _soften_edges(img: Image, bg_mask: PackedByteArray, w: int, h: int, bg_color: Color, soft_tol: float) -> void:
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var idx := y * w + x
			if bg_mask[idx] != 0:
				continue
			var has_bg_neighbor := (
				bg_mask[idx - 1] != 0 or bg_mask[idx + 1] != 0 or
				bg_mask[idx - w] != 0 or bg_mask[idx + w] != 0
			)
			if has_bg_neighbor:
				var c := img.get_pixel(x, y)
				var d := _color_dist(c, bg_color)
				if d < soft_tol:
					var alpha_factor := clampf(d / soft_tol, 0.25, 0.9)
					img.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * alpha_factor))


static func _crop_to_content(img: Image) -> Image:
	var rect := img.get_used_rect()
	if rect.size.x <= 0 or rect.size.y <= 0:
		return img
	var pad := 4
	var x0 := maxi(0, rect.position.x - pad)
	var y0 := maxi(0, rect.position.y - pad)
	var x1 := mini(img.get_width(), rect.position.x + rect.size.x + pad)
	var y1 := mini(img.get_height(), rect.position.y + rect.size.y + pad)
	var cropped := img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
	return cropped
