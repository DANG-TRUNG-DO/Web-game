# Tài Liệu Tổng Thể Dự Án: Arcadia Gaming Platform & Card War

> **Đối tượng tài liệu:** Tài liệu kỹ thuật toàn diện (Architecture, Features, Engineering Principles, Solved Problems) kết hợp **Cẩm nang định vị CV & Phỏng vấn cho vị trí Senior Software Engineer**.  
> **Nguồn dữ liệu:** Đối chiếu trực tiếp từ mã nguồn thực tế, cấu hình hạ tầng, bộ test tự động và báo cáo thực nghiệm trong repository.

---

## 1. Tổng Quan Dự Án & Kiến Trúc Hệ Thống

### 1.1. Tầm nhìn sản phẩm
**Arcadia Gaming Platform** là nền tảng web game đa trò chơi (**Multi-Game Browser Gaming Ecosystem**), cho phép người chơi sử dụng **một tài khoản duy nhất (Shared Identity / SSO)** để khám phá và chơi trực tiếp nhiều tựa game trên trình duyệt, trong khi mỗi tựa game được phát triển, đóng gói, triển khai và mở rộng **hoàn toàn độc lập (Independent Game Hosting)**.

**Card War** — tựa game chiến đấu thẻ bài 2D Cartoon (hỗ trợ cả chiến dịch **PvE AI** lẫn **Real-time PvP** qua WebSocket) — là tựa game đầu tiên vận hành trên hệ sinh thái này.

### 1.2. Sơ đồ kiến trúc tổng thể

```mermaid
flowchart TB
    Browser["Trình duyệt người dùng (Browser)"]

    subgraph TrackA["Track A: Web Platform (Modular Monolith)"]
        PW["Platform Web\n(React 19 + TS + Vite)"]
        KC["Keycloak 26\n(OIDC + PKCE)"]
        PAPI["Platform Backend\n(Java 21 + Spring Boot 3.5)"]
        PDB[("Platform DB\nPostgreSQL 16")]
        PREDIS[("Platform Redis 7\nCache / RateLimit / Leaderboard")]
    end

    subgraph EventBus["Shared Async Backbone"]
        KAFKA["Apache Kafka 3.9\n(KRaft Mode + DLQ)"]
    end

    subgraph TrackB["Track B: Card War Game (Independent Microservice)"]
        CWWEB["Card War Web Client\n(Godot 4 HTML5/WASM\nSingle-Threaded)"]
        LB["Nginx Load Balancer\n(Consistent Hash by ?room)"]
        CWAPI["Card War Backend\n(Java 21 + Spring Boot 3.5\nREST + WebSocket PvP)"]
        CWDB[("Card War DB\nPostgreSQL 16")]
        CWREDIS[("Card War Redis 7\nPvP Lease & Command Log")]
    end

    subgraph Obs["Observability Stack"]
        PROM["Prometheus\n(Metrics)"]
        TEMPO["Grafana Tempo\n(OTLP Traces)"]
        LOKI["Loki + Promtail\n(Structured Logs)"]
        GRAF["Grafana 11\n(Unified Dashboards)"]
    end

    Browser --> PW
    Browser --> CWWEB
    PW -- "OIDC Auth Code + PKCE" --> KC
    PW -- "Bearer OIDC JWT" --> PAPI
    PW <-- "iframe + postMessage v1.0\n(Single-Use Launch Ticket)" --> CWWEB

    CWWEB -- "Game-Scoped JWT + WS /ws/pvp" --> LB
    LB --> CWAPI
    CWAPI -- "B2B Redeem API\n(X-Service-Api-Key)" --> PAPI

    PAPI --> PDB
    PAPI --> PREDIS
    CWAPI --> CWDB
    CWAPI --> CWREDIS

    CWAPI -- "Transactional Outbox Relay" --> KAFKA
    KAFKA -- "Idempotent Consumer" --> PAPI

    PAPI -. "OTLP / Metrics / Logs" .-> PROM
    PAPI -.-> TEMPO
    PAPI -.-> LOKI
    CWAPI -.-> PROM
    PROM --> GRAF
    TEMPO --> GRAF
    LOKI --> GRAF
```

### 1.3. Chiến lược phát triển song song (Parallel Track Architecture)
Hệ thống được chia cứng thành 2 track độc lập, chỉ giao tiếp qua thư mục hợp đồng đóng băng (`contracts/`):
- **Frozen Contracts:** OpenAPI (`platform-public.yaml`, `platform-internal.yaml`, `card-war-api.yaml`), giao thức `postmessage-v1.md`, và `combat-test-vectors.json`.
- **Mock Harnesses:** Track A phát triển và test độc lập nhờ `contracts/mocks/mock-game/`; Track B phát triển và test độc lập nhờ `contracts/mocks/mock-platform/` và `LocalDevAuthProvider` trong Godot Editor.
- Khi tích hợp toàn hệ thống (`infrastructure/docker-compose.full.yml`), chỉ cần đổi biến môi trường (`PLATFORM_INTERNAL_API_URL` và `gameUrl`), **không cần sửa bất kỳ dòng code nghiệp vụ nào**.

