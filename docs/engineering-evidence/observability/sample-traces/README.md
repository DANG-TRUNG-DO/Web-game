# Observability Evidence & Sample Traces

> **Track A (`webplatform`)** — Prometheus metrics, OpenTelemetry distributed tracing (Tempo), and structured correlation logs (Loki + Promtail).

---

## 1. Stack Components
- **Compose Manifest:** [`infrastructure/observability/docker-compose.observability.yml`](../../../infrastructure/observability/docker-compose.observability.yml)
- **Grafana Dashboard:** [`arcadia-platform-overview.json`](../../../infrastructure/observability/grafana/dashboards/arcadia-platform-overview.json) (`http://localhost:3005`)
  - Panels: HTTP RPS, HTTP Latency `p50`/`p95`/`p99`, HTTP `5xx` Error Rate, HikariCP Pool (`active`, `idle`, `pending`), Redis Catalog Cache Hit Ratio (`arcadia_cache_catalog_requests_total`), Kafka Consumer Lag & Event Outcomes (`arcadia_kafka_events_processed_total`).

---

## 2. Observed Log Correlation & Trace Propagation
Every HTTP request passes through [`CorrelationIdFilter.java`](../../../webplatform/backend/src/main/java/com/arcadia/platform/shared/observability/CorrelationIdFilter.java), which:
1. Propagates or generates `X-Correlation-Id` and returns both `X-Correlation-Id` and `X-Trace-Id` response headers.
2. Tags the active OpenTelemetry Span with `correlationId`.
3. Emits logs with `[correlationId] [trace=traceId span=spanId]`, enabling Grafana Tempo → Loki trace-to-logs jump:

```text
2026-12-13T13:19:45.066+07:00 WARN  [86efb21e-5b84-440b-9ad7-206bdd84edd3] [trace=546b9dff6c95ba45659664ac708b87d0 span=fdfdad6aafd702d0] [http-nio-18080-exec-108] c.a.p.m.c.i.CatalogCacheStore - Redis unavailable when reading catalog list cache; falling back to DB: Redis command timed out
```

---

## 3. Verified Prometheus Metric Families (`/actuator/prometheus`)
Confirmed scraped in `PlatformIntegrationTest`:
- `http_server_requests_seconds_bucket` / `_count` / `_sum`
- `hikaricp_connections_active`, `hikaricp_connections_idle`, `hikaricp_connections_pending`
- `arcadia_cache_catalog_requests_total{operation="list|slug",result="hit|miss|fallback"}`
- `arcadia_launch_tickets_issued_total{game="..."}`
- `arcadia_launch_tickets_redeemed_total{game="...",result="success|failure"}`
- `arcadia_launch_ratelimit_checks_total{result="allowed|throttled|fallback"}`
- `arcadia_kafka_events_processed_total{eventType="game.match.completed",result="processed|duplicate|rejected"}`
