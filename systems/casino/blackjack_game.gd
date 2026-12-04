class_name BlackjackGame
extends RefCounted
## Blackjack rules (no UI). 6-deck shoe, dealer stands on all 17s, dealer peeks
## for blackjack (insurance offered on an ace), blackjack pays 3:2.
## Up to SPOTS betting spots per round (multi-hand). Per spot: a main bet and
## optional side bets Perfect Pairs and 21+3, settled right after the deal.
## Hands: hit, stand, double (first two cards, also after a split), split equal
## values up to MAX_HANDS per spot (split aces get one card each).
## Money: everything is taken when it is placed (deal, double, split,
## insurance) and paid on settlement, all through Economy, so leaving the table
## can never avoid a loss. Every step is appended to `events`; the 3D table
## replays that log, so the visuals always show exactly what was decided.
## Cards are ints 0..51: rank = card % 13 (0 = ace .. 12 = king), suit = card / 13.

const Result := preload("res://systems/economy/economy.gd").Result

enum State { BETTING, INSURANCE, PLAYER_TURN, FINISHED }
enum Outcome { NONE, PLAYER_BLACKJACK, PLAYER_WIN, DEALER_BUST, PUSH, DEALER_WIN, PLAYER_BUST, DEALER_BLACKJACK }

const SPOTS := 3
const MAX_HANDS := 4  ## per spot, after re-splitting
const MIN_BET := 10
const MAX_BET := 500
const BET_STEP := 10  ## keeps 3:2 and insurance (half the bet) whole
const SIDE_MAX := 100
const SIDE_STEP := 5
const DECKS := 6
const RESHUFFLE_BELOW := 78  ## cards left in the shoe (~25%)
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["♠", "♥", "♦", "♣"]
## Side bet pay tables ("to 1"): [name, multiplier to 1]
const PERFECT_PAIRS := {"perfect": ["Perfect pair", 25], "colored": ["Gekleurd paar", 12], "mixed": ["Gemengd paar", 6]}
const TWENTY_ONE_3 := {"suited_trips": ["Drie gelijke, zelfde kleur", 100], "straight_flush": ["Straight flush", 40],
	"trips": ["Drie gelijke", 30], "straight": ["Straat", 10], "flush": ["Flush", 5]}


## One hand of cards with its own bet (a split makes more of these per spot).
class Hand:
	var cards: Array[int] = []
	var bet := 0
	var doubled := false
	var split := false  ## made by splitting (21 is then not a blackjack)
	var done := false
	var outcome := Outcome.NONE
	var payout := 0  ## paid back on settlement, stake included


## One betting spot: main bet, side bets and its hands.
class Spot:
	var index := 0
	var bet := 0
	var pairs_bet := 0
	var trips_bet := 0  ## 21+3
	var insurance := 0
	var hands: Array = []  ## of Hand
	var pairs_result := ""  ## key of PERFECT_PAIRS or ""
	var trips_result := ""  ## key of TWENTY_ONE_3 or ""
	var side_payout := 0


signal changed

var state := State.BETTING
var spots: Array = []  ## of Spot, in play order
var dealer: Array[int] = []
var shoe: Array[int] = []
var active_spot := 0
var active_hand := 0
var events: Array[Dictionary] = []  ## visual log of this round (see header)
var insurance_payout := 0
var rng: CasinoRng
var _stacked := false  # tests: keep the stacked shoe


func _init(random: CasinoRng = null) -> void:
	rng = random if random else CasinoRng.new()
	_reshuffle()


# ---------------------------------------------------------------- rules

static func card_value(card: int) -> int:
	var r := card % 13
	return 11 if r == 0 else mini(r + 1, 10)


static func hand_value(cards: Array[int]) -> int:
	var total := 0
	var aces := 0
	for c in cards:
		total += card_value(c)
		if c % 13 == 0:
			aces += 1
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total


## True if an ace is still counted as 11.
static func is_soft(cards: Array[int]) -> bool:
	var hard := 0
	var has_ace := false
	for c in cards:
		hard += 1 if c % 13 == 0 else card_value(c)
		has_ace = has_ace or c % 13 == 0
	return has_ace and hard + 10 <= 21


static func is_blackjack(cards: Array[int]) -> bool:
	return cards.size() == 2 and hand_value(cards) == 21


