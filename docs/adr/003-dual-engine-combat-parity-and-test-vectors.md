# ADR-003: Dual-Engine Combat Parity (GDScript PvE ↔ Java PvP)

- **Status:** Accepted
- **Scope:** `games/card-war/client/scripts/core/`, `games/card-war/backend/.../pvp/combat/`, `contracts/card-war/combat-test-vectors.json`

## Context
- Chế độ **PvE** cần phản hồi tức thì, chạy mượt trên Godot client (kể cả `LocalDevMode` offline).
- Chế độ **PvP** phải là **server-authoritative** trên Java Spring Boot để chống gian lận (client hack HP/ATK/deck) và đảm bảo đồng bộ giữa 2 người chơi.
- Viết lại logic bằng 2 ngôn ngữ (GDScript và Java) có rủi ro cao bị lệch rule (combat drift).

## Decision
1. Giữ kiến trúc **mirror 1-1** giữa `scripts/core/*.gd` và `pvp/combat/*.java` (cùng cấu trúc `CombatEngine`, `CreatureInstance`, `DeckManager`, `EffectResolver`, `LandState`, `ReactionSystem`, `SpellSpec`, `StatusRegistry`).
2. Mọi thay đổi luật chiến đấu được khóa bằng **Shared Combat Test Vectors** tại `contracts/card-war/combat-test-vectors.json`.
3. Cả 2 phía chạy cùng một file vector: `test_combat_vector_parity.gd` (Godot) và `CombatVectorParityTest.java` (Java).

## Consequences / Guardrails for Agents
- **Không bao giờ** chỉ sửa một bên khi thay đổi combat rule, status effect, spell spec, hoặc land mechanics.
- Luôn chạy cả 2 parity test suites sau khi chỉnh sửa combat.