### 1.4. Công nghệ sử dụng (Full Tech Stack)

| Tầng hệ thống | Công nghệ chính |
| :--- | :--- |
| **Platform Frontend** | React 19, TypeScript, Vite 6, React Router 7, TanStack Query 5, `oidc-client-ts` (PKCE), Nginx |
| **Platform Backend** | Java 21 (LTS), Spring Boot 3.5, Spring Security OAuth2 Resource Server, Spring Data JPA, Flyway, Spring Data Redis, Spring Kafka, ArchUnit, Checkstyle |
| **Game Client (Card War)** | Godot 4 (GDScript), Single-Threaded HTML5/WASM Export, `JavaScriptBridge`, GL Compatibility Renderer |
| **Game Backend (Card War)** | Java 21, Spring Boot 3.5, Spring WebSocket, Spring Security (Game-Scoped JWT), Flyway (17 migrations), Redis (PvP State Sync), Kafka Outbox, Nginx Consistent Hashing LB |
| **Data, Identity & Messaging** | Keycloak 26, PostgreSQL 16 (2 instances độc lập), Redis 7 (2 instances), Apache Kafka 3.9 (KRaft mode — không dùng ZooKeeper) |
| **Observability** | OpenTelemetry (Micrometer OTLP), Prometheus, Grafana Tempo, Grafana Loki + Promtail, Grafana 11 |
| **Testing & CI/CD** | JUnit 5, Mockito, Testcontainers (PostgreSQL, Kafka, Redis), WireMock, ArchUnit, Grafana k6, PowerShell Chaos Scripts, GitHub Actions (CI per track + Local CD) |

---

## 2. Chi Tiết Toàn Bộ Tính Năng

### 2.1. Track A — Arcadia Web Platform (`webplatform/`)

1. **Quản lý danh tính & SSO (`identity` + Keycloak 26):**
   - Đăng nhập/đăng xuất tập trung chuẩn **OIDC Authorization Code + PKCE** (không lưu client secret trên trình duyệt).
   - Pre-configured Realm (`realm-export.json`) với phân quyền RBAC (`PLAYER`, `ADMIN`) đọc trực tiếp từ `realm_access.roles` trong JWT.
2. **Hồ sơ người chơi & Lịch sử hoạt động (`player`, `activity`):**
   - Tự động đồng bộ tài khoản người chơi lần đầu đăng nhập (`GET /api/v1/players/me`), hỗ trợ cập nhật hồ sơ (`PUT /api/v1/players/me`) có Bean Validation.
   - Ghi nhận lịch sử chơi game xuyên nền tảng (`GET /api/v1/players/me/activity`) được cập nhật bất đồng bộ qua Kafka.
3. **Danh mục game & Cổng quản trị (`catalog`):**
   - Duyệt danh sách game có tìm kiếm (`q`), lọc thể loại (`genre`) và **Cursor-based Pagination** (`GET /api/v1/games`).
   - Cache tốc độ cao bằng Redis Cache-Aside với cơ chế vô hiệu hóa cache tức thì khi Admin thay đổi dữ liệu.
   - Cổng Admin (`AdminGamesPage.tsx` + `/api/v1/admin/games/**`): Tạo/sửa game, đổi trạng thái (`ACTIVE`/`MAINTENANCE`/`ARCHIVED`), xoay vòng `X-Service-Api-Key` (`RotateApiKey`) cho các game backend.
4. **Cơ chế khởi chạy game bảo mật (`gamelaunch` + `PlayGamePage.tsx`):**
   - Cấp vé khởi chạy dùng một lần (`POST /api/v1/games/{slug}/launch`), có **Redis Rate Limiting** chống spam launch.
   - Nhúng game vào `<iframe>` với bắt tay `postMessage` v1.0 an toàn, timeout bảo vệ 15s, chế độ toàn màn hình (Fullscreen) và xử lý lỗi phiên rõ ràng.
5. **Bảng xếp hạng toàn nền tảng (`leaderboard`):**
   - Lưu trữ và truy vấn bảng xếp hạng theo từng tựa game với độ phức tạp $O(\log N)$ nhờ **Redis Sorted Sets**, hiển thị trên `LeaderboardPage.tsx`.

### 2.2. Track B — Card War Game (`games/card-war/`)

1. **Hệ thống chiến đấu chiến thuật chuyên sâu (Core Combat Engine):**
   - **Hệ thống 5 vùng đất (5-Land System):** Triệu hồi sinh vật (`SUMMON`), Hiến tế triệu hồi (`TRIBUTE_SUMMON`), Thu hồi (`RECALL`), kích hoạt kỹ năng chủ động/bị động (`SKILL`), tấn công (`ATTACK`).
   - **Hệ thống Phép thuật & Trạng thái (`SpellSpec`, `StatusRegistry`, `EffectResolver`):** Hiệu ứng sát thương, hồi máu, buff/debuff, hiệu ứng hình ảnh VFX chuyên biệt theo từng trạng thái.
   - **Hệ thống Mộ bài & Phản ứng (`Graveyard/Revive`, `ReactionSystem`, `Reveal/Choice`):** Hồi sinh sinh vật từ mộ bài, chọn bài/lật bài tương tác và chuỗi phản ứng chiến đấu.
