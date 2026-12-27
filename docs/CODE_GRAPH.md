# Arcadia Gaming Platform & Card War — Agent Code Graph

> **Mục đích:** Bản đồ mã nguồn (Code Graph) tối ưu cho AI Agent đọc nhanh để định vị file, hiểu ranh giới module, luồng dữ liệu liên dịch vụ và các cặp code đồng bộ (parity) trước khi sửa code.
> **Cập nhật theo hiện trạng repo:** `webplatform/`, `games/card-war/`, `contracts/`, `infrastructure/`.

---

## 1. Task-to-Code Routing Table (Tra cứu nhanh cho Agent)

| Khi cần làm việc với... | Đọc / Sửa các file chính | Test kiểm chứng bắt buộc |
| :--- | :--- | :--- |
| **Launch game / iframe / Ticket** | `webplatform/backend/.../gamelaunch/*`, `webplatform/frontend/src/pages/PlayGamePage.tsx`, `games/card-war/backend/.../session/*`, `games/card-war/client/scripts/platform/web_bridge_auth.gd` | `GameLaunchServiceTest.java`, `PlatformIntegrationTest.java` |
| **Auth / Keycloak / Security** | `webplatform/backend/.../shared/security/*`, `webplatform/frontend/src/auth/*`, `games/card-war/backend/.../security/*`, `games/card-war/backend/.../config/SecurityConfig.java` | `PlatformIntegrationTest.java`, `CardWarIntegrationTest.java` |
| **Catalog / Admin Game (Platform)** | `webplatform/backend/.../modules/catalog/*`, `webplatform/frontend/src/pages/AdminGamesPage.tsx` | `ModuleBoundaryArchTest.java`, `PlatformIntegrationTest.java` |
| **Activity / Leaderboard / Kafka** | `games/card-war/backend/.../events/PlatformEventOutboxService.java`, `webplatform/backend/.../modules/activity/*`, `webplatform/backend/.../modules/leaderboard/*` | `ResilienceIntegrationTest.java`, `PlatformIntegrationTest.java` |
| **Card War Combat Logic (PvE + PvP)** | **PHẢI SỬA CẢ HAI:** `games/card-war/client/scripts/core/*.gd` **VÀ** `games/card-war/backend/.../pvp/combat/*.java` + `contracts/card-war/combat-test-vectors.json` | `CombatVectorParityTest.java`, `test_combat_vector_parity.gd`, `PvpPhase*Test.java` |
| **PvP Realtime / WebSocket / Redis** | `games/card-war/backend/.../pvp/*`, `pvp/ws/*`, `games/card-war/client/scripts/platform/pvp_client.gd`, `scripts/pvp/pvp_battle_presenter.gd` | `PvpIntegrationTest.java`, `PvpRecoveryAndOutboxTest.java`, `test_pvp_battle_flow.gd` |
| **Card / Creature / Map Catalog (Game)** | `games/card-war/backend/.../catalog/*`, `db/migration/V*.sql`, `games/card-war/client/scripts/data/*` | `CardWarIntegrationTest.java` |
| **Deck / Progression / PvE Match** | `games/card-war/backend/.../player/*`, `games/card-war/backend/.../match/*` | `CardWarIntegrationTest.java` |
| **Godot UI / VFX / Scenes** | `games/card-war/client/scenes/*`, `games/card-war/client/scripts/ui/*` | `test_battle_scene_flow.gd`, `test_anim_stat_timing.gd`, `test_map_layout.gd` |

---

## 2. System Topology & Cross-Service Dependency Graph

```mermaid
flowchart LR
    subgraph Browser["Browser Client"]
        FE["Platform Web (React/Vite :3000)"]
        IFRAME["Card War Web Export (Godot HTML5 :3001)"]
        FE <-->|"postMessage v1.0\n(GAME_READY / LAUNCH_TICKET)"| IFRAME
    end

    subgraph TrackA["Track A: Web Platform (webplatform/)"]
        KC["Keycloak OIDC (:8180)"]
        PB["Platform Backend\nSpring Boot (:8080)"]
        PDB[("platform_db\nPostgreSQL :5432")]
        REDIS[("Redis :6379\nCatalog Cache + Rate Limit\n+ Leaderboard ZSET + PvP State")]
        KAFKA(("Kafka :9092\nGame Match Events"))
    end

    subgraph TrackB["Track B: Card War (games/card-war/)"]
        CB["Card War Backend\nSpring Boot (:8081)"]
        CDB[("cardwar_db\nPostgreSQL :5433")]
    end

    FE -->|"OIDC PKCE"| KC
    FE -->|"REST + Bearer OIDC JWT"| PB
    PB --> PDB
    PB --> REDIS
    KAFKA -->|"GameEventKafkaConsumer"| PB

    IFRAME -->|"REST + Game JWT"| CB
    IFRAME <-->|"WebSocket /ws/pvp"| CB
    CB -->|"B2B POST /internal/v1/launch-tickets/redeem\n(X-Service-Api-Key)"| PB
    CB --> CDB
    CB --> REDIS
    CB -->|"Transactional Outbox Relay"| KAFKA
```

