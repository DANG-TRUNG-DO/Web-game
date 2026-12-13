extends AuthProvider

## Web Portal auth provider using Godot JavaScriptBridge + postMessage v1.0.
## Full ticket exchange with Card War Backend is completed in Track B Phase 3.
func authenticate() -> void:
	if not OS.has_feature("web"):
		call_deferred("emit_signal", "auth_failed", "NOT_WEB", "WebBridgeAuth requires HTML5 runtime.")
		return

	var js_ready := """
		(function() {
			if (window.parent && window.parent !== window) {
				window.parent.postMessage({
					protocolVersion: '1.0',
					type: 'GAME_READY',
					timestamp: new Date().toISOString(),
					payload: { gameSlug: 'card-war', clientVersion: '0.1.0' }
				}, '*');
			}
		})();
	"""
	JavaScriptBridge.eval(js_ready)
