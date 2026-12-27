# Domain Invariants & Rules Reference (For AI Agents)

> Tài liệu tổng hợp các **bất biến nghiệp vụ (invariants)** và **schema chuẩn** đang chạy trong code thực tế. Agent đọc file này trước khi sửa combat, thêm lá bài, tạo migration, hoặc chỉnh luồng launch/event.

---

## 1. Platform Invariants (`webplatform/`)

1. **Identity & Security:**
   - Mọi user xác thực qua Keycloak OIDC (PKCE trên Frontend, OAuth2 Resource Server trên Backend).
   - Launch Ticket: random token, lưu DB dưới dạng **SHA-256 hash**, TTL 60 giây, chỉ dùng **1 lần** (`UPDATE ... RETURNING` nguyên tử).
   - Error response chuẩn **RFC 7807 `ProblemDetail`** (qua `GlobalExceptionHandler`), không leak stack trace.
2. **Modular Monolith Boundaries (ArchUnit):**
   - `domain` không được phụ thuộc `presentation` hoặc `infrastructure`.
   - Không gọi trực tiếp `Repository` của module khác; giao tiếp qua `application` interface/DTO (`IdentityService`, `PlayerLookupService`, `GameCatalogLookup`, `LeaderboardUpdater`).
3. **Event Idempotency:**
   - Mọi Kafka event tiêu thụ ở `activity` đều ghi nhận vào `processed_events` trong cùng transaction trước khi cập nhật `PlatformActivity` và `LeaderboardUpdater`.

---

## 2. Card War Combat Invariants (`games/card-war/`)

### 2.1. Bố cục sân & Tài nguyên (5-Land System)
- **Không có Energy/Mana:** Thay bằng hệ thống **5 ô Land** (index `0..4`) cho mỗi đội (`P1` / `P2`) + cơ chế **Star Tribute Summon** (quái vật sao cao yêu cầu hiến tế/điều kiện theo sao).
- **Tấn công đối diện (Opposite Land Attack):** Quái vật ở ô `i` tấn công quái vật đối diện ở ô `i` của địch; nếu ô đối diện trống thì đánh trực tiếp vào **Hero HP** địch (Hero HP mặc định `100`).
- **Virtual Shield đã loại bỏ (V15):** Mọi card/skill mới dùng `max_hp_buff` / `heal` / `FORTIFY`, không dùng `shield`.
- **Dual-Engine Parity:** Mọi thay đổi rule dưới đây phải khớp 100% giữa `scripts/core/*.gd` và `pvp/combat/*.java`.

### 2.2. Status Effects Registry (`StatusRegistry` / `PvpStatusRegistry`)
Hệ thống có đúng **16 status codes** chuẩn:

| Nhóm | Status Codes | Tick Timing |
| :--- | :--- | :--- |
| **Elemental / DoT** | `BURN`, `POISON`, `SHOCK` | `TURN_START` |
| **Elemental / Utility** | `WET`, `CHILL` | `TURN_END` |
| **HoT / Buff** | `REGEN` | `TURN_START` |
| **Crowd Control / Lock** | `STUN`, `DISARM`, `SKILL_LOCK`, `SILENCE`, `ROOT` | `TURN_END` |
| **Combat Modifiers** | `ANTI_HEAL`, `VULNERABLE`, `FORTIFY`, `DAMAGE_IMMUNE`, `SPELL_IMMUNE` | Theo registry (`TURN_END` / `ON_CONSUME`) |

Block flags hợp lệ: `ATTACK`, `SKILL`, `RECALL`, `PASSIVE`, `HEAL`.

### 2.3. Land Statuses (`LandState` / `PvpLandState`)
Ô đất (0..4) tồn tại độc lập với quái vật đứng trên nó và hỗ trợ:
- `LAND_SEAL` (Phong ấn — chặn triệu hồi lên ô đất)
- `LAND_HAZARD` (Đất độc — mặc định `4` sát thương)
- `LAND_BLESSING` (Thánh địa — mặc định `+3` buff)
- Hoặc các status thuộc nhóm `ELEMENTAL` từ `StatusRegistry`.

### 2.4. Spell Engine v2 Schema (`SpellSpec` / `PvpSpellSpec`)
- `SCHEMA_VERSION = 2`, tối đa `MAX_STEPS = 4`, tối đa `MAX_TARGET_SLOTS = 2`, mô tả tối đa `248` ký tự.
- **Role:** `COST` (`PAY_HERO_HP`, `SACRIFICE_ALLY`) hoặc `EFFECT`.
- **Run condition per step:** `ALWAYS`, `ON_HIT`, `ON_KILL`.
- **Cast conditions:** `NONE`, `FROM_TURN`, `MIN_ALLIES`, `HAS_FACTION`, `HERO_HP_BELOW_PCT`.
- **Slot filters:** `ENEMY_CREATURE`, `ALLY_CREATURE`, `ANY_CREATURE`, `ENEMY_LAND`, `ALLY_LAND`, `ANY_LAND`.
- **Main effect types:**
  `DAMAGE`, `DAMAGE_HERO`, `EXECUTE`, `HEAL`, `HEAL_HERO`, `STAT_BUFF`, `STAT_DEBUFF`, `APPLY_STATUS`, `CLEANSE`, `DISPEL`, `MODIFY_COOLDOWN`, `BOUNCE`, `DRAW`, `APPLY_LAND_STATUS`, `CLEAR_LAND_STATUS`, `SWAP_LAND`, `REVIVE`, `REVEAL_ZONE`, `PEEK_AND_DISCARD`, `SEARCH_DECK`.
- **VFX styles:** `ARCANE`, `FIRE`, `POISON`, `LIGHTNING`, `HOLY`, `SHADOW`, `ICE`.

---

## 3. Data Persistence & Concurrency Invariants

| Thành phần | Cơ chế bắt buộc |
| :--- | :--- |
| Schema changes | **Chỉ qua Flyway** (`ddl-auto: validate` / không dùng `update`). Không sửa file `V*__*.sql` đã apply. |
| Deck updates (`PlayerDeck`) | **Optimistic Locking** (`@Version`). |
| Player progression (`PlayerProgression`) | **Optimistic Locking** (`version`, thêm từ `V8`). |
| Match completion (`POST /api/v1/matches/complete`) | **Idempotency-Key** duy nhất trong DB transaction. |
| Match → Platform events | **Transactional Outbox** (`PlatformEventOutbox`, `PvpMatchOutbox`) → Kafka → `ProcessedEvent`. |
