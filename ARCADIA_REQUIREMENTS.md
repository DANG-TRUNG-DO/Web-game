# ARCADIA GAMING PLATFORM — MASTER REQUIREMENTS & PARALLEL EXECUTION SPEC

> **Mục đích tài liệu:** Đây là tài liệu đặc tả gốc (Single Source of Truth) cho toàn bộ hệ sinh thái **Arcadia Gaming Platform**, được thiết kế để **2 luồng phát triển độc lập (Track A: `webplatform/` và Track B: `games/card-war/`)** có thể triển khai song song bởi 2 Agent/Developer mà không cần chờ nhau hoàn thành.

---

## 1. Product Vision & Scope

### 1.1. Tầm nhìn sản phẩm
**Arcadia Gaming Platform** là một nền tảng web game đa trò chơi (Multi-Game Browser Gaming Ecosystem), nơi người chơi sử dụng **một tài khoản duy nhất (Shared Identity)** để khám phá và chơi trực tiếp nhiều tựa game trên trình duyệt, trong khi mỗi tựa game được phát triển, đóng gói, triển khai và mở rộng **độc lập (Independent Game Hosting)**.

**Card War** (game chiến đấu thẻ bài 2D Cartoon lấy cảm hứng từ *Card Wars Kingdom*) là tựa game đầu tiên trên nền tảng.

### 1.2. Mục tiêu kỹ thuật (Senior Java Backend Portfolio)
Dự án được thiết kế để chứng minh năng lực kỹ thuật thực tế ở trình độ Senior Engineer thông qua mã nguồn, bài test và số liệu đo đạc thực nghiệm:
- **Modular Monolith + Selective Microservices** (DDD Bounded Contexts + ArchUnit enforcement).
- **Enterprise Identity & Cross-Origin Security** (Keycloak OIDC + Authorization Code + PKCE, Single-use Hashed Launch Ticket, Secure `postMessage` handshake, Game-Scoped Session).
- **Strict Database Ownership** (Mỗi hệ thống sở hữu PostgreSQL DB riêng, không join chéo, Optimistic Locking, Idempotency Key).
- **Event-Driven Reliability** (Kafka + Transactional Outbox Pattern + Idempotent Consumers + Retry/DLQ).
- **Observability & Performance Engineering** (OpenTelemetry, Prometheus, Grafana, k6 load testing trước/sau tối ưu).

### 1.3. Ngoài phạm vi MVP (Out of Scope)
- Real-time PvP multiplayer / Matchmaking / WebSocket combat (mở rộng sau MVP).
- Thanh toán thật (Payment gateway / In-app purchase).
- Chat realtime, hệ thống bạn bè phức tạp.
- Kubernetes / Multi-region cloud deployment (MVP dùng Docker Compose; Production dùng single-region VPS/Cloud).

---

## 2. Kiến trúc tổng thể & Ranh giới sở hữu (Ownership Boundaries)

### 2.1. Sơ đồ kiến trúc logic
```text
                         BROWSER (User)
                               │
              ┌────────────────┴────────────────┐
              ▼                                 ▼
     [ Platform Web ]                  [ Card War Web ]
    React + TS + Vite              Godot 4.3+ HTML5/WASM
   (http://localhost:3000)         (http://localhost:3001)
              │                      ▲ (iframe + postMessage)
              │ OIDC (PKCE)          │
              ▼                      │ Game-Scoped JWT
         [ Keycloak ]                ▼
   (http://localhost:8180)   [ Card War Backend ]
              │              Java 21 + Spring Boot
              ▼             (http://localhost:8081)
      [ Platform API ]               │
    Java 21 + Spring Boot  ◄─────────┤ B2B: POST /internal/v1/launch-tickets/redeem
   (http://localhost:8080)           │
              │                      ▼
    ┌─────────┼─────────┐     [ Card War DB ]
    ▼         ▼         ▼      PostgreSQL:5433
[Platform DB][Redis] [Kafka] ◄── Outbox Worker (Phase 3)
PostgreSQL:5432
```

