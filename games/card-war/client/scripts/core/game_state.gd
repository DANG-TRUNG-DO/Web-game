class_name GameState
extends RefCounted

const TEAM_PLAYER := "PLAYER"
const TEAM_ENEMY := "ENEMY"

var stage: StageDef
var turn_number: int = 0
var active_team: String = TEAM_PLAYER
var winner: String = "" # "", "PLAYER", "ENEMY"

var player_creatures: Array[CreatureInstance] = []
var enemy_creatures: Array[CreatureInstance] = []

var player_deck: DeckManager
var enemy_deck: DeckManager

var player_energy: int = 0
var player_max_energy: int = 0
var enemy_energy: int = 0
var enemy_max_energy: int = 0

var cards_played_count: int = 0


func get_team_creatures(team: String) -> Array[CreatureInstance]:
	return player_creatures if team == TEAM_PLAYER else enemy_creatures


func get_enemy_team(team: String) -> String:
	return TEAM_ENEMY if team == TEAM_PLAYER else TEAM_PLAYER


func get_alive_creatures(team: String) -> Array[CreatureInstance]:
	var alive: Array[CreatureInstance] = []
	for c in get_team_creatures(team):
		if c.is_alive():
			alive.append(c)
	return alive


func get_creature_by_id(creature_id: String) -> CreatureInstance:
	for c in player_creatures:
		if c.id == creature_id:
			return c
	for c in enemy_creatures:
		if c.id == creature_id:
			return c
	return null


func get_deck(team: String) -> DeckManager:
	return player_deck if team == TEAM_PLAYER else enemy_deck


func get_energy(team: String) -> int:
	return player_energy if team == TEAM_PLAYER else enemy_energy


func set_energy(team: String, value: int) -> void:
	if team == TEAM_PLAYER:
		player_energy = maxi(0, value)
	else:
		enemy_energy = maxi(0, value)


func get_max_energy(team: String) -> int:
	return player_max_energy if team == TEAM_PLAYER else enemy_max_energy


func set_max_energy(team: String, value: int) -> void:
	if team == TEAM_PLAYER:
		player_max_energy = value
	else:
		enemy_max_energy = value
