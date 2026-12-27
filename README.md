# Arcadia Gaming Platform

**Arcadia Gaming Platform** là nền tảng web game đa trò chơi (**Multi-Game Browser Gaming Ecosystem**), cho phép người chơi sử dụng **một tài khoản duy nhất (Shared Identity)** để khám phá và chơi trực tiếp nhiều tựa game ngay trên trình duyệt, trong khi mỗi tựa game được phát triển, đóng gói, triển khai và mở rộng **độc lập (Independent Game Hosting)**.

**Card War** — tựa game chiến đấu thẻ bài 2D Cartoon (hỗ trợ cả PvE AI và Real-time PvP qua WebSocket) — là tựa game đầu tiên chạy trên nền tảng này.

---

## 1. Kiến trúc tổng thể (System Architecture)

Hệ thống được thiết kế theo mô hình **Modular Monolith (Platform) + Independent Microservice (Game)**, tách biệt hoàn toàn thành 2 luồng phát triển song song (**Track A: `webplatform/`** và **Track B: `games/card-war/`**) và chỉ giao tiếp qua các **Frozen Contracts** trong thư mục `contracts/`.

```text
                           BROWSER (User)
                                 │
              ┌──────────────────┴──────────────────┐
              ▼                                     ▼
     [ Platform Web ]                       [ Card War Web ]
  React 19 + TS + Vite                   Godot 4 HTML5 / WASM
 (http://localhost:5173)                (http://localhost:3001)
              │                           ▲ (iframe + postMessage v1.0)
              │ OIDC (PKCE)               │ Game-Scoped JWT + WebSocket PvP
              ▼                           ▼
         [ Keycloak 26 ]           [ Card War Backend ]
    (http://localhost:8180)       Java 21 + Spring Boot 3.5
              │                   (http://localhost:8081)
              ▼                           │
      [ Platform API ] ◄──────────────────┤ B2B: POST /internal/v1/launch-tickets/redeem
  Java 21 + Spring Boot 3.5               │ (X-Service-Api-Key + Atomic SQL UPDATE)
    (http://localhost:8080)               │
              │                           ├────────────────────┐
    ┌─────────┼─────────┐                 ▼                    ▼
    ▼         ▼         ▼          [ Card War DB ]      [ Card War Redis ]
[Platform DB][Redis 7][Kafka 3.9]  PostgreSQL 16         Redis 7 (PvP Sync)
PostgreSQL 16    ▲      ▲         (host:5433)            (host:6380)
 (host:5434)     │      │
                 │      └── Transactional Outbox Pattern + Idempotent Consumers + DLQ
                 └───────── Observability: OpenTelemetry → Tempo, Prometheus, Loki, Grafana
```

### Đặc điểm kiến trúc & bảo mật cốt lõi
- **Zero Code Sharing & Strict DB Ownership:** Platform (`platform_db`) và Card War (`cardwar_db`) sở hữu cơ sở dữ liệu PostgreSQL riêng biệt, tuyệt đối không dùng chung entity/domain class hay truy vấn chéo DB.
- **Modular Monolith với ArchUnit:** `webplatform/backend` chia theo DDD Bounded Contexts (`identity`, `player`, `catalog`, `gamelaunch`, `activity`, `leaderboard`) và kiểm soát ranh giới tự động bằng **ArchUnit**.
- **Secure Cross-Origin Game Launch:**
  - Không bao giờ truyền Platform OIDC Access/Refresh Token qua URL hoặc vào `iframe` game.
  - Platform cấp **Single-use Launch Ticket** (lưu dưới dạng **SHA-256 hash**, TTL 60 giây), truyền qua `postMessage` v1.0 (kiểm tra chặt `event.origin` & `event.source`).
  - Game Backend đổi ticket qua B2B API (`X-Service-Api-Key`) bằng câu lệnh SQL **atomic `UPDATE ... RETURNING`**, sau đó cấp **Game-Scoped JWT** (`aud: card-war`).
- **Data Consistency & Resilience:** Flyway migrations, Optimistic Locking (`@Version`) cho quản lý Deck, `Idempotency-Key` cho kết quả trận đấu, **Transactional Outbox Pattern** + **Idempotent Consumers** + **Retry/DLQ** trên Apache Kafka, và Redis Cache-Aside với graceful fallback.

---

## 2. Công nghệ sử dụng (Full Technology Stack)