2. **Chế độ chơi PvE AI & Bảo vệ gian lận:**
   - Nhiều màn chơi PvE với AI thông minh biết tối ưu Energy và mục tiêu.
   - Server quản lý phiên PvE (`PveMatchSession`) có TTL 30 phút và giới hạn tốc độ bắt đầu trận (Rate Limit) nhằm chống farm thưởng tự động.
3. **Chế độ Real-time PvP Multiplayer (WebSocket + Authoritative Server):**
   - Tạo phòng/vào phòng theo mã (`PvpRoomController`), ghép trận và chiến đấu thời gian thực qua WebSocket (`/ws/pvp`).
   - **Server-Authoritative Engine:** Toàn bộ luật đấu PvP chạy trên Java Backend (`PvpCombatEngine`), chống gian lận sửa bộ nhớ phía client.
   - Hỗ trợ timeout lượt đánh, đầu hàng (forfeit), kết nối lại (reconnect) và phục hồi trận đấu khi node gặp sự cố.
4. **Vòng lặp Meta-Game & Tiến trình (`player`, `match`):**
   - Tự động cấp **Starter Pack** (sinh vật + bộ bài khởi đầu) cho người chơi mới.
   - **Collection & Deck Builder:** Xây dựng bộ bài theo luật, lưu lên server với cơ chế chống ghi đè đồng thời.
   - **Progression & Battle History:** Cộng EXP, Gold, lên cấp (Level-up) và tra cứu lịch sử trận đấu (Cursor Pagination).
5. **Hệ thống CMS quản trị nội dung game (`AdminCatalogController`, `AdminMapController`, `MediaController`):**
   - Cho phép Admin quản lý định nghĩa lá bài, sinh vật, biến thể animation, bản đồ chiến trường (`BattlefieldMapDefinition`) và tài nguyên media (`CardMedia`) trực tiếp qua API.

---

## 3. Nguyên Lý Thiết Kế & Cơ Chế Hoạt Động Cốt Lõi

### 3.1. Modular Monolith & Kiểm soát ranh giới tự động (ArchUnit)
Thay vì nhảy thẳng vào Microservices gây phức tạp quá mức cho Platform, `webplatform/backend` được thiết kế theo **Modular Monolith** với 6 Bounded Contexts: `identity`, `player`, `catalog`, `gamelaunch`, `activity`, `leaderboard`.
- **Nguyên tắc:** Tầng `domain` không được phụ thuộc vào `application`, `infrastructure`, `presentation`; module này tuyệt đối không được truy cập trực tiếp repository/domain/controller của module khác; package `shared` không được phụ thuộc ngược vào `modules`.
- **Thực thi bằng code:** Các quy tắc này được khóa cứng bởi bộ test [ModuleBoundaryArchTest.java](../webplatform/backend/src/test/java/com/arcadia/platform/architecture/ModuleBoundaryArchTest.java) chạy tự động trong CI. Nếu bất kỳ developer nào vô tình vi phạm kiến trúc, build sẽ lập tức thất bại.

### 3.2. Cơ chế Cross-Origin Game Launch bảo mật (Zero Token Leakage)
Một lỗi bảo mật kinh điển của web game portal là truyền Access Token của nền tảng qua query string URL (`?token=...`) hoặc đưa thẳng vào `iframe` game. Arcadia giải quyết triệt để bằng quy trình 8 bước:

```mermaid
sequenceDiagram
    autonumber
    participant PW as Platform Web (SPA)
    participant PAPI as Platform API (8080)
    participant CW as Card War iframe (WASM)
    participant CWAPI as Card War Backend (8081)

    PW->>PAPI: POST /api/v1/games/card-war/launch (Bearer OIDC JWT)
    Note over PAPI: Sinh random ticket 64-char<br/>Lưu SHA-256(ticket), TTL 60s
    PAPI-->>PW: { launchId, ticket, gameUrl, gameOrigin }
    PW->>CW: Mount iframe(gameUrl)
    CW->>PW: postMessage(GAME_READY)
    Note over PW: Kiểm tra chặt event.origin & event.source
    PW->>CW: postMessage(LAUNCH_TICKET, targetOrigin=gameOrigin)
    CW->>CWAPI: POST /api/v1/sessions/exchange { ticket, launchId }
    CWAPI->>PAPI: POST /internal/v1/launch-tickets/redeem (X-Service-Api-Key)
    Note over PAPI: Atomic SQL:<br/>UPDATE ... WHERE ticket_hash=? AND status='ISSUED'<br/>AND expires_at > NOW() RETURNING *
    PAPI-->>CWAPI: 200 OK { playerId, displayName, roles }
    Note over CWAPI: Cấp Game-Scoped JWT (aud: "card-war", TTL 1h)
    CWAPI-->>CW: { gameToken, playerProfile }
    CW->>PW: postMessage(SESSION_ESTABLISHED)
```