static func card_name(card: int) -> String:
	return RANKS[card % 13] + SUITS[card / 13]


static func is_red(card: int) -> bool:
	return card / 13 in [1, 2]


## Perfect Pairs on the first two cards: "perfect" (same card), "colored"
## (same colour, other suit), "mixed" (other colour), "" = no pair.
static func pairs_kind(a: int, b: int) -> String:
	if a % 13 != b % 13:
		return ""
	if a / 13 == b / 13:
		return "perfect"
	return "colored" if is_red(a) == is_red(b) else "mixed"


## 21+3: the player's two cards + the dealer's up card as a poker hand.
static func trips_kind(cards: Array[int]) -> String:
	var ranks: Array[int] = []
	var suits := {}
	for c in cards:
		ranks.append(c % 13)
		suits[c / 13] = true
	ranks.sort()
	var flush := suits.size() == 1
	var trips := ranks[0] == ranks[2]
	var straight := not trips and ranks[0] != ranks[1] and ranks[1] != ranks[2] and \
		(ranks[2] - ranks[0] == 2 or ranks == [0, 11, 12])  # Q-K-A counts, ace low too
	if trips:
		return "suited_trips" if flush else "trips"
	if straight:
		return "straight_flush" if flush else "straight"
	return "flush" if flush else ""


func valid_bet(amount: int) -> bool:
	return amount >= MIN_BET and amount <= MAX_BET and amount % BET_STEP == 0


func valid_side(amount: int) -> bool:
	return amount == 0 or (amount >= SIDE_STEP and amount <= SIDE_MAX and amount % SIDE_STEP == 0)


func hand() -> Hand:
	if state != State.PLAYER_TURN or active_spot >= spots.size():
		return null
	return spots[active_spot].hands[active_hand]


func can_double() -> bool:
	var h := hand()
	return h != null and h.cards.size() == 2 and not h.doubled and not (h.split and h.cards[0] % 13 == 0) and Economy.can_afford(h.bet)


func can_split() -> bool:
	var h := hand()
	return h != null and h.cards.size() == 2 and card_value(h.cards[0]) == card_value(h.cards[1]) \
		and spots[active_spot].hands.size() < MAX_HANDS and Economy.can_afford(h.bet)


## Total money on the table right now (all bets of this round).
func total_staked() -> int:
	var t := 0
	for s: Spot in spots:
		t += s.pairs_bet + s.trips_bet + s.insurance
		for h: Hand in s.hands:
			t += h.bet
	return t


## Total paid back this round (stake included).
func total_paid() -> int:
	var t := insurance_payout
	for s: Spot in spots:
		t += s.side_payout
		for h: Hand in s.hands:
			t += h.payout
	return t


# ---------------------------------------------------------------- actions

## bets: one Dictionary per spot you play, {"spot": 0..2, "bet", "pairs", "trips"}.
func deal(bets: Array) -> Result:
	if state in [State.PLAYER_TURN, State.INSURANCE] or bets.is_empty() or bets.size() > SPOTS:
		return Result.INVALID_AMOUNT
	var total := 0
	var used := {}
	for b: Dictionary in bets:
		var i := int(b.get("spot", 0))
		if i < 0 or i >= SPOTS or used.has(i) or not valid_bet(int(b.get("bet", 0))) \
				or not valid_side(int(b.get("pairs", 0))) or not valid_side(int(b.get("trips", 0))):
			return Result.INVALID_AMOUNT
		used[i] = true
		total += int(b.bet) + int(b.get("pairs", 0)) + int(b.get("trips", 0))
	var paid: Result = Economy.spend(total, "Blackjack inzet", "casino_blackjack")
	if paid != Result.OK:
		return paid
	if shoe.size() < RESHUFFLE_BELOW and not _stacked:
		_reshuffle()
	spots.clear()
	dealer.clear()
	events.clear()
	insurance_payout = 0
	var sorted := bets.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.spot) < int(b.spot))
	for b: Dictionary in sorted:
		var s := Spot.new()
		s.index = int(b.spot)
		s.bet = int(b.bet)
		s.pairs_bet = int(b.get("pairs", 0))
		s.trips_bet = int(b.get("trips", 0))
		var h := Hand.new()
		h.bet = s.bet
		s.hands.append(h)
		spots.append(s)
	events.append({"type": "bets"})
	# Real order: one card to every spot, dealer up card, second round, hole card.
	for round_i in 2:
		for s: Spot in spots:
			_give(s, 0)
		var c := _draw()
		dealer.append(c)
		events.append({"type": "dealer_card", "card": c, "hidden": round_i == 1})
	_settle_side_bets()
	if dealer[0] % 13 == 0:
		state = State.INSURANCE
		events.append({"type": "insurance_offer"})
	else:
		_peek()
	changed.emit()
	return Result.OK


