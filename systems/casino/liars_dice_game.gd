class_name LiarsDiceGame
extends RefCounted
## Liar's Dice (GDD: saloon gambling). Pure rules, no UI, so it can be tested
## and later run on the co-op host.
##
## Every seat hides five dice under a cup. In turn, each seat raises the bid
## "at least Q dice show face F" (ones are wild and count for every face), or
## calls the previous bidder a liar. All cups are lifted: if the bid holds,
## the caller loses a die, otherwise the bidder does. A seat with no dice is
## out; the last seat with dice takes the pot. Seat 0 is the player.

signal bid_made(seat: int, quantity: int, face: int)
signal challenged(caller: int, bidder: int, actual: int, loser: int)
signal finished(winner: int)

const START_DICE := 5

var dice: Array = []  ## per seat: Array[int] of faces 1-6 (empty = out)
var names: PackedStringArray = []
var bluffiness: PackedFloat32Array = []  ## per AI seat: 0 honest .. 1 reckless
var turn := 0
var bid_quantity := 0  ## 0 = no bid yet this round
var bid_face := 0
var bidder := -1
var winner := -1
var rng := RandomNumberGenerator.new()


func _init(seat_names: PackedStringArray = ["You", "Hank", "Molly", "Silas"], seed := -1) -> void:
	names = seat_names
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	for i in names.size():
		dice.append([])
		bluffiness.append(rng.randf_range(0.1, 0.6))
	for i in names.size():
		for d in START_DICE:
			dice[i].append(0)
	roll_all()


func roll_all() -> void:
	for seat in dice.size():
		for d in dice[seat].size():
			dice[seat][d] = rng.randi_range(1, 6)
	bid_quantity = 0
	bid_face = 0
	bidder = -1


func seats_in() -> Array:
	var list := []
	for i in dice.size():
		if not dice[i].is_empty():
			list.append(i)
	return list


func total_dice() -> int:
	var n := 0
	for d in dice:
		n += d.size()
	return n


## How many dice on the whole table count for `face` (ones are wild).
func count_face(face: int) -> int:
	var n := 0
	for d in dice:
		for v in d:
			if v == face or (v == 1 and face != 1):
				n += 1
	return n


## A new bid must raise the quantity, or keep it and raise the face.
func is_valid_bid(quantity: int, face: int) -> bool:
	if face < 1 or face > 6 or quantity < 1 or quantity > total_dice():
		return false
	return quantity > bid_quantity or (quantity == bid_quantity and face > bid_face)


func bid(seat: int, quantity: int, face: int) -> bool:
	if seat != turn or winner >= 0 or not is_valid_bid(quantity, face):
		return false
	bid_quantity = quantity
	bid_face = face
	bidder = seat
	bid_made.emit(seat, quantity, face)
	turn = next_seat(seat)
	return true


## Calls the last bid a lie. Returns the seat that lost a die (-1 if not allowed).
func call_liar(seat: int) -> int:
	if seat != turn or bidder < 0 or winner >= 0:
		return -1
	var actual := count_face(bid_face)
	var loser := seat if actual >= bid_quantity else bidder
	(dice[loser] as Array).pop_back()
	challenged.emit(seat, bidder, actual, loser)
	var left := seats_in()
	if left.size() == 1:
		winner = left[0]
		finished.emit(winner)
		return loser
	roll_all()
	turn = loser if not dice[loser].is_empty() else next_seat(loser)
	return loser


func next_seat(seat: int) -> int:
	for k in range(1, dice.size() + 1):
		var s := (seat + k) % dice.size()
		if not dice[s].is_empty():
			return s
	return seat


## The AI's move for `seat`: {"call": true} or {"quantity": q, "face": f}.
## It knows its own dice and expects 1/3 of the unseen dice to match a face
## (the face itself or a wild one); bluffers push past that expectation.
func ai_move(seat: int) -> Dictionary:
	var own: Array = dice[seat]
	var unseen := total_dice() - own.size()
	var expect := func(face: int) -> float:
		var mine := 0
		for v in own:
			if v == face or (v == 1 and face != 1):
				mine += 1
		return mine + unseen * (1.0 / 6.0 if face == 1 else 1.0 / 3.0)
	if bidder >= 0:
		var margin: float = bid_quantity - expect.call(bid_face)
		if margin > 1.2 + bluffiness[seat] * 1.5 or bid_quantity >= total_dice():
			return {"call": true}
	# Best face to bid: the one we hold most of.
	var best_face := 2
	var best := -1.0
	for f in range(2, 7):
		var e: float = expect.call(f) + rng.randf() * bluffiness[seat]
		if e > best:
			best = e
			best_face = f
	var q := maxi(1, floori(best))
	if not is_valid_bid(q, best_face):
		q = bid_quantity + (0 if best_face > bid_face else 1)
	if not is_valid_bid(q, best_face):
		return {"call": true}
	if q - expect.call(best_face) > 2.0 + bluffiness[seat] * 2.0 and bidder >= 0:
		return {"call": true}
	return {"quantity": q, "face": best_face}
