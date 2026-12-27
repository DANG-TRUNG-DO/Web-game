# ADR-005: Retire Virtual Shield (Khiên ảo) to Max HP / Heal

- **Status:** Accepted (applied in Flyway `V15__remove_shield_convert_to_hp.sql`)
- **Scope:** Card War Catalog, `SpellSpec`, `CreatureInstance`, `PvpCreatureInstance`

## Context
Cơ chế Virtual Shield (Khiên ảo) chồng chéo với HP tối đa và hồi máu, làm rối UI trên thẻ bài/sân đấu và tăng độ phức tạp tính toán sát thương/điều kiện kỹ năng (`HAS_SHIELD`).

## Decision
- Loại bỏ hoàn toàn Virtual Shield khỏi catalog lá bài và kỹ năng quái vật kể từ migration `V15`.
- Toàn bộ giá trị `shield` / `shieldValue` cũ được chuyển đổi sang `max_hp_buff` / `maxHpValue` hoặc `heal`, và điều kiện `HAS_SHIELD` chuyển về `ALWAYS`.
- Các assertion cũ trong test vectors giữ `shield: 0` để xác nhận không còn tạo khiên ảo.

## Consequences / Guardrails for Agents
- Khi tạo card, skill hoặc passive mới: **KHÔNG** dùng `shield` hay `shieldValue`; hãy dùng `max_hp_buff`, `maxHpValue`, `heal`, hoặc status `FORTIFY` / `DAMAGE_IMMUNE`.
