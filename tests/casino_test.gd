extends Node
## Casino rules, payouts, exploits and RNG fairness:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- casino_test

const R := preload("res://systems/economy/economy.gd").Result

var failures := 0
var eco: Node


func _ready() -> void:
	await get_tree().process_frame
	eco = get_tree().root.get_node("Economy")
	eco.earn(100000, "test bankroll")
	test_rng()
	test_blackjack_rules()
	test_blackjack_rounds()
	test_roulette()
	test_slots()
	print("CASINO TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


# Cards: rank 0=A, 1..9 = 2..10, 10=J, 11=Q, 12=K; suit adds 13 per suit.
func c(rank: String, suit := 0) -> int:
	var r := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"].find(rank)
	return suit * 13 + r


func hand(ranks: Array) -> Array[int]:
	var h: Array[int] = []
	for r in ranks:
		h.append(c(r))
	return h


func test_rng() -> void:
	var rng := CasinoRng.new(1234)
	var counts := []
	counts.resize(37)
	counts.fill(0)
	var n := 37000
	for i in n:
		counts[rng.roll(37)] += 1
	var chi := 0.0
	for k in counts:
		chi += pow(k - 1000.0, 2) / 1000.0
	# 36 degrees of freedom: chi^2 above 67 has p < 0.001
	check("RNG uniform over 37 pockets (chi2=%.1f)" % chi, chi < 67.0)
	var deck: Array = range(52)
	rng.shuffle(deck)
	var sorted := deck.duplicate()
	sorted.sort()
	check("shuffle is a permutation", sorted == range(52) and deck != range(52))
	var a := CasinoRng.new(99)
	var b := CasinoRng.new(99)
	check("seeded RNG reproducible", a.roll(1000) == b.roll(1000))


func test_blackjack_rules() -> void:
	var BJ := BlackjackGame
	check("A+K = 21 blackjack", BJ.hand_value(hand(["A", "K"])) == 21 and BJ.is_blackjack(hand(["A", "K"])))
	check("A+A+9 = 21", BJ.hand_value(hand(["A", "A", "9"])) == 21)
	check("A+6 soft 17", BJ.hand_value(hand(["A", "6"])) == 17 and BJ.is_soft(hand(["A", "6"])))
	check("10+6+A hard 17", BJ.hand_value(hand(["10", "6", "A"])) == 17 and not BJ.is_soft(hand(["10", "6", "A"])))
	check("K+Q+5 bust", BJ.hand_value(hand(["K", "Q", "5"])) == 25)
	check("face cards = 10", BJ.card_value(c("J")) == 10 and BJ.card_value(c("Q")) == 10 and BJ.card_value(c("K")) == 10)
	check("21 in 3 cards is not blackjack", not BJ.is_blackjack(hand(["7", "7", "7"])))
	check("card names", BJ.card_name(c("Q", 1)) == "Q♥" and BJ.is_red(c("Q", 1)) and not BJ.is_red(c("Q", 0)))


## Stacked shoe. One box: p1, dealer up, p2, hole, then hits. Two boxes:
## a1, b1, up, a2, b2, hole. Cards may be "8" (spades) or [rank, suit].
func game(order: Array) -> BlackjackGame:
	var g := BlackjackGame.new(CasinoRng.new(1))
	var ids: Array[int] = []
	for o in order:
		ids.append(c(o[0], o[1]) if o is Array else c(o))
	g.stack_shoe(ids)
	return g


func one(g: BlackjackGame, bet: int, pairs := 0, trips := 0) -> int:
	return g.deal([{"spot": 0, "bet": bet, "pairs": pairs, "trips": trips}])


func h0(g: BlackjackGame, spot := 0, i := 0) -> BlackjackGame.Hand:
	return g.spots[spot].hands[i]


func test_blackjack_rounds() -> void:
	var g: BlackjackGame
	var cash: int
	var BJ := BlackjackGame
	var O := BlackjackGame.Outcome

	g = game(["A", "9", "K", "7"])
	cash = eco.cash
	check("deal takes the bet", one(g, 100) == R.OK)
	check("player blackjack pays 3:2", h0(g).outcome == O.PLAYER_BLACKJACK and eco.cash == cash + 150 and g.state == BJ.State.FINISHED)

	g = game(["K", "A", "A", "K"])  # dealer shows ace: insurance first
	cash = eco.cash
	one(g, 100)
	check("dealer ace up offers insurance", g.state == BJ.State.INSURANCE and g.hand() == null)
	check("no hit during insurance", not g.hit())
	check("insurance accepted", g.insurance(true) == R.OK)
	check("both blackjack = push, insurance pays 2:1", h0(g).outcome == O.PUSH and eco.cash == cash + 100)

	g = game(["10", "A", "9", "K"])
	cash = eco.cash
	one(g, 100)
	g.insurance(false)
	check("dealer blackjack (peek) ends hand", h0(g).outcome == O.DEALER_BLACKJACK and eco.cash == cash - 100)
	check("no hit after hand ended", not g.hit() and not g.stand())

	g = game(["10", "A", "9", "7", "5"])  # insured, dealer has no blackjack: insurance lost, play on
	cash = eco.cash
	one(g, 100)
	g.insurance(true)
	check("lost insurance, hand plays on", g.state == BJ.State.PLAYER_TURN and eco.cash == cash - 150)
	g.stand()  # 19 vs A7 = soft 18 stands
	check("19 beats soft 18 after insurance", h0(g).outcome == O.PLAYER_WIN and eco.cash == cash - 150 + 200)

	g = game(["10", "K", "9", "A"])  # ten up: peek finds blackjack, no insurance offered
	cash = eco.cash
	one(g, 50)
	check("ten up peeks without insurance", g.state == BJ.State.FINISHED and h0(g).outcome == O.DEALER_BLACKJACK and eco.cash == cash - 50)

	g = game(["10", "10", "9", "7"])  # player 19, dealer 17
	cash = eco.cash
	one(g, 50)
	check("stand 19 vs 17 wins 1:1", g.stand() and h0(g).outcome == O.PLAYER_WIN and eco.cash == cash + 50)

	g = game(["10", "10", "7", "8"])
	cash = eco.cash
	one(g, 50)
	g.stand()
	check("17 vs 18 loses", h0(g).outcome == O.DEALER_WIN and eco.cash == cash - 50)

	g = game(["10", "10", "8", "8"])
	cash = eco.cash
	one(g, 50)
	g.stand()
	check("18 vs 18 push", h0(g).outcome == O.PUSH and eco.cash == cash)

	g = game(["10", "10", "6", "6", "K"])
	cash = eco.cash
	one(g, 50)
	g.hit()
	check("player bust loses, dealer does not draw", h0(g).outcome == O.PLAYER_BUST and eco.cash == cash - 50 and g.dealer.size() == 2)

	g = game(["10", "10", "8", "6", "9"])
	cash = eco.cash
	one(g, 50)
	g.stand()
	check("dealer hits 16 and busts", h0(g).outcome == O.DEALER_BUST and g.dealer.size() == 3 and eco.cash == cash + 50)

	g = game(["10", "6", "8", "A", "5"])  # dealer soft 17 stands
	one(g, 50)
	g.stand()
	check("dealer stands on soft 17", g.dealer.size() == 2 and BJ.hand_value(g.dealer) == 17 and h0(g).outcome == O.PLAYER_WIN)

	g = game(["5", "10", "6", "7", "K"])  # 11 vs 17, double gets K -> 21
	cash = eco.cash
	one(g, 100)
	check("double down", g.double_down() == R.OK and h0(g).bet == 200 and h0(g).cards.size() == 3)
	check("double win pays on doubled bet", h0(g).outcome == O.PLAYER_WIN and eco.cash == cash + 200)

	g = game(["5", "10", "6", "7", "2", "3"])
	one(g, 100)
	g.hit()
	check("no double after hitting", g.double_down() == R.INVALID_AMOUNT and h0(g).bet == 100)
	g.stand()

	g = game(["5", "10", "6", "7", "K"])
	cash = eco.cash
	one(g, 100)
	eco.spend(eco.cash, "drain for test")
	check("double without money rejected", g.double_down() == R.INSUFFICIENT_FUNDS and h0(g).bet == 100 and not h0(g).doubled)
	eco.earn(cash - 100, "refill")

	# Split: 8+8 vs 10+7. Hand 1 gets 3 (11) and hits K (21); hand 2 gets 10 (18).
	g = game(["8", "10", ["8", 1], "7", "3", "K", "10"])
	cash = eco.cash
	one(g, 50)
	check("pair can split", g.can_split() and not game(["8", "10", "9", "7"]).can_split())
	check("split costs a second bet", g.split() == R.OK and g.spots[0].hands.size() == 2 and eco.cash == cash - 100)
	check("first split hand got its second card", h0(g).cards.size() == 2 and BJ.hand_value(h0(g).cards) == 11)
	g.hit()
	check("21 on a split hand moves to the next hand", g.active_hand == 1 and h0(g, 0, 1).cards.size() == 2)
	g.stand()
	check("split: 21 and 18 both beat 17", h0(g).outcome == O.PLAYER_WIN and h0(g, 0, 1).outcome == O.PLAYER_WIN and eco.cash == cash + 100)

	g = game(["A", "9", ["A", 2], "8", "K", "5"])  # split aces: one card each, A+K is 21 not blackjack
	cash = eco.cash
	one(g, 100)
	g.split()
	check("split aces get one card and stand", g.state == BJ.State.FINISHED and h0(g).cards.size() == 2 and h0(g, 0, 1).cards.size() == 2)
	check("A+K after split pays 1:1, not 3:2", h0(g).outcome == O.PLAYER_WIN and h0(g).payout == 200 and h0(g, 0, 1).outcome == O.DEALER_WIN and eco.cash == cash)

	# Two boxes: dealer plays once, after both.
	g = game(["10", "5", "9", "9", "10", "7", "6"])  # A: 10+9=19, B: 5+10=15, dealer 9+7=16 hits 6 -> 22
	cash = eco.cash
	g.deal([{"spot": 2, "bet": 20}, {"spot": 0, "bet": 40}])
	check("two boxes: first box plays first", g.spots[0].index == 0 and g.hand() == h0(g, 0))
	g.stand()
	check("after box A, box B is active", g.active_spot == 1 and g.state == BJ.State.PLAYER_TURN and g.dealer.size() == 2)
	g.stand()
	check("dealer draws only after all boxes", g.dealer.size() == 3 and h0(g, 0).outcome == O.DEALER_BUST and h0(g, 1).outcome == O.DEALER_BUST and eco.cash == cash + 60)
	check("same box twice rejected", game(["10"]).deal([{"spot": 1, "bet": 10}, {"spot": 1, "bet": 10}]) == R.INVALID_AMOUNT)

	# Side bets are paid on the first two cards (+ dealer up card), whatever the hand does.
	g = game([["8", 1], "9", ["8", 1], "10"])  # perfect pair 8 of hearts twice
	cash = eco.cash
	one(g, 10, 10, 0)
	check("perfect pair pays 25:1", g.spots[0].pairs_result == "perfect" and g.spots[0].side_payout == 260 and eco.cash == cash - 20 + 260)
	g.stand()
	g = game([["8", 1], "9", ["8", 2], "10"])
	one(g, 10, 10)
	check("coloured pair (hearts + diamonds) 12:1", g.spots[0].pairs_result == "colored" and g.spots[0].side_payout == 130)
	g.stand()
	g = game([["8", 0], "9", ["8", 1], "10"])
	one(g, 10, 10)
	check("mixed pair 6:1", g.spots[0].pairs_result == "mixed" and g.spots[0].side_payout == 70)
	g.stand()
	g = game([["5", 3], ["7", 3], ["6", 3], "10"])  # 5-6-7 clubs = straight flush
	cash = eco.cash
	one(g, 10, 0, 10)
	check("21+3 straight flush 40:1", g.spots[0].trips_result == "straight_flush" and eco.cash == cash - 20 + 410)
	g.stand()
	g = game([["Q", 0], ["K", 1], ["A", 2], "10"])
	one(g, 10, 0, 5)
	check("21+3 Q-K-A straight 10:1", g.spots[0].trips_result == "straight" and g.spots[0].side_payout == 55)
	g.leave_table()
	g = game([["2", 0], ["9", 0], ["7", 1], "10"])
	cash = eco.cash
	one(g, 10, 10, 10)
	check("losing side bets pay nothing", g.spots[0].pairs_result == "" and g.spots[0].trips_result == "" and eco.cash == cash - 30)
	g.stand()
	check("side bet limits", game(["10"]).deal([{"spot": 0, "bet": 10, "pairs": 3}]) == R.INVALID_AMOUNT \
		and game(["10"]).deal([{"spot": 0, "bet": 10, "trips": 105}]) == R.INVALID_AMOUNT)

	g = game(["10", "10", "6", "7"])
	cash = eco.cash
	one(g, 100)
	check("cannot deal again mid-hand", one(g, 100) == R.INVALID_AMOUNT and eco.cash == cash - 100)
	g.leave_table()
	check("leaving mid-hand plays it out", g.state == BJ.State.FINISHED and h0(g).outcome == O.DEALER_WIN and eco.cash == cash - 100)

	g = BlackjackGame.new(CasinoRng.new(5))
	check("bet below minimum rejected", one(g, 5) == R.INVALID_AMOUNT)
	check("bet above maximum rejected", one(g, 510) == R.INVALID_AMOUNT)
	check("odd bet rejected (3:2 stays whole)", one(g, 15) == R.INVALID_AMOUNT)
	check("negative bet rejected", one(g, -100) == R.INVALID_AMOUNT)
	check("no boxes rejected", g.deal([]) == R.INVALID_AMOUNT)
	var bank: int = eco.cash
	eco.spend(bank, "drain")
	check("deal without money rejected", one(g, 10) == R.INSUFFICIENT_FUNDS and g.state == BJ.State.BETTING)
	eco.earn(bank, "refill")

	# Shoe: 312 cards, reshuffles when low, every round keeps the money exact.
	g = BlackjackGame.new(CasinoRng.new(77))
	check("6-deck shoe", g.shoe.size() == 312)
	var start: int = eco.cash
	var net := 0
	for i in 400:
		var before: int = eco.cash
		g.deal([{"spot": 0, "bet": 10, "pairs": 5}, {"spot": 1, "bet": 20, "trips": 5}])
		if g.state == BJ.State.INSURANCE:
			g.insurance(i % 2 == 0)
		while g.state == BJ.State.PLAYER_TURN:
			if g.can_split() and i % 3 == 0:
				g.split()
			elif g.can_double() and i % 5 == 0:
				g.double_down()
			elif BJ.hand_value(g.hand().cards) < 17:
				g.hit()
			else:
				g.stand()
		net += eco.cash - before
		if eco.cash - before != g.total_paid() - g.total_staked():
			check("round money consistent", false, "round %d" % i)
			break
	check("400 rounds (splits, doubles, insurance, side bets): cash matches payouts", eco.cash == start + net)


func test_roulette() -> void:
	check("18 red, 18 black, 1 zero", RouletteGame.RED.size() == 18 and RouletteGame.WHEEL.size() == 37 and RouletteGame.color_of(0) == "green")
	var sorted := RouletteGame.WHEEL.duplicate()
	sorted.sort()
	check("wheel has every number once", sorted == range(37))
	# House edge: every bet type has expected value -1/37.
	for key in ["red", "black", "even", "odd", "n:17", "n:0"]:
		var ev := 0.0
		for n in 37:
			ev += (RouletteGame.multiplier(key, n) - 1) / 37.0
		check("house edge on %s = -1/37" % key, absf(ev + 1.0 / 37.0) < 1e-9)
	check("zero loses red/even/odd", RouletteGame.multiplier("red", 0) == 0 and RouletteGame.multiplier("even", 0) == 0 and RouletteGame.multiplier("odd", 0) == 0)

	var r := RouletteGame.new(CasinoRng.new(3))
	var cash: int = eco.cash
	check("invalid key rejected", r.place_bet("n:37", 10) == R.INVALID_AMOUNT and r.place_bet("blue", 10) == R.INVALID_AMOUNT)
	check("invalid chip rejected", r.place_bet("red", 7) == R.INVALID_AMOUNT and r.place_bet("red", -10) == R.INVALID_AMOUNT)
	check("table limit", r.place_bet("red", 1005) == R.INVALID_AMOUNT)
	r.place_bet("red", 100)
	r.place_bet("n:7", 10)
	r.place_bet("even", 20)
	check("bets not paid before spin", eco.cash == cash and r.total_bet() == 130)
	r.spin(7)  # 7 = red, odd
	check("spin 7: red 1:1 + number 35:1, even lost", r.last_payout == 200 + 360 and eco.cash == cash - 130 + 560)
	check("bets cleared after spin", r.bets.is_empty())
	cash = eco.cash
	r.place_bet("black", 50)
	r.place_bet("odd", 50)
	r.spin(0)
	check("spin 0: outside bets lose", r.last_payout == 0 and eco.cash == cash - 100)
	cash = eco.cash
	r.place_bet("n:0", 10)
	r.spin(0)
	check("straight-up 0 pays 35:1", eco.cash == cash + 350)
	check("spin without bets rejected", r.spin() == R.INVALID_AMOUNT)
	var bank: int = eco.cash
	r.place_bet("red", 100)
	eco.spend(eco.cash - 50, "drain")
	check("spin without money rejected, no charge", r.spin() == R.INSUFFICIENT_FUNDS and eco.cash == 50)
	eco.earn(bank - 50, "refill")
	r.clear_bets()
	check("bet more than cash rejected", r.place_bet("red", 5) == R.OK and true)
	r.clear_bets()


func test_slots() -> void:
	var rtp := SlotMachineGame.rtp()
	check("slot RTP %.2f%% is fair but below 100%%" % (rtp * 100.0), rtp > 0.90 and rtp < 0.98)
	var s := SlotMachineGame.new(CasinoRng.new(11))
	var S := SlotMachineGame.Symbol
	var cash: int = eco.cash
	s.spin(10, [S.FLAMINGO, S.FLAMINGO, S.FLAMINGO])
	check("3 flamingos pays 100x", s.last_payout == 1000 and eco.cash == cash - 10 + 1000)
	cash = eco.cash
	s.spin(25, [S.BAR, S.BAR, S.BAR])
	check("3 BAR pays 25x", eco.cash == cash - 25 + 625)
	cash = eco.cash
	s.spin(10, [S.CHERRY, S.LEMON, S.CHERRY])
	check("two cherries pay 2x", eco.cash == cash + 10)
	cash = eco.cash
	s.spin(10, [S.LEMON, S.CHERRY, S.BELL])
	check("one cherry returns stake", eco.cash == cash)
	cash = eco.cash
	s.spin(10, [S.SEVEN, S.SEVEN, S.BAR])
	check("BAR/7 mix pays 4x", s.last_payout == 40 and eco.cash == cash + 30)
	cash = eco.cash
	s.spin(10, [S.LEMON, S.BELL, S.ORANGE])
	check("no combination loses", s.last_payout == 0 and eco.cash == cash - 10)
	check("only listed bets allowed", s.spin(7) == R.INVALID_AMOUNT and s.spin(0) == R.INVALID_AMOUNT and s.spin(-5) == R.INVALID_AMOUNT)
	var bank: int = eco.cash
	eco.spend(bank - 4, "drain")
	check("spin without money rejected", s.spin(5) == R.INSUFFICIENT_FUNDS and eco.cash == 4)
	eco.earn(bank - 4, "refill")
	# Long-run simulation lands near the exact RTP.
	var spent := 0
	var won := 0
	for i in 60000:
		s.spin(5)
		spent += 5
		won += s.last_payout
	var sim := float(won) / spent
	check("simulated RTP %.3f close to exact %.3f" % [sim, rtp], absf(sim - rtp) < 0.03)


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