### 2.2. Nguyên tắc Ownership bắt buộc
| Miền trách nhiệm | Chủ sở hữu | Quy tắc cứng |
| :--- | :--- | :--- |
| Tài khoản, Đăng nhập, Phân quyền | **Web Platform** (Keycloak + `identity`) | Game **không** tự quản lý mật khẩu, **không** giữ Platform OIDC Access/Refresh Token. |
| Thông tin người chơi chung, Danh mục game, Lịch sử chơi tổng, Bảng xếp hạng chung | **Web Platform** (`player`, `catalog`, `activity`, `leaderboard`) | Game **không** truy cập trực tiếp Platform DB. |
| Gameplay, Lá bài, Nhân vật, Bộ bài (Deck), Trận đấu, Tiến trình riêng của Card War | **Card War** (`games/card-war/`) | Platform **không** chứa logic gameplay và **không** truy cập trực tiếp Card War DB. |
| Giao tiếp giữa 2 hệ thống | **Frozen Contracts** (`contracts/`) | Chỉ giao tiếp qua REST API Contract, `postMessage` Protocol và Kafka Event Schema. Tuyệt đối **không** import Java class qua lại. |

---

## 3. Technology Stack chính thức

| Thành phần | Công nghệ | Ghi chú |
| :--- | :--- | :--- |
| **Platform Frontend** | React 19 + TypeScript + Vite | SPA, OIDC Authorization Code + PKCE (`oidc-client-ts`) |
| **Platform Backend** | Java 21 + Spring Boot 3.5.x | Modular Monolith, Spring Security OAuth2 Resource Server, Flyway, ArchUnit |
| **Identity Provider** | Keycloak 26.x | Pre-configured `realm-export.json` qua Docker |
| **Game Client** | Godot 4.3+ (GDScript) | **Single-Threaded Web Export** (không yêu cầu `SharedArrayBuffer` / COOP-COEP) |
| **Game Backend** | Java 21 + Spring Boot 3.5.x | Đồng bộ stack Java, sở hữu DB riêng, cấp Game-Scoped JWT |
| **Databases** | PostgreSQL 16 (2 instances độc lập) | Port `5432` (Platform), Port `5433` (Card War) |
| **Cache & Rate Limit** | Redis 7 | Kích hoạt từ Phase 3 (Catalog cache, Rate limit, Leaderboard Sorted Sets) |
| **Messaging** | Apache Kafka (KRaft mode) | Kích hoạt từ Phase 3 (Transactional Outbox + Idempotent Consumer) |
| **Observability** | OpenTelemetry + Prometheus + Grafana + Tempo + Loki | Kích hoạt từ Phase 3 |
| **Testing & CI** | JUnit 5, Mockito, Testcontainers, ArchUnit, k6, GitHub Actions | Chạy tự động theo từng track |

---

## 4. Cấu trúc Monorepo & Quy hoạch Port Local

```text
c:\DangTrungDo\webgame\
├── ARCADIA_REQUIREMENTS.md          # File đặc tả gốc này
├── contracts/                       # [SHARED - Đóng băng ở Phase 0]
│   ├── openapi/
│   │   ├── platform-public.yaml     # API cho Platform Web
│   │   ├── platform-internal.yaml   # B2B API: Launch Ticket Redeem
│   │   └── card-war-api.yaml        # API của Card War Backend
│   ├── asyncapi/
│   │   └── game-events.yaml         # Schema sự kiện Kafka (Phase 3)
│   ├── game-sdk/
│   │   └── postmessage-v1.md        # Đặc tả giao thức iframe <-> host
│   └── mocks/
│       ├── mock-game/               # Game HTML/JS giả lập cho Track A test độc lập
│       └── mock-platform/           # Host HTML + Mock Redeem API cho Track B test độc lập
│
├── webplatform/                     # [TRACK A - Agent Web Platform]
│   ├── REQUIREMENTS.md
│   ├── PLAN.md
│   ├── frontend/
│   ├── backend/
│   ├── keycloak/
│   └── docker-compose.yml
│
├── games/
│   └── card-war/                    # [TRACK B - Agent Card War]
│       ├── REQUIREMENTS.md
│       ├── PLAN.md
│       ├── client/                  # Godot 4.3+ project
│       ├── backend/                 # Java 21 Spring Boot service
│       └── docker-compose.yml
│
├── infrastructure/
│   ├── docker-compose.full.yml      # Tích hợp toàn hệ thống (Track A + Track B)
│   └── observability/
│
└── docs/
    ├── adr/
    ├── architecture/
    └── engineering-evidence/        # Báo cáo k6, traces, failure injection cho CV
```

