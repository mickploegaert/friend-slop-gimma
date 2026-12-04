class_name RouletteGame
extends RefCounted
## European roulette (single zero, 0..36). Bet keys:
##   outside: "red" "black" "even" "odd" "low" (1-18) "high" (19-36)  pay 1:1
##            "d1".."d3" dozens, "c1".."c3" columns (c1 = 1,4,7..)      pay 2:1
##   inside:  "n:17" straight 35:1, "sp:a-b" split 17:1 (a < b, neighbours),
##            "st:k" street of k,k+1,k+2 (k = 1,4..34) 11:1,
##            "co:a" corner a,a+1,a+3,a+4 (a % 3 != 0, a <= 32) 8:1
## Zero loses all outside bets. Every bet has the same house edge, 1/37.
## All bets are paid at spin() in one go and settled immediately via Economy;
## the UI only animates the already-decided result.

const Result := preload("res://systems/economy/economy.gd").Result

const RED := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
## Pocket order on a European wheel, clockwise from 0.
const WHEEL := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const CHIP_STEP := 5
const MAX_TOTAL_BET := 1000

signal changed

var bets := {}  # key -> amount (not paid until spin)
var last_number := -1
var last_payout := 0
var last_total_bet := 0
var history: Array[int] = []
var rng: CasinoRng


func _init(random: CasinoRng = null) -> void:
	rng = random if random else CasinoRng.new()


static func is_red(n: int) -> bool:
	return n in RED


static func color_of(n: int) -> String:
	return "green" if n == 0 else ("red" if is_red(n) else "black")


static func valid_key(key: String) -> bool:
	return not numbers(key).is_empty()


## The numbers a bet key covers (empty = invalid key).
static func numbers(key: String) -> Array[int]:
	var out: Array[int] = []
	match key:
		"red":
			out.assign(RED)
		"black":
			for n in range(1, 37):
				if not n in RED:
					out.append(n)
		"even", "odd":
			for n in range(1, 37):
				if (n % 2 == 0) == (key == "even"):
					out.append(n)
		"low", "high":
			out.assign(range(1, 19) if key == "low" else range(19, 37))
		"d1", "d2", "d3":
			var d := key.substr(1).to_int() - 1
			out.assign(range(d * 12 + 1, d * 12 + 13))
		"c1", "c2", "c3":
			out.assign(range(key.substr(1).to_int(), 37, 3))
	if not out.is_empty():
		return out
	var arg := key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"n":
			if arg.is_valid_int() and arg.to_int() >= 0 and arg.to_int() <= 36:
				out.append(arg.to_int())
		"sp":
			var a := arg.get_slice("-", 0)
			var b := arg.get_slice("-", 1)
			if a.is_valid_int() and b.is_valid_int() and _neighbours(a.to_int(), b.to_int()):
				out.assign([a.to_int(), b.to_int()])
		"st":
			if arg.is_valid_int() and arg.to_int() >= 1 and arg.to_int() <= 34 and arg.to_int() % 3 == 1:
				out.assign(range(arg.to_int(), arg.to_int() + 3))
		"co":
			var c := arg.to_int() if arg.is_valid_int() else -1
			if c >= 1 and c <= 32 and c % 3 != 0:
				out.assign([c, c + 1, c + 3, c + 4])
	return out


## Two numbers next to each other on the layout (0 touches 1, 2 and 3).
static func _neighbours(a: int, b: int) -> bool:
	if a >= b or a < 0 or b > 36:
		return false
	if a == 0:
		return b <= 3
	return (b == a + 1 and a % 3 != 0) or b == a + 3


## Win multiplier including the stake (0 = lost): pays 36/k for k numbers.
static func multiplier(key: String, n: int) -> int:
	var covered := numbers(key)
	return 36 / covered.size() if n in covered else 0


func total_bet() -> int:
	var t := 0
	for k in bets:
		t += bets[k]
	return t


func place_bet(key: String, amount: int) -> Result:
	if not valid_key(key) or amount <= 0 or amount % CHIP_STEP != 0:
		return Result.INVALID_AMOUNT
	if total_bet() + amount > MAX_TOTAL_BET:
		return Result.INVALID_AMOUNT
	if not Economy.can_afford(total_bet() + amount):
		return Result.INSUFFICIENT_FUNDS
	bets[key] = bets.get(key, 0) + amount
	changed.emit()
	return Result.OK


## Takes one bet back off the table (nothing was paid yet). Returns its amount.
func remove_bet(key: String) -> int:
	var amount: int = bets.get(key, 0)
	if bets.erase(key):
		changed.emit()
	return amount


func clear_bets() -> void:
	bets.clear()
	changed.emit()


## Pays all bets, spins, pays out. Returns the result code; number in last_number.
func spin(forced_number := -1) -> Result:
	var total := total_bet()
	if total <= 0:
		return Result.INVALID_AMOUNT
	var paid: Result = Economy.spend(total, "Roulette inzet", "casino_roulette")
	if paid != Result.OK:
		return paid
	var n := forced_number if forced_number >= 0 else rng.roll(37)
	var win := 0
	for k in bets:
		win += bets[k] * multiplier(k, n)
	last_number = n
	last_payout = win
	last_total_bet = total
	history.push_front(n)
	if history.size() > 12:
		history.pop_back()
	if win > 0:
		Economy.earn(win, "Roulette uitbetaling (%d)" % n, "casino_roulette")
	bets.clear()
	changed.emit()
	return Result.OK