### 2.1. Platform Frontend (`webplatform/frontend`)
| Công nghệ | Phiên bản | Vai trò |
| :--- | :--- | :--- |
| **React** & **React DOM** | `19.0.0` | Xây dựng giao diện SPA hiện đại |
| **TypeScript** | `~5.7.2` | Kiểm tra kiểu tĩnh (Static Typing) |
| **Vite** (`@vitejs/plugin-react`) | `6.1.0` | Build tool & Dev Server (HMR) |
| **React Router DOM** | `7.1.5` | Định tuyến phía client (Client-side Routing) |
| **TanStack React Query** | `5.66.0` | Quản lý server state, caching và đồng bộ dữ liệu API |
| **oidc-client-ts** | `3.1.0` | Luồng xác thực OIDC Authorization Code + PKCE với Keycloak |
| **Nginx** | `1.27-alpine` | Phục vụ static production build (SPA fallback) trong Docker |

### 2.2. Platform Backend (`webplatform/backend`)
| Công nghệ | Phiên bản | Vai trò |
| :--- | :--- | :--- |
| **Java (Eclipse Temurin)** | `21 LTS` | Ngôn ngữ lập trình & Runtime |
| **Spring Boot** | `3.5.0` | Core application framework (Modular Monolith) |
| **Spring Web & Validation** | `3.5.0` | RESTful APIs, RFC 7807 `ProblemDetail`, Bean Validation |
| **Spring Security & OAuth2 Resource Server** | `3.5.0` | Xác thực JWT từ Keycloak (JWKS), RBAC (`PLAYER`, `ADMIN`) |
| **Spring Data JPA (Hibernate)** | `3.5.0` | ORM & quản lý giao dịch CSDL (HikariCP connection pool) |
| **Flyway** (`flyway-core`, `flyway-database-postgresql`) | Bundled SB 3.5 | Quản lý phiên bản schema PostgreSQL (schema-first) |
| **Spring Data Redis** | `3.5.0` | Catalog Cache-Aside, Rate Limiting, Leaderboard Sorted Sets |
| **Spring Kafka** | `3.5.0` | Tiêu thụ sự kiện game bất đồng bộ, Retry & Dead Letter Queue (DLQ) |
| **Spring Boot Actuator** | `3.5.0` | Health checks (`/actuator/health`), Readiness/Liveness probes |
| **Micrometer & OpenTelemetry (OTLP)** | Bundled SB 3.5 | Xuất metrics Prometheus & Distributed Tracing (`micrometer-tracing-bridge-otel`, `opentelemetry-exporter-otlp`) |
| **Logstash Structured Console Logging** | Bundled SB 3.5 | Ghi log JSON có cấu trúc phục vụ thu thập qua Promtail/Loki |
| **Apache Maven** | `3.9.9` | Quản lý phụ thuộc & đóng gói build |

### 2.3. Game Client — Card War (`games/card-war/client`)
| Công nghệ | Phiên bản | Vai trò |
| :--- | :--- | :--- |
| **Godot Engine** | `4.3+` (project target `4.8`) | Game Engine 2D Cartoon cho Card War |
| **GDScript** | Godot 4 | Logic chiến đấu thuần (`scripts/core/`), quản lý UI & scene |
| **GL Compatibility Renderer** | OpenGL ES 3 / WebGL 2 | Render đa nền tảng tương thích tốt trên trình duyệt |
| **Single-Threaded HTML5 / WebAssembly Export** | WASM + JS | Xuất chạy trực tiếp trong cross-origin `iframe` mà không cần `SharedArrayBuffer` / COOP-COEP |
| **Godot `JavaScriptBridge`** | Built-in | Bắt tay `postMessage` v1.0 giữa Godot WASM và Platform Web Host |
| **Nginx** | `1.27-alpine` | Phục vụ gói Web Export (`.wasm`, `.pck`, `.js`, `.html`) |