> **Hard Rule:** `webplatform/backend` và `games/card-war/backend` **KHÔNG** chia sẻ code Java và **KHÔNG** truy cập chéo DB (`platform_db` vs `cardwar_db`). Mọi giao tiếp giữa 2 track đi qua `contracts/`.

---

## 3. Track A — Web Platform Code Graph (`webplatform/`)

### 3.1. Platform Frontend (`webplatform/frontend/src/`)

```mermaid
flowchart TD
    MAIN["main.tsx"] --> APP["App.tsx"]
    APP --> AUTH["auth/AuthContext.tsx"]
    AUTH --> OIDC["auth/oidcConfig.ts"]
    APP --> NAV["components/Navbar.tsx"]
    NAV --> ICONS["components/Icons.tsx"]

    APP --> HOME["pages/HomePage.tsx"]
    APP --> DETAIL["pages/GameDetailPage.tsx"]
    APP --> PLAY["pages/PlayGamePage.tsx"]
    APP --> PROFILE["pages/ProfilePage.tsx"]
    APP --> LB["pages/LeaderboardPage.tsx"]
    APP --> ADMIN["pages/AdminGamesPage.tsx"]
    APP --> CB["pages/AuthCallbackPage.tsx"]

    HOME & DETAIL & PLAY & PROFILE & LB & ADMIN --> API["api/client.ts"]
    API --> TYPES["api/types.ts"]
    API --> AUTH
```

### 3.2. Platform Backend Modular Monolith (`webplatform/backend/`)

