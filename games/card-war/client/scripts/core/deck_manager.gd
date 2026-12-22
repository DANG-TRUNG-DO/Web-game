class_name DeckManager
extends RefCounted

const HAND_LIMIT: int = 7

var draw_pile: Array[CardDef] = []
var hand: Array[CardDef] = []
var discard_pile: Array[CardDef] = []
var _rng: RandomNumberGenerator


func _init(initial_cards: Array[CardDef] = [], rng: RandomNumberGenerator = null) -> void:
	_rng = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	reset(initial_cards)


func reset(initial_cards: Array[CardDef]) -> void:
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	for c in initial_cards:
		draw_pile.append(c)
	shuffle_draw_pile()


func shuffle_draw_pile() -> void:
	var n := draw_pile.size()
	for i in range(n - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := draw_pile[i]
		draw_pile[i] = draw_pile[j]
		draw_pile[j] = tmp


func draw(count: int) -> Array[CardDef]:
	var drawn: Array[CardDef] = []
	for _i in range(count):
		if hand.size() >= HAND_LIMIT:
			break
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			_recycle_discard_into_draw()
		if draw_pile.is_empty():
			break
		var card: CardDef = draw_pile.pop_back()
		hand.append(card)
		drawn.append(card)
	return drawn


func discard_from_hand(hand_index: int) -> CardDef:
	if hand_index < 0 or hand_index >= hand.size():
		return null
	var card: CardDef = hand[hand_index]
	hand.remove_at(hand_index)
	discard_pile.append(card)
	return card


func add_to_hand_or_discard(card: CardDef) -> bool:
	if card == null:
		return false
	if hand.size() >= HAND_LIMIT:
		discard_pile.append(card)
		return true
	hand.append(card)
	return false


func _recycle_discard_into_draw() -> void:
	for c in discard_pile:
		draw_pile.append(c)
	discard_pile.clear()
	shuffle_draw_pile()
