# GEMINI.md — Track B: Card War (`games/card-war/`)

> Scoped guide for AI agents working inside `games/card-war/`. Always respect root [`GEMINI.md`](../GEMINI.md), [`docs/CODE_GRAPH.md`](../docs/CODE_GRAPH.md), and [`docs/DOMAIN_INVARIANTS.md`](../docs/DOMAIN_INVARIANTS.md).

## 1. Track Boundaries & Critical Rules
- **DO NOT** edit files under `webplatform/` when doing Track B work.
- Validate HTML5 iframe integration against `contracts/mocks/mock-platform/` (`:3098` / `:8098`).
- **Dual-Engine Combat Parity (CRITICAL):**
  - PvE runs in Godot GDScript (`games/card-war/client/scripts/core/*.gd`).
  - PvP runs server-authoritatively in Java (`games/card-war/backend/src/main/java/com/arcadia/cardwar/pvp/combat/*.java`).
  - Any combat rule change **MUST** be applied to BOTH engines, covered in `contracts/card-war/combat-test-vectors.json`, and pass both parity test suites.
- **Godot Web Export:** Must remain **Single-Threaded** (`variant/thread_support=false`) with GL Compatibility renderer so cross-origin iframes work without `SharedArrayBuffer` / COOP-COEP.
- **Arena 3D Presentation Boundary:** 3D battle maps (`client/arena3d/`, `Arena3DView`) are strictly presentation-only. Never modify `scripts/core/`, backend combat/catalog schemas, or `contracts/` for 3D rendering. 2D maps remain independent, first-class, and must pass all existing tests unchanged.
- **Shield Retired (V15):** Virtual Shield (`Khiên ảo`) has been removed; use `max_hp_buff` / `heal` instead. Do not reintroduce `shield` fields in new cards or skills.

## 2. Database & Flyway (`cardwar_db`, port `5433`)
- Migrations live in `games/card-war/backend/src/main/resources/db/migration/` (latest: `V18`).
- **Never** modify applied migrations; always check the highest `V<N>` and create `V<N+1>__<description>.sql`.
- Deck updates use Optimistic Locking (`@Version`); match completion enforces `Idempotency-Key`; cross-service events use `PlatformEventOutbox`.

## 3. Verification Playbook (Run before finishing)

```powershell
# 1. Start local Track B infra (PostgreSQL, Mock Platform)
docker compose -f games/card-war/docker-compose.yml up -d

# 2. Java Backend Combat Parity & Unit Tests (fast)
mvn -f games/card-war/backend/pom.xml test -Dtest=CombatVectorParityTest,PvpCombatEngineTest

# 3. Full Java Backend Test Suite (includes PvP & Integration tests)
mvn -f games/card-war/backend/pom.xml test

# 4. Godot Headless Unit & Parity Tests
$godot = "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path games/card-war/client --script res://tests/run_tests.gd
& $godot --headless --path games/card-war/client --script res://tests/test_combat_vector_parity.gd

# 5. Export Single-Threaded Web Build (when web-export changes)
.\games\card-war\export-web.ps1
```
