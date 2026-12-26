---
name: card-war-creature-importer
description: >-
  Import formatted Card War creature image folders (any folder order, tiered size bands 1..40,
  fuzzy 9-archetype inference, AI-assisted Vietnamese naming from image content + filename,
  automatic Gemini watermark cleanup via ImageBgRemover Mode 3 Hybrid+Magic Wand) into
  custom_cards_bundle.json, Flyway SQL migration, and cardwar_db.
  Use whenever the user asks to import, batch-create, or generate Card War creature cards from
  a formatted asset folder (e.g. ocean/formatted, corn/formatted, candy_creature/formatted).
---

# Card War Creature Importer Skill

Quy trình tự động tạo hàng loạt thẻ Quái Vật (Creatures) cho **Card War** từ thư mục ảnh `formatted/`, không phụ thuộc thứ tự thư mục con, ánh xạ dải kích thước phân tầng `1..40` (`S/M/L` giữ cỡ vừa `59%–203%`, `XL/XXL/XXXL` vọt lên `247%–400%`), suy luận mờ 9 nhóm nhân vật, đặt tên tiếng Việt dựa trên **cả tên file lẫn nội dung ảnh thật**, và tự động làm sạch logo Gemini ở góc dưới-phải ảnh model (`*_x.*`) bằng chính `ImageBgRemover` chế độ 3 (`MODE_HYBRID_WAND`).

---

## Cấu trúc file & Nguồn chân lý duy nhất (Single Source of Truth)
* `games/card-war/client/assets/data/creature_stat_rules.json` — **Nguồn chân lý duy nhất (SSOT)** được dùng chung bởi cả **Game (`card_creator.gd`)** và **Skill (`import_creatures.py`)**: chứa trọng số `1:3:4`, dung sai `±3`, 1 dòng `star_budgets` (`1★..5★`), 6 hệ, `size_ladder`, và 9 nhóm nhân vật theo `% tỷ trọng` + alias. Khi muốn đổi khoảng cách Budget giữa các sao, sửa tỷ trọng nhóm, hay thêm nhóm/hệ mới → chỉ sửa đúng 1 file này.
* `scripts/import_creatures.py` — Đọc trực tiếp `creature_stat_rules.json`, parse không phụ thuộc thứ tự folder + ánh xạ Size phân tầng `1..40` (`band_ranges`) + suy luận mờ 9 nhóm + sinh `custom_cards_bundle.json` & Flyway migration `V<next>__add_<slug>_creatures.sql`.
* `scripts/clean_gemini_watermark.gd` — Script Godot Headless tự động phát hiện cụm logo Gemini tách biệt ở góc dưới-phải của ảnh model (`*_x.*`) và xóa bằng `ImageBgRemover` chế độ 3 (`MODE_HYBRID_WAND`).

---

## Quy trình thực hiện (5 bước bắt buộc)

### Bước 1: Quét khô (`--dry-run`) để phân tích cấu trúc & kiểm tra lỗi
Chạy lệnh (thay `<INPUT_DIR>` bằng thư mục người dùng chỉ định, ví dụ `games/card-war/client/assets/art/creatures/ocean/formatted`):

```powershell
python .agents/skills/card-war-creature-importer/scripts/import_creatures.py `
  --input "<INPUT_DIR>" --dry-run --json-out "<SCRATCH_DIR>/scan.json"