### Quy hoạch Port chuẩn (Tránh xung đột khi chạy song song)
| Service | Port | Track |
| :--- | :--- | :--- |
| Platform Web (Vite) | `3000` | Track A |
| Platform Backend (Spring Boot) | `8080` | Track A |
| Keycloak | `8180` | Track A |
| Platform PostgreSQL | `5432` | Track A |
| Mock Game Static Server | `3099` | Track A (Dev) |
| Card War Web Export / Dev Static | `3001` | Track B |
| Card War Backend (Spring Boot) | `8081` | Track B |
| Card War PostgreSQL | `5433` | Track B |
| Mock Platform Host & Mock Redeem API | `3098` / `8098` | Track B (Dev) |
| Redis | `6379` | Phase 3 |
| Kafka | `9092` | Phase 3 |

---

## 5. Frozen Integration Contracts (Điểm chạm duy nhất giữa 2 Track)

### 5.1. Secure Game Launch & `postMessage` Protocol v1.0
Mọi tin nhắn `postMessage` phải tuân thủ envelope chuẩn và **bắt buộc kiểm tra `event.origin` & `event.source`**:
```json
{
  "protocolVersion": "1.0",
  "type": "GAME_READY | LAUNCH_TICKET | SESSION_ESTABLISHED | SESSION_ERROR | GAME_EVENT",
  "timestamp": "2026-12-13T00:00:00Z",
  "payload": {}
}
```

**Trình tự bắt tay (Handshake Sequence):**
1. **Platform Web → Platform API:** `POST /api/v1/games/{slug}/launch` (Bearer OIDC Token) → nhận `{ launchId, ticket, gameUrl, gameOrigin, expiresAt }`.
2. **Platform Web** mount `<iframe src="{gameUrl}">`.
3. **Game Client → Platform Web (`postMessage`):**
   ```json
   { "protocolVersion": "1.0", "type": "GAME_READY", "payload": { "gameSlug": "card-war", "clientVersion": "0.1.0" } }
   ```
4. **Platform Web → Game Client (`postMessage` tới đúng `gameOrigin`):**
   ```json
   { "protocolVersion": "1.0", "type": "LAUNCH_TICKET", "payload": { "launchId": "uuid", "ticket": "opaque-random-64-char", "expiresAt": "ISO-8601" } }
   ```
5. **Game Client → Card War Backend:** `POST /api/v1/sessions/exchange` với `{ "ticket": "...", "launchId": "..." }`.
6. **Card War Backend → Platform API (B2B):** `POST /internal/v1/launch-tickets/redeem` (Header: `X-Service-Api-Key: <game-service-key>`).
   - **Request:**
     ```json
     { "ticket": "opaque-random-64-char", "gameSlug": "card-war" }
     ```
   - **Response `200 OK`:**
     ```json
     {
       "launchId": "uuid",
       "playerId": "uuid",
       "displayName": "PlayerOne",
       "avatarUrl": "https://...",
       "roles": ["PLAYER"],
       "issuedAt": "ISO-8601"
     }
     ```
   - **Response lỗi:** `400/401/409/410` (invalid, wrong game, already consumed, expired).
   - **Yêu cầu bảo mật bắt buộc:** Platform API lưu `SHA-256(ticket)`, TTL 60 giây, tiêu thụ bằng câu lệnh SQL **atomic** (`UPDATE ... WHERE ticket_hash = ? AND game_slug = ? AND status = 'ISSUED' AND expires_at > NOW() RETURNING ...`).
