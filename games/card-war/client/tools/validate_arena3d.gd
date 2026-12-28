extends SceneTree

## Trình kiểm tra tự động (Validator) cho mọi scene Arena 3D theo chuẩn skill card-war-arena3d.
## Chạy headless:
##   Godot_v4.8-stable_win64_console.exe --headless --path games/card-war/client --script res://tools/validate_arena3d.gd -- --scene=res://arena3d/candy/candy_arena.tscn

const MAX_TRIANGLES_HIGH := 150000
const MAX_MESH_INSTANCES := 250
const MAX_DIRECTIONAL_LIGHTS := 1

var _scene_path: String = ""
var _errors: Array[String] = []
var _warnings: Array[String] = []


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene_path = arg.substr("--scene=".length())
	call_deferred("_run")


func _run() -> void:
	if _scene_path.is_empty():
		printerr("[ValidateArena3D] Thiếu --scene=<res://...tscn>")
		quit(1)
		return

	var packed := load(_scene_path) as PackedScene
	if packed == null:
		printerr("[ValidateArena3D] Không nạp được scene: %s" % _scene_path)
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame

	# 1. Kiểm tra CameraRig & BattleCamera
	var cam := _find_by_name(scene, "BattleCamera") as Camera3D
	if cam == null:
		_errors.append("Thiếu node Camera3D tên 'BattleCamera'")

	# 2. Kiểm tra đủ 10 LandAnchors (Enemy0..4, Player0..4)
	var anchors_root := _find_by_name(scene, "LandAnchors")
	if anchors_root == null:
		_errors.append("Thiếu node 'LandAnchors'")
	else:
		var enemy_z := 0.0
		var player_z := 0.0
		for i in range(5):
			var e := anchors_root.get_node_or_null("Enemy%d" % i) as Marker3D
			var p := anchors_root.get_node_or_null("Player%d" % i) as Marker3D
			if e == null:
				_errors.append("Thiếu Marker3D 'LandAnchors/Enemy%d'" % i)
			else:
				enemy_z += e.global_position.z
			if p == null:
				_errors.append("Thiếu Marker3D 'LandAnchors/Player%d'" % i)
			else:
				player_z += p.global_position.z
		if _errors.is_empty() and not (enemy_z / 5.0 < player_z / 5.0):
			_errors.append("Hàng Enemy phải nằm ở phía xa (-Z nhỏ hơn Player): enemy_z=%.2f, player_z=%.2f" % [enemy_z / 5.0, player_z / 5.0])

	# 3. Kiểm tra 10 LandPads
	var pads_root := _find_by_name(scene, "LandPads")
	if pads_root == null:
		_errors.append("Thiếu node 'LandPads'")
	else:
		for i in range(5):
			if pads_root.get_node_or_null("EnemyPad%d" % i) == null:
				_errors.append("Thiếu pad 'LandPads/EnemyPad%d'" % i)
			if pads_root.get_node_or_null("PlayerPad%d" % i) == null:
				_errors.append("Thiếu pad 'LandPads/PlayerPad%d'" % i)

	# 4. Thống kê ngân sách mesh / triangles / lights / Compatibility-unsafe nodes
	var stats := {"meshes": 0, "multimeshes": 0, "triangles": 0, "dir_lights": 0, "omni_lights": 0, "decals": 0}
	_collect_stats(scene, stats)

	if stats["triangles"] > MAX_TRIANGLES_HIGH:
		_errors.append("Vượt ngân sách tam giác High (%d > %d)" % [stats["triangles"], MAX_TRIANGLES_HIGH])
	if stats["meshes"] > MAX_MESH_INSTANCES:
		_warnings.append("Số lượng MeshInstance3D cao (%d > %d) — cân nhắc gộp MultiMesh" % [stats["meshes"], MAX_MESH_INSTANCES])
	if stats["dir_lights"] > MAX_DIRECTIONAL_LIGHTS:
		_warnings.append("Có %d DirectionalLight3D (khuyến nghị <= 1 cho WebGL2 Compatibility)" % stats["dir_lights"])
	if stats["decals"] > 0:
		_warnings.append("Phát hiện %d Decal node — cẩn thận giới hạn WebGL2 Compatibility" % stats["decals"])

	print("=== ValidateArena3D: %s ===" % _scene_path)
	print("Stats: meshes=%d, multimeshes=%d, approx_triangles=%d, dir_lights=%d, omni_lights=%d" % [
		stats["meshes"], stats["multimeshes"], stats["triangles"], stats["dir_lights"], stats["omni_lights"]
	])
	for w in _warnings:
		print("[CẢNH BÁO] %s" % w)
	for e in _errors:
		printerr("[LỖI] %s" % e)

	scene.queue_free()
	await process_frame
	print("=== Kết quả: %s (%d lỗi, %d cảnh báo) ===" % ["ĐẠT" if _errors.is_empty() else "THẤT BẠI", _errors.size(), _warnings.size()])
	quit(0 if _errors.is_empty() else 1)


func _find_by_name(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for ch in node.get_children():
		var found := _find_by_name(ch, target_name)
		if found != null:
			return found
	return null


func _collect_stats(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		stats["meshes"] += 1
		var m := (node as MeshInstance3D).mesh
		if m != null:
			stats["triangles"] += _count_mesh_triangles(m)
	elif node is MultiMeshInstance3D:
		stats["multimeshes"] += 1
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			var count := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			stats["triangles"] += _count_mesh_triangles(mm.mesh) * maxi(0, count)
	elif node is DirectionalLight3D:
		stats["dir_lights"] += 1
	elif node is OmniLight3D or node is SpotLight3D:
		stats["omni_lights"] += 1
	elif node is Decal:
		stats["decals"] += 1
	elif node is GPUParticles3D:
		var gp := node as GPUParticles3D
		if gp.trail_enabled:
			_errors.append("GPUParticles3D '%s' bật trail_enabled (không hỗ trợ trên WebGL2 Compatibility)" % gp.name)
	for ch in node.get_children():
		_collect_stats(ch, stats)


func _count_mesh_triangles(m: Mesh) -> int:
	var total := 0
	for s in range(m.get_surface_count()):
		var arrays := m.surface_get_arrays(s)
		if arrays.is_empty():
			continue
		var indices = arrays[Mesh.ARRAY_INDEX]
		if indices is PackedInt32Array and indices.size() > 0:
			total += indices.size() / 3
		else:
			var verts = arrays[Mesh.ARRAY_VERTEX]
			if verts is PackedVector3Array:
				total += verts.size() / 3
	return total
