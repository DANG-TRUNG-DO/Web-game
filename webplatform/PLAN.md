# WEB PLATFORM (ARCADIA) — IMPLEMENTATION PLAN

> **Track A (`webplatform/`)** — Kế hoạch triển khai chi tiết từng Phase, có thể thực thi hoàn toàn độc lập với `games/card-war/` nhờ `contracts/mocks/mock-game/`.

---

## Phase 0: Contracts, Infra Skeleton & Mock Game (Đồng bộ đầu dự án)
**Mục tiêu:** Đóng băng hợp đồng giao tiếp và dựng hạ tầng local tối thiểu cho Track A.

### Công việc cụ thể
1. **Contracts (`contracts/`):**
   - Viết `contracts/openapi/platform-public.yaml` và `contracts/openapi/platform-internal.yaml`.
   - Viết `contracts/game-sdk/postmessage-v1.md` chốt schema `GAME_READY`, `LAUNCH_TICKET`, `SESSION_ESTABLISHED`, `SESSION_ERROR`.
2. **Mock Game (`contracts/mocks/mock-game/`):**
   - Tạo 1 trang HTML/JS tĩnh (chạy port `3099`) giả lập 1 game độc lập:
     - Gửi `GAME_READY` lên `window.parent`.
     - Nhận `LAUNCH_TICKET`, hiển thị thông tin ticket & nút test gọi `/internal/v1/launch-tickets/redeem` (hoặc gọi qua proxy test) để kiểm chứng luồng handshake.
     - Có nút giả lập lỗi (`SESSION_ERROR`) và gửi `GAME_EVENT`.
3. **Local Infrastructure (`webplatform/docker-compose.yml`):**
   - `platform-postgres` (PostgreSQL 16, port `5432`).
   - `keycloak` (Keycloak 26, port `8180`, tự động import `webplatform/keycloak/realm-export.json` gồm realm `arcadia`, client `arcadia-web` cấu hình PKCE, 2 test users: `player1` và `admin1`).
   - `mock-game` (nginx static server, port `3099`).

### Definition of Done (DoD)
- `docker compose -f webplatform/docker-compose.yml up -d` chạy xanh toàn bộ.
- Truy cập Keycloak tại `http://localhost:8180` thấy sẵn realm `arcadia` và test users.
- Truy cập `http://localhost:3099` thấy trang Mock Game.

---

## Phase 1: Platform Core MVP (Chạy song song 100% với Card War)
**Mục tiêu:** Hoàn thiện Web Platform chạy đầy đủ từ Login → Catalog → Profile → Launch `mock-game` với bảo mật chuẩn Senior.

### Phase 1.1 — Backend Foundation & Security (`webplatform/backend`)
1. Khởi tạo Spring Boot 3.5.x (Java 21, Maven/Gradle), cấu trúc Modular Monolith (`identity`, `player`, `catalog`, `gamelaunch`, `shared`).
2. Cấu hình **Spring Security OAuth2 Resource Server** kết nối Keycloak (`issuer-uri`), trích xuất roles từ `realm_access.roles`.
3. Cấu hình Flyway migrations (`V1__init_platform_schema.sql`, `V2__seed_initial_games.sql`).
4. Thiết lập Global Exception Handler chuẩn RFC 7807 (`ProblemDetail`) + Correlation ID filter.
5. Viết bộ **ArchUnit tests** (`ModuleBoundaryArchTest.java`) khóa dependency giữa các module.

### Phase 1.2 — Core Modules Implementation
1. **`identity` + `player`:**
   - Auto-sync user khi gọi `GET /api/v1/players/me`.
   - `PUT /api/v1/players/me` cập nhật profile có Bean Validation.
2. **`catalog`:**
   - `GET /api/v1/games` (lọc `genre`, tìm `q`, cursor-based pagination).
   - `GET /api/v1/games/{slug}`.
   - Admin CRUD endpoints (`/api/v1/admin/games/**`) bảo vệ bằng `@PreAuthorize("hasRole('ADMIN')")`.
3. **`gamelaunch` (Trọng tâm Security Engineering):**
   - `POST /api/v1/games/{slug}/launch`: sinh random ticket, hash SHA-256, lưu DB TTL 60s.
   - `POST /internal/v1/launch-tickets/redeem`: filter xác thực `X-Service-Api-Key`, thực hiện **atomic SQL update** tiêu thụ ticket.
   - Viết **Testcontainers Integration Tests**:
     - Test redeem thành công trả đúng `playerId` & profile.
     - Test replay attack (dùng lại ticket lần 2 → `409 Conflict`).
     - Test expired ticket (`410 Gone`) & wrong game slug (`403 Forbidden`).
     - **Concurrency test:** bắn 10 thread cùng lúc với 1 ticket → đúng 1 thread `200 OK`, 9 thread còn lại bị từ chối.

### Phase 1.3 — Platform Frontend (`webplatform/frontend`)
1. Khởi tạo React + TypeScript + Vite + Router + TanStack Query.
2. Tích hợp Keycloak OIDC (Authorization Code + PKCE) dùng `oidc-client-ts`.
3. Xây dựng UI/UX hiện đại (Dark Gaming Portal theme):
   - Navbar (Logo, Games, Leaderboard, Login/Profile dropdown).
   - Trang Home & Game Library (search + filter).
   - Trang Game Detail + nút **Play Now**.
   - Trang **Play Game (`/play/:slug`)**:
     - Gọi `POST /launch`, mở `iframe`, xử lý chặt `postMessage` (`event.origin` & `event.source` validation), timeout 15s, Fullscreen mode.
   - Trang My Profile & trang Admin quản lý game cơ bản.