## Answer the insurance question (dealer shows an ace): insure = half of each
## spot's bet, pays 2:1 if the dealer has blackjack.
func insurance(insure: bool) -> Result:
	if state != State.INSURANCE:
		return Result.INVALID_AMOUNT
	if insure:
		var cost := 0
		for s: Spot in spots:
			cost += s.bet / 2
		var paid: Result = Economy.spend(cost, "Blackjack verzekering", "casino_blackjack")
		if paid != Result.OK:
			return paid
		for s: Spot in spots:
			s.insurance = s.bet / 2
		events.append({"type": "insured"})
	_peek()
	changed.emit()
	return Result.OK


func hit() -> bool:
	var h := hand()
	if h == null:
		return false
	_give(spots[active_spot], active_hand)
	var v := hand_value(h.cards)
	if v >= 21:
		h.done = true
		_advance()
	changed.emit()
	return true


func stand() -> bool:
	var h := hand()
	if h == null:
		return false
	h.done = true
	events.append({"type": "stand", "spot": spots[active_spot].index, "hand": active_hand})
	_advance()
	changed.emit()
	return true


func double_down() -> Result:
	var h := hand()
	if h == null or h.cards.size() != 2 or h.doubled or (h.split and h.cards[0] % 13 == 0):
		return Result.INVALID_AMOUNT
	var paid: Result = Economy.spend(h.bet, "Blackjack verdubbeling", "casino_blackjack")
	if paid != Result.OK:
		return paid
	h.bet *= 2
	h.doubled = true
	events.append({"type": "double", "spot": spots[active_spot].index, "hand": active_hand, "amount": h.bet / 2})
	_give(spots[active_spot], active_hand)
	h.done = true
	_advance()
	changed.emit()
	return Result.OK


func split() -> Result:
	var h := hand()
	if h == null or h.cards.size() != 2 or card_value(h.cards[0]) != card_value(h.cards[1]) \
			or spots[active_spot].hands.size() >= MAX_HANDS:
		return Result.INVALID_AMOUNT
	var paid: Result = Economy.spend(h.bet, "Blackjack splitsen", "casino_blackjack")
	if paid != Result.OK:
		return paid
	var s: Spot = spots[active_spot]
	var n := Hand.new()
	n.bet = h.bet
	n.split = true
	h.split = true
	n.cards.append(h.cards.pop_back())
	s.hands.insert(active_hand + 1, n)
	events.append({"type": "split", "spot": s.index, "hand": active_hand, "amount": h.bet})
	var aces := h.cards[0] % 13 == 0
	_give(s, active_hand)
	if aces:  # split aces: one card each, no more decisions
		_give(s, active_hand + 1)
		h.done = true
		n.done = true
	elif hand_value(h.cards) == 21:
		h.done = true
	_advance()
	changed.emit()
	return Result.OK


## Leaving the table mid-round: open hands are stood (no free exit), insurance declined.
func leave_table() -> void:
	if state == State.INSURANCE:
		insurance(false)
	while state == State.PLAYER_TURN:
		stand()


## Tests only: cards are drawn in the given order (first element first).
func stack_shoe(draw_order: Array) -> void:
	shoe.assign(draw_order)
	shoe.reverse()
	_stacked = true


# ---------------------------------------------------------------- internals

func _give(s: Spot, hand_i: int) -> void:
	var c := _draw()
	s.hands[hand_i].cards.append(c)
	events.append({"type": "card", "spot": s.index, "hand": hand_i, "card": c})