- **Tại sao an toàn?**
  1. Platform OIDC Access/Refresh Token **không bao giờ rời khỏi Platform Web**.
  2. Ticket chỉ sống 60 giây, chỉ lưu bản băm **SHA-256** trong DB (nếu lộ DB vẫn không lấy được ticket gốc), và bị tiêu thụ bởi câu lệnh SQL **Atomic `UPDATE ... RETURNING`** — triệt tiêu hoàn toàn Race Condition khi nhiều request cùng redeem 1 ticket.
  3. Game chỉ nhận được **Game-Scoped JWT** (`aud: card-war`), không thể dùng token này để gọi API của Platform hoặc của tựa game khác.

### 3.3. Kiến trúc Event-Driven chịu lỗi (Transactional Outbox + Idempotent Consumer + DLQ)
Khi kết thúc trận đấu ở Card War, dữ liệu vừa phải lưu vào `cardwar_db` vừa phải cập nhật lịch sử & bảng xếp hạng ở `webplatform`. Nếu gọi trực tiếp Kafka trong cùng request HTTP sẽ gặp bài toán **Dual-Write Problem** (DB commit thành công nhưng Kafka lỗi, hoặc ngược lại).

**Cơ chế giải quyết trong hệ thống:**
1. **Phía Producer (`games/card-war/backend`):**
   - Trong cùng 1 DB transaction lưu `battle_history` và `player_progression`, [PlatformEventOutboxService.java](../games/card-war/backend/src/main/java/com/arcadia/cardwar/events/PlatformEventOutboxService.java) ghi bản ghi `game.match.completed` vào bảng `platform_event_outbox`.
   - Scheduled Worker quét các event đến hạn, xử lý **từng bản ghi trong transaction độc lập (`PROPAGATION_REQUIRES_NEW`)** kết hợp khóa dòng (`FOR UPDATE`) để tránh gửi trùng giữa nhiều instance.
   - Gửi lên Kafka topic `arcadia.game.events.v1` với **Partition Key = `playerId`** (đảm bảo thứ tự sự kiện theo từng người chơi). Nếu lỗi, tự động tính **Exponential Backoff** (tối đa 12 lần retry trước khi đánh dấu `FAILED`).
2. **Phía Consumer (`webplatform/backend`):**
   - Đọc sự kiện từ Kafka và kiểm tra/ghi `eventId` vào bảng `processed_events` (Primary Key constraint) **trong cùng transaction** với việc ghi `platform_activity` — đảm bảo **Exactly-Once Effect** dù Kafka giao tin nhắn trùng lặp (At-Least-Once Delivery).
   - Các sự kiện lỗi (Poison Pill, ví dụ `playerId` không tồn tại) được retry theo Exponential Backoff (250ms → 500ms → 1000ms) rồi chuyển vào **Dead Letter Queue (`arcadia.game.events.v1.dlq`)** để không làm tắc consumer group.

### 3.4. Kiến trúc Real-time PvP: Horizontal Scaling, Chống Split-Brain & Deterministic Replay
Đây là một trong những điểm kỹ thuật ấn tượng nhất của dự án:
1. **Consistent Hashing cho WebSocket:** [nginx-pvp-lb.conf](../games/card-war/nginx-pvp-lb.conf) dùng chỉ thị `hash $arg_room consistent;` để điều hướng mọi kết nối WebSocket của cùng một phòng chơi (`?room=<roomCode>`) về đúng cùng một node backend.
2. **Chống Split-Brain bằng Redis Distributed Lease:** [PvpRedisMatchStore.java](../games/card-war/backend/src/main/java/com/arcadia/cardwar/pvp/PvpRedisMatchStore.java) sử dụng `SET NX EX 30s` (`tryAcquireOwnership`) và gia hạn lease định kỳ (`renewOwnership`) để đảm bảo tại một thời điểm **chỉ có duy nhất 1 node** sở hữu quyền xử lý một trận PvP.
3. **Command Sourcing & Deterministic Replay:** Khi trận PvP bắt đầu, metadata (`rngSeed`, bộ bài 2 bên, đội đi trước) được lưu vào Redis, và mọi lệnh hợp lệ (`appendCommand`) đều được ghi nối tiếp kèm sequence number. Nếu node đang giữ trận bị crash, node khác có thể dựng lại chính xác 100% trạng thái trận đấu bằng cách replay command log từ `rngSeed`.
4. **Memory Fallback Buffer khi DB sập:** Khi trận PvP kết thúc mà PostgreSQL tạm thời mất kết nối, `PvpMatchPersistenceService` giữ kết quả trong bộ đệm RAM (`syncPending: true`) và tự động xả (drain) vào DB ngay khi kết nối phục hồi.

