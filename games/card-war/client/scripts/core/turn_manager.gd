class_name TurnManager
extends RefCounted

enum Phase {
	IDLE,
	PLAYER_TURN,
	AI_TURN,
	GAME_OVER,
}

signal phase_changed(old_phase: int, new_phase: int)

var current_phase: int = Phase.IDLE


func transition_to(next_phase: int) -> void:
	if current_phase == next_phase:
		return
	var prev := current_phase
	current_phase = next_phase
	phase_changed.emit(prev, next_phase)


func is_player_turn() -> bool:
	return current_phase == Phase.PLAYER_TURN


func is_ai_turn() -> bool:
	return current_phase == Phase.AI_TURN


func is_game_over() -> bool:
	return current_phase == Phase.GAME_OVER