func _settle_side_bets() -> void:
	for s: Spot in spots:
		var cards: Array[int] = s.hands[0].cards
		if s.pairs_bet > 0:
			s.pairs_result = pairs_kind(cards[0], cards[1])
			if s.pairs_result != "":
				s.side_payout += s.pairs_bet * (1 + PERFECT_PAIRS[s.pairs_result][1])
		if s.trips_bet > 0:
			var three: Array[int] = [cards[0], cards[1], dealer[0]]
			s.trips_result = trips_kind(three)
			if s.trips_result != "":
				s.side_payout += s.trips_bet * (1 + TWENTY_ONE_3[s.trips_result][1])
		if s.pairs_bet > 0 or s.trips_bet > 0:
			events.append({"type": "side", "spot": s.index, "pairs": s.pairs_result, "trips": s.trips_result,
				"won": s.side_payout, "staked": s.pairs_bet + s.trips_bet})
		if s.side_payout > 0:
			Economy.earn(s.side_payout, "Blackjack side bet", "casino_blackjack")


## Dealer checks the hole card (only with an ace or a ten showing).
func _peek() -> void:
	var dbj := is_blackjack(dealer)
	if card_value(dealer[0]) >= 10:
		events.append({"type": "peek", "blackjack": dbj})
	for s: Spot in spots:
		if s.insurance > 0 and dbj:
			insurance_payout += s.insurance * 3
	if insurance_payout > 0:
		Economy.earn(insurance_payout, "Blackjack verzekering uitbetaald", "casino_blackjack")
	if dbj:
		_finish()
		return
	state = State.PLAYER_TURN
	active_spot = 0
	active_hand = 0
	for s: Spot in spots:  # naturals stand by themselves
		var h: Hand = s.hands[0]
		h.done = is_blackjack(h.cards)
	_advance(true)


## Moves to the next unfinished hand; when none is left the dealer plays.
func _advance(from_start := false) -> void:
	if not from_start and hand() != null and not hand().done:
		return
	while active_spot < spots.size():
		var s: Spot = spots[active_spot]
		while active_hand < s.hands.size():
			var h: Hand = s.hands[active_hand]
			if not h.done:
				if h.cards.size() == 1:  # second card of a split hand
					_give(s, active_hand)
					if hand_value(h.cards) == 21:
						h.done = true
						continue
				events.append({"type": "turn", "spot": s.index, "hand": active_hand})
				return
			active_hand += 1
		active_spot += 1
		active_hand = 0
	_finish()


func _finish() -> void:
	state = State.FINISHED
	events.append({"type": "reveal"})
	var dbj := is_blackjack(dealer)
	var needs_dealer := false
	for s: Spot in spots:
		for h: Hand in s.hands:
			if hand_value(h.cards) <= 21 and not (is_blackjack(h.cards) and not h.split):
				needs_dealer = true
	if needs_dealer and not dbj:
		while hand_value(dealer) < 17:  # stands on all 17s, soft included
			var c := _draw()
			dealer.append(c)
			events.append({"type": "dealer_card", "card": c, "hidden": false})
	var d := hand_value(dealer)
	var paid := 0
	for s: Spot in spots:
		for h: Hand in s.hands:
			var p := hand_value(h.cards)
			var natural := is_blackjack(h.cards) and not h.split
			if natural and dbj:
				h.outcome = Outcome.PUSH
			elif natural:
				h.outcome = Outcome.PLAYER_BLACKJACK
			elif dbj:
				h.outcome = Outcome.DEALER_BLACKJACK
			elif p > 21:
				h.outcome = Outcome.PLAYER_BUST
			elif d > 21:
				h.outcome = Outcome.DEALER_BUST
			elif p > d:
				h.outcome = Outcome.PLAYER_WIN
			elif p == d:
				h.outcome = Outcome.PUSH
			else:
				h.outcome = Outcome.DEALER_WIN
			match h.outcome:
				Outcome.PLAYER_BLACKJACK:
					h.payout = h.bet + h.bet * 3 / 2
				Outcome.PLAYER_WIN, Outcome.DEALER_BUST:
					h.payout = h.bet * 2
				Outcome.PUSH:
					h.payout = h.bet
				_:
					h.payout = 0
			paid += h.payout
	if paid > 0:
		Economy.earn(paid, "Blackjack uitbetaling", "casino_blackjack")
	events.append({"type": "settle"})


func _draw() -> int:
	if shoe.is_empty():
		_reshuffle()
	return shoe.pop_back()


func _reshuffle() -> void:
	shoe.clear()
	for d in DECKS:
		for c in 52:
			shoe.append(c)
	rng.shuffle(shoe)
	_stacked = false
