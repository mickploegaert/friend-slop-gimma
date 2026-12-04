class_name SlotMachineGame
extends RefCounted
## Three-reel slot machine with weighted symbols. Pays per bet:
## three of a kind (table below), any mix of BAR and 7 x4, two cherries x2,
## one cherry x1 (stake back). The return-to-player is exact and tested
## (see rtp()), about 96.7%. Three flamingos is the jackpot.

const Result := preload("res://systems/economy/economy.gd").Result

enum Symbol { CHERRY, LEMON, ORANGE, BELL, BAR, SEVEN, FLAMINGO }
const NAMES := ["Kers", "Citroen", "Sinaasappel", "Bel", "BAR", "Zeven", "Flamingo"]
const ICONS := ["cherry", "lemon", "orange", "bell", "bar", "seven", "flamingo"]
const WEIGHTS: Array[int] = [6, 6, 5, 4, 3, 2, 1]  # out of 27, same on every reel
const THREE_OF_A_KIND := [6, 7, 10, 15, 25, 50, 100]  # multiplier, stake included
const BETS := [5, 10, 25, 50, 100]
const MIXED_BAR_SEVEN := 4
enum Tier { NONE, PUSH, SMALL, BIG, JACKPOT }
const REELS := 3

signal spun(symbols: Array[int], payout: int)

var last_symbols: Array[int] = [Symbol.SEVEN, Symbol.SEVEN, Symbol.SEVEN]
var last_payout := 0
var rng: CasinoRng


func _init(random: CasinoRng = null) -> void:
	rng = random if random else CasinoRng.new()


static func multiplier(symbols: Array[int]) -> int:
	if symbols[0] == symbols[1] and symbols[1] == symbols[2]:
		return THREE_OF_A_KIND[symbols[0]]
	if symbols.all(func(x: int) -> bool: return x == Symbol.BAR or x == Symbol.SEVEN):
		return MIXED_BAR_SEVEN
	var cherries := symbols.count(Symbol.CHERRY)
	return 2 if cherries == 2 else (1 if cherries == 1 else 0)


## How loud the machine celebrates a result.
static func tier(symbols: Array[int]) -> Tier:
	var m := multiplier(symbols)
	if symbols.count(Symbol.FLAMINGO) == 3:
		return Tier.JACKPOT
	if m >= 15:
		return Tier.BIG
	return Tier.SMALL if m > 1 else (Tier.PUSH if m == 1 else Tier.NONE)


static func describe(symbols: Array[int]) -> String:
	if symbols[0] == symbols[1] and symbols[1] == symbols[2]:
		return "3x %s!" % NAMES[symbols[0]]
	if multiplier(symbols) == MIXED_BAR_SEVEN:
		return "BAR & zeven mix"
	match symbols.count(Symbol.CHERRY):
		2:
			return "Twee kersen"
		1:
			return "Een kers: inzet terug"
	return "Niets"


## Exact expected return per dollar bet, over all 27^3 outcomes.
static func rtp() -> float:
	var total_w := 0
	for w in WEIGHTS:
		total_w += w
	var expected := 0.0
	for a in WEIGHTS.size():
		for b in WEIGHTS.size():
			for c in WEIGHTS.size():
				var p := float(WEIGHTS[a] * WEIGHTS[b] * WEIGHTS[c]) / pow(total_w, 3)
				var s: Array[int] = [a, b, c]
				expected += p * multiplier(s)
	return expected


func spin(bet: int, forced: Array[int] = []) -> Result:
	if not bet in BETS:
		return Result.INVALID_AMOUNT
	var paid: Result = Economy.spend(bet, "Gokkast inzet", "casino_slots")
	if paid != Result.OK:
		return paid
	var symbols: Array[int] = []
	for i in REELS:
		symbols.append(forced[i] if forced.size() == REELS else rng.weighted(WEIGHTS))
	last_symbols = symbols
	last_payout = bet * multiplier(symbols)
	if last_payout > 0:
		Economy.earn(last_payout, "Gokkast: %s" % describe(symbols), "casino_slots")
	spun.emit(symbols, last_payout)
	return Result.OK