```

Kiểm tra output:
1. **Thứ tự folder bất kỳ:** Script tự đọc toàn bộ tên thư mục cha thành tập hợp tag (sao, size, nhóm, hệ).
2. **Ánh xạ dải Size phân tầng `1..40` (`band_ranges` trong `creature_stat_rules.json`):**
   - Nhóm thường giữ cỡ vừa phải (`50%–203%`): `XXS` (`1–2`), `XS` (`1–4`), `S` (`2–6` ≈ `59%–95%`), `M` (`7–12` ≈ `104%–149%`), `L` (`13–18` ≈ `158%–203%`), `AUTO` (`6–11` ≈ `95%–140%`).
   - Nhóm khổng lồ vọt lên `247%–400%`: `XL` (`23–29` ≈ `247%–301%`), `XXL` (`30–35` ≈ `310%–355%`), `XXXL` (`36–40` ≈ `364%–400%`).
3. **Nếu có `unknown_tags`:** Agent tự suy luận ngữ nghĩa sang `star`, `size`, `archetype` (1 trong 9 mã: `BALANCED`, `STRIKER`, `TANK`, `HP_TANK`, `BRUISER`, `SUPPORT`, `GLASS_CANNON`, `COLOSSUS`, `FORTRESS`), hoặc `faction`, rồi ghi file `<SCRATCH_DIR>/tag_overrides.json` dạng:
   ```json
   { "bao_cat": { "type": "archetype", "value": "COLOSSUS" } }
   ```
   và truyền `--tag-overrides "<SCRATCH_DIR>/tag_overrides.json"`.
4. **Nếu có `missing_pairs`:** Báo rõ cho người dùng biết file nào thiếu cặp ảnh card hoặc ảnh model `_x`.

---

### Bước 2: Tự động kiểm tra & xóa logo Gemini trên ảnh Model (`*_x.*`)
Chạy Godot Headless với `clean_gemini_watermark.gd` (tự tìm `Godot_v4.8-stable_win64_console.exe` hoặc `godot` trong PATH):

```powershell
# 1) Quét thử xem những ảnh model nào dính logo Gemini ở góc dưới-phải
& "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" `
  --headless --path "games/card-war/client" `
  --script "C:\DangTrungDo\webgame\.agents\skills\card-war-creature-importer\scripts\clean_gemini_watermark.gd" `
  -- "<ABS_INPUT_DIR>" --dry-run

# 2) Nếu phát hiện (detected > 0), chạy bỏ --dry-run để xóa bằng ImageBgRemover Mode 3 (Hybrid + Magic Wand)
& "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" `
  --headless --path "games/card-war/client" `
  --script "C:\DangTrungDo\webgame\.agents\skills\card-war-creature-importer\scripts\clean_gemini_watermark.gd" `
  -- "<ABS_INPUT_DIR>"
```

---

### Bước 3: Tự nghĩ tên tiếng Việt dựa theo tên file gợi ý + nội dung ảnh thật
1. Đọc danh sách `rows` từ `<SCRATCH_DIR>/scan.json`.
2. Gọi `read_file` trực tiếp lên các file `card_file` (theo từng batch song song 6–10 ảnh/lượt, đặt `ImageOptions: { MediaResolution: "low" }` để tiết kiệm token nhưng vẫn thấy rõ ngoại hình sinh vật).
3. Dựa trên **tên file gốc + hình dáng/đặc điểm trong ảnh + hệ (Faction)**, sáng tạo tên hiển thị tiếng Việt ngắn gọn, sinh động (2–5 từ, viết hoa chữ cái đầu mỗi tiếng, ví dụ: *Cá Mập Sóng Biển*, *Vua Bạch Tuộc*, *Gấu Bánh Kem*).
4. Lưu bảng ánh xạ `{"<base_stem>": "<Tên tiếng Việt>"}` ra `<SCRATCH_DIR>/names.json`.

---

### Bước 4: Ghi đồng bộ vào Client Bundle, Flyway Migration & PostgreSQL
Chạy importer với `--apply`:

```powershell
python .agents/skills/card-war-creature-importer/scripts/import_creatures.py `
  --input "<INPUT_DIR>" `
  --names-json "<SCRATCH_DIR>/names.json" `
  --apply
```
*(Kèm `--tag-overrides` và `--faction` nếu cần).*

Sau đó, nếu Docker container `arcadia-cardwar-postgres` đang chạy, áp dụng luôn file Flyway `V<next>__add_<slug>_creatures.sql` vừa sinh vào `cardwar_db` để người dùng thấy ngay ở cả chế độ Online:

```powershell
Get-Content -Raw -Encoding UTF8 "<CREATED_MIGRATION_SQL>" | docker exec -i arcadia-cardwar-postgres psql -U cardwar -d cardwar_db -v ON_ERROR_STOP=1
```

---

### Bước 5: Xác minh bằng Godot Headless Tests
Chạy lại bộ test của client để đảm bảo `custom_cards_bundle.json` parse sạch 100% và toàn bộ thẻ mới render được `CardUI`:

```powershell
& "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" `
  --headless --path "games/card-war/client" --script "res://tests/run_tests.gd"
```

---

## Nguyên tắc chất lượng
* Mọi chỉ số random bắt buộc thỏa mãn khoảng `(hp, atk, def)` của nhóm + bậc sao và `abs(HP + 3*ATK + 4*DEF - target_budget) <= 3`.
* Mặc định không có nội tại (`NONE`), không có kĩ năng (`NONE`), toàn bộ animation = `1` (trừ khi người dùng yêu cầu khác).
* Không bao giờ xóa ảnh gốc hay commit các file không liên quan nếu người dùng chưa yêu cầu commit.
