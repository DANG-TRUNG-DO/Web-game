# ADR-001: Zero Code Sharing & Parallel Track Architecture

- **Status:** Accepted
- **Scope:** `webplatform/`, `games/card-war/`, `contracts/`

## Context
Arcadia là nền tảng đa game (multi-game platform), trong đó Card War chỉ là game đầu tiên. Nếu `webplatform/backend` và `games/card-war/backend` chia sẻ chung thư viện Java domain/entity hoặc truy cập chung database, mọi thay đổi schema ở game sẽ làm vỡ platform và ngược lại.

## Decision
1. **Database-per-Service:** `platform_db` (port `5432`) thuộc độc quyền Track A; `cardwar_db` (port `5433`) thuộc độc quyền Track B.
2. **Zero Shared Domain Code:** Không có module Maven dùng chung giữa hai backend.
3. **Contract-First Integration:** Toàn bộ giao tiếp đi qua `contracts/` (OpenAPI YAML, `postMessage` v1, Kafka events). Hai track phát triển & test độc lập nhờ `contracts/mocks/`.
4. **Modular Monolith in Track A:** `webplatform/backend` tách 6 bounded contexts được bảo vệ bởi `ModuleBoundaryArchTest.java`.

## Consequences / Guardrails for Agents
- Không tạo cross-DB query, không copy/share JPA `@Entity` giữa 2 backend.
- Không sửa `contracts/` mà chưa có xác nhận rõ từ user và cập nhật đồng bộ cả 2 track.
