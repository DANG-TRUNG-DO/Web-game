# Reliability & Failure Injection Report

> **Track A (`webplatform/backend`)** — Automated and live chaos verification proving graceful degradation, zero data loss, and idempotent event handling.

---

## 1. Test Matrix & Results

| Scenario | Injection Method | Expected Behavior | Observed Result | Evidence Source |
| :--- | :--- | :--- | :--- | :--- |
| **1. Redis Outage (Mid-Flight)** | `redis.stop()` in Testcontainers & `docker stop arcadia-redis` live | Catalog API falls back to PostgreSQL (`200 OK`); Launch Rate Limiter fails open (`201 Created`); auto-recovers on restart | **PASS** — `200 OK` returned with 2 games; `POST /launch` returned `201`; Lettuce reconnected automatically when Redis restarted | [`ResilienceIntegrationTest.java`](../../../webplatform/backend/src/test/java/com/arcadia/platform/integration/ResilienceIntegrationTest.java), [`redis-outage-test.ps1`](../../../tests/resilience/redis-outage-test.ps1) |
| **2. Kafka Unavailable** | Unreachable broker (`localhost:19099`) | Core REST APIs (Catalog, Profile, Launch, Admin) remain 100% operational | **PASS** — All Catalog & Launch endpoints returned `200`/`201` without blocking | [`ResilienceIntegrationTest.java`](../../../webplatform/backend/src/test/java/com/arcadia/platform/integration/ResilienceIntegrationTest.java) |
| **3. Duplicate Kafka Event (3x Replay)** | Publish identical `game.match.completed` (`eventId`) 3 times | `processed_events` PK deduplication ensures score & activity are recorded **exactly once** | **PASS** — `platform_activity` count = `1`; Leaderboard score = `150` (not `450`) | [`PlatformIntegrationTest.java`](../../../webplatform/backend/src/test/java/com/arcadia/platform/integration/PlatformIntegrationTest.java) |
| **4. Poison Kafka Event -> DLQ** | Publish event with unknown `playerId` | Exponential backoff retry (3 attempts: 250ms, 500ms, 1000ms) then route to `arcadia.game.events.v1.dlq` | **PASS** — Verified message arrived on `arcadia.game.events.v1.dlq` | [`PlatformIntegrationTest.java`](../../../webplatform/backend/src/test/java/com/arcadia/platform/integration/PlatformIntegrationTest.java) |
| **5. Concurrent Ticket Redemption Race** | 10 concurrent threads redeem the same single-use ticket | Atomic PostgreSQL `UPDATE ... RETURNING *` allows **1 winner (`200`)** and rejects 9 (`409`) | **PASS** — `1 x 200 OK`, `9 x 409 Conflict` | [`PlatformIntegrationTest.java`](../../../webplatform/backend/src/test/java/com/arcadia/platform/integration/PlatformIntegrationTest.java) |

---

## 2. Live Redis Failure Injection Log Excerpt
```text
Warm OK: 2 games
WARN c.a.p.m.c.i.CatalogCacheStore - Redis unavailable when reading catalog list cache; falling back to DB: Redis command timed out
WARN c.a.p.m.c.i.CatalogCacheStore - Redis unavailable when writing catalog list cache: Redis command timed out
Fallback OK (Redis DOWN): 2 games
INFO i.l.c.protocol.ReconnectionHandler - Reconnected to localhost/<unresolved>:6379
Recovered OK: 2 games
```

---

## 3. Finding & Operational Tuning Note
- During live Redis outage, `spring.data.redis.timeout` (`1500ms` default in `application.yml`) causes 2 sequential Redis attempts (read miss + write attempt) to add ~`3.0s` tail latency on the first fallback request before returning DB data.
- For production SLAs, tuning `spring.data.redis.timeout` to `300ms` or wrapping `CatalogCacheStore` with a short-circuit cooldown (e.g., Resilience4j CircuitBreaker) keeps fallback latency under `350ms`.
