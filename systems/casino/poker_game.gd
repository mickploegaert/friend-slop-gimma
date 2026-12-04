class_name PokerGame
extends RefCounted
## Five-card draw poker (agreed: poker after the dice). Pure rules, no UI.
## One hand: everyone antes, gets five cards, may swap up to three, then a
## single betting round (check/bet/call/fold, fixed bet size), showdown.
## Cards are ints 0..51: rank = c % 13 (0 = deuce .. 12 = ace), suit = c / 13.
## Seat 0 is the player.

const RANK_NAMES := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const SUITS := ["♣", "♦", "♥", "♠"]
const HAND_NAMES := ["High card", "Pair", "Two pair", "Three of a kind", "Straight", "Flush", "Full house", "Four of a kind", "Straight flush"]

var names: PackedStringArray
var hands: Array = []  ## per seat: Array[int]
var folded: Array = []
var pot := 0
var ante := 10
var bet_size := 20
var deck: Array = []
var rng := RandomNumberGenerator.new()


func _init(seat_names: PackedStringArray = ["You", "Hank", "Molly"], seed := -1) -> void:
	names = seat_names
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()


func deal() -> void:
	deck = range(52)
	for i in range(deck.size() - 1, 0, -1):  # Fisher-Yates with our rng
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	hands.clear()
	folded.clear()
	pot = ante * names.size()
	for s in names.size():
		hands.append([])
		folded.append(false)
		for k in 5:
			hands[s].append(deck.pop_back())


## Swaps the cards at `indices` (max 3) for new ones from the deck.
func draw(seat: int, indices: Array) -> void:
	for i in indices.slice(0, 3):
		hands[seat][i] = deck.pop_back()


static func card_name(c: int) -> String:
	return RANK_NAMES[c % 13] + SUITS[c / 13]


## Comparable score: [category, tie-breaker ranks...]; bigger wins.
static func evaluate(hand: Array) -> Array:
	var ranks := hand.map(func(c: int) -> int: return c % 13)
	ranks.sort()
	ranks.reverse()
	var counts := {}
	for r in ranks:
		counts[r] = counts.get(r, 0) + 1
	var groups := counts.keys()
	groups.sort_custom(func(a: int, b: int) -> bool: return counts[a] > counts[b] or (counts[a] == counts[b] and a > b))
	var flush: bool = hand.all(func(c: int) -> bool: return c / 13 == hand[0] / 13)
	var unique := counts.size() == 5
	var straight: bool = unique and (ranks[0] - ranks[4] == 4)
	if unique and ranks == [12, 3, 2, 1, 0]:  # the wheel: A-2-3-4-5
		straight = true
		groups = [3, 2, 1, 0, -1]
	var shape: Array = groups.map(func(r: int) -> int: return counts.get(r, 1))
	var cat := 0
	if straight and flush:
		cat = 8
	elif shape[0] == 4:
		cat = 7
	elif shape[0] == 3 and shape[1] == 2:
		cat = 6
	elif flush:
		cat = 5
	elif straight:
		cat = 4
	elif shape[0] == 3:
		cat = 3
	elif shape[0] == 2 and shape[1] == 2:
		cat = 2
	elif shape[0] == 2:
		cat = 1
	return [cat] + groups


static func beats(a: Array, b: Array) -> int:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return 1 if a[i] > b[i] else -1
	return 0


## AI draw: keep pairs and better, otherwise keep the two highest cards.
func ai_draw(seat: int) -> Array:
	var hand: Array = hands[seat]
	var score := evaluate(hand)
	if score[0] >= 4:
		return []
	var counts := {}
	for c in hand:
		counts[c % 13] = counts.get(c % 13, 0) + 1
	var swap := []
	for i in hand.size():
		if counts[hand[i] % 13] == 1:
			swap.append(i)
	if score[0] == 0:  # nothing: keep the two highest
		swap.sort_custom(func(a: int, b: int) -> bool: return hand[a] % 13 < hand[b] % 13)
		swap = swap.slice(0, 3)
	return swap.slice(0, 3)


## AI betting: strong hands bet/call, weak ones fold to a bet (sometimes bluff).
func ai_wants_in(seat: int, facing_bet: bool) -> bool:
	var cat: int = evaluate(hands[seat])[0]
	if cat >= 2:
		return true
	if cat == 1:
		return evaluate(hands[seat])[1] >= 7 or not facing_bet or rng.randf() < 0.5
	return rng.randf() < (0.12 if facing_bet else 0.3)


## Plays the betting round: `player_in` = the player bets/calls (true) or folds.
## Returns the winning seat; the pot goes to them.
func showdown(player_in: bool) -> int:
	if not player_in:
		folded[0] = true
	else:
		pot += bet_size
	for s in range(1, names.size()):
		if ai_wants_in(s, player_in):
			pot += bet_size
		else:
			folded[s] = true
	var best := -1
	for s in names.size():
		if folded[s]:
			continue
		if best < 0 or beats(evaluate(hands[s]), evaluate(hands[best])) > 0:
			best = s
	if best < 0:  # everybody folded: the last one to fold takes it
		best = names.size() - 1
	return best
