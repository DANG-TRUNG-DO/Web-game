extends AuthProvider

## Web Portal auth provider using Godot JavaScriptBridge + postMessage v1.0.
## Handshake:
##   1) If not inside an iframe (opened directly at :3001), fail fast so Boot can offer Guest/Dev login.
##   2) Mount listener (strict event.source === window.parent & origin allow-list)
##   3) Emit GAME_READY -> window.parent
##   4) Receive LAUNCH_TICKET -> POST /api/v1/sessions/exchange -> Game-Scoped JWT
##   5) Emit SESSION_ESTABLISHED (or SESSION_ERROR) -> window.parent

const TRUSTED_ORIGINS := [
	"http://localhost:3000",
	"http://localhost:5173",
	"http://localhost:3098",
	"http://127.0.0.1:3000",
	"http://127.0.0.1:5173",
	"http://127.0.0.1:3098",
]
const HANDSHAKE_TIMEOUT_SEC := 8.0

var _js_callback: JavaScriptObject
var _trusted_parent_origin: String = ""
var _completed: bool = false


func authenticate() -> void:
	if not OS.has_feature("web"):
		call_deferred("emit_signal", "auth_failed", "NOT_WEB", "WebBridgeAuth requires HTML5 runtime.")
		return

	var in_iframe := bool(JavaScriptBridge.eval("Boolean(window.parent && window.parent !== window)"))
	if not in_iframe:
		call_deferred("emit_signal", "auth_failed", "STANDALONE_WEB", "Đang mở trực tiếp ngoài cổng Platform.")
		return

	_completed = false
	_js_callback = JavaScriptBridge.create_callback(_on_js_ticket_received)
	var win := JavaScriptBridge.get_interface("window")
	win._arcadiaOnLaunchTicketJson = _js_callback

	var trusted_json := JSON.stringify(TRUSTED_ORIGINS)
	var js_setup := """
		(function() {
			var allowed = %s;

			if (!window._arcadiaListenerMounted) {
				window._arcadiaListenerMounted = true;
				window.addEventListener('message', function(event) {
					if (!window.parent || window.parent === window) return;
					if (event.source !== window.parent) return;
					if (allowed.indexOf(event.origin) === -1) return;
					var d = event.data;
					if (!d || d.protocolVersion !== '1.0' || d.type !== 'LAUNCH_TICKET') return;
					console.log('[CardWar WebBridge] Received LAUNCH_TICKET from', event.origin);
					if (window._arcadiaOnLaunchTicketJson && d.payload) {
						window._arcadiaOnLaunchTicketJson(JSON.stringify({
							ticket: String(d.payload.ticket || ''),
							launchId: String(d.payload.launchId || ''),
							origin: String(event.origin)
						}));
					}
				});
			}

			var target = '';
			if (document.referrer) {
				try {
					var refOrigin = new URL(document.referrer).origin;
					if (allowed.indexOf(refOrigin) !== -1) {
						target = refOrigin;
					}
				} catch (e) {}
			}
			var readyMsg = {
				protocolVersion: '1.0',
				type: 'GAME_READY',
				timestamp: new Date().toISOString(),
				payload: { gameSlug: 'card-war', clientVersion: '0.1.0' }
			};
			if (target) {
				console.log('[CardWar WebBridge] Sending GAME_READY to', target);
				window.parent.postMessage(readyMsg, target);
			} else {
				for (var i = 0; i < allowed.length; i++) {
					window.parent.postMessage(readyMsg, allowed[i]);
				}
			}
		})();
	""" % trusted_json
	JavaScriptBridge.eval(js_setup)

	var timer := get_tree().create_timer(HANDSHAKE_TIMEOUT_SEC)
	timer.timeout.connect(_on_handshake_timeout)


func _on_js_ticket_received(args: Array) -> void:
	if _completed or args.is_empty():
		return
	var parsed = JSON.parse_string(str(args[0]))
	if not (parsed is Dictionary):
		_fail_and_notify("TICKET_INVALID", "Dữ liệu LAUNCH_TICKET không hợp lệ.")
		return

	var ticket := str(parsed.get("ticket", ""))
	var launch_id := str(parsed.get("launchId", ""))
	_trusted_parent_origin = str(parsed.get("origin", ""))

	if ticket.is_empty() or launch_id.is_empty():
		_fail_and_notify("TICKET_INVALID", "Thiếu ticket hoặc launchId.")
		return

	_exchange_ticket_async(ticket, launch_id)


func _exchange_ticket_async(ticket: String, launch_id: String) -> void:
	var api_base := _resolve_backend_base_url()
	var api := ApiClient.new(api_base)
	add_child(api)
	var res := await api.exchange_ticket(ticket, launch_id)
	api.queue_free()

	if _completed:
		return

	if res["ok"] and res["data"] is Dictionary:
		_completed = true
		var d: Dictionary = res["data"]
		var session := {
			"mode": "WEB_PORTAL",
			"baseUrl": api_base,
			"accessToken": str(d.get("accessToken", "")),
			"expiresIn": int(d.get("expiresIn", 3600)),
			"playerId": str(d.get("playerId", "")),
			"displayName": str(d.get("displayName", "Player")),
			"roles": d.get("roles", ["PLAYER"]),
		}
		_post_to_parent("SESSION_ESTABLISHED", {
			"playerId": session["playerId"],
			"displayName": session["displayName"],
		})
		authenticated.emit(session)
	else:
		var status := int(res.get("status", 0))
		var code := "BACKEND_UNAVAILABLE"
		if status == 410:
			code = "TICKET_EXPIRED"
		elif status == 401 or status == 403 or status == 409:
			code = "TICKET_INVALID"
		_fail_and_notify(code, str(res.get("error", "Không thể kết nối máy chủ Card War")))


func _on_handshake_timeout() -> void:
	if not _completed:
		_fail_and_notify("HANDSHAKE_TIMEOUT", "Quá thời gian chờ LAUNCH_TICKET từ Platform.")


func _fail_and_notify(code: String, message: String) -> void:
	if _completed:
		return
	_completed = true
	_post_to_parent("SESSION_ERROR", {"code": code, "message": message})
	auth_failed.emit(code, message)


func _post_to_parent(msg_type: String, payload: Dictionary) -> void:
	if not OS.has_feature("web"):
		return
	var target := _trusted_parent_origin if not _trusted_parent_origin.is_empty() else "*"
	var js := """
		(function() {
			if (window.parent && window.parent !== window) {
				window.parent.postMessage({
					protocolVersion: '1.0',
					type: %s,
					timestamp: new Date().toISOString(),
					payload: %s
				}, %s);
			}
		})();
	""" % [JSON.stringify(msg_type), JSON.stringify(payload), JSON.stringify(target)]
	JavaScriptBridge.eval(js)


static func _resolve_backend_base_url() -> String:
	if OS.has_feature("web"):
		var configured := str(JavaScriptBridge.eval("window.CARDWAR_API_BASE_URL || ''"))
		if not configured.is_empty():
			return configured.trim_suffix("/")
		var proto := str(JavaScriptBridge.eval("window.location.protocol || 'http:'"))
		var host := str(JavaScriptBridge.eval("window.location.hostname || 'localhost'"))
		return "%s//%s:8081" % [proto, host]
	return ApiClient.DEFAULT_BASE_URL
