class_name GameState
extends RefCounted

const TEAM_PLAYER := "PLAYER"
const TEAM_ENEMY := "ENEMY"
const LAND_COUNT: int = 5
const DEFAULT_HERO_HP: int = 100

var stage: StageDef
var turn_number: int = 0
var active_team: String = TEAM_PLAYER
var winner: String = "" # "", "PLAYER", "ENEMY"

var player_hero_hp: int = DEFAULT_HERO_HP
var player_hero_max_hp: int = DEFAULT_HERO_HP
var enemy_hero_hp: int = DEFAULT_HERO_HP
var enemy_hero_max_hp: int = DEFAULT_HERO_HP

## Mỗi bên có đúng 5 ô Land (chứa CreatureInstance hoặc null)
var player_lands: Array = []
var enemy_lands: Array = []
## Trạng thái địa hình hạng nhất cho 5 ô Land mỗi phe
var player_land_states: Array[LandState] = []
var enemy_land_states: Array[LandState] = []
var player_enemy_hand_revealed_until_turn: int = 0
var enemy_enemy_hand_revealed_until_turn: int = 0

var player_deck: DeckManager
var enemy_deck: DeckManager

var cards_played_count: int = 0


func _init() -> void:
	player_lands.resize(LAND_COUNT)
	enemy_lands.resize(LAND_COUNT)
	player_land_states.clear()
	enemy_land_states.clear()
	for i in range(LAND_COUNT):
		player_lands[i] = null
		enemy_lands[i] = null
		player_land_states.append(LandState.new(TEAM_PLAYER, i))
		enemy_land_states.append(LandState.new(TEAM_ENEMY, i))


func get_lands(team: String) -> Array:
	return player_lands if team == TEAM_PLAYER else enemy_lands


func get_land_states(team: String) -> Array[LandState]:
	return player_land_states if team == TEAM_PLAYER else enemy_land_states


func get_land_state(team: String, land_index: int) -> LandState:
	if land_index < 0 or land_index >= LAND_COUNT:
		return null
	return get_land_states(team)[land_index]


func get_enemy_team(team: String) -> String:
	return TEAM_ENEMY if team == TEAM_PLAYER else TEAM_PLAYER


func get_creature_at(team: String, land_index: int) -> CreatureInstance:
	if land_index < 0 or land_index >= LAND_COUNT:
		return null
	var lands := get_lands(team)
	return lands[land_index] as CreatureInstance


func set_creature_at(team: String, land_index: int, inst: CreatureInstance) -> void:
	if land_index < 0 or land_index >= LAND_COUNT:
		return
	var lands := get_lands(team)
	lands[land_index] = inst
	if inst != null:
		inst.land_index = land_index


func get_alive_creatures(team: String) -> Array[CreatureInstance]:
	var alive: Array[CreatureInstance] = []
	for item in get_lands(team):
		var c := item as CreatureInstance
		if c != null and c.is_alive():
			alive.append(c)
	return alive


func get_empty_land_indices(team: String) -> Array[int]:
	var empty: Array[int] = []
	var lands := get_lands(team)
	for i in range(LAND_COUNT):
		var c := lands[i] as CreatureInstance
		if c == null or not c.is_alive():
			empty.append(i)
	return empty


func get_summonable_empty_land_indices(team: String) -> Array[int]:
	var out: Array[int] = []
	var lands := get_lands(team)
	for i in range(LAND_COUNT):
		var c := lands[i] as CreatureInstance
		var ls := get_land_state(team, i)
		if (c == null or not c.is_alive()) and (ls == null or not ls.is_sealed()):
			out.append(i)
	return out


func get_creature_by_id(creature_id: String) -> CreatureInstance:
	for item in player_lands:
		var c := item as CreatureInstance
		if c != null and c.id == creature_id:
			return c
	for item in enemy_lands:
		var c := item as CreatureInstance
		if c != null and c.id == creature_id:
			return c
	return null


func get_deck(team: String) -> DeckManager:
	return player_deck if team == TEAM_PLAYER else enemy_deck


func get_hero_hp(team: String) -> int:
	return player_hero_hp if team == TEAM_PLAYER else enemy_hero_hp


func get_hero_max_hp(team: String) -> int:
	return player_hero_max_hp if team == TEAM_PLAYER else enemy_hero_max_hp


func damage_hero(team: String, amount: int) -> int:
	if amount <= 0:
		return 0
	if team == TEAM_PLAYER:
		var before := player_hero_hp
		player_hero_hp = maxi(0, player_hero_hp - amount)
		return before - player_hero_hp
	else:
		var before := enemy_hero_hp
		enemy_hero_hp = maxi(0, enemy_hero_hp - amount)
		return before - enemy_hero_hp


func heal_hero(team: String, amount: int) -> int:
	if amount <= 0:
		return 0
	if team == TEAM_PLAYER:
		var before := player_hero_hp
		player_hero_hp = mini(player_hero_max_hp, player_hero_hp + amount)
		return player_hero_hp - before
	else:
		var before := enemy_hero_hp
		enemy_hero_hp = mini(enemy_hero_max_hp, enemy_hero_hp + amount)
		return enemy_hero_hp - before