Base package: `com.arcadia.platform`
Kiến trúc nội bộ mỗi module: `presentation` → `application` → `domain` ← `infrastructure`.
Ranh giới module được kiểm soát tự động bởi [`ModuleBoundaryArchTest.java`](file:///c:/DangTrungDo/webgame/webplatform/backend/src/test/java/com/arcadia/platform/architecture/ModuleBoundaryArchTest.java).

```mermaid
flowchart TD
    subgraph Shared["shared/"]
        SEC["security/\nSecurityConfig, CurrentUser,\nKeycloakJwtAuthenticationConverter"]
        KERN["kernel/\nApiException, GlobalExceptionHandler,\nSha256Hasher"]
        OBS["observability/\nCorrelationIdFilter"]
    end

    subgraph Modules["modules/ (Cross-Module Dependencies Verified)"]
        ID["identity\nIdentityService, PlatformUser"]
        PL["player\nPlayerController, PlayerProfileService,\nPlayerLookupService, PlayerProfile"]
        CAT["catalog\nGameCatalogController, AdminGameController,\nGameCatalogService, GameCatalogLookup,\nCatalogCacheStore (Redis), Game"]
        GL["gamelaunch\nGameLaunchController, InternalLaunchTicketController,\nGameLaunchService, LaunchRateLimiter (Redis),\nGameLaunchTicket"]
        ACT["activity\nPlayerActivityController, GameEventKafkaConsumer,\nActivityService, PlatformActivity, ProcessedEvent"]
        LB["leaderboard\nLeaderboardController, LeaderboardService,\nLeaderboardUpdater, RedisLeaderboardStore,\nLeaderboardScore"]
    end

    PL -->|"IdentityService"| ID
    GL -->|"GameCatalogLookup"| CAT
    GL -->|"IdentityService"| ID
    GL -->|"PlayerLookupService"| PL
    ACT -->|"IdentityService"| ID
    ACT -->|"PlayerLookupService"| PL
    ACT -->|"LeaderboardUpdater"| LB
    LB -->|"GameCatalogLookup"| CAT
    LB -->|"PlayerLookupService"| PL
```

- **Flyway Migrations (`platform_db`):**
  - `V1__init_platform_schema.sql` — users, player_profiles, games, game_launch_tickets, platform_activities
  - `V2__seed_initial_games.sql` — seed `card-war` & initial catalog
  - `V3__add_processed_events_and_leaderboard.sql` — idempotent Kafka consumer table & leaderboard_scores

---

## 4. Track B — Card War Code Graph (`games/card-war/`)

### 4.1. Card War Backend (`games/card-war/backend/`)

Base package: `com.arcadia.cardwar`

```mermaid
flowchart TD
    CFG["config/\nCardWarProperties, SecurityConfig"]
    SEC["security/\nGameJwtAuthFilter, GameJwtService, GamePrincipal"]
    SH["shared/\nApiException, GlobalExceptionHandler"]

    SESS["session/\nSessionController, DevSessionController,\nSessionService, PlatformRedeemClient"]
    CAT["catalog/\nCatalogController, MediaController,\nAdminCatalogController, AdminCatalogService,\nAdminMapController, AdminMapService,\nCard/Creature/Stage/Map/Media Entities & Repos"]
    PL["player/\nPlayerController, DeckService,\nPlayerProvisioningService,\nPlayerCard/Creature/Deck/Progression"]
    MATCH["match/\nMatchController, MatchService,\nPveMatchSession, BattleHistory"]
    EVT["events/\nPlatformEventOutbox, PlatformEventOutboxService\n(Kafka Producer Relay)"]

    subgraph PvP["pvp/ (Server-Authoritative Realtime PvP)"]
        ROOM["PvpRoomController, PvpRoomService, PvpRoom"]
        STORE["PvpRedisMatchStore (Redis State + Fencing)"]
        PERSIST["PvpMatchPersistenceService, PvpMatchOutbox"]
        WS["ws/\nWebSocketConfig, PvpWebSocketHandler,\nPvpMatchCoordinator, PvpActiveMatch,\nPvpSessionBinding"]
        COMBAT["combat/\nPvpCombatEngine, PvpCreatureInstance,\nPvpDeckManager, PvpEffectResolver,\nPvpLandState, PvpReactionSystem,\nPvpSpellSpec, PvpStatusRegistry"]
    end

    CFG --> SEC
    SESS --> PL
    SESS --> SEC
    PL --> CAT
    CAT --> PL
    MATCH --> CAT
    MATCH --> PL
    MATCH --> EVT

    ROOM --> PL
    WS --> ROOM
    WS --> STORE
    WS --> COMBAT
    WS --> PERSIST
    WS --> CAT
    WS --> PL
    WS --> SEC
    COMBAT --> CAT
    PERSIST --> MATCH
    PERSIST --> PL
    PERSIST --> EVT
```

- **Flyway Migrations (`cardwar_db`):** `V1` → `V18` (schema cốt lõi, catalog seed, 5-land cards, PvP rooms/outbox, optimistic locking `progression_version`, maps/media, animation variants, skill specs, PvE sessions + platform outbox, custom creatures).

### 4.2. Card War Godot Client (`games/card-war/client/`)

- **Main Scene:** `scenes/boot/boot.tscn`
- **Autoload Singleton:** `CursorManager` (`scripts/ui/cursor_manager.gd`)

```mermaid
flowchart TD
    subgraph Scenes["scenes/ (UI Flow)"]
        BOOT["boot/boot.tscn + boot.gd"]
        MENU["main_menu/main_menu.tscn + .gd"]
        BATTLE["battle/battle_scene.tscn + .gd"]
        DICT["card_dictionary/card_dictionary.tscn + .gd"]
        CC["card_creator/card_creator.tscn + .gd"]
        MC["map_creator/map_creator.tscn + .gd"]
        BOOT --> MENU
        MENU --> BATTLE & DICT & CC & MC
    end

    subgraph Platform["scripts/platform/"]
        GS["game_session.gd"]
        AUTH["auth_provider.gd\n├── local_dev_auth.gd\n└── web_bridge_auth.gd"]
        API["api_client.gd"]
        PVPC["pvp_client.gd (WebSocket)"]
    end

    subgraph Core["scripts/core/ (Pure Combat Logic — No UI)"]
        CE["combat_engine.gd"]
        TM["turn_manager.gd"]
        ST["game_state.gd"]
        CI["creature_instance.gd"]
        DM["deck_manager.gd"]
        ER["effect_resolver.gd"]
        LS["land_state.gd"]
        RS["reaction_system.gd"]
        SS["spell_spec.gd"]
        SR["status_registry.gd"]
    end

    subgraph Other["Support Layers"]
        AI["scripts/ai/enemy_ai.gd"]
        DATA["scripts/data/\ncatalog_data, card_def, creature_def,\nstage_def, battlefield_map_def"]
        PVPP["scripts/pvp/pvp_battle_presenter.gd"]
        UI["scripts/ui/\ncard_ui, creature_node, land_slot,\nbattlefield_map_renderer, combat_vfx,\nstatus_vfx_layer, spell_cast_overlay,\ncartoon_creature_sprite, image_bg_remover, ..."]
    end

    BOOT --> AUTH --> GS --> API
    MENU --> API & DATA & PVPC
    BATTLE --> CE & AI & UI & PVPP
    PVPP --> PVPC
    CE --> TM & ST & CI & DM & ER & LS & RS & SS & SR
    CE --> DATA
```

---

## 5. Cross-Language Combat Parity Map (QUAN TRỌNG)

Card War chạy **2 bản Combat Engine song song**: GDScript (PvE client) và Java (PvP server-authoritative). Khi sửa rule combat, **bắt buộc sửa đồng bộ cả 2 bên** và chạy parity vector tests.

| Trách nhiệm | Godot GDScript (`games/card-war/client/scripts/core/`) | Java Backend (`games/card-war/backend/.../pvp/combat/`) |
| :--- | :--- | :--- |
| Combat Orchestrator | `combat_engine.gd` + `turn_manager.gd` + `game_state.gd` | `PvpCombatEngine.java` |
| Creature Runtime State | `creature_instance.gd` | `PvpCreatureInstance.java` |
| Deck / Hand / Graveyard | `deck_manager.gd` | `PvpDeckManager.java` |
| Effect Resolution | `effect_resolver.gd` | `PvpEffectResolver.java` |
| Land / Biome State | `land_state.gd` | `PvpLandState.java` |
| Reaction / Counter Timing | `reaction_system.gd` | `PvpReactionSystem.java` |
| Spell Specification | `spell_spec.gd` | `PvpSpellSpec.java` |
| Status Effects Registry | `status_registry.gd` | `PvpStatusRegistry.java` |
| **Shared Test Vectors** | `contracts/card-war/combat-test-vectors.json` | `contracts/card-war/combat-test-vectors.json` |
| **Parity Test Runner** | `games/card-war/client/tests/test_combat_vector_parity.gd` | `.../pvp/combat/CombatVectorParityTest.java` |

---

## 6. Contracts, Mocks & Infrastructure

- **Frozen Contracts (`contracts/`):**
  - `contracts/openapi/platform-public.yaml` — Public REST API của Web Platform
  - `contracts/openapi/platform-internal.yaml` — B2B Internal API (`redeem` ticket)
  - `contracts/openapi/card-war-api.yaml` — REST API của Card War
  - `contracts/game-sdk/postmessage-v1.md` — Giao thức `postMessage` giữa Host & iframe
  - `contracts/card-war/combat-test-vectors.json` — Bộ test vector đồng nhất PvE/PvP
- **Dev Mocks (`contracts/mocks/`):**
  - `mock-game/` (`:3099`) — dùng để test Track A độc lập
  - `mock-platform/` (`:3098` / `:8098`) — dùng để test Track B độc lập
- **Infrastructure & Tests:**
  - `infrastructure/docker-compose.full.yml` — full stack integration
  - `infrastructure/observability/` — Grafana, Loki, Prometheus, Promtail, Tempo
  - `tests/performance/` (k6: `catalog-browse.js`, `mixed-traffic.js`) & `tests/resilience/` (`redis-outage-test.ps1`)
  - `.agents/skills/card-war-creature-importer/` — Skill tự động import creature cards từ folder ảnh

---

<!-- AUTO-GENERATED-INVENTORY:START -->
## 7. Auto-Synced Codebase Snapshot

> Được sinh tự động bởi `scripts/sync-code-graph.ps1 -Update`. Chạy `scripts/sync-code-graph.ps1 -Check` để phát hiện drift.

| Metric | Value |
| :--- | :--- |
| Platform Backend Java files | 67 |
| Platform Frontend TS/TSX files | 16 |
| Card War Backend Java files | 69 |
| Card War Godot Scripts / Scenes | 66 scripts / 11 scenes |
| Platform Flyway Latest | `V3__add_processed_events_and_leaderboard.sql (total: 3)` |
| Card War Flyway Latest | `V18__sync_missing_custom_mon_cards.sql (total: 18)` |
| Contracts / ADRs / Project Skills | 8 contracts / 6 ADRs / 5 skills |

**Verified Platform Cross-Module Edges:**
- `activity -> identity`
- `activity -> leaderboard`
- `activity -> player`
- `gamelaunch -> catalog`
- `gamelaunch -> identity`
- `gamelaunch -> player`
- `leaderboard -> catalog`
- `leaderboard -> player`
- `player -> identity`
<!-- AUTO-GENERATED-INVENTORY:END -->