### 2.4. Game Backend — Card War (`games/card-war/backend`)
| Công nghệ | Phiên bản | Vai trò |
| :--- | :--- | :--- |
| **Java (Eclipse Temurin)** | `21 LTS` | Ngôn ngữ lập trình & Runtime |
| **Spring Boot** | `3.5.0` | Dịch vụ backend độc lập cho Card War |
| **Spring WebSocket** | `3.5.0` | Real-time PvP multiplayer combat (`/ws/pvp`) |
| **Spring Security** | `3.5.0` | Phát hành & xác thực **Game-Scoped JWT** (`aud: card-war`), B2B Service API Key |
| **Spring Data JPA & Flyway** | `3.5.0` | Lưu trữ Cards, Creatures, Decks (`@Version`), Matches (`Idempotency-Key`), Outbox Events |
| **Spring Data Redis** | `3.5.0` | Đồng bộ trạng thái phòng chơi PvP đa node (Horizontal Scaling) |
| **Spring Kafka** | `3.5.0` | Xuất bản sự kiện `game.match.completed` từ Transactional Outbox |
| **Spring Boot Actuator & Micrometer Prometheus** | `3.5.0` | Health checks & metrics giám sát |
| **Nginx Load Balancer** (`nginx-pvp-lb.conf`) | `1.27` | Cân bằng tải HTTP & Consistent Hashing (`hash $arg_room consistent`) cho WebSocket PvP |

### 2.5. Identity, Databases, Cache & Messaging
| Công nghệ | Phiên bản / Docker Image | Vai trò |
| :--- | :--- | :--- |
| **Keycloak** | `quay.io/keycloak/keycloak:26.0` | Identity Provider (OIDC, OAuth2, PKCE, Realm import tự động `realm-export.json`) |
| **PostgreSQL** | `postgres:16-alpine` | 2 database độc lập: `platform_db` và `cardwar_db` |
| **Redis** | `redis:7-alpine` | Cache-Aside, Rate Limiting, Leaderboard Sorted Sets (Platform) & PvP state sync (Card War) |
| **Apache Kafka (KRaft Mode)** | `apache/kafka:3.9.0` | Event streaming không cần ZooKeeper (`arcadia.game.events.v1`) |

### 2.6. Observability & Monitoring (`infrastructure/observability/`)
| Công nghệ | Phiên bản / Docker Image | Vai trò |
| :--- | :--- | :--- |
| **Prometheus** | `prom/prometheus:v3.1.0` | Thu thập và lưu trữ time-series metrics |
| **Grafana Tempo** | `grafana/tempo:2.6.1` | Distributed Tracing backend (nhận OTLP gRPC `4317` / HTTP `4318`) |
| **Grafana Loki** | `grafana/loki:3.3.2` | Tổng hợp và truy vấn log tập trung |
| **Promtail** | `grafana/promtail:3.3.2` | Thu thập container logs từ Docker daemon đẩy về Loki |
| **Grafana** | `grafana/grafana:11.4.0` | Dashboard trực quan hóa Metrics, Traces và Logs (pre-provisioned) |

### 2.7. Testing, Code Quality & Performance Engineering
| Công nghệ | Phiên bản | Vai trò |
| :--- | :--- | :--- |
| **JUnit 5 & Mockito** | Bundled SB 3.5 | Unit testing cho business logic & combat engine |
| **Spring Security Test & Spring Kafka Test** | Bundled SB 3.5 | Kiểm thử phân quyền, JWT & Embedded Kafka |
| **Testcontainers** (`postgresql`, `kafka`, `junit-jupiter`) | Bundled SB 3.5 | Integration test với PostgreSQL & Kafka container thật |
| **ArchUnit** (`archunit-junit5`) | `1.3.0` | Kiểm thử tự động ranh giới kiến trúc Modular Monolith |
| **WireMock** (`wiremock-standalone`) | `3.12.1` | Giả lập B2B HTTP calls (Card War Backend ↔ Platform Internal API) |
| **Maven Checkstyle Plugin** | `3.6.0` | Kiểm soát chuẩn định dạng & chất lượng mã nguồn Java |
| **Grafana k6** (`grafana/k6`) | Latest | Load testing HTTP (Catalog Browse, Mixed Traffic) và WebSocket PvP (`pvp-ws-loadtest.js`) |
| **PowerShell Chaos/Resilience Scripts** | `pwsh` | Kiểm thử chịu lỗi (ví dụ: `redis-outage-test.ps1`) |

