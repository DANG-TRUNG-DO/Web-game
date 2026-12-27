# ADR-004: Transactional Outbox (Kafka) & Redis State Store cho PvP

- **Status:** Accepted
- **Scope:** `games/card-war/backend/.../events/`, `pvp/`, `webplatform/backend/.../activity/`, `leaderboard/`

## Context
1. Khi trận đấu kết thúc, Card War phải lưu `BattleHistory` + cập nhật `PlayerProgression` trong `cardwar_db` **và** phát sự kiện sang `webplatform` để cập nhật Activity & Leaderboard. Nếu gọi HTTP/Kafka trực tiếp ngoài DB transaction sẽ xảy ra mất sự kiện hoặc dữ liệu không nhất quán (dual-write problem).
2. Trong PvP real-time WebSocket, nếu mở rộng ngang nhiều instance Card War Backend, giữ trạng thái trận hoàn toàn trong RAM dễ gây split-brain hoặc mất trận khi instance restart.

## Decision
1. **Transactional Outbox + Idempotent Consumer:**
   - Card War ghi `PlatformEventOutbox` (và `PvpMatchOutbox`) trong **cùng DB transaction** với kết quả trận đấu, sau đó relay lên Kafka.
   - Web Platform (`GameEventKafkaConsumer` + `ActivityService`) khử trùng bằng bảng `processed_events` (`ProcessedEventRepository`), đảm bảo at-least-once delivery không cộng trùng điểm Leaderboard.
2. **Redis-Backed PvP Match Store:**
   - `PvpRedisMatchStore` lưu snapshot/state trận PvP và cơ chế bảo vệ chống ghi đè đồng thời giữa các node, cho phép phục hồi trận và scale ngang sau `nginx-pvp-lb.conf`.

## Consequences / Guardrails for Agents
- Không gửi sự kiện Kafka trực tiếp từ Controller/Service bỏ qua bảng Outbox.
- Không bỏ qua kiểm tra `ProcessedEvent` khi thêm Kafka consumer mới ở Platform.