### 3.5. Đảm bảo đồng nhất Logic đa ngôn ngữ (Cross-Language Combat Parity)
Vì chế độ PvE chạy trên Godot Client (**GDScript**) còn chế độ PvP chạy Server-Authoritative trên Backend (**Java 21**), rủi ro lớn nhất là hai engine bị lệch công thức tính sát thương/hiệu ứng.
- **Giải pháp:** Định nghĩa bộ kịch bản kiểm thử chuẩn độc lập với ngôn ngữ tại [combat-test-vectors.json](../contracts/card-war/combat-test-vectors.json) và chạy tự động trong [CombatVectorParityTest.java](../games/card-war/backend/src/test/java/com/arcadia/cardwar/pvp/combat/CombatVectorParityTest.java) ở mỗi lần CI chạy.

### 3.6. Caching, Consistency & Observability
- **Redis Cache-Aside với `O(1)` Versioned Invalidation:** Thay vì dùng `KEYS *` (gây block Redis) để xóa cache danh sách game khi Admin cập nhật, `CatalogCacheStore` tăng một khóa phiên bản `arcadia:catalog:list-ver` trong $O(1)$ để vô hiệu hóa toàn bộ các truy vấn phân trang/lọc cũ tức thì.
- **Graceful Degradation:** Khi Redis sập, Catalog tự động fallback về PostgreSQL (`200 OK`) và Rate Limiter tự động fail-open thay vì làm sập toàn hệ thống.
- **Optimistic Locking (`@Version`) & Idempotency-Key:** Chống mất dữ liệu khi sửa Deck đồng thời trên 2 thiết bị (`409 Conflict`) và chống cộng thưởng 2 lần khi mạng chập chờn gửi lặp `POST /api/v1/matches/complete`.
- **Full-Stack Observability:** `CorrelationIdFilter` tự động gắn `X-Correlation-Id` và `X-Trace-Id` vào HTTP header, OpenTelemetry Span và log JSON, cho phép nhảy trực tiếp từ Trace (Grafana Tempo) sang Log (Grafana Loki) kèm custom Prometheus metrics nghiệp vụ.

---

## 4. Các Vấn Đề Kỹ Thuật Đã Giải Quyết (Engineering Problems Solved)

| # | Vấn đề thực tế (Problem) | Rủi ro nếu xử lý sơ sài | Giải pháp đã triển khai | Kiểm chứng (Verification) |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **Lộ phiên đăng nhập khi nhúng game khác domain** | Game độc hại hoặc XSS lấy cắp Platform OIDC Token | Single-use SHA-256 Launch Ticket (TTL 60s) + `postMessage` origin check + Game-Scoped JWT | `PlatformIntegrationTest` (replay, expired, wrong-game tests) |
| **2** | **Race Condition khi đổi vé dùng 1 lần** | Kẻ tấn công bắn nhiều request song song tạo nhiều phiên từ 1 ticket | Atomic PostgreSQL `UPDATE ... WHERE status='ISSUED' RETURNING *` | Concurrency test: 10 threads → đúng `1 x 200 OK`, `9 x 409 Conflict` |
| **3** | **Godot HTML5 bị chặn trong Cross-Origin `iframe`** | Godot multi-threaded yêu cầu `SharedArrayBuffer` & COOP/COEP headers làm gãy nhúng iframe | Cấu hình **Single-Threaded Web Export** + giao tiếp qua `JavaScriptBridge` | Chạy thực tế qua `mock-platform` và `webplatform` trên Chrome/Edge |
| **4** | **Dual-Write & Mất sự kiện khi Kafka sập** | Kết thúc trận xong nhưng bảng xếp hạng không cập nhật hoặc mất dữ liệu | **Transactional Outbox Pattern** (`REQUIRES_NEW` + `FOR UPDATE` + Exponential Backoff) | `ResilienceIntegrationTest` + `PlatformEventOutboxService` |
| **5** | **Trùng lặp điểm số / cộng thưởng 2 lần** | Mạng chập chờn retry API hoặc Kafka giao trùng tin nhắn (At-Least-Once) | `Idempotency-Key` unique constraint cho REST + bảng `processed_events` PK cho Kafka Consumer | Replay 3 lần cùng 1 event → chỉ ghi nhận đúng 1 lần (`150` điểm, không phải `450`) |
| **6** | **Ghi đè dữ liệu bộ bài (Lost Update)** | Người chơi mở 2 tab cùng sửa 1 Deck | **Optimistic Locking (`@Version`)** trên entity `PlayerDeck` | Concurrent update test → 1 thành công, 1 trả `409 Conflict` |
| **7** | **Nghẽn cổ chai Database khi duyệt Catalog** | 100 VUs đọc DB trực tiếp đẩy p95 lên `301ms` (vượt SLA 200ms) | Redis Cache-Aside (`TTL 300s`) + `O(1)` versioned list invalidation | k6 Load Test: p95 giảm **63.3%** (`301ms → 110ms`), RPS tăng **1.93x** |
| **8** | **Hiệu ứng domino khi Redis hoặc DB tạm sập** | Lỗi phụ thuộc tầng cache/DB kéo sập toàn bộ API người dùng | Graceful Fallback (Catalog fallback DB, RateLimit fail-open) + Memory Fallback Buffer cho PvP | `redis-outage-test.ps1` + `PvpRecoveryAndOutboxTest` |
| **9** | **Split-Brain & Mất trạng thái khi scale WebSocket PvP** | 2 người chơi cùng phòng nối vào 2 server khác nhau hoặc rớt trận khi node restart | Nginx Consistent Hashing (`?room`) + Redis Lease (`SET NX EX`) + Deterministic Command-Log Replay | `PvpRecoveryAndOutboxTest` (`redisLeasePreventsSplitBrainBetweenTwoNodes`, `deterministicReplay...`) |
| **10** | **Trôi kiến trúc (Architecture Drift) & Lệch logic** | Dev gọi chéo repository giữa các module; PvE (GDScript) lệch luật với PvP (Java) | **ArchUnit** khóa ranh giới module + Shared `combat-test-vectors.json` chạy trên CI | `ModuleBoundaryArchTest` + `CombatVectorParityTest` trong GitHub Actions |

