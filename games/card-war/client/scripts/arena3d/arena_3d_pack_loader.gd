class_name Arena3DPackLoader
extends Node

## Bộ tải lười (Lazy Loader) gói tài nguyên .pck cho các Battle Map 3D trên Web Export.
## - Nếu scene đã tồn tại sẵn trong project (Editor / gói đã mount): nạp ngay lập tức.
## - Nếu chưa có trên Web: kiểm tra cache user://packs/ -> tải qua HTTPRequest -> mount bằng ProjectSettings.load_resource_pack().
## - Nếu thất bại: trả về false để Arena3DView fallback an toàn sang greybox_arena.tscn.

signal pack_ready(scene_path: String, ok: bool)

const CACHE_DIR := "user://packs"

var _http: HTTPRequest = null
var _pending_scene_path: String = ""
var _pending_local_path: String = ""

static var _mounted_packs: Dictionary = {}


func ensure_scene_available(scene_path: String, pack_url: String) -> void:
	if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		call_deferred("emit_signal", "pack_ready", scene_path, true)
		return

	if pack_url.is_empty():
		call_deferred("emit_signal", "pack_ready", scene_path, false)
		return

	var file_name := pack_url.get_file()
	if file_name.is_empty():
		file_name = "arena3d_pack.pck"
	var local_path := "%s/%s" % [CACHE_DIR, file_name]

	if _mounted_packs.has(local_path) and ResourceLoader.exists(scene_path):
		call_deferred("emit_signal", "pack_ready", scene_path, true)
		return

	# Nếu file đã được cache trong user://packs/ (IndexedDB trên Web), mount ngay
	if FileAccess.file_exists(local_path):
		if _mount_pack(local_path) and ResourceLoader.exists(scene_path):
			call_deferred("emit_signal", "pack_ready", scene_path, true)
			return

	# Tải từ origin hiện tại (trên trình duyệt Web) hoặc URL đầy đủ
	var resolved_url := _resolve_pack_url(pack_url)
	if resolved_url.is_empty():
		call_deferred("emit_signal", "pack_ready", scene_path, false)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	_pending_scene_path = scene_path
	_pending_local_path = local_path

	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = 20.0
		_http.request_completed.connect(_on_request_completed)
		add_child(_http)

	_http.download_file = local_path
	var err := _http.request(resolved_url)
	if err != OK:
		push_warning("[Arena3DPackLoader] Không thể gửi yêu cầu tải gói 3D: %s (err=%d)" % [resolved_url, err])
		call_deferred("emit_signal", "pack_ready", scene_path, false)


func _resolve_pack_url(pack_url: String) -> String:
	if pack_url.begins_with("http://") or pack_url.begins_with("https://"):
		return pack_url
	if OS.has_feature("web"):
		var origin := str(JavaScriptBridge.eval("window.location.origin + window.location.pathname.replace(/\\/[^\\/]*$/, '')"))
		var rel := pack_url.lstrip("/")
		return "%s/%s" % [origin.rstrip("/"), rel]
	return ""


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("[Arena3DPackLoader] Tải gói 3D thất bại (result=%d, http=%d)" % [result, response_code])
		pack_ready.emit(_pending_scene_path, false)
		return
	var mounted := _mount_pack(_pending_local_path)
	var ok := mounted and ResourceLoader.exists(_pending_scene_path)
	pack_ready.emit(_pending_scene_path, ok)


func _mount_pack(local_path: String) -> bool:
	if _mounted_packs.has(local_path):
		return true
	var ok := ProjectSettings.load_resource_pack(local_path, false)
	if ok:
		_mounted_packs[local_path] = true
	return ok