### 2.8. Contracts, Mocks, Containerization & CI/CD
| Công nghệ | Phiên bản | Vai trò |
| :--- | :--- | :--- |
| **OpenAPI 3.x** | YAML | Đặc tả REST contracts (`platform-public.yaml`, `platform-internal.yaml`, `card-war-api.yaml`) |
| **Node.js** | `22-alpine` | Build Frontend & chạy Mock Platform Redeem API (`contracts/mocks/mock-platform/api/server.mjs`) |
| **Docker & Docker Compose** | Multi-stage builds | Đóng gói và vận hành toàn bộ hạ tầng local & tích hợp |
| **GitHub Actions** | Workflows CI/CD | CI riêng cho từng Track (`webplatform-ci.yml`, `card-war-ci.yml`) & Self-Hosted Windows Local CD (`local-cd.yml`) |
| **PowerShell & Windows Batch** | `pwsh` / `.bat` | Tự động hóa khởi chạy (`start-all.bat`, `stop-all.bat`), export Godot Web (`export-web.ps1`), deploy local (`scripts/deploy-local.ps1`) |

---

## 3. Cấu trúc thư mục (Monorepo Layout)

```text
.
├── ARCADIA_REQUIREMENTS.md          # Đặc tả tổng thể toàn hệ thống
├── GEMINI.md                        # Hướng dẫn quy tắc kiến trúc & workspace
├── start-all.bat / stop-all.bat     # Script khởi chạy / dừng nhanh toàn bộ trên Windows
├── contracts/                       # Frozen Contracts giữa Track A và Track B
│   ├── openapi/                     # platform-public.yaml, platform-internal.yaml, card-war-api.yaml
│   ├── game-sdk/                    # postmessage-v1.md
│   ├── card-war/                    # combat-test-vectors.json (đối chiếu parity GDScript ↔ Java)
│   └── mocks/                       # mock-game (Track A dev) & mock-platform (Track B dev)
├── webplatform/                     # [Track A] Web Platform
│   ├── frontend/                    # React 19 + TypeScript + Vite
│   ├── backend/                     # Java 21 + Spring Boot 3.5 Modular Monolith
│   ├── keycloak/                    # realm-export.json (OIDC pre-config)
│   └── docker-compose.yml           # Hạ tầng độc lập cho Track A
├── games/card-war/                  # [Track B] Card War Game
│   ├── client/                      # Godot 4 project (GDScript)
│   ├── web-export/                  # Gói HTML5/WASM đã export
│   ├── backend/                     # Java 21 + Spring Boot 3.5 + WebSocket PvP
│   ├── loadtest/                    # k6 PvP WebSocket load test
│   ├── nginx-pvp-lb.conf            # Cấu hình Nginx LB cho WebSocket PvP
│   └── docker-compose.yml           # Hạ tầng độc lập cho Track B
├── infrastructure/
│   ├── docker-compose.full.yml      # Tích hợp đầy đủ Track A + Track B + Kafka/Redis
│   └── observability/               # Prometheus, Tempo, Loki, Promtail, Grafana
├── tests/
│   ├── performance/                 # k6 scripts (catalog-browse.js, mixed-traffic.js)
│   └── resilience/                  # Failure injection (redis-outage-test.ps1)
├── docs/engineering-evidence/       # Báo cáo k6, failure injection, sample traces
├── scripts/deploy-local.ps1         # Script CD local (export Godot + rebuild stack)
└── .github/workflows/               # CI/CD pipelines (Track A, Track B, Local CD)
```

---

## 4. Quy hoạch Port Local

| Dịch vụ | Port Host | Thành phần / Track |
| :--- | :--- | :--- |
| **Platform Web (Vite Dev / Nginx)** | `5173` | Track A |
| **Platform Backend (Spring Boot)** | `8080` | Track A |
| **Keycloak (OIDC & Admin Console)** | `8180` | Track A |
| **Platform PostgreSQL (`platform_db`)** | `5434` *(container `5432`)* | Track A |
| **Platform Redis** | `6379` | Track A / Shared |
| **Apache Kafka (KRaft)** | `9092` | Shared Event Bus |
| **Mock Game Static Server** | `3099` | Track A (Dev) |
| **Card War Web Export (Nginx)** | `3001` | Track B |
| **Card War Backend (Spring Boot + WS)** | `8081` | Track B |
| **Card War PostgreSQL (`cardwar_db`)** | `5433` *(container `5432`)* | Track B |
| **Card War Redis (PvP Sync)** | `6380` *(container `6379`)* | Track B |
| **Mock Platform Host / Redeem API** | `3098` / `8098` | Track B (Dev) |
| **Grafana Dashboard** | `3005` | Observability |
| **Prometheus** | `9090` | Observability |
| **Grafana Tempo (HTTP / OTLP gRPC / HTTP)** | `3200` / `4317` / `4318` | Observability |
| **Grafana Loki** | `3100` | Observability |