---

## 5. Bằng Chứng Thực Nghiệm Định Lượng (Quantitative Evidence)

Các số liệu dưới đây được đo trực tiếp bằng **Grafana k6** và **Chaos / Testcontainers Suite** (lưu tại [baseline-vs-optimized.md](engineering-evidence/performance/baseline-vs-optimized.md) và [failure-injection-report.md](engineering-evidence/reliability/failure-injection-report.md)):

### 5.1. Hiệu năng Load Test (k6 — 100 VUs Catalog Browse)

| Chỉ số đo đạc | Baseline (DB trực tiếp) | Optimized (Redis Cache-Aside) | Mức cải thiện |
| :--- | :---: | :---: | :---: |
| **Throughput (RPS)** | `579.47 req/s` | `1,120.79 req/s` | **+93.4% (1.93x)** |
| **Avg Latency** | `120.09 ms` | `37.64 ms` | **-68.7%** |
| **Median (p50) Latency** | `89.64 ms` | `23.16 ms` | **-74.2%** |
| **p95 Latency (SLA < 200ms)** | `301.41 ms` (FAIL) | `110.57 ms` (**PASS**) | **-63.3%** |
| **Error Rate** | `0.00%` | `0.00%` | Ổn định tuyệt đối |

### 5.2. Tải hỗn hợp có xác thực (k6 — 200 Peak VUs Mixed Traffic)
- Phân bổ tải: `65%` Catalog & Leaderboard, `20%` Authenticated Profile, `15%` Launch Ticket (có xác thực Keycloak OIDC JWT + ghi PostgreSQL).
- Kết quả: **`37,429` requests**, tốc độ **`431.58 req/s`**, tỷ lệ thành công **`99.99%`**, **`0.00%` HTTP 5xx**.

### 5.3. Kiểm thử chịu lỗi (Chaos / Failure Injection Matrix)
- **Tắt Redis giữa chừng (`docker stop arcadia-redis`):** Catalog trả `200 OK` từ DB, Launch API trả `201 Created`, Lettuce tự động kết nối lại ngay khi Redis bật lại.
- **Kafka ngắt kết nối:** Toàn bộ REST API lõi hoạt động bình thường `100%`; sự kiện trận đấu nằm an toàn trong Outbox và tự động đồng bộ khi Kafka lên lại.
- **Replay 3x cùng 1 sự kiện Kafka:** Điểm bảng xếp hạng và lịch sử trận chỉ tính đúng **1 lần**.
- **Poison Event:** Tự động retry 3 lần theo Exponential Backoff và đẩy sang `arcadia.game.events.v1.dlq`.
- **10 luồng tranh chấp 1 Launch Ticket:** Đúng `1 x 200 OK`, `9 x 409 Conflict`.

---

## 6. Điểm Mạnh Khi Đưa Vào CV Của Một Senior Software Engineer

### 6.1. Tại sao dự án này tạo khác biệt lớn so với pet project thông thường?
Hầu hết ứng viên chỉ làm ứng dụng CRUD đơn giản (Spring Boot + React + MySQL). Dự án **Arcadia Gaming Platform & Card War** thể hiện rõ tư duy của một **Senior Software Engineer** ở 7 trụ cột mà Hiring Manager và Principal Engineer tìm kiếm:

