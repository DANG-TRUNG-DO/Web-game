class_name CatalogData
extends RefCounted

## Built-in offline catalog matching the Card War Backend seed schema (Phase 2).
## 5 Creatures, 15 Cards (Attack / Spell-Status / Buff-Heal), 3 PvE Stages.

var creatures: Dictionary = {} # code -> CreatureDef
var cards: Dictionary = {} # code -> CardDef
var stages: Array[StageDef] = []


func _init() -> void:
	load_default_catalog()


func load_default_catalog() -> void:
	creatures.clear()
	cards.clear()
	stages.clear()

	for c_dict in _default_creatures():
		var c := CreatureDef.from_dict(c_dict)
		creatures[c.code] = c

	for card_dict in _default_cards():
		var card := CardDef.from_dict(card_dict)
		cards[card.code] = card

	for s_dict in _default_stages():
		stages.append(StageDef.from_dict(s_dict))


func get_creature(code: String) -> CreatureDef:
	return creatures.get(code, null)


func get_card(code: String) -> CardDef:
	return cards.get(code, null)


func get_stage(code: String) -> StageDef:
	for s in stages:
		if s.code == code:
			return s
	return stages[0] if not stages.is_empty() else null


func get_default_player_creatures() -> Array[CreatureDef]:
	return [
		get_creature("corn_knight"),
		get_creature("flame_imp"),
		get_creature("plains_pup"),
	]


func get_default_player_deck() -> Array[CardDef]:
	var codes := [
		"atk_claw_swipe", "atk_claw_swipe",
		"atk_corn_smash", "atk_corn_smash",
		"atk_pierce_fang",
		"atk_flame_rush",
		"atk_vampiric_bite",
		"spl_fireball", "spl_fireball",
		"spl_meteor_rain",
		"spl_zap_bolt",
		"buf_honey_heal", "buf_honey_heal",
		"buf_bark_shield",
		"buf_battle_cry",
	]
	return build_card_list(codes)


func build_creature_list(codes: PackedStringArray) -> Array[CreatureDef]:
	var out: Array[CreatureDef] = []
	for code in codes:
		var def := get_creature(code)
		if def != null:
			out.append(def)
	return out


func build_card_list(codes: Array) -> Array[CardDef]:
	var out: Array[CardDef] = []
	for code in codes:
		var def := get_card(str(code))
		if def != null:
			out.append(def)
	return out


static func _default_creatures() -> Array:
	return [
		{
			"code": "corn_knight",
			"name": "Kernel Knight",
			"faction": "CORN",
			"baseHp": 44,
			"baseAtk": 8,
			"baseDef": 3,
			"rarity": "RARE",
			"spriteKey": "corn_knight",
			"passiveCode": "TOUGH_HUSK",
			"passiveDescription": "Starts battle with 6 Shield.",
		},
		{
			"code": "flame_imp",
			"name": "Ember Imp",
			"faction": "FLAME",
			"baseHp": 34,
			"baseAtk": 11,
			"baseDef": 1,
			"rarity": "COMMON",
			"spriteKey": "flame_imp",
			"passiveCode": "BLAZING_AURA",
			"passiveDescription": "+2 bonus damage with Attack cards.",
		},
		{
			"code": "swamp_toad",
			"name": "Bog Ribbit",
			"faction": "SWAMP",
			"baseHp": 40,
			"baseAtk": 7,
			"baseDef": 2,
			"rarity": "COMMON",
			"spriteKey": "swamp_toad",
			"passiveCode": "VENOM_SKIN",
			"passiveDescription": "Attackers take Poison (3 dmg, 1 turn).",
		},
		{
			"code": "plains_pup",
			"name": "Clover Pup",
			"faction": "PLAINS",
			"baseHp": 38,
			"baseAtk": 8,
			"baseDef": 2,
			"rarity": "COMMON",
			"spriteKey": "plains_pup",
			"passiveCode": "PACK_SPIRIT",
			"passiveDescription": "Heals 3 HP at the start of its team's turn.",
		},
		{
			"code": "flame_drake",
			"name": "Cinder Drake",
			"faction": "FLAME",
			"baseHp": 48,
			"baseAtk": 10,
			"baseDef": 2,
			"rarity": "EPIC",
			"spriteKey": "flame_drake",
			"passiveCode": "PYRO_SCALE",
			"passiveDescription": "Starts battle with +2 ATK.",
		},
	]


