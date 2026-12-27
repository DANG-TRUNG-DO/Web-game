# GEMINI.md — Arcadia Gaming Platform Workspace Guide

This repository is the **Arcadia Gaming Platform** monorepo: a Senior-grade multi-game browser gaming platform (`webplatform/`) and its first independent 2D Cartoon game, **Card War** (`games/card-war/`).

Before making architectural or implementation changes, read the relevant specification and navigation docs:
- **Code Graph (START HERE to locate files & dependencies):** `docs/CODE_GRAPH.md`
- **Domain Invariants (Combat rules, schemas, constraints):** `docs/DOMAIN_INVARIANTS.md`
- **Architecture Decisions (WHY key choices were made):** `docs/adr/`
- **Track-Scoped Guides:** `webplatform/GEMINI.md` (Track A), `games/card-war/GEMINI.md` (Track B)
- **Master Spec & Contracts:** `ARCADIA_REQUIREMENTS.md`
- **Track A (Web Platform):** `webplatform/REQUIREMENTS.md`, `webplatform/PLAN.md`
- **Track B (Card War):** `games/card-war/REQUIREMENTS.md`, `games/card-war/PLAN.md`
- **Frozen Contracts:** `contracts/openapi/platform-public.yaml`, `contracts/openapi/platform-internal.yaml`, `contracts/game-sdk/postmessage-v1.md`, `contracts/card-war/combat-test-vectors.json`

---

## 1. Repository Structure & Track Ownership

```text
.
├── contracts/          # FROZEN shared contracts (OpenAPI, AsyncAPI, postMessage v1, mocks)
├── webplatform/        # Track A: React+TS frontend, Java 21 Spring Boot backend, Keycloak
├── games/card-war/     # Track B: Godot 4.3+ client, Java 21 Spring Boot backend
├── infrastructure/     # Full integration Docker Compose & observability (Phase 2+)
└── docs/               # ADRs, architecture docs, engineering-evidence/
```

### Parallel Development Rules
- **Track A (`webplatform/`)** and **Track B (`games/card-war/`)** are developed **100% independently**.
- When working on **Track A**, do not modify `games/card-war/`. Validate the launch/iframe flow against `contracts/mocks/mock-game/` (`http://localhost:3099`).
- When working on **Track B**, do not modify `webplatform/`. Validate gameplay in Godot Editor (`LocalDevMode`) and HTML5 integration against `contracts/mocks/mock-platform/` (`http://localhost:3098` / `8098`).
- **Do not break frozen contracts** in `contracts/` without explicit user approval and updating both tracks.

---

## 2. Non-Negotiable Architecture & Security Rules

1. **Strict Ownership & Zero Code Sharing:**
   - Platform owns Identity, Player Profile, Game Catalog, Launch Tickets, Platform Activity, and Leaderboard (`platform_db`, port `5432`).
   - Card War owns Cards, Creatures, Decks, Battles, and Game Progression (`cardwar_db`, port `5433`).
   - **Never** share Java entity/domain classes or perform cross-database queries between `webplatform/backend` and `games/card-war/backend`.
2. **Modular Monolith Boundaries (`webplatform/backend`):**
   - Bounded contexts under `com.arcadia.platform.modules.*`: `identity`, `player`, `catalog`, `gamelaunch`, `activity`, `leaderboard`.
   - Enforce module isolation with **ArchUnit** tests (`domain` must not depend on `presentation`/`infrastructure`; no cross-module repository access).
3. **Authentication & Cross-Origin Game Launch Security:**
   - Platform uses **Keycloak (OIDC Authorization Code + PKCE)** + Spring Security OAuth2 Resource Server.
   - **Never** pass Platform OIDC Access Tokens or Refresh Tokens in URLs or into the game `iframe`.
   - Launch flow: `POST /api/v1/games/{slug}/launch` → single-use random ticket stored as **SHA-256 hash** (TTL 60s) → `postMessage` v1.0 (`GAME_READY` → `LAUNCH_TICKET`) with strict `event.origin` & `event.source` checks → B2B `POST /internal/v1/launch-tickets/redeem` (authenticated via `X-Service-Api-Key`, consumed via **atomic SQL `UPDATE ... RETURNING`**) → Game Backend issues **Game-Scoped JWT** (`aud: card-war`).