1. **Tư duy kiến trúc thực dụng (Pragmatic Architecture):** Biết chọn **Modular Monolith** cho Platform thay vì lạm dụng Microservices, nhưng tách **Independent Microservice** cho Game để mở rộng độc lập; dùng **ArchUnit** để biến luật kiến trúc thành bài test tự động thay vì chỉ viết trên giấy.
2. **Bảo mật cấp doanh nghiệp (Enterprise Security Engineering):** Hiểu sâu về OAuth2/OIDC PKCE, ranh giới bảo mật Cross-Origin (`iframe`/`postMessage`), cơ chế băm SHA-256 cho opaque token, Atomic SQL chống race condition và phân tách quyền bằng Game-Scoped JWT.
3. **Kỹ thuật hệ thống phân tán (Distributed Systems Mastery):** Làm chủ các pattern khó nhất trong phỏng vấn Senior: **Transactional Outbox**, **Idempotent Consumer**, **DLQ**, **Optimistic Locking**, **Consistent Hashing**, **Distributed Lease (chống Split-Brain)** và **Deterministic Command Replay**.
4. **Hiệu năng dựa trên số liệu (Data-Driven Performance Engineering):** Không nói suông "đã dùng Redis cho nhanh", mà có kịch bản **k6** đo **trước/sau** (Baseline vs Optimized), xác định nút thắt (HikariCP pool contention, CPU/DB write contention ở 200 VUs) và đề xuất hướng scale tiếp theo.
5. **Tư duy vận hành & Chịu lỗi (Production Readiness & Chaos Testing):** Tích hợp đủ **3 trụ cột Observability** (Metrics – Traces – Logs) với Correlation ID xuyên suốt, đồng thời tự viết bài test Failure Injection (tắt Redis, tắt Kafka, tắt DB) để chứng minh Graceful Degradation.
6. **Kỷ luật chất lượng & Làm việc nhóm quy mô lớn:** Thiết kế **Contract-First** (OpenAPI, `postMessage` spec, Mock Harness) cho phép nhiều team/track phát triển song song không chặn nhau; có **Testcontainers**, **WireMock**, **Checkstyle** và **GitHub Actions CI/CD**.
7. **Khả năng làm chủ Full-Stack & Đa miền (End-to-End Ownership):** Kết nối mượt mà từ React/TypeScript, Java 21 Spring Boot, PostgreSQL/Redis/Kafka, Nginx LB cho tới Game Engine Godot 4/WASM.

---

### 6.2. Mẫu viết vào CV (Sẵn sàng sử dụng)

#### Phiên bản Tiếng Anh (Khuyên dùng cho công ty Product / Global / BigTech)

> **Arcadia Gaming Platform & Card War** — *Lead / Solo Architect & Senior Backend Engineer*  
> *Tech Stack: Java 21, Spring Boot 3.5, PostgreSQL 16, Redis 7, Apache Kafka (KRaft), Keycloak (OIDC/PKCE), WebSocket, Nginx, React 19, TypeScript, Godot 4 (WASM), OpenTelemetry, Prometheus, Grafana (Tempo/Loki), Docker, k6, Testcontainers, ArchUnit.*
> - **Architected a multi-game browser gaming platform** combining a **Modular Monolith** (6 DDD bounded contexts enforced via **ArchUnit**) with an independently hosted **Card War** game microservice (REST + Authoritative WebSocket PvP), achieving strict database ownership and zero shared domain code via frozen OpenAPI/`postMessage` contracts.
> - **Engineered zero-token-leakage cross-origin game launch security** using Keycloak OIDC (Auth Code + PKCE), single-use **SHA-256 hashed launch tickets** (60s TTL), `postMessage` origin/source validation, atomic PostgreSQL `UPDATE ... RETURNING` redemption (verified under 10-thread concurrency tests), and **Game-Scoped JWTs**.
> - **Built fault-tolerant event-driven & real-time PvP systems:** implemented **Transactional Outbox** (`REQUIRES_NEW` + `FOR UPDATE` + exponential backoff) → Kafka → **Idempotent Consumers** (`processed_events` PK) + DLQ; scaled WebSocket PvP horizontally via **Nginx Consistent Hashing**, **Redis Distributed Ownership Leases** (preventing split-brain), and **Deterministic Command-Log Replay**.
> - **Optimized read-heavy Catalog APIs with Redis Cache-Aside** and $O(1)$ versioned invalidation, validated with **k6 load testing (100 VUs)**: boosted throughput by **1.93x** (`579.5 → 1,120.8 req/s`) and reduced p95 latency by **63.3%** (`301.4ms → 110.6ms`, meeting `<200ms` SLA) with `99.99%` success under 200-VU mixed authenticated load.
> - **Verified production resilience & full-stack observability:** integrated OpenTelemetry tracing, Prometheus custom metrics, and Loki structured logs; validated graceful degradation (Redis/Kafka/DB outage fallbacks) via automated **Testcontainers**, **WireMock**, and live chaos scripts in **GitHub Actions CI**.

#### Phiên bản Tiếng Việt (Dùng cho CV tiếng Việt)

