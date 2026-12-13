class_name StageDef
extends Resource

@export var code: String = ""
@export var display_name: String = ""
@export var difficulty: String = "NOVICE" # NOVICE, CHALLENGER, BOSS
@export var enemy_creatures: PackedStringArray = PackedStringArray()
@export var enemy_deck: PackedStringArray = PackedStringArray()
@export var reward_exp: int = 50
@export var reward_gold: int = 30
@export var subtitle: String = ""


static func from_dict(d: Dictionary) -> StageDef:
	var res := StageDef.new()
	res.code = str(d.get("code", ""))
	res.display_name = str(d.get("name", d.get("displayName", res.code)))
	res.difficulty = str(d.get("difficulty", "NOVICE"))
	res.subtitle = str(d.get("subtitle", ""))
	res.reward_exp = int(d.get("rewardExp", d.get("reward_exp", 50)))
	res.reward_gold = int(d.get("rewardGold", d.get("reward_gold", 30)))

	var creatures_arr: Array = d.get("enemyCreatures", d.get("enemy_creatures", []))
	var c_packed := PackedStringArray()
	for c in creatures_arr:
		c_packed.append(str(c))
	res.enemy_creatures = c_packed

	var deck_arr: Array = d.get("enemyDeck", d.get("enemy_deck", []))
	var d_packed := PackedStringArray()
	for card in deck_arr:
		d_packed.append(str(card))
	res.enemy_deck = d_packed
	return res
