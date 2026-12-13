# Performance Engineering Report: Baseline vs. Redis Cache-Aside

> **Track A (`webplatform/backend`)** — Quantitative load-test evidence executed with **Grafana k6** (`grafana/k6:latest`) against Spring Boot 3.5.0 (Java 21), PostgreSQL 16, Redis 7, Kafka 3.9, and Keycloak 26 on local Windows Docker Desktop.

---

## 1. Test Environment & Scripts
- **Target:** `arcadia-platform-backend` (`platform-backend-0.1.0-SNAPSHOT.jar`, HikariCP max pool `20`, Tomcat default threads).
- **Load Generator:** `grafana/k6:latest` via Docker (`--add-host=host.docker.internal:host-gateway`).
- **Scripts:**
  - Scenario 1 (Catalog Browse): [`tests/performance/catalog-browse.js`](../../../tests/performance/catalog-browse.js) — `100` constant VUs for `20s` hitting `GET /api/v1/games` (with `genre` and `q` filters) and `GET /api/v1/games/{slug}`.
  - Scenario 2 (Mixed Traffic): [`tests/performance/mixed-traffic.js`](../../../tests/performance/mixed-traffic.js) — ramp to `200` peak VUs (`65%` Catalog + Leaderboard, `20%` Authenticated Profile `GET /api/v1/players/me`, `15%` Game Launch `POST /api/v1/games/mock-game/launch` with Keycloak OIDC JWT).

---

## 2. Scenario 1 Results: 100 VUs Catalog Browse (Before vs. After Redis Cache-Aside)

| Metric | Baseline (No Redis Cache) | Optimized (Redis Cache-Aside) | Improvement |
| :--- | :---: | :---: | :---: |
| **Total Requests (20s)** | `11,666` | `22,636` | **+94.0%** |
| **Throughput (RPS)** | `579.47 req/s` | `1,120.79 req/s` | **1.93x** |
| **Avg Latency** | `120.09 ms` | `37.64 ms` | **-68.7%** |
| **Median (p50) Latency** | `89.64 ms` | `23.16 ms` | **-74.2%** |
| **p90 Latency** | `241.35 ms` | `75.92 ms` | **-68.5%** |
| **p95 Latency (SLA < 200ms)** | `301.41 ms` (FAIL) | `110.57 ms` (**PASS**) | **-63.3%** |
| **List Endpoint p95** | `309.39 ms` | `123.41 ms` | **-60.1%** |
| **Slug Endpoint p95** | `294.06 ms` | `97.60 ms` | **-66.8%** |
| **Error Rate** | `0.00%` (`0 / 11,666`) | `0.00%` (`0 / 22,636`) | — |

### Visual Comparison (Throughput & p95 Latency)
```text
Throughput (req/s) — Higher is better
Baseline  (DB only) : ███████████████████████████ 579.5 req/s
Optimized (Redis)   : ████████████████████████████████████████████████████ 1,120.8 req/s (+93.4%)

p95 Latency (ms) — Lower is better (Target SLA: 200ms)
Baseline  (DB only) : ██████████████████████████████ 301.41 ms [EXCEEDS 200ms SLA]
Optimized (Redis)   : ███████████ 110.57 ms [PASSES 200ms SLA]
```

### Engineering Analysis
1. **Why Baseline hit 301ms p95:** Every `GET /api/v1/games` and `GET /api/v1/games/{slug}` acquired a JDBC connection from the 20-connection HikariCP pool and executed PostgreSQL `LOWER(...) LIKE ...` / slug queries under 100-VU concurrency.
2. **Why Redis Cache-Aside cut p95 by 63.3%:** `CatalogCacheStore` serves serialized JSON directly from Redis (`TTL=300s`) with `O(1)` versioned list invalidation (`arcadia:catalog:list-ver`) on Admin mutations, eliminating PostgreSQL round-trips on read-heavy catalog browsing.

---

## 3. Scenario 2 Results: 200 VUs Mixed Authenticated Traffic

| Metric | Observed Value | Notes |
| :--- | :---: | :--- |
| **Peak VUs** | `200` | Ramp 20s → Hold 20s → Ramp down 20s |
| **Total Requests** | `37,429` (`431.58 req/s`) | Across Catalog, Leaderboard, Profile, Launch |
| **Check Success Rate** | `99.99%` (`37,427 / 37,429`) | `0.00%` HTTP 5xx; 2 tail dial timeouts during teardown |
| **Catalog Endpoint (`avg` / `p95`)** | `112.40 ms` / `338.16 ms` | Contended with single-node CPU + DB writes |
| **Launch Endpoint (`avg` / `p95`)** | `165.21 ms` / `416.69 ms` | Includes JWT validation + PostgreSQL `INSERT` |

### Observations & Next Bottlenecks Identified
- Under 200 concurrent VUs sharing a single local Windows host with PostgreSQL, Redis, Kafka, and Keycloak, **CPU & DB write contention** on `POST /api/v1/games/{slug}/launch` (generating `SecureRandom` + SHA-256 + `game_launch_tickets` row insert) pushed `p95` above the 200ms/300ms targets despite `99.99%` reliability.
- **Recommended production scaling:** Isolate DB/Redis on dedicated nodes, increase HikariCP pool / horizontal backend replicas behind a load balancer, and keep `spring.data.redis.timeout` tight (`300ms`–`500ms`) for faster circuit-breaking.