---

## 5. Hướng dẫn cài đặt & chạy dự án (Quick Start)

### Yêu cầu môi trường
- **Docker Desktop** (hỗ trợ Docker Compose v2)
- **JDK 21** (Eclipse Temurin) & **Maven 3.9+** (nếu chạy backend trực tiếp ngoài Docker)
- **Node.js 22+** & **npm** (nếu chạy frontend trực tiếp)
- **Godot 4.3+** (nếu chỉnh sửa hoặc export lại client Card War)
- **Grafana k6** *(tùy chọn, dùng để chạy load test)*

### Cách 1: Khởi chạy nhanh trên Windows (Dev Mode)
Chạy script có sẵn tại thư mục gốc để bật Docker containers và mở 3 tab Windows Terminal (Platform Backend, Platform Frontend, Card War Backend):
```powershell
.\start-all.bat
```
Dừng toàn bộ dịch vụ:
```powershell
.\stop-all.bat
```

### Cách 2: Chạy Full Stack bằng Docker Compose
```powershell
# Chạy Track A + Redis + Kafka + Mock Game
docker compose -f infrastructure/docker-compose.full.yml up -d --build

# Chạy đầy đủ cả Track A và Track B (Card War)
docker compose -f infrastructure/docker-compose.full.yml --profile cardwar up -d --build
```

### Cách 3: Chạy độc lập từng Track
- **Track A (Web Platform):**
  ```powershell
  docker compose -f webplatform/docker-compose.yml up -d
  ```
- **Track B (Card War):**
  ```powershell
  docker compose -f games/card-war/docker-compose.yml up -d
  ```

### Khởi chạy Observability Stack (Prometheus, Tempo, Loki, Grafana)
```powershell
docker compose -f infrastructure/observability/docker-compose.observability.yml up -d
```
Truy cập Grafana tại `http://localhost:3005` (tài khoản mặc định: `admin` / `admin`).

---

## 6. Kiểm thử & Đánh giá hiệu năng

### Chạy Test Suite (Unit, ArchUnit, Checkstyle, Testcontainers)
```powershell
# Track A — Platform Backend (Checkstyle + Unit + ArchUnit + Testcontainers + Kafka)
mvn -f webplatform/backend/pom.xml checkstyle:check test

# Track A — Platform Frontend (TypeScript check + Production Build)
npm --prefix webplatform/frontend run build

# Track B — Card War Backend (Unit + Combat Parity + WireMock + Testcontainers)
mvn -f games/card-war/backend/pom.xml test
```

### Load Testing & Failure Injection
- **Catalog Browse & Mixed Traffic (k6):** `tests/performance/catalog-browse.js`, `tests/performance/mixed-traffic.js`
  - Kết quả thực nghiệm (100 VUs): Redis Cache-Aside giúp tăng throughput từ `579.5 req/s` lên `1,120.8 req/s` (**1.93x**) và giảm p95 latency từ `301.41 ms` xuống `110.57 ms` (**-63.3%**).
- **Card War PvP WebSocket Load Test (k6):**
  ```powershell
  k6 run games/card-war/loadtest/pvp-ws-loadtest.js
  ```
- **Resilience / Failure Injection:** `tests/resilience/redis-outage-test.ps1`

Xem chi tiết số liệu tại:
- [docs/engineering-evidence/performance/baseline-vs-optimized.md](docs/engineering-evidence/performance/baseline-vs-optimized.md)
- [docs/engineering-evidence/reliability/failure-injection-report.md](docs/engineering-evidence/reliability/failure-injection-report.md)

---

## 7. Tài liệu tham khảo trong dự án
- **Đặc tả tổng thể:** [ARCADIA_REQUIREMENTS.md](ARCADIA_REQUIREMENTS.md)
- **Track A (Web Platform):** [webplatform/REQUIREMENTS.md](webplatform/REQUIREMENTS.md) | [webplatform/PLAN.md](webplatform/PLAN.md)
- **Track B (Card War):** [games/card-war/REQUIREMENTS.md](games/card-war/REQUIREMENTS.md) | [games/card-war/PLAN.md](games/card-war/PLAN.md)
- **Frozen Contracts:** [contracts/game-sdk/postmessage-v1.md](contracts/game-sdk/postmessage-v1.md) | [contracts/openapi/](contracts/openapi/)
