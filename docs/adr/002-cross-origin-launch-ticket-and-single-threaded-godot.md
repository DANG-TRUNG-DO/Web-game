# ADR-002: Cross-Origin Launch Ticket & Single-Threaded Godot Web Export

- **Status:** Accepted
- **Scope:** `gamelaunch/`, `PlayGamePage.tsx`, `session/`, `web_bridge_auth.gd`, `export-web.ps1`

## Context
Game chạy trong cross-origin `iframe` (`:3001`) nhúng trong Platform Web (`:3000`). Nếu truyền OIDC Access/Refresh Token qua URL query hoặc `postMessage`, token nền tảng có nguy cơ bị rò rỉ vào browser history, logs hoặc game bên thứ ba. Ngoài ra, Godot Multi-Threaded Web Export đòi hỏi `SharedArrayBuffer` và header `COOP/COEP`, gây xung đột nghiêm trọng khi nhúng cross-origin `iframe` và tải tài nguyên ngoài.

## Decision
1. **Zero Platform Token Leakage:**
   - Platform tạo random single-use launch ticket (TTL 60s), lưu **SHA-256 hash** trong DB.
   - Chuyển ticket qua `postMessage` v1 (`GAME_READY` → `LAUNCH_TICKET`) với kiểm tra nghiêm ngặt `event.origin` và `event.source`.
   - Game Backend đổi ticket qua B2B `POST /internal/v1/launch-tickets/redeem` (`X-Service-Api-Key`), tiêu thụ bằng atomic SQL `UPDATE ... RETURNING`, rồi tự cấp **Game-Scoped JWT** (`aud: card-war`).
2. **Single-Threaded Godot Web Export:**
   - Giữ `variant/thread_support=false` và `gl_compatibility` trong `export_presets.cfg` / `export-web.ps1`.

## Consequences / Guardrails for Agents
- Tuyệt đối không đưa OIDC token vào URL hoặc `iframe`.
- Không bật `variant/thread_support=true` trong Godot export preset.
