# WEB PLATFORM (ARCADIA) — REQUIREMENTS SPECIFICATION

> **Phạm vi:** Track A (`webplatform/`). Tài liệu này tuân thủ tuyệt đối các nguyên tắc ownership và frozen contracts trong [ARCADIA_REQUIREMENTS.md](file:///c:/DangTrungDo/webgame/ARCADIA_REQUIREMENTS.md).
> **Độc lập phát triển:** Track A phải chạy, kiểm thử và nghiệm thu đầy đủ bằng `contracts/mocks/mock-game/` mà **không phụ thuộc** vào việc `games/card-war/` đã hoàn thành hay chưa.

---

## 1. Vai trò & Trách nhiệm (Domain Ownership)
Web Platform là cổng game đa trò chơi (Multi-Game Portal), sở hữu hoàn toàn:
1. **Identity & Access Control:** Tích hợp Keycloak (OIDC + Authorization Code + PKCE), đồng bộ tài khoản nội bộ (`platform_users`).
2. **Player Profile:** Thông tin hiển thị (display name, avatar, bio, preferences).
3. **Game Catalog:** Danh sách game, metadata, ảnh bìa, thể loại, trạng thái phát hành (`DRAFT`, `PUBLISHED`, `MAINTENANCE`, `ARCHIVED`), cấu hình `gameUrl` và `allowedOrigin`.
4. **Game Launch & Session Broker:** Cấp phát, lưu trữ hash và tiêu thụ **single-use launch ticket** (atomic, TTL 60s), xác thực service-to-service khi game backend gọi `redeem`.
5. **Player Activity & Leaderboard (Phase 3):** Tiếp nhận event từ Kafka (Idempotent Consumer), lưu lịch sử chơi game và tính bảng xếp hạng (Redis Sorted Sets).
6. **Administration:** Quản lý danh mục game và trạng thái người chơi (RBAC: `ROLE_ADMIN`).

**Ràng buộc cứng:**
- Không chứa bất kỳ luật chơi, bảng thẻ bài hay dữ liệu gameplay nào của Card War.
- Không truyền Platform OIDC Access Token hoặc Refresh Token xuống `iframe` hoặc qua URL query string.

---

## 2. Yêu cầu chức năng (Functional Requirements)

### 2.1. Authentication & Identity (`identity` module)
- **FR-AUTH-01:** Đăng ký / Đăng nhập / Đăng xuất qua **Keycloak** (OIDC Authorization Code Flow + PKCE cho React SPA).
- **FR-AUTH-02:** Platform Backend hoạt động như **Spring Security OAuth2 Resource Server**, xác thực JWT từ Keycloak JWKS endpoint.
- **FR-AUTH-03:** Tự động provision/sync bản ghi `platform_users` và `player_profiles` lần đầu khi user hợp lệ gọi API (`GET /api/v1/players/me`), map theo `keycloak_sub` (UUID).
- **FR-AUTH-04:** Hỗ trợ RBAC cơ bản với 2 vai trò: `PLAYER` (mặc định) và `ADMIN`.
- **FR-AUTH-05:** Không lưu Refresh Token dài hạn trong `localStorage`; sử dụng in-memory token + silent renew / refresh rotation của Keycloak.

### 2.2. Player Profile (`player` module)
- **FR-PLR-01:** Xem hồ sơ cá nhân (`GET /api/v1/players/me`) và hồ sơ công khai theo ID (`GET /api/v1/players/{playerId}`).
- **FR-PLR-02:** Cập nhật `displayName`, `avatarUrl`, `bio` (`PUT /api/v1/players/me`) với validation độ dài, ký tự hợp lệ và chống XSS.

### 2.3. Game Catalog (`catalog` module)
- **FR-CAT-01:** Xem danh sách game đang `PUBLISHED` (`GET /api/v1/games`) hỗ trợ lọc theo thể loại (`genre`), tìm kiếm từ khóa (`q`) và **cursor-based pagination**.
- **FR-CAT-02:** Xem chi tiết 1 game theo `slug` (`GET /api/v1/games/{slug}`), bao gồm mô tả, ảnh screenshots, phiên bản, trạng thái.
- **FR-CAT-03 (Admin):** Tạo, cập nhật, đổi trạng thái game (`POST /api/v1/admin/games`, `PUT /api/v1/admin/games/{slug}`, `PATCH /api/v1/admin/games/{slug}/status`).
- **FR-CAT-04:** Seed sẵn 2 game trong Flyway migration cho môi trường dev:
  - `card-war` (mặc định trỏ `http://localhost:3001`, có thể override bằng env var).
  - `mock-game` (trỏ `http://localhost:3099` để test độc lập Track A).

### 2.4. Secure Game Launch (`game-launch` module)
- **FR-LCH-01:** `POST /api/v1/games/{slug}/launch` (yêu cầu đăng nhập):
  - Kiểm tra user đang `ACTIVE` và game đang `PUBLISHED`.
  - Sinh `ticket` ngẫu nhiên an toàn (`SecureRandom`, 32 bytes Base64URL).
  - Lưu `SHA-256(ticket)` vào bảng `game_launch_tickets` với `status = 'ISSUED'`, `expires_at = NOW() + 60s`.
  - Trả về `{ launchId, ticket, gameUrl, gameOrigin, expiresAt }`.
- **FR-LCH-02:** `POST /internal/v1/launch-tickets/redeem` (B2B Internal API):
  - Xác thực bằng header `X-Service-Api-Key` (mỗi game có service key riêng lưu dạng hash hoặc cấu hình per-game).
  - Thực hiện **atomic update** trong PostgreSQL:
    ```sql
    UPDATE game_launch_tickets
    SET status = 'CONSUMED', consumed_at = NOW()
    WHERE ticket_hash = :hash
      AND game_slug = :gameSlug
      AND status = 'ISSUED'
      AND expires_at > NOW()
    RETURNING id, player_id, issued_at;
    ```
  - Đảm bảo 2 request đồng thời dùng cùng 1 ticket chỉ có **đúng 1 request thành công**, request thứ 2 bị từ chối (`409 Conflict`).
  - Ticket hết hạn trả `410 Gone`; ticket sai/không tồn tại trả `401 Unauthorized`; sai `gameSlug` trả `403 Forbidden`.
  - Ghi nhận audit log cho mọi lượt phát hành và tiêu thụ ticket (thành công & thất bại).

### 2.5. Platform Web Frontend (`webplatform/frontend`)
- **FR-WEB-01:** Trang **Home** (Hero banner, Featured Games, Quick Play).
- **FR-WEB-02:** Trang **Game Library** (tìm kiếm, lọc thể loại, thẻ game).
- **FR-WEB-03:** Trang **Game Detail** (mô tả, ảnh, nút **Play Now** — nếu chưa login thì redirect Keycloak rồi quay lại).
- **FR-WEB-04:** Trang **Play Game (`/play/:slug`)**:
  - Gọi `POST /api/v1/games/{slug}/launch`.
  - Render `<iframe src={gameUrl} sandbox="allow-scripts allow-same-origin allow-forms allow-popups" />` + nút Fullscreen / Reload.
  - Lắng nghe `window.addEventListener('message', ...)`, **kiểm tra chặt `event.origin === gameOrigin` và `event.source === iframeRef.current.contentWindow`**.
  - Nhận `GAME_READY` → gửi `LAUNCH_TICKET` → hiển thị trạng thái `SESSION_ESTABLISHED` / `SESSION_ERROR`.
  - Xử lý timeout nếu game không gửi `GAME_READY` sau 15 giây.
- **FR-WEB-05:** Trang **My Profile** (xem/sửa profile, xem lịch sử chơi ở Phase 3).
- **FR-WEB-06:** Trang **Leaderboard** (Phase 3) và **Admin Game Management** (tối giản cho `ROLE_ADMIN`).

### 2.6. Activity & Leaderboard (Phase 3 — Event-Driven)
- **FR-EVT-01:** Kafka Consumer lắng nghe topic `arcadia.game.events.v1` (`game.match.completed`).
- **FR-EVT-02:** **Idempotent Consumer:** Lưu `processed_events(event_id PRIMARY KEY)` trong cùng transaction với việc cập nhật `platform_activity` để chống xử lý trùng.
- **FR-EVT-03:** Retry với Exponential Backoff + Dead Letter Topic (`arcadia.game.events.v1.dlq`).
- **FR-EVT-04:** Cập nhật Leaderboard theo từng `gameSlug` bằng **Redis Sorted Sets** (`ZINCRBY` / `ZREVRANGE`), có API `GET /api/v1/games/{slug}/leaderboard`.

---

## 3. Kiến trúc nội bộ Platform Backend (Modular Monolith)

```text
webplatform/backend/src/main/java/com/arcadia/platform/
├── modules/
│   ├── identity/         # Keycloak user sync, current user context
│   ├── player/           # Player profile domain, service, repository, controller
│   ├── catalog/          # Game catalog domain, search, admin CRUD
│   ├── gamelaunch/       # Launch ticket lifecycle, atomic redeem, audit
│   ├── activity/         # Play history & Kafka event consumer (Phase 3)
│   └── leaderboard/      # Ranking service & Redis sorted sets (Phase 3)
└── shared/
    ├── kernel/           # Base entities, domain exceptions, ProblemDetail (RFC 7807)
    ├── security/         # OAuth2 Resource Server config, Service API Key filter
    └── observability/    # Correlation ID filter, OpenTelemetry, metrics (Phase 3)
```

### Quy tắc ArchUnit bắt buộc (Chạy trong CI / `mvn test`)
1. Module A **không được** import package `infrastructure` hoặc `repository` của Module B.
2. Giao tiếp liên module chỉ đi qua public `application` interface / DTO hoặc Spring Application Events.
3. Layer `domain` không được phụ thuộc vào `presentation` (web controller) hay `infrastructure`.

---

## 4. Thiết kế Database (`platform_db` — PostgreSQL 16)
Quản lý 100% bằng **Flyway migrations** (`src/main/resources/db/migration/`):
- `platform_users (id UUID PK, keycloak_sub UUID UNIQUE, email, status, created_at, updated_at)`
- `player_profiles (player_id UUID PK FK -> platform_users, display_name, avatar_url, bio, updated_at)`
- `games (id UUID PK, slug VARCHAR UNIQUE, title, summary, description, genre, cover_url, game_url, allowed_origin, status, service_api_key_hash, created_at, updated_at)`
- `game_launch_tickets (id UUID PK, ticket_hash VARCHAR(64) UNIQUE, game_slug, player_id, status, issued_at, expires_at, consumed_at)` — Composite Index `(game_slug, status, expires_at)`.
- `platform_activity (id UUID PK, event_id UUID UNIQUE, player_id, game_slug, match_id, result, score, exp_gained, occurred_at)` — Composite Index `(player_id, occurred_at DESC)`.
- `processed_events (event_id UUID PK, event_type, processed_at)` (Phase 3).

---

## 5. Yêu cầu phi chức năng (Non-Functional Requirements)
- **Bảo mật:** Không lộ stack trace (dùng RFC 7807 `ProblemDetail`), rate limit cho `POST /launch` (Phase 3), kiểm tra nghiêm ngặt CORS và `postMessage` origin, security test cho replay attack & concurrent ticket redemption.
- **Hiệu năng (Mục tiêu kiểm thử k6 ở Phase 4):**
  - Catalog API p95 < 200ms (sau khi bật Redis cache & indexing).
  - Game Launch API p95 < 300ms.
  - Error rate < 0.1% dưới tải giả định 200 RPS.
- **Chất lượng kiểm thử:**
  - Unit tests (JUnit 5 + Mockito) cho domain & application logic.
  - Integration tests (**Testcontainers PostgreSQL**) cho atomic ticket redemption (gồm multi-threaded concurrency test), Flyway migrations, REST controllers.
  - Architecture tests (**ArchUnit**) kiểm tra ranh giới module.
