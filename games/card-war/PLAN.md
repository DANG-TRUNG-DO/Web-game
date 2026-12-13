# CARD WAR GAME — IMPLEMENTATION PLAN

> **Track B (`games/card-war/`)** — Kế hoạch triển khai chi tiết từng Phase, chạy hoàn toàn độc lập với `webplatform/` nhờ **Godot LocalDevMode** và **`contracts/mocks/mock-platform/`**.

---

## Phase 0: Setup Workspace & Mock Platform Harness
**Mục tiêu:** Thiết lập môi trường phát triển độc lập cho cả Godot Client và Java Backend.

### Công việc cụ thể
1. **Mock Platform (`contracts/mocks/mock-platform/`):**
   - Tạo 1 trang `host.html` (port `3098`) nhúng Card War HTML5 vào `iframe`, tự động lắng nghe `GAME_READY` và gửi lại `LAUNCH_TICKET` mẫu (`dev-ticket-123`).
   - Tạo 1 Mock Redeem API nhẹ (Node/WireMock/JSON server tại port `8098`) đáp ứng đúng `POST /internal/v1/launch-tickets/redeem` theo `contracts/openapi/platform-internal.yaml`.
2. **Local Infrastructure (`games/card-war/docker-compose.yml`):**
   - `cardwar-postgres` (PostgreSQL 16, port `5433`).
   - `mock-platform-api` (port `8098`) & `mock-platform-host` (port `3098`).
3. **Khởi tạo 2 sub-project:**
   - `games/card-war/client/`: Khởi tạo Godot 4.3+ project (`project.godot`), cấu trúc thư mục tách `scripts/core` và `scenes/`, cấu hình preset export **Web (Single-Threaded)**.
   - `games/card-war/backend/`: Khởi tạo Spring Boot 3.5.x (Java 21), Flyway, Spring Security (Game-Scoped JWT), Testcontainers.

### Definition of Done (DoD)
- `docker compose -f games/card-war/docker-compose.yml up -d` chạy xanh.
- Mở được Godot project không lỗi và chạy được `mvn test` trên backend skeleton.

---

## Phase 1: Playable Core Combat Prototype (Godot Client — Offline First)
**Mục tiêu:** Có ngay 1 trận đấu Card War 2D Cartoon chơi được mượt mà trong Godot Editor (F5), logic tách khỏi UI.

### Phase 1.1 — Data Model & Pure Combat Engine
1. Định nghĩa `CreatureDef`, `CardDef`, `StageDef` bằng Godot `Resource` (hoặc load từ JSON để dễ đồng bộ với backend).
2. Cài đặt `DeckManager` (draw, shuffle, discard, hand limit).
3. Cài đặt `EffectResolver` (Damage, Shield, Heal, Burn/Poison).
4. Cài đặt `TurnManager` & `CombatEngine` (phát Signal cho mọi sự kiện: `card_played`, `creature_damaged`, `creature_died`, `turn_changed`, `match_ended`).
5. Cài đặt `EnemyAI` (AI biết đánh bài hợp lệ theo Energy, ưu tiên hạ sinh vật ít máu hoặc dùng hồi máu khi thấp HP).
6. Viết automated tests cho `CombatEngine` (đảm bảo không có bug tính sát thương/âm HP/kẹt lượt).

### Phase 1.2 — 2D Cartoon Battlefield & Sprite Animations
1. Dựng bộ asset 2D Cartoon MVP (5 sinh vật, 12–15 lá bài, 1 nền battlefield — có thể dùng sprite placeholder sắc nét trước rồi thay art hoàn chỉnh mà không sửa code).
2. Xây dựng `CreatureNode` với `AnimationPlayer` / `AnimatedSprite2D` (4 state: `Idle`, `Attack`, `Hit`, `Death`), thanh HP/Shield và floating damage text.
3. Xây dựng `CardUI` (hover phóng to, highlight mục tiêu hợp lệ, click hoặc drag-and-drop để ra bài).
4. Xây dựng `BattleScene` kết nối Signal từ `CombatEngine` → chạy tuần tự animation (Animation Queue để các hiệu ứng không đè lên nhau) + màn hình Victory/Defeat.

### Definition of Done (DoD)
- Bấm `F5` trong Godot Editor chơi trọn vẹn 1 trận đấu 3v3 với AI: rút bài, tiêu Energy, sinh vật có animation đánh/trúng đòn/gục, kết thúc trận thắng/thua sạch sẽ không crash.

---

## Phase 2: Card War Backend (Java 21) & Meta-Game Loop
**Mục tiêu:** Hoàn thiện Backend Java sở hữu dữ liệu game và nối Godot Client (Collection, Deck Builder, Progression, Battle History).

### Phase 2.1 — Card War Backend Implementation (`games/card-war/backend`)
1. Flyway migrations:
   - `V1__init_cardwar_schema.sql` (tạo đầy đủ các bảng domain).
   - `V2__seed_catalog.sql` (seed 5 sinh vật, 15 lá bài, 3 màn PvE).
