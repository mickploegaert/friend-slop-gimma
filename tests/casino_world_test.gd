extends Node
## Casino in the world: walk in, sit down at every game with E and play it on
## the table itself. Checks money, that the 3D animation shows exactly what the
## game decided (cards, ball pocket, reels) and the exploit guards.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- casino_world_test

const R := preload("res://systems/economy/economy.gd").Result

var failures := 0
var main: Node
var player: CharacterBody3D
var interactor: Interactor
var eco: Node
var gm: Node
var overlay: Control


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	player.third_person = false  # these checks aim along the head line (first person)
	interactor = player.get_node("Head/Camera3D/Interactor")
	eco = get_tree().root.get_node("Economy")
	gm = get_tree().root.get_node("GameManager")
	overlay = main.get_node("Menus/CasinoOverlay")
	eco.earn(5000, "test bankroll")
	await frames(10)
	await test_walk_in()
	await test_blackjack()
	await test_roulette()
	await test_slots()
	await test_bar()
	print("CASINO WORLD TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func test_walk_in() -> void:
	await aim(Vector3(-0.9, 0.1, -9.0), Vector3(-0.9, 1.6, -10.9))
	check("casino door targeted", interactor.target is DoorInteractable)
	await press("interact")
	await get_tree().create_timer(0.8).timeout
	player.rotation.y = 0.0
	player.pitch = 0.0
	Input.action_press("move_forward")
	for i in 240:
		await get_tree().physics_frame
		if player.global_position.z < -16.0:
			break
	Input.action_release("move_forward")
	check("walked through door into the hall", player.global_position.z < -16.0, str(player.global_position))
	await frames(20)
	check("standing on the casino floor", player.is_on_floor() and player.global_position.y > 0.05)


func sit_at(from: Vector3, at: Vector3, game_id: String) -> CasinoSeat:
	await aim(from, at)
	check("%s targeted" % game_id, interactor.target is CasinoTable and interactor.target.game_id == game_id, str(interactor.target))
	await press("interact")
	var seat: CasinoSeat = interactor.target.seat() if interactor.target is CasinoTable else null
	check("%s: seated, no separate screen, HUD hidden" % game_id, seat != null and seat.active and gm.current_menu == overlay
		and not player.controls_enabled and get_viewport().get_camera_3d() == seat.camera and not main.get_node("HUD").visible)
	seat.speed = 10.0
	return seat


func test_blackjack() -> void:
	var seat: BlackjackSeat = await sit_at(Vector3(-6.5, 0.1, -16.9), Vector3(-6.5, 0.95, -18.0), "blackjack")
	check("dealer in uniform behind the table", seat.dealer != null and seat.dealer.outfit == "dealer"
		and seat.to_local(seat.dealer.global_position).z < -0.6)
	check("felt hit test finds boxes and side bets", BlackjackSeat.key_at(BlackjackSeat.spot_pos(2)) == "2:bet"
		and BlackjackSeat.key_at(BlackjackSeat.side_pos(0, "pairs")) == "0:pairs" and BlackjackSeat.key_at(BlackjackSeat.side_pos(1, "trips")) == "1:trips")
	check("side bet needs a main bet first", seat.place("1:pairs", 10) == R.INVALID_AMOUNT)
	# 10+9 = 19 vs dealer 10+7: stand wins 1:1
	seat.game.stack_shoe(ranks([9, 9, 8, 6]))
	var cash: int = eco.cash
	check("chips placed, not yet paid", seat.place("1:bet", 50) == R.OK and eco.cash == cash and seat._bet_stacks.has("1:bet"))
	check("deal", seat.deal() == R.OK and eco.cash == cash - 50)
	check("no second deal while dealing", seat.busy and seat.deal() == R.INVALID_AMOUNT and eco.cash == cash - 50)
	await idle(seat)
	var row: Array = seat._hands.get("1:0", [])
	check("4 cards on the table, hole card face down", row.size() == 2 and seat._dealer_cards.size() == 2 and seat._hole_hidden
		and absf(seat._dealer_cards[1].basis.y.y + 1.0) < 0.05 and row[0].basis.y.y > 0.95)
	check("cards lie on the felt in front of the box", row.size() == 2 and row[1].position.distance_to(BlackjackSeat.card_target(1, 0, 1, 1)) < 0.01
		and absf(seat._dealer_cards[0].position.y - seat.FELT_Y) < 0.01)
	check("hit/stand/double/split offered", _ids(seat) == ["hit", "stand", "double", "split"])
	seat.do_action("stand")
	await idle(seat)
	check("stand 19 vs 17 wins", seat.game.spots[0].hands[0].outcome == BlackjackGame.Outcome.PLAYER_WIN and eco.cash == cash + 50, str(eco.cash - cash))
	check("hole card turned face up", not seat._hole_hidden and seat._dealer_cards[1].basis.y.y > 0.95)
	# Double down: 5+6 = 11 gets a K, dealer 10+7
	seat.game.stack_shoe(ranks([4, 9, 5, 6, 12]))
	cash = eco.cash
	seat.place("1:bet", 50)
	check("new bet clears the old round", seat._dealer_cards.is_empty())
	seat.deal()
	await idle(seat)
	seat.do_action("double")
	await idle(seat)
	check("double down 21 vs 17 pays double bet", seat.game.spots[0].hands[0].bet == 100 and eco.cash == cash + 100 and seat._hands["1:0"].size() == 3)
	# Two boxes + split: box 0 gets 8,8 (split), box 2 gets 10,6. Dealer 10+6 hits 9 -> bust.
	seat.game.stack_shoe(ranks([7, 9, 9, 7, 5, 5, 2, 9, 8]))
	cash = eco.cash
	seat.place("0:bet", 20)
	seat.place("2:bet", 30)
	seat.deal()
	await idle(seat)
	check("can split 8-8", seat.game.can_split() and _ids(seat).has("split"))
	seat.do_action("split")
	await idle(seat)
	check("split: two hands on the felt, second bet placed", seat._hands.get("0:0", []).size() == 2 and seat._hands.get("0:1", []).size() == 1
		and seat._stacks.has("0:1") and eco.cash == cash - 70)
	seat.do_action("stand")
	await idle(seat)
	check("second split hand got its card", seat._hands.get("0:1", []).size() == 2)
	seat.do_action("stand")
	await idle(seat)
	seat.do_action("stand")
	await idle(seat)
	check("dealer plays after all boxes and busts: 3 hands paid", seat.game.state == BlackjackGame.State.FINISHED and seat._dealer_cards.size() == 3
		and eco.cash == cash + 70, str(eco.cash - cash))
	# Insurance: 10+9 vs A + K. Insured, dealer has blackjack: insurance pays 2:1, hand lost = even.
	seat.game.stack_shoe(ranks([9, 0, 8, 12]))
	cash = eco.cash
	seat.place("1:bet", 100)
	seat.deal()
	await idle(seat)
	check("insurance question asked", seat.game.state == BlackjackGame.State.INSURANCE and _ids(seat) == ["insure", "no_insure"])
	seat.do_action("insure")
	await idle(seat)
	check("insured against dealer blackjack: break even", seat.game.state == BlackjackGame.State.FINISHED and eco.cash == cash)
	# Side bet: perfect pair of 8 of hearts (both cards suit 1)
	seat.game.stack_shoe(ranks([20, 9, 20, 6]))
	cash = eco.cash
	seat.place("1:bet", 10)
	seat.place("1:pairs", 10)
	seat.deal()
	await idle(seat)
	check("perfect pair side bet paid on the table", seat.game.spots[0].pairs_result == "perfect" and eco.cash == cash - 20 + 260)
	seat.do_action("stand")
	await idle(seat)
	# Walking away mid-hand: 16 vs 18 is played out as a stand -> loss
	seat.game.stack_shoe(ranks([9, 9, 5, 7]))
	cash = eco.cash
	seat.place("1:bet", 50)
	seat.deal()
	await idle(seat)
	await press("pause")
	await frames(30)
	check("Esc mid-hand stands up", not seat.active and player.controls_enabled and main.get_node("HUD").visible)
	check("leaving mid-hand still loses the bet", seat.game.state == BlackjackGame.State.FINISHED and eco.cash == cash - 50)
	check("player camera back", get_viewport().get_camera_3d() == player.get_node("Head/Camera3D"))
	var bank: int = eco.cash
	seat = await sit_at(Vector3(-6.5, 0.1, -16.9), Vector3(-6.5, 0.95, -18.0), "blackjack")
	check("table empty when you sit down again", seat._cards.get_child_count() == 0 and seat.bets.is_empty())
	eco.spend(eco.cash - 40, "drain")
	check("chips limited by cash", seat.place("1:bet", 50) == R.INSUFFICIENT_FUNDS and seat.place("1:bet", 40) == R.OK)
	seat.do_action("clear")
	eco.earn(bank - 40, "refill")
	check("box limit $500", seat.place("0:bet", 500) == R.OK and seat.place("0:bet", 10) == R.INVALID_AMOUNT)
	seat.do_action("clear")
	seat.stand_up()
	await frames(20)


func test_roulette() -> void:
	var seat: RouletteSeat = await sit_at(Vector3(6.0, 0.1, -17.2), Vector3(6.0, 0.95, -19.8), "roulette")
	seat.do_action("chip2")  # $25
	var cash: int = eco.cash
	seat.bet_on("red")
	seat.bet_on("n:7")
	seat.bet_on("n:7")
	check("chips stacked on the felt, not yet paid", eco.cash == cash and seat._stacks.has("n:7") and seat.game.bets["n:7"] == 50)
	var keys: Array[String] = ["n:0", "red", "black", "even", "odd", "low", "high", "d1", "d2", "d3", "c1", "c2", "c3", "sp:0-1", "sp:0-2", "sp:0-3"]
	for n in range(1, 37):
		keys.append("n:%d" % n)
		if n <= 33:
			keys.append("sp:%d-%d" % [n, n + 3])
		if n % 3 != 0:
			keys.append("sp:%d-%d" % [n, n + 1])
		if n % 3 == 1 and n <= 34:
			keys.append("st:%d" % n)
		if n % 3 != 0 and n <= 32:
			keys.append("co:%d" % n)
	var wrong := []
	for k in keys:
		if RouletteSeat.key_at(RouletteSeat.bet_position(k)) != k:
			wrong.append(k)
	check("all %d bets: chips land where clicking places them" % keys.size(), wrong.is_empty(), str(wrong))
	check("spin", seat.spin() == R.OK)
	check("no bets or spins during the spin", seat.busy and seat.spin() == R.INVALID_AMOUNT)
	await idle(seat)
	var n: int = seat.game.last_number
	var expected := 25 * RouletteGame.multiplier("red", n) + 50 * RouletteGame.multiplier("n:7", n)
	check("spin pays per the odds (landed %d)" % n, eco.cash == cash - 75 + expected and seat.game.last_payout == expected)
	check("ball rests in the drawn pocket", seat.number_under_ball() == n, "ball %d" % seat.number_under_ball())
	for forced in [0, 32, 26, 17, 5]:
		seat.bet_on("odd", 5)
		seat.spin(forced)
		await idle(seat)
		check("forced %d: ball lands in pocket %d" % [forced, forced], seat.number_under_ball() == forced, str(seat.number_under_ball()))
	await frames(30)
	check("ball keeps riding its pocket while the wheel turns", seat.number_under_ball() == 5)
	seat.do_action("chip3")  # $100
	for i in 10:
		seat.bet_on("black")
	check("table limit $1000", seat.bet_on("black") == R.INVALID_AMOUNT and seat.game.total_bet() == 1000)
	seat.do_action("clear")
	seat.bet_on("odd", 5)
	cash = eco.cash
	await press("pause")
	await frames(20)
	check("standing up with unplayed chips costs nothing", not seat.active and eco.cash == cash)


func test_slots() -> void:
	var seat: SlotSeat = await sit_at(Vector3(0.0, 0.1, -25.6), Vector3(0.0, 1.15, -27.7), "slots")
	seat.do_action("up")
	seat.do_action("up")
	check("bet steps through the listed bets", seat.bet == 50)
	for i in 3:
		var cash: int = eco.cash
		check("spin %d: lever pulled" % i, seat.pull() == R.OK and seat.busy)
		check("no second pull while busy", seat.pull() == R.INVALID_AMOUNT)
		var lowest := 0.0
		for f in 12:
			await get_tree().process_frame
			lowest = maxf(lowest, seat.lever.rotation.x)
		check("spin %d: lever swings down" % i, lowest > 0.2, str(lowest))
		await idle(seat)
		var landed := []
		for reel in seat.reels:
			landed.append(SlotSeat.symbol_on_line(reel))
		check("spin %d: reels show the result %s" % [i, str(seat.game.last_symbols)], landed == Array(seat.game.last_symbols), str(landed))
		check("spin %d: money = -bet + payout" % i, eco.cash == cash - 50 + seat.game.last_payout)
	await frames(30)
	check("lever sprang back", seat.lever.rotation.x < 0.05)
	seat.forced = ranks([6, 6, 6])
	var cash2: int = eco.cash
	seat.pull()
	await idle(seat)
	check("3 flamingos pay 100x", eco.cash == cash2 + 50 * 99)
	await press("pause")
	await frames(20)
	check("Esc stands up", not seat.active and gm.current_menu == null)


func _ids(seat: CasinoSeat) -> Array:
	var a := []
	for x: Dictionary in seat._actions():
		a.append(x.id)
	return a


func test_bar() -> void:
	await aim(Vector3(8.0, 0.1, -24.4), Vector3(8.6, 1.0, -26.2))
	check("bar counter is a shop", interactor.target is ShopCounter)
	await press("interact")
	var shop_ui: Control = main.get_node("Menus/ShopUI")
	check("bar opens drinks shop", shop_ui.visible and shop_ui.shop.id == "tiki_loco")
	shop_ui.close()


func ranks(r: Array) -> Array[int]:
	var a: Array[int] = []
	a.assign(r)
	return a


func idle(seat: CasinoSeat) -> void:
	for i in 900:
		if not seat.busy:
			return
		await get_tree().process_frame


func aim(from: Vector3, at: Vector3) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	var d := at - (from + Vector3(0, 1.62, 0))
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await frames(6)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await frames(1)


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
