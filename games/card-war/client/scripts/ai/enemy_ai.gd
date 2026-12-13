class_name EnemyAI
extends RefCounted

## Picks legal, sensible actions for the AI team given current GameState & Energy.
## Prioritizes:
## 1) Healing / Shielding low-HP allies (< 55% HP)
## 2) Lethal or lowest-HP enemy elimination with Attack / Spell cards
## 3) AoE spells when 2+ player creatures are alive
## 4) Buffs / Draw cards when affordable


static func choose_next_action(state: GameState, team: String = GameState.TEAM_ENEMY) -> Dictionary:
	var deck := state.get_deck(team)
	var energy := state.get_energy(team)
	var allies := state.get_alive_creatures(team)
	var enemies := state.get_alive_creatures(state.get_enemy_team(team))

	if allies.is_empty() or enemies.is_empty() or deck.hand.is_empty():
		return {}

	var best_score: float = -1.0
	var best_action: Dictionary = {}

	var strongest_ally := _pick_highest_atk(allies)
	var wounded_ally := _pick_lowest_hp_ratio(allies)
	var weakest_enemy := _pick_lowest_hp(enemies)

	for i in range(deck.hand.size()):
		var card: CardDef = deck.hand[i]
		if card.energy_cost > energy:
			continue

		var target_mode := card.get_target_mode()
		var score := 0.0
		var attacker_id := strongest_ally.id if card.requires_attacker() else ""
		var target_id := ""

		if card.card_type == "ATTACK":
			target_id = weakest_enemy.id
			var expected_dmg := card.power + strongest_ally.atk
			if strongest_ally.def.passive_code == "BLAZING_AURA":
				expected_dmg += 2
			score = 40.0 + float(expected_dmg)
			if expected_dmg >= weakest_enemy.hp + weakest_enemy.shield:
				score += 50.0 # Prioritize lethal!
		elif card.card_type == "SPELL":
			if target_mode == "ALL_ENEMIES":
				score = 35.0 + float(card.power * enemies.size())
				if enemies.size() >= 2:
					score += 25.0
				if not str(card.effect.get("status", "")).is_empty():
					score += 12.0 * float(enemies.size())
			else:
				target_id = weakest_enemy.id
				score = 38.0 + float(card.power)
				if card.power >= weakest_enemy.hp + weakest_enemy.shield:
					score += 48.0
				if int(card.effect.get("draw", 0)) > 0:
					score += 8.0
		elif card.card_type == "BUFF":
			var heal_amt := int(card.effect.get("heal", 0))
			var shield_amt := int(card.effect.get("shield", 0))
			var atk_buff := int(card.effect.get("atk_buff", 0))
			var draw_amt := int(card.effect.get("draw", 0))

			if target_mode == "ALL_ALLIES":
				var avg_missing := 0.0
				for a in allies:
					avg_missing += float(a.max_hp - a.hp)
				score = 20.0 + avg_missing * 1.4 + float(shield_amt * allies.size())
				if wounded_ally.hp_ratio() < 0.65:
					score += 30.0
			elif target_mode == "SINGLE_ALLY":
				if heal_amt > 0:
					if wounded_ally.hp >= wounded_ally.max_hp:
						continue # Don't waste pure heal on full HP
					target_id = wounded_ally.id
					score = 30.0 + float(mini(heal_amt, wounded_ally.max_hp - wounded_ally.hp)) * 2.0
					if wounded_ally.hp_ratio() < 0.55:
						score += 45.0
				elif shield_amt > 0:
					target_id = wounded_ally.id
					score = 26.0 + float(shield_amt)
					if wounded_ally.hp_ratio() < 0.55:
						score += 30.0
				elif atk_buff > 0:
					target_id = strongest_ally.id
					score = 32.0 + float(atk_buff * 4)
			elif target_mode == "NONE" and draw_amt > 0:
				if deck.hand.size() >= DeckManager.HAND_LIMIT:
					continue
				score = 28.0 + float(draw_amt * 6)

		if score > best_score:
			best_score = score
			best_action = {
				"hand_index": i,
				"attacker_id": attacker_id,
				"target_id": target_id,
			}

	return best_action


static func _pick_highest_atk(creatures: Array[CreatureInstance]) -> CreatureInstance:
	var best := creatures[0]
	for c in creatures:
		if c.atk > best.atk:
			best = c
	return best


static func _pick_lowest_hp(creatures: Array[CreatureInstance]) -> CreatureInstance:
	var best := creatures[0]
	for c in creatures:
		if (c.hp + c.shield) < (best.hp + best.shield):
			best = c
	return best


static func _pick_lowest_hp_ratio(creatures: Array[CreatureInstance]) -> CreatureInstance:
	var best := creatures[0]
	for c in creatures:
		if c.hp_ratio() < best.hp_ratio():
			best = c
	return best