static func _default_cards() -> Array:
	return [
		# --- ATTACK / STRIKE (5) ---
		{
			"code": "atk_claw_swipe",
			"name": "Claw Swipe",
			"cardType": "ATTACK",
			"energyCost": 1,
			"power": 4,
			"rarity": "COMMON",
			"description": "Strike 1 enemy for 4 + ATK damage.",
			"effect": {"target": "SINGLE_ENEMY"},
		},
		{
			"code": "atk_corn_smash",
			"name": "Cob Crusher",
			"cardType": "ATTACK",
			"energyCost": 2,
			"power": 8,
			"rarity": "COMMON",
			"description": "Heavy strike for 8 + ATK damage.",
			"effect": {"target": "SINGLE_ENEMY"},
		},
		{
			"code": "atk_pierce_fang",
			"name": "Venom Fang",
			"cardType": "ATTACK",
			"energyCost": 2,
			"power": 5,
			"rarity": "RARE",
			"description": "Deal 5 + ATK damage and Poison (4/turn, 2T).",
			"effect": {"target": "SINGLE_ENEMY", "status": "POISON", "status_turns": 2, "status_value": 4},
		},
		{
			"code": "atk_flame_rush",
			"name": "Blaze Charge",
			"cardType": "ATTACK",
			"energyCost": 3,
			"power": 10,
			"rarity": "RARE",
			"description": "Deal 10 + ATK damage and Burn (5/turn, 2T).",
			"effect": {"target": "SINGLE_ENEMY", "status": "BURN", "status_turns": 2, "status_value": 5},
		},
		{
			"code": "atk_vampiric_bite",
			"name": "Leech Bite",
			"cardType": "ATTACK",
			"energyCost": 2,
			"power": 5,
			"rarity": "RARE",
			"description": "Deal 5 + ATK damage; attacker heals 5 HP.",
			"effect": {"target": "SINGLE_ENEMY", "lifesteal": 5},
		},
		# --- SPELL / AoE / STATUS (5) ---
		{
			"code": "spl_fireball",
			"name": "Cartoon Fireball",
			"cardType": "SPELL",
			"energyCost": 2,
			"power": 12,
			"rarity": "COMMON",
			"description": "Deal 12 dmg to 1 enemy & Burn (4/turn, 2T).",
			"effect": {"target": "SINGLE_ENEMY", "status": "BURN", "status_turns": 2, "status_value": 4},
		},
		{
			"code": "spl_meteor_rain",
			"name": "Popcorn Meteor",
			"cardType": "SPELL",
			"energyCost": 3,
			"power": 9,
			"rarity": "EPIC",
			"description": "Blast ALL enemies for 9 damage each.",
			"effect": {"target": "ALL_ENEMIES"},
		},
		{
			"code": "spl_toxic_cloud",
			"name": "Swamp Miasma",
			"cardType": "SPELL",
			"energyCost": 2,
			"power": 5,
			"rarity": "RARE",
			"description": "Deal 5 dmg & Poison ALL enemies (3/turn, 2T).",
			"effect": {"target": "ALL_ENEMIES", "status": "POISON", "status_turns": 2, "status_value": 3},
		},
		{
			"code": "spl_zap_bolt",
			"name": "Spark Zap",
			"cardType": "SPELL",
			"energyCost": 1,
			"power": 7,
			"rarity": "COMMON",
			"description": "Deal 7 damage to 1 enemy and draw 1 card.",
			"effect": {"target": "SINGLE_ENEMY", "draw": 1},
		},
		{
			"code": "spl_acid_splash",
			"name": "Ooze Splash",
			"cardType": "SPELL",
			"energyCost": 3,
			"power": 14,
			"rarity": "RARE",
			"description": "Deal 14 armor-piercing damage to 1 enemy.",
			"effect": {"target": "SINGLE_ENEMY", "armor_pierce": true},
		},
		# --- BUFF / HEAL (5) ---
		{
			"code": "buf_honey_heal",
			"name": "Meadow Nectar",
			"cardType": "BUFF",
			"energyCost": 1,
			"power": 0,
			"rarity": "COMMON",
			"description": "Restore 10 HP to 1 ally.",
			"effect": {"target": "SINGLE_ALLY", "heal": 10},
		},
		{
			"code": "buf_bark_shield",
			"name": "Husky Shield",
			"cardType": "BUFF",
			"energyCost": 1,
			"power": 0,
			"rarity": "COMMON",
			"description": "Grant 10 Shield to 1 ally.",
			"effect": {"target": "SINGLE_ALLY", "shield": 10},
		},
		{
			"code": "buf_battle_cry",
			"name": "War Horn",
			"cardType": "BUFF",
			"energyCost": 2,
			"power": 0,
			"rarity": "RARE",
			"description": "Grant +4 ATK to 1 ally for the battle.",
			"effect": {"target": "SINGLE_ALLY", "atk_buff": 4},
		},
		{
			"code": "buf_team_bloom",
			"name": "Sunbeam Chorus",
			"cardType": "BUFF",
			"energyCost": 3,
			"power": 0,
			"rarity": "EPIC",
			"description": "Heal ALL allies 7 HP and grant 5 Shield.",
			"effect": {"target": "ALL_ALLIES", "heal": 7, "shield": 5},
		},
		{
			"code": "buf_tactical_prep",
			"name": "Clever Plan",
			"cardType": "BUFF",
			"energyCost": 1,
			"power": 0,
			"rarity": "COMMON",
			"description": "Draw 2 cards immediately.",
			"effect": {"target": "NONE", "draw": 2},
		},
	]