4. **Godot Web Export Constraint:**
   - Card War (`games/card-war/client`) uses **Godot 4.3+ GDScript** with **Single-Threaded Web Export** so it runs inside cross-origin `iframe`s without requiring `SharedArrayBuffer` / COOP-COEP headers.
   - Keep pure combat logic (`scripts/core/`) decoupled from UI scenes (`scenes/`).
5. **Data Consistency & Resilience:**
   - All schema changes must go through **Flyway** migrations (never `ddl-auto: update`).
   - Deck updates in Card War must use **Optimistic Locking (`@Version`)**.
   - Match completion (`POST /api/v1/matches/complete`) must enforce **Idempotency-Key** uniqueness in a DB transaction.
   - Asynchronous Platform↔Game events (Phase 3/4) must use **Transactional Outbox Pattern** + **Idempotent Consumers** + Retry/DLQ.

---

## 3. Local Port Map

| Service | Port | Owner |
| :--- | :--- | :--- |
| Platform Web (Vite) | `3000` | Track A |
| Platform Backend (Spring Boot) | `8080` | Track A |
| Keycloak | `8180` | Track A |
| Platform PostgreSQL | `5432` | Track A |
| Mock Game (Nginx) | `3099` | Track A (Dev) |
| Card War Web Export | `3001` | Track B |
| Card War Backend (Spring Boot) | `8081` | Track B |
| Card War PostgreSQL | `5433` | Track B |
| Mock Platform Host / API | `3098` / `8098` | Track B (Dev) |
| Redis / Kafka (Phase 3+) | `6379` / `9092` | Shared Infra |

---

## 4. Common Commands

```powershell
# Track A local infrastructure (PostgreSQL, Keycloak, Mock Game)
docker compose -f webplatform/docker-compose.yml up -d

# Track B local infrastructure (PostgreSQL, Mock Platform) — once Phase 0 Track B is created
docker compose -f games/card-war/docker-compose.yml up -d
```

---

## 5. Engineering & Testing Standards
- **Java 21 + Spring Boot 3.5.x:** Use RFC 7807 `ProblemDetail` for all error responses; never leak stack traces.
- **Tests Required for Core Features:**
  - Unit tests: JUnit 5 + Mockito.
  - Integration tests: **Testcontainers (PostgreSQL)** + WireMock (for B2B calls).
  - Concurrency/Security tests: atomic ticket redemption race test, replay attack test, Optimistic Locking conflict test, Idempotency duplicate-submit test.
  - Architecture tests: ArchUnit in `webplatform/backend`.
- **Phased Infrastructure:** Do not introduce Redis, Kafka, or OpenTelemetry/Grafana ahead of their designated phases in `PLAN.md`.

---

## 6. Agent Context Maintenance Policy (When to Update Docs)

Before finishing a task, evaluate whether any of the triggers below were touched. **Do NOT touch context docs** for routine bug fixes, UI/CSS/VFX tweaks, internal refactors within an existing package, or standard card/creature/map data additions (except running `sync-code-graph.ps1 -Update` if a Flyway migration was added).

| Change Trigger | Required Action |
| :--- | :--- |
| Added/deleted source files, Flyway migrations, or changed cross-module imports | Run `.\scripts\sync-code-graph.ps1 -Update`. |
| Added/removed a module, service, package, or Godot scene | Also update the Mermaid graph / routing table in `docs/CODE_GRAPH.md`. |
| Changed combat rules, status effects, `SpellSpec` schema, or security/concurrency invariants | Update `docs/DOMAIN_INVARIANTS.md`. |
| Made a major architectural decision or reversed an existing ADR | Add a new `docs/adr/00X-<slug>.md` and link it in `docs/adr/README.md` (never edit old ADRs). |
| Changed ports, tool paths, or build/test commands | Update the relevant `GEMINI.md` (`webplatform/GEMINI.md`, `games/card-war/GEMINI.md`, or root). |
