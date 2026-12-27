# GEMINI.md — Track A: Arcadia Web Platform (`webplatform/`)

> Scoped guide for AI agents working inside `webplatform/`. Always respect root [`GEMINI.md`](../GEMINI.md) and consult [`docs/CODE_GRAPH.md`](../docs/CODE_GRAPH.md).

## 1. Track Boundaries
- **DO NOT** edit files under `games/card-war/` when doing Track A work.
- Validate the iframe launch flow independently against `contracts/mocks/mock-game/` (`http://localhost:3099`).
- **Modular Monolith Boundaries (`com.arcadia.platform.modules.*`):**
  - 6 bounded contexts: `identity`, `player`, `catalog`, `gamelaunch`, `activity`, `leaderboard`.
  - Allowed cross-module calls go strictly through `application` service interfaces / DTOs (never cross-module repositories or domain entities).
  - Enforced automatically by `ModuleBoundaryArchTest.java`.

## 2. Database & Flyway (`platform_db`, port `5432`)
- Migrations live in `webplatform/backend/src/main/resources/db/migration/`.
- **Never** edit an already-applied migration (`V1`..`V3`); always create `V<next>__<description>.sql`.
- Launch tickets are stored as **SHA-256 hashes** (`Sha256Hasher`) and consumed via atomic `UPDATE ... RETURNING`.

## 3. Verification Playbook (Run before finishing)

```powershell
# 1. Start local Track A infra (PostgreSQL, Keycloak, Mock Game)
docker compose -f webplatform/docker-compose.yml up -d

# 2. Enforce Modular Monolith architecture boundaries (fast)
mvn -f webplatform/backend/pom.xml test -Dtest=ModuleBoundaryArchTest

# 3. Run unit & integration tests (Testcontainers + WireMock)
mvn -f webplatform/backend/pom.xml test

# 4. Frontend TypeScript typecheck & production build
npm --prefix webplatform/frontend run build
```