static func _default_stages() -> Array:
	return [
		{
			"code": "stage_novice",
			"name": "Meadow Skirmish",
			"difficulty": "NOVICE",
			"subtitle": "Warm up against a friendly meadow squad.",
			"enemyCreatures": ["plains_pup", "swamp_toad", "flame_imp"],
			"enemyDeck": [
				"atk_claw_swipe", "atk_claw_swipe", "atk_claw_swipe",
				"atk_corn_smash", "atk_corn_smash",
				"spl_zap_bolt", "spl_zap_bolt",
				"spl_fireball",
				"buf_honey_heal", "buf_honey_heal",
				"buf_bark_shield", "buf_bark_shield",
				"atk_vampiric_bite", "buf_tactical_prep", "spl_toxic_cloud",
			],
			"rewardExp": 50,
			"rewardGold": 30,
		},
		{
			"code": "stage_challenger",
			"name": "Swamp Showdown",
			"difficulty": "CHALLENGER",
			"subtitle": "Watch out for Poison clouds and armored knights!",
			"enemyCreatures": ["corn_knight", "swamp_toad", "flame_imp"],
			"enemyDeck": [
				"atk_claw_swipe", "atk_claw_swipe",
				"atk_corn_smash", "atk_corn_smash",
				"atk_pierce_fang", "atk_pierce_fang",
				"spl_toxic_cloud", "spl_toxic_cloud",
				"spl_fireball", "spl_acid_splash",
				"buf_honey_heal", "buf_bark_shield",
				"buf_battle_cry", "buf_team_bloom", "atk_vampiric_bite",
			],
			"rewardExp": 90,
			"rewardGold": 60,
		},
		{
			"code": "stage_boss",
			"name": "Volcano Finale",
			"difficulty": "BOSS",
			"subtitle": "Cinder Drake leads an explosive flame assault!",
			"enemyCreatures": ["corn_knight", "flame_drake", "swamp_toad"],
			"enemyDeck": [
				"atk_corn_smash", "atk_corn_smash",
				"atk_flame_rush", "atk_flame_rush",
				"atk_pierce_fang",
				"spl_fireball", "spl_fireball",
				"spl_meteor_rain", "spl_meteor_rain",
				"spl_acid_splash",
				"buf_honey_heal", "buf_bark_shield",
				"buf_battle_cry", "buf_team_bloom", "buf_tactical_prep",
			],
			"rewardExp": 150,
			"rewardGold": 110,
		},
	]
