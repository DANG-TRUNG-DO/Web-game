class_name TurnManager
extends RefCounted

## Quy trình 1 lượt chặt chẽ:
## RÚT BÀI (tự động) -> ĐẶT QUÁI VẬT -> DÙNG PHÉP -> KĨ NĂNG QUÁI VẬT -> TẤN CÔNG -> KẾT THÚC LƯỢT.
## Một khi đã sang bước sau thì các bước trước bị khóa, không thể quay lại.

enum Step {
	SUMMON,          # Bước 2: Đặt / thu hồi quái vật lên Land
	SPELL,           # Bước 3: Sử dụng lá bài phép
	SKILL,           # Bước 4: Kích hoạt kĩ năng đặc biệt của quái vật
	ATTACK,          # Bước 5: Tấn công ô Land đối diện
	AWAITING_CHOICE, # Tạm dừng chờ người chơi chọn (PEEK_AND_DISCARD / SEARCH_DECK)
	AI_TURN,         # Lượt của AI
	GAME_OVER,
}

signal step_changed(old_step: int, new_step: int)

var current_step: int = Step.SUMMON


func transition_to(next_step: int) -> void:
	if current_step == next_step:
		return
	var prev := current_step
	current_step = next_step
	step_changed.emit(prev, next_step)


func can_summon() -> bool:
	return current_step == Step.SUMMON


func can_cast_spell() -> bool:
	return current_step == Step.SUMMON or current_step == Step.SPELL


func can_use_skill() -> bool:
	return current_step == Step.SUMMON or current_step == Step.SPELL or current_step == Step.SKILL


func can_attack() -> bool:
	return current_step == Step.SUMMON or current_step == Step.SPELL or current_step == Step.SKILL or current_step == Step.ATTACK


func is_player_active() -> bool:
	return current_step in [Step.SUMMON, Step.SPELL, Step.SKILL, Step.ATTACK]


func is_ai_turn() -> bool:
	return current_step == Step.AI_TURN


func is_game_over() -> bool:
	return current_step == Step.GAME_OVER


static func step_label(step: int) -> String:
	match step:
		Step.SUMMON:
			return "1. Đặt Quái Vật"
		Step.SPELL:
			return "2. Dùng Bài Phép"
		Step.SKILL:
			return "3. Kĩ Năng Quái Vật"
		Step.ATTACK:
			return "4. Tấn Công Land Đối Diện"
		Step.AWAITING_CHOICE:
			return "Đang chờ lựa chọn"
		Step.AI_TURN:
			return "Lượt Đối Thủ (AI)"
		Step.GAME_OVER:
			return "Kết Thúc Trận"
		_:
			return ""