### Definition of Done (DoD)
- `mvn test` xanh 100% (bao gồm Unit tests, ArchUnit tests, Testcontainers concurrency tests).
- User mở `http://localhost:3000` → đăng nhập `player1` qua Keycloak → vào `mock-game` → bấm Play → `mock-game` trong `iframe` nhận `LAUNCH_TICKET` và hiển thị trạng thái kết nối thành công.

---

## Phase 2: Full Integration với Card War
**Mục tiêu:** Nối Web Platform thật với Card War (Godot HTML5 + Card War Backend) mà không sửa logic nghiệp vụ.

### Công việc cụ thể
1. Dựng `infrastructure/docker-compose.full.yml` kết nối mạng Docker giữa Track A và Track B.
2. Cập nhật cấu hình `card-war` trong Platform Catalog (`gameUrl = http://localhost:3001`, `allowedOrigin = http://localhost:3001`, cấp `X-Service-Api-Key` khớp với Card War Backend).
3. Kiểm thử End-to-End (E2E):
   - Đăng nhập trên Platform → bấm Play Card War → Godot HTML5 tải mượt trong `iframe` → bắt tay `GAME_READY` → `LAUNCH_TICKET` → Card War Backend redeem thành công → hiện đúng tên người chơi trên Platform trong game.
   - Test edge cases: F5 trang khi đang chơi, hết hạn ticket, mở trực tiếp URL Card War ngoài Platform.

### Definition of Done (DoD)
- Chơi trọn vẹn 1 trận Card War trực tiếp trên Web Platform bằng tài khoản Keycloak chung.

---

## Phase 3: Distributed Events, Caching & Observability (Senior Tier)
**Mục tiêu:** Bổ sung kiến trúc phân tán có khả năng phục hồi và quan sát toàn hệ thống.

### Công việc cụ thể
1. **Redis Caching & Rate Limiting:**
   - Cache `GET /api/v1/games` và `GET /api/v1/games/{slug}` với chiến lược Cache-Aside + evict khi Admin sửa game.
   - Rate limit cho `POST /api/v1/games/{slug}/launch` (ví dụ: 10 req/phút/user) dùng Redis.
2. **Kafka Event Consumers (`activity` & `leaderboard`):**
   - Chạy Kafka (KRaft) trong Docker Compose.
   - Consume `arcadia.game.events.v1` (`game.match.completed`).
   - Cài đặt **Idempotent Consumer** (`processed_events` table trong cùng DB transaction) + Retry Exponential Backoff + DLQ (`arcadia.game.events.v1.dlq`).
   - Cập nhật bảng xếp hạng trên **Redis Sorted Sets** và expose `GET /api/v1/games/{slug}/leaderboard`, `GET /api/v1/players/me/activity`.
   - Hiển thị Lịch sử chơi trên trang Profile và Bảng xếp hạng trên trang Leaderboard.
3. **Observability Stack:**
   - Gắn OpenTelemetry Java Agent / Micrometer Tracing + Prometheus metrics + Structured JSON Logging (correlationId).
   - Dựng Grafana + Prometheus + Tempo + Loki trong `infrastructure/observability/`.
   - Tạo Dashboard theo dõi: RPS, p50/p95/p99 latency, Error rate, HikariCP pool, Redis hit ratio, Kafka consumer lag.

### Definition of Done (DoD)
- Kết thúc 1 trận Card War → trang Profile trên Web Platform tự cập nhật lịch sử trận và Leaderboard cập nhật điểm.
- Gửi lại cùng 1 event Kafka 3 lần → chỉ tính điểm đúng 1 lần (Idempotency verified).
- Xem được distributed trace xuyên suốt từ Platform API → Card War Backend trên Grafana Tempo.

---

## Phase 4: Performance Engineering, Failure Injection & CV Evidence
**Mục tiêu:** Tạo ra bằng chứng kỹ thuật định lượng (số liệu thật) để đưa vào CV Senior Java Backend.

### Công việc cụ thể
1. Viết kịch bản **k6 load test** (`tests/performance/`):
   - Scenario 1: 100 VUs browse Game Catalog (5 phút) — đo **trước và sau** khi bật Redis cache + DB index.
   - Scenario 2: 200–500 VUs mixed traffic (Catalog + Profile + Launch Ticket).
2. Thực hiện **Failure Injection tests** (`tests/resilience/`):
   - Tắt Redis → Catalog API vẫn sống (graceful fallback về DB).
   - Tắt Kafka → Card War vẫn lưu trận đấu thành công; bật lại Kafka → Platform nhận đủ event từ Outbox.
3. Thiết lập GitHub Actions CI (`webplatform-ci.yml`: build, unit/ArchUnit/Testcontainers test, Checkstyle/Spotless).
4. Xuất báo cáo vào `docs/engineering-evidence/`:
   - `performance/baseline-vs-optimized.md` (kèm biểu đồ/số liệu p95, throughput).
   - `reliability/failure-injection-report.md`.
   - `observability/sample-traces/` (ảnh chụp trace & Grafana dashboard).

### Definition of Done (DoD)
- Có đầy đủ báo cáo số liệu thực nghiệm, CI pipeline xanh, README và ADR hoàn chỉnh sẵn sàng trình bày trong CV/phỏng vấn.
