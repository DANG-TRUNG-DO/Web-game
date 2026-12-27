# Architecture Decision Records (ADRs)

> **Mục đích cho AI Agent:** Các file ADR dưới đây ghi lại **TẠI SAO** hệ thống được thiết kế theo cách hiện tại. **Không tự ý refactor ngược** các quyết định này nếu không có yêu cầu tường minh từ người dùng.

| ADR | Tiêu đề | Phạm vi |
| :--- | :--- | :--- |
| [ADR-001](001-zero-code-sharing-and-parallel-tracks.md) | Zero Code Sharing & Parallel Track Architecture | Toàn hệ thống |
| [ADR-002](002-cross-origin-launch-ticket-and-single-threaded-godot.md) | Cross-Origin Launch Ticket (SHA-256) & Single-Threaded Godot Web Export | Launch / Security / Godot |
| [ADR-003](003-dual-engine-combat-parity-and-test-vectors.md) | Dual-Engine Combat Parity (GDScript PvE ↔ Java PvP) qua Shared Test Vectors | Card War Combat |
| [ADR-004](004-transactional-outbox-and-redis-pvp-fencing.md) | Transactional Outbox (Kafka) & Redis State Store cho Realtime PvP | Eventing / PvP Scaling |
| [ADR-005](005-retire-virtual-shield-to-max-hp.md) | Loại bỏ Virtual Shield (Khiên ảo), chuẩn hóa sang Max HP / Heal (V15) | Card War Domain |