> **Arcadia Gaming Platform & Card War** — *Kiến trúc sư hệ thống & Senior Backend Engineer*  
> *Công nghệ: Java 21, Spring Boot 3.5, PostgreSQL 16, Redis 7, Apache Kafka (KRaft), Keycloak (OIDC/PKCE), WebSocket, Nginx, React 19/TypeScript, Godot 4 (HTML5/WASM), OpenTelemetry, Prometheus, Grafana/Tempo/Loki, k6, Testcontainers, ArchUnit.*
> - **Thiết kế kiến trúc nền tảng game đa trò chơi** theo mô hình **Modular Monolith** (6 Bounded Contexts kiểm soát ranh giới tự động bằng **ArchUnit**) kết hợp **Game Microservice độc lập**, tách biệt hoàn toàn CSDL và giao tiếp qua Frozen Contracts (OpenAPI, `postMessage` v1.0).
> - **Xây dựng luồng khởi chạy game Cross-Origin bảo mật cao:** Tích hợp Keycloak OIDC + PKCE, vé khởi chạy dùng một lần băm **SHA-256** (TTL 60s), tiêu thụ bằng **Atomic SQL `UPDATE ... RETURNING`** (chống race condition với 10 luồng đồng thời) và cấp **Game-Scoped JWT**, không để lộ token nền tảng vào `iframe`.
> - **Triển khai hệ thống phân tán & Real-time PvP chịu lỗi:** Áp dụng **Transactional Outbox Pattern** → Apache Kafka → **Idempotent Consumer** + Retry/DLQ; mở rộng ngang WebSocket PvP bằng **Nginx Consistent Hashing**, **Redis Distributed Lease** (chống Split-Brain) và **Deterministic Replay** từ command log.
> - **Tối ưu hiệu năng có đo đạc định lượng (k6):** Áp dụng Redis Cache-Aside với cơ chế vô hiệu hóa cache $O(1)$ giúp tăng throughput **1.93 lần** (`579.5 → 1,120.8 req/s`) và giảm p95 latency **63.3%** (`301.4ms → 110.6ms`); hệ thống đạt độ ổn định **99.99%** ở tải hỗn hợp 200 VUs.
> - **Thiết lập Observability & Chaos Testing:** Tích hợp OpenTelemetry + Prometheus + Tempo + Loki (Correlation ID xuyên suốt) và kiểm thử chịu lỗi thực tế khi tắt Redis/Kafka/DB trên Testcontainers & GitHub Actions CI.

---

### 6.3. Chuẩn bị trả lời phỏng vấn Senior (Các câu hỏi sâu thường gặp)

> [!TIP]
> Khi đưa dự án này vào CV, interviewer gần như chắc chắn sẽ xoáy sâu vào 4 câu hỏi dưới đây. Bạn có thể tự tin trả lời dựa trên chính những gì đã làm:

1. **"Tại sao bạn chọn Modular Monolith cho Platform mà không tách hết thành Microservices ngay từ đầu?"**
   - *Trả lời:* Các domain `identity`, `player`, `catalog`, `gamelaunch`, `activity`, `leaderboard` có mức độ liên kết cao và chung chu kỳ phát hành. Dùng Modular Monolith giúp tránh network latency, distributed transaction và chi phí vận hành sớm, đồng thời vẫn đảm bảo khả năng tách thành microservice trong tương lai nhờ **ArchUnit** khóa chặt ranh giới module. Trong khi đó, từng tựa game (`Card War`) có vòng đời, công nghệ và tải đột biến khác hẳn nên được tách thành Microservice độc lập hoàn toàn.
2. **"Nếu 2 request cùng lúc gửi 1 Launch Ticket để đổi phiên thì sao? Dùng `SELECT` rồi mới `UPDATE` có được không?"**
   - *Trả lời:* `SELECT` rồi mới `UPDATE` sẽ dính **TOCTOU Race Condition** (cả 2 luồng đều thấy `ISSUED` rồi cùng cấp phiên). Trong dự án, tôi dùng câu lệnh SQL nguyên tử `UPDATE ... WHERE ticket_hash = ? AND status = 'ISSUED' AND expires_at > NOW() RETURNING *` để PostgreSQL khóa mức dòng (row-level lock), đảm bảo đúng 1 luồng thắng (`200 OK`) và 9 luồng còn lại nhận `409 Conflict` — đã chứng minh bằng bài test 10 thread chạy song song trên Testcontainers.
3. **"Tại sao phải dùng Transactional Outbox thay vì gửi thẳng Kafka sau khi lưu DB?"**
   - *Trả lời:* Nếu `db.save()` thành công nhưng `kafka.send()` lỗi (do mạng hoặc Kafka downtime), dữ liệu lịch sử và bảng xếp hạng sẽ bị lệch vĩnh viễn (Dual-Write Problem). Ghi vào bảng `platform_event_outbox` trong cùng DB transaction đảm bảo tính nguyên tử (Atomicity). Outbox Worker đọc với `FOR UPDATE` trong `REQUIRES_NEW` transaction độc lập cho từng record để một event lỗi không rollback các event khác, và phía Platform dùng `processed_events` PK đảm bảo **Idempotency**.
4. **"Trong k6 load test, khi Redis sập bạn phát hiện ra vấn đề gì về độ trễ?"**
   - *Trả lời:* (Đây là chi tiết *rất ăn điểm Senior* vì thể hiện bạn thực sự đo đạc và nhìn ra trade-off!) Trong bài test tắt Redis thực tế, vì `spring.data.redis.timeout` mặc định là `1500ms`, một request fallback phải chờ 2 lần timeout nối tiếp (read miss + write attempt) làm tail latency tăng lên ~`3.0s` trước khi trả dữ liệu từ DB. Từ thực nghiệm đó, tôi ghi nhận hướng tối ưu cho production là hạ timeout xuống `300ms` hoặc bọc thêm Circuit Breaker (Resilience4j) với thời gian cooldown ngắn để giữ fallback latency dưới `350ms`.
