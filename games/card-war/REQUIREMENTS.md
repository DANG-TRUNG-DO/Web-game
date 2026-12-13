# CARD WAR GAME — REQUIREMENTS SPECIFICATION

> **Phạm vi:** Track B (`games/card-war/`). Tài liệu này tuân thủ tuyệt đối các nguyên tắc ownership và frozen contracts trong [ARCADIA_REQUIREMENTS.md](file:///c:/DangTrungDo/webgame/ARCADIA_REQUIREMENTS.md).
> **Độc lập phát triển:** Track B phải phát triển, chơi thử và kiểm thử đầy đủ bằng **Godot LocalDevMode** (F5 trong Editor) và **`contracts/mocks/mock-platform/`** (khi chạy HTML5) mà **không phụ thuộc** vào việc `webplatform/` đã hoàn thành hay chưa.

---

## 1. Tổng quan sản phẩm & Phong cách đồ họa
- **Thể loại:** 2D Turn-Based Card Battle & Creature Collection, lấy cảm hứng từ *Card Wars Kingdom*.
- **Phong cách đồ họa:** **2D Cartoon** — màu sắc tươi sáng, viền đậm (bold outline), nhân vật sinh vật vui nhộn, nền fantasy, thẻ bài có khung màu theo hệ/độ hiếm và artwork riêng.
- **Engine & Export:** **Godot 4.3+ (GDScript)**, bắt buộc cấu hình **Single-Threaded Web Export (HTML5/WASM/WebGL 2.0)** để chạy mượt trong `iframe` cross-origin mà không cần `SharedArrayBuffer` / COOP-COEP.
- **Game Backend:** **Java 21 + Spring Boot 3.5.x + PostgreSQL 16** (port `8081` / DB `5433`), đồng bộ stack với Web Platform nhưng **tách biệt hoàn toàn codebase và database**.

---

## 2. Thiết kế Gameplay (Core Game Design — MVP)

> [!NOTE]
> Phần luật chơi chi tiết dưới đây được chốt theo phong cách **Card Wars Kingdom-Lite (Creature Team + Action Cards)** dựa trên mong muốn "làm giống Card Wars Kingdom" ở đoạn chat trước. Nếu bạn muốn đổi sang kiểu **Hero HP + Triệu hồi lính lên lane (kiểu Hearthstone)**, có thể chỉnh lại mục 2.1 trước khi code Phase 1.

### 2.1. Core Combat Loop (Đề xuất mặc định cho MVP)
- **Đội hình (Team):** Mỗi bên (Người chơi và AI) mang ra sân **3 Sinh vật (Creatures)** đứng ở 3 vị trí cố định trên Battlefield.
- **Mỗi Sinh vật có:**
  - `HP` (Máu), `ATK` (Tấn công cơ bản), `DEF` (Giáp/Phòng thủ), `Faction` (Hệ: ví dụ *Plains*, *Corn*, *Swamp*, *Flame*), và 1 **Passive/Trait** đơn giản.
  - 4 trạng thái animation 2D tối thiểu: `Idle`, `Attack`, `Hit`, `Death`.
- **Hệ thống Energy (Mana):**
  - Lượt 1 bắt đầu với **2 Energy**, mỗi lượt tăng +1 Energy (tối đa 10 Energy), hồi đầy đầu lượt.
- **Thẻ bài & Bộ bài (Deck & Hand):**
  - Mỗi bộ bài (Deck) gồm **15 lá bài** (tối đa 3 bản sao cho mỗi lá bài thường).
  - Đầu trận rút **4 lá**, đầu mỗi lượt rút **1 lá** (tối đa 7 lá trên tay; hết bài thì xào lại Discard Pile).
  - **3 nhóm thẻ bài / kỹ năng chính trong MVP:**
    1. **Attack / Strike Cards:** Chọn 1 sinh vật phe ta tấn công mục tiêu phe địch (gây sát thương = `baseDamage + creature.ATK` hoặc hiệu ứng đặc biệt).
    2. **Spell / AoE Cards:** Gây sát thương trực tiếp, thiêu đốt (Burn/Poison), hoặc đánh diện rộng toàn bộ đội hình địch.
    3. **Buff / Heal Cards:** Hồi máu (`Heal`), tạo giáp (`Shield`), hoặc tăng `ATK` cho 1 sinh vật đồng minh.
- **Điều kiện thắng / thua:**
  - Hạ gục toàn bộ **3 sinh vật** của đối phương → **WIN**.
  - Toàn bộ 3 sinh vật phe ta bị hạ → **LOSS**.
- **Chế độ chơi MVP:** **PvE vs AI** (3 màn/độ khó tăng dần: *Novice*, *Challenger*, *Boss*).

### 2.2. Nội dung MVP tối thiểu (Content Scope)
- **5 Sinh vật (Creatures)** với 2D Cartoon sprite + 4 animation (`Idle`, `Attack`, `Hit`, `Death`).
- **12–15 Lá bài (Cards)** phủ đủ 3 loại kỹ năng (Attack, Spell/Status, Buff/Heal).
- **1 Battlefield** 2D Cartoon hoàn chỉnh chia 3 vùng:
  1. **Battlefield (Giữa):** 3 sinh vật phe ta (trái) vs 3 sinh vật AI (phải), thanh HP/Shield, hiệu ứng số sát thương bay lên (floating damage numbers) & VFX đơn giản.
  2. **Card Hand (Dưới):** Các lá bài xếp quạt, hỗ trợ **hover zoom, click chọn mục tiêu hoặc kéo thả (drag-and-drop)**.
  3. **Game HUD (Trên/Góc):** Số lượt, thanh Energy, số lá còn trong Deck/Discard, nút **End Turn**, tên & cấp độ người chơi.

### 2.3. Meta-Game (Ngoài trận đấu)
- **Main Menu:** Play (Chọn màn AI), Deck Builder, Card Collection, Battle History.
- **Card Collection & Deck Builder:** Xem toàn bộ sinh vật và lá bài đang sở hữu, lắp đội hình 3 sinh vật + deck 15 lá, lưu lên server.
- **Progression:** Sau mỗi trận thắng/thua nhận **EXP** và **Gold** (thắng nhiều hơn thua), lên cấp (Player Level) và mở khóa thêm lá bài/sinh vật mới.

---

## 3. Kiến trúc Godot Client (`games/card-war/client`)

### 3.1. Nguyên tắc bắt buộc: Tách tuyệt đối Game Logic khỏi UI
```text
games/card-war/client/
├── project.godot
├── scenes/
│   ├── boot/             # Bootstrapper: detect Web vs LocalDevMode, auth handshake
│   ├── main_menu/
│   ├── battle/           # BattleView, Battlefield, CreatureNode, CardUI, HUD
│   ├── deck_builder/
│   └── collection/
├── scripts/
│   ├── core/             # Pure GDScript (không phụ thuộc Node UI nếu có thể)
│   │   ├── game_state.gd
│   │   ├── combat_engine.gd     # Xử lý luật đánh bài, sát thương, buff, win/loss
│   │   ├── turn_manager.gd      # State machine: PLAYER_TURN -> AI_TURN -> GAME_OVER
│   │   ├── deck_manager.gd      # Draw, shuffle, discard
│   │   └── effect_resolver.gd   # Damage, Heal, Shield, Burn/Poison
│   ├── ai/
│   │   └── enemy_ai.gd          # AI chọn lá bài & mục tiêu hợp lý theo Energy
│   ├── data/                    # Resource classes: CardDef, CreatureDef, StageDef
│   ├── platform/                # Integration Layer (Adapter Pattern)
│   │   ├── auth_provider.gd     # Interface chung
│   │   ├── local_dev_auth.gd    # Dùng khi bấm F5 trong Godot Editor
│   │   ├── web_bridge_auth.gd   # Dùng JavaScriptBridge + postMessage khi chạy Web
│   │   └── api_client.gd        # HTTPRequest wrapper gọi Card War Backend
│   └── ui/                      # Chỉ lắng nghe Signal từ CombatEngine để chạy animation
└── assets/
    ├── art/                     # 2D Cartoon sprites, card frames, backgrounds
    ├── vfx/
    └── audio/
```

### 3.2. Dual Dev Mode (Chạy độc lập không cần Web Platform)
1. **Editor Local Mode (`OS.has_feature("web") == false`):**
   - Dùng `LocalDevAuthProvider`: tự động đăng nhập bằng tài khoản dev cục bộ (hoặc gọi thẳng Card War Backend với dev profile), vào thẳng Main Menu / Battle khi bấm `F5`.
   - Hỗ trợ chế độ `Offline Fallback` (lưu local JSON) để dev gameplay ngay cả khi chưa bật Docker Backend.
2. **Web Portal Mode (`OS.has_feature("web") == true`):**
   - Dùng `WebBridgeAuthProvider` thông qua `JavaScriptBridge`:
     - Phát `GAME_READY` lên `window.parent` (`postMessage`).
     - Nhận `LAUNCH_TICKET` → gọi `POST /api/v1/sessions/exchange` tới Card War Backend → lưu Game-Scoped JWT trong bộ nhớ RAM.
     - Phát `SESSION_ESTABLISHED` hoặc `SESSION_ERROR` về `window.parent`.
   - Có thể test đầy đủ chế độ này bằng `contracts/mocks/mock-platform/` mà **không cần bật Web Platform thật**.

---

## 4. Yêu cầu Card War Backend (`games/card-war/backend`)

### 4.1. Công nghệ & Kiến trúc
- **Java 21 + Spring Boot 3.5.x**, **PostgreSQL 16** (port `5433`), **Flyway**, **JUnit 5 + Testcontainers**.
- Giao tiếp với Platform Backend **chỉ qua 1 điểm chạm REST**: `POST {PLATFORM_INTERNAL_API_URL}/internal/v1/launch-tickets/redeem` (cấu hình qua env var để dễ tráo giữa Mock Platform `http://localhost:8098` và Platform thật `http://localhost:8080`).

### 4.2. Functional Requirements (API)
- **FR-CW-AUTH-01:** `POST /api/v1/sessions/exchange`:
  - Nhận `{ ticket, launchId }` từ Godot Client.
  - Gọi B2B `POST /internal/v1/launch-tickets/redeem` sang Platform (kèm `X-Service-Api-Key`).
  - Nếu hợp lệ: tự động khởi tạo **Starter Pack** (3 sinh vật khởi đầu + 15 lá bài + 1 default deck) cho `playerId` nếu là lần đầu vào game.
  - Ký và trả về **Game-Scoped JWT** (`iss: card-war`, `aud: card-war`, `sub: playerId`, TTL 1 giờ) + thông tin profile.
- **FR-CW-CAT-01:** `GET /api/v1/catalog` — trả danh sách toàn bộ `card_definitions`, `creature_definitions`, `stages` (data-driven để Godot đồng bộ chỉ số).
- **FR-CW-PLR-01:** `GET /api/v1/player/state` — trả tiến trình (level, exp, gold), bộ sưu tập thẻ/sinh vật và các bộ bài của người chơi.
- **FR-CW-DECK-01:** `PUT /api/v1/player/decks/{deckId}` — cập nhật đội hình (3 sinh vật) + bộ bài (15 lá):
  - Validate luật deck (đúng 3 sinh vật sở hữu, đúng 15 lá bài sở hữu, không quá 3 bản sao/lá).
  - Bắt buộc dùng **Optimistic Locking (`@Version`)** để tránh lost update khi gửi 2 request song song (trả `409 Conflict` nếu sai version).
- **FR-CW-MATCH-01:** `POST /api/v1/matches/complete` — ghi nhận kết quả trận đấu PvE:
  - Bắt buộc nhận header `Idempotency-Key` (UUID sinh từ đầu trận đấu).
  - Kiểm tra unique `idempotency_key` trong DB transaction: nếu gửi trùng → trả lại đúng kết quả cũ (`200 OK`) mà **không cộng thưởng lần 2**.
  - Validate tính hợp lý cơ bản (`durationSeconds`, `stageId`, `deckId` thuộc về user).
  - Tính thưởng (`expGained`, `goldGained`, kiểm tra lên cấp, mở khóa thẻ mới), lưu `battle_history`, cập nhật `player_progression`.
  - *(Phase 4)* Chèn bản ghi `game.match.completed` vào bảng `game_outbox_events` **trong cùng DB transaction** (Transactional Outbox Pattern).
- **FR-CW-HIST-01:** `GET /api/v1/player/matches` — xem lịch sử trận đấu (cursor-based pagination).

### 4.3. Thiết kế Database (`cardwar_db` — PostgreSQL 16)
Quản lý 100% bằng **Flyway**:
- `creature_definitions (id, code UNIQUE, name, faction, base_hp, base_atk, base_def, rarity, sprite_key)`
- `card_definitions (id, code UNIQUE, name, card_type, energy_cost, power, effect_json, rarity, artwork_key)`
- `player_progression (player_id UUID PK, display_name, level, exp, gold, created_at, updated_at)`
- `player_creatures (id UUID PK, player_id, creature_code, level, unlocked_at)`
- `player_cards (id UUID PK, player_id, card_code, quantity)`
- `player_decks (id UUID PK, player_id, name, creature_codes JSONB, card_codes JSONB, is_active, version BIGINT NOT NULL, updated_at)`
- `battle_history (id UUID PK, idempotency_key UUID UNIQUE NOT NULL, player_id, stage_code, deck_id, result, score, exp_gained, gold_gained, duration_seconds, played_at)`
- `game_outbox_events (id UUID PK, aggregate_id, event_type, payload JSONB, status, retry_count, created_at, published_at)` (Phase 4).

---

## 5. Yêu cầu kiểm thử & Chất lượng
- **Godot Client:** Unit test (GUT framework hoặc GDScript test runner) cho `CombatEngine`, `DeckManager`, `EffectResolver` (chứng minh logic chiến đấu đúng mà không cần mở UI).
- **Card War Backend:**
  - Unit tests (JUnit 5 + Mockito) cho Deck validation, Reward calculation, Level-up logic.
  - Integration tests (**Testcontainers PostgreSQL + WireMock** giả lập Platform Redeem API):
    - Test `sessions/exchange` với WireMock (thành công, ticket hết hạn, ticket đã dùng).
    - Test **Optimistic Locking** khi 2 request cùng sửa 1 deck.
    - Test **Idempotency** khi gửi trùng `POST /matches/complete` với cùng `Idempotency-Key` → vàng/EXP chỉ cộng đúng 1 lần.
    - *(Phase 4)* Test **Outbox Recovery** khi Kafka tạm ngắt.