2. **Session Exchange & Auth:**
   - `POST /api/v1/sessions/exchange`: gọi `PLATFORM_INTERNAL_API_URL/internal/v1/launch-tickets/redeem` (kèm `X-Service-Api-Key`), auto-provision Starter Pack cho người chơi mới, trả **Game-Scoped JWT**.
   - Spring Security filter xác thực Game-Scoped JWT cho toàn bộ API `/api/v1/player/**`, `/api/v1/matches/**`.
   - Thêm profile `dev` cho phép đăng nhập nhanh khi test từ Godot Editor (`LocalDevMode`).
3. **Gameplay APIs:**
   - `GET /api/v1/catalog`
   - `GET /api/v1/player/state`
   - `PUT /api/v1/player/decks/{deckId}` (validate luật deck + **Optimistic Locking `@Version`**).
   - `POST /api/v1/matches/complete` (**Idempotency Key** unique constraint + transaction cộng EXP/Gold/Level-up + lưu `battle_history`).
   - `GET /api/v1/player/matches` (cursor pagination).
4. **Integration Tests (Testcontainers + WireMock):**
   - Test `sessions/exchange` (200, 401, 409, 410).
   - Test concurrent deck update → 1 thành công, 1 trả `409 Conflict`.
   - Test duplicate `POST /matches/complete` cùng `Idempotency-Key` → thưởng chỉ cộng đúng 1 lần.

### Phase 2.2 — Meta-Game UI trong Godot Client
1. Xây dựng `ApiClient` (HTTPRequest async wrapper tự gắn Bearer Game-Scoped JWT).
2. Xây dựng màn **Main Menu**, **Stage Select (3 màn AI)**, **Card Collection**, **Deck Builder** (lắp 3 sinh vật + 15 lá bài, lưu lên Backend kèm `version`).
3. Kết nối kết thúc trận đấu → gửi `POST /api/v1/matches/complete` (với `Idempotency-Key` tạo từ đầu trận) → hiển thị bảng thưởng EXP/Gold/Level-up.

### Definition of Done (DoD)
- `mvn test` xanh 100% (bao gồm Testcontainers + WireMock + Optimistic Locking + Idempotency tests).
- Chơi từ Godot Editor → chỉnh Deck → đánh thắng 1 trận → tắt game mở lại vẫn giữ nguyên Deck, Level, Gold và Lịch sử trận từ PostgreSQL.

---

## Phase 3: HTML5 Export & Integration với Mock Platform → Real Platform
**Mục tiêu:** Đưa Card War lên trình duyệt web, hoàn thiện bắt tay `postMessage` và tích hợp thật với Web Platform.

### Công việc cụ thể
1. Cài đặt `WebBridgeAuthProvider` trong Godot dùng `JavaScriptBridge` để nói chuyện đúng chuẩn `contracts/game-sdk/postmessage-v1.md` (`GAME_READY` → `LAUNCH_TICKET` → `sessions/exchange` → `SESSION_ESTABLISHED`).
2. Export Godot sang **HTML5 (Single-Threaded Web Export)**, tối ưu dung lượng assets (WebP/OGG), kiểm thử trên Chrome/Edge qua `mock-platform-host` (`http://localhost:3098`).
3. Kiểm thử tích hợp thật với Track A qua `infrastructure/docker-compose.full.yml`:
   - Trỏ `PLATFORM_INTERNAL_API_URL=http://platform-backend:8080`.
   - Kiểm tra đầy đủ luồng đăng nhập Keycloak trên Web Platform → Play Card War trong `iframe` → lưu tiến trình đúng tài khoản.

### Definition of Done (DoD)
- Card War chạy mượt trên trình duyệt bên trong `iframe` của Web Platform mà không có lỗi CORS/COOP/COEP hay lỗi `postMessage`.

---

## Phase 4: Transactional Outbox Pattern & Polish (Senior Tier)
**Mục tiêu:** Xuất bản sự kiện trận đấu sang Web Platform bất đồng bộ, chịu lỗi cao (không mất dữ liệu khi Kafka sập).

### Công việc cụ thể
1. Thêm Flyway migration `V3__add_outbox_table.sql` (`game_outbox_events`).
2. Cập nhật `POST /api/v1/matches/complete`: ghi bản ghi `game.match.completed` (đúng schema `contracts/asyncapi/game-events.yaml`) vào `game_outbox_events` **trong cùng database transaction** với `battle_history` và `player_progression`.
3. Cài đặt **Outbox Relay Worker** (polling hoặc scheduled batch với `SELECT ... FOR UPDATE SKIP LOCKED`) publish event lên Kafka topic `arcadia.game.events.v1` (key = `playerId`), đánh dấu `PUBLISHED` hoặc retry với exponential backoff.
4. Viết **Failure Injection Test**:
   - Tắt Kafka → hoàn thành trận đấu → API vẫn trả `200 OK`, tiến trình vẫn lưu DB, event nằm ở `PENDING` trong `game_outbox_events`.
   - Bật lại Kafka → Outbox Worker tự động đẩy event → Web Platform nhận đủ và cập nhật Leaderboard.
5. Gắn OpenTelemetry tracing + Prometheus metrics cho Card War Backend.

### Definition of Done (DoD)
- Outbox test xanh, không mất event khi Kafka downtime, distributed trace hiển thị trọn vẹn từ lúc kết thúc trận ở Card War đến lúc Platform cập nhật Leaderboard.