7. **Card War Backend → Game Client:** Trả về **Game-Scoped JWT** (`aud: "card-war"`, `sub: playerId`, TTL 1 giờ) + `playerProfile`.
8. **Game Client → Platform Web (`postMessage`):** `SESSION_ESTABLISHED` (hoặc `SESSION_ERROR`).

### 5.2. Async Event Contract (Phase 3 — Kafka)
- Topic: `arcadia.game.events.v1`
- Key: `playerId` (đảm bảo thứ tự theo từng người chơi).
- Event chuẩn `game.match.completed`:
  ```json
  {
    "eventId": "uuid",
    "eventType": "game.match.completed",
    "schemaVersion": "1.0",
    "occurredAt": "ISO-8601",
    "gameSlug": "card-war",
    "payload": {
      "matchId": "uuid",
      "playerId": "uuid",
      "mode": "PVE_AI",
      "result": "WIN | LOSS",
      "score": 120,
      "expGained": 50,
      "durationSeconds": 185
    }
  }
  ```

---

## 6. Quy trình thực thi song song cho 2 Agent (Parallel Agent Execution)

1. **Bước 0 (Đồng bộ chung — làm 1 lần):** Tạo thư mục `contracts/` gồm OpenAPI specs, `postmessage-v1.md`, `contracts/mocks/mock-game/` và `contracts/mocks/mock-platform/`.
2. **Track A (`webplatform/`) — Độc lập hoàn toàn:**
   - Đọc `ARCADIA_REQUIREMENTS.md`, `webplatform/REQUIREMENTS.md`, `webplatform/PLAN.md`.
   - Chạy `webplatform/docker-compose.yml` (có sẵn `mock-game` tại `http://localhost:3099`).
   - Xây dựng, kiểm thử toàn bộ Login → Catalog → Profile → Launch `mock-game` → Redeem Ticket mà **không chạm vào `games/`**.
3. **Track B (`games/card-war/`) — Độc lập hoàn toàn:**
   - Đọc `ARCADIA_REQUIREMENTS.md`, `games/card-war/REQUIREMENTS.md`, `games/card-war/PLAN.md`.
   - Chạy `games/card-war/docker-compose.yml` (có sẵn `mock-platform` tại `http://localhost:3098` & Mock Redeem API tại `8098`).
   - Trong Godot Editor (F5): dùng `LocalDevAuthProvider` để dev gameplay nhanh không cần trình duyệt.
   - Khi export HTML5: mở qua `mock-platform` để test full `JavaScriptBridge` + `postMessage` + `Card War Backend` mà **không chạm vào `webplatform/`**.
4. **Bước Tích hợp (Integration):**
   - Chạy `infrastructure/docker-compose.full.yml`.
   - Đổi biến môi trường `PLATFORM_INTERNAL_API_URL` của Card War Backend từ `http://mock-platform:8098` sang `http://platform-backend:8080`, và đổi `gameUrl` trong Platform Catalog từ `mock-game` sang `http://localhost:3001`.
   - Không cần sửa logic code ở cả hai bên!

---

## 7. Tài liệu con theo từng Track
- **Track A (Web Platform):**
  - [webplatform/REQUIREMENTS.md](file:///c:/DangTrungDo/webgame/webplatform/REQUIREMENTS.md)
  - [webplatform/PLAN.md](file:///c:/DangTrungDo/webgame/webplatform/PLAN.md)
- **Track B (Card War):**
  - [games/card-war/REQUIREMENTS.md](file:///c:/DangTrungDo/webgame/games/card-war/REQUIREMENTS.md)
  - [games/card-war/PLAN.md](file:///c:/DangTrungDo/webgame/games/card-war/PLAN.md)
