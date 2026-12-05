extends Node
## Co-op over the network: run a host and a client at the same time (two processes).
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- coop_test host
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- coop_test client
## The host stands at HOST_POS, the client walks to CLIENT_POS; each checks it sees
## the other there. The client then shoots at the host (friendly fire: blocked) and
## at the deputy (applied by the host), and the host checks the results.

const PORT := 24999
const HOST_POS := Vector3(4, 0.2, 2)
const CLIENT_POS := Vector3(-6, 0.2, -3)
const DEPUTY_POS := Vector3(-12, 0.1, 4)  ## the host moves the deputy here; the client must see it

var failures := 0


func _ready() -> void:
	var role: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "host"
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	var me: CharacterBody3D = main.get_node("Player")
	for npc in get_tree().get_nodes_in_group("npcs"):
		npc.set_process(false)
		npc.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	if role == "host":
		await _host(main, me)
	else:
		await _client(main, me)
	print("TEST coop_test %s: %s" % [role, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	await get_tree().create_timer(1.0).timeout  # let the last packets go out
	get_tree().quit(1 if failures else 0)


func _host(main: Node, me: CharacterBody3D) -> void:
	me.global_position = HOST_POS
	var deputy: Node = main.find_child("deputy_ruth", true, false)
	var dep_health := Health.find_on(deputy)
	var dep_before := dep_health.health
	var my_before: int = me.health.health
	check("hosting works", Coop.host(PORT) == OK)
	var menu := Coop.open_menu()
	check("F8 co-op window opens", menu != null and GameManager.current_menu == menu)
	if menu:
		menu.close()
	GameManager.set_paused(true)
	check("pausing doesn't freeze the world in co-op", not get_tree().paused)
	GameManager.set_paused(false)
	check("host player renamed", me.name == "Player_1")
	var t := 0.0
	while Coop.peer_count() == 0 and t < 40.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	check("a client joined", Coop.peer_count() == 1)
	if Coop.peer_count() == 0:
		return
	var id: int = Coop.multiplayer.get_peers()[0]
	var partner := main.get_node_or_null("Player_%d" % id) as Node3D
	check("partner body spawned", partner != null)
	check("Players.all() counts both", Players.all().size() == 2)
	check("still our own camera", (me.get_node("Head/Camera3D") as Camera3D).current)
	deputy.global_position = DEPUTY_POS
	await _wait_until(func() -> bool: return partner.global_position.distance_to(CLIENT_POS) < 0.5, 10.0)
	check("partner walked to where the client is", partner.global_position.distance_to(CLIENT_POS) < 0.5,
		str(partner.global_position))
	# The client shoots us (blocked: no PvP) and the deputy (counts).
	await _wait_until(func() -> bool: return dep_health.health < dep_before, 10.0)
	check("client's shot hurt the deputy (applied by the host)", dep_health.health == dep_before - 25,
		"%d -> %d" % [dep_before, dep_health.health])
	check("friendly fire blocked", me.health.health == my_before)
	# A bounty: the gang spawns here and on the client; the reward reaches the client.
	Bounties.travel_chance = 0.0
	check("host takes the card shark poster", Bounties.accept("card_shark"))
	Bounties.apply_modifier("armed")  # (the client should read it on its poster too)
	Combat.hit(Deer.herd(get_tree())[0], 999, {"source": me})  # (and see this deer drop)
	await get_tree().create_timer(2.0).timeout
	Combat.hit(Bounties.target, 9999, {"source": me})
	await get_tree().create_timer(0.5).timeout
	check("his hat is the proof", Bounties.status == "dead" and Bounties.take_proof())
	check("host collects", Bounties.claim() > 0)
	var biscuit: Node3D = null
	for h in get_tree().get_nodes_in_group("horses"):
		if h.horse_name == "Biscuit":
			biscuit = h
	await _wait_until(func() -> bool: return biscuit.puppet and biscuit.global_position.distance_to(Vector3(20, 0.05, 2)) < 1.0, 15.0)
	check("partner rides Biscuit here too", biscuit.puppet and biscuit.rider == partner, str(biscuit.rider))
	check("Biscuit is where the partner rides it", biscuit.global_position.distance_to(Vector3(20, 0.05, 2)) < 1.0,
		str(biscuit.global_position))
	check("partner's cowboy sits on the horse", partner.get("mount") == biscuit)
	# The client takes a poster at its own board: the host's game makes it happen.
	await _wait_until(func() -> bool: return Bounties.active != null, 15.0)
	check("client's poster taken on the host", Bounties.active != null and Bounties.active.id == "snake_oil")
	await _wait_until(func() -> bool: return Bounties.lead != Vector3.INF, 10.0)
	check("the partner's campfire find shows on our compass", Bounties.lead != Vector3.INF and Bounties.lead_radius == 22.0)
	await _wait_until(func() -> bool: return Bounties.active == null, 10.0)
	check("client's drop handled by the host", Bounties.active == null)
	# We go down; the client picks us up before the respawn timer.
	var fell_at := me.global_position
	Combat.hit(me, 9999)
	check("host is down", me.dead)
	await _wait_until(func() -> bool: return not me.dead, 10.0)
	check("partner picked us up", not me.dead and me.health.health > 0)
	check("still where we fell (not respawned)", me.global_position.distance_to(fell_at) < 1.0)
	# Liar's Dice together: the partner walks to the table, we sit down and deal them in.
	var table: DiceTable = main.find_child("LiarsDiceTable", true, false)
	await _wait_until(func() -> bool: return partner.global_position.distance_to(table.global_position) < DiceTable.SEAT_RANGE, 15.0)
	get_tree().root.set_meta("instant_ai", true)
	check("we sit down at the dice table", table.sit_down())
	check("partner dealt in", table.remote_seats.size() == 1 and table.pot() == 100)
	await get_tree().create_timer(1.0).timeout
	check("our opening bid", table.player_bid(1, 2))
	await _wait_until(func() -> bool: return table.game != null and table.game.bid_quantity >= 2, 10.0)
	check("the partner's bid reached our game", table.game != null and table.game.bid_quantity >= 2)
	table.leave()
	# Five-card draw together.
	var poker: PokerTable = main.find_child("PokerTable", true, false)
	await _wait_until(func() -> bool: return partner.global_position.distance_to(poker.global_position) < PokerTable.SEAT_RANGE, 15.0)
	check("we deal five-card draw", poker.sit_down() and poker.remote_seats.size() == 1)
	poker.player_draw([])
	check("we wait for the partner to draw", poker._stage == "wait" and poker.player_bet(true) == -1)
	await _wait_until(func() -> bool: return poker._stage == "bet", 15.0)
	check("everyone drew: our turn to bet", poker._stage == "bet")
	poker.player_bet(true)
	await _wait_until(func() -> bool: return poker._stage == "done", 15.0)
	check("the hand settles once the partner has played", poker._stage == "done" and poker.game.pot >= 30)
	await get_tree().create_timer(1.0).timeout  # let the partner read the showdown
	poker.leave()
	# Roulette: one wheel. We sit with a bet down; the partner's spin turns it.
	var wheel: RouletteSeat = main.find_child("RouletteTable", true, false).get_node("Game")
	me.global_position = wheel.global_position + Vector3(0, 0.2, 1.4)
	me.reset_physics_interpolation()
	await get_tree().create_timer(0.5).timeout
	wheel.speed = 10.0
	check("we sit at the roulette wheel", wheel.sit() and wheel.bet_on("red", 5) == RouletteGame.Result.OK)
	var cash: int = Economy.cash
	await _wait_until(func() -> bool: return wheel.game.last_number >= 0, 30.0)
	print("  host wheel number: %d" % wheel.game.last_number)
	check("the partner's spin turned our wheel too", wheel.game.last_number >= 0 and wheel.game.bets.is_empty()
		and Economy.cash == cash - 5 + wheel.game.last_payout)
	await _wait_until(func() -> bool: return not wheel.busy, 15.0)
	wheel.stand_up()
	# Blackjack: our round's result reaches the partner standing at the table.
	var bj: BlackjackSeat = main.find_child("BlackjackTable", true, false).get_node("Game")
	await _wait_until(func() -> bool: return partner.global_position.distance_to(bj.global_position) < 5.0, 15.0)
	me.global_position = bj.global_position + Vector3(0, 0.2, 1.4)
	me.reset_physics_interpolation()
	await get_tree().create_timer(0.5).timeout
	bj.speed = 10.0
	bj.game.stack_shoe([9, 9, 8, 6] as Array[int])  # 19 against the dealer's 17
	check("we play a blackjack round", bj.sit() and bj.place("1:bet", 10) == BlackjackGame.Result.OK and bj.deal() == BlackjackGame.Result.OK)
	await _wait_until(func() -> bool: return not bj.busy, 10.0)
	bj.do_action("stand")
	await _wait_until(func() -> bool: return not bj.busy, 10.0)
	bj.stand_up()
	Coop.set_pvp(true)  # optional PvP: the host flips it for everyone
	await get_tree().create_timer(0.5).timeout
	Coop.set_pvp(false)
	# Pings: the partner marks a spot; it shows on our compass and map too.
	await _wait_until(func() -> bool: return Pings.pings.values().any(func(pg: Dictionary) -> bool: return (pg.position as Vector3).x == 33.0), 15.0)
	check("the partner's ping shows up here", Pings.pings.values().any(func(pg: Dictionary) -> bool: return (pg.position as Vector3).x == 33.0))
	# GDD §11: a target bribes, the posse votes who keeps it. Both vote to split.
	Bounties.completed.erase("bank_robber")
	check("host takes the bank robber's poster", Bounties.accept("bank_robber"))
	Bounties.surrender()
	Bounties._interrogated = true  # (skip "where's the loot?": straight to the gold he offers)
	var bribe_cash: int = Economy.cash
	Bounties._capture_pressed()  # E on him: with a partner online it goes to a vote
	check("the offer goes to the posse", Coop.vote_open and Coop._vote_left > 0.0)
	Coop.vote(1)
	await _wait_until(func() -> bool: return not Coop.vote_open, 25.0)
	check("split two ways: $150 each", Economy.cash == bribe_cash + 150 and Bounties.completed.get("bank_robber") == "bribed",
		"%d %s" % [Economy.cash - bribe_cash, Bounties.completed.get("bank_robber")])
	check("tally: most votes win, a tie is the rope", Coop.tally({1: 1, 2: 1, 3: 0}) == 1 and Coop.tally({1: 1, 2: 2}) == 0 and Coop.tally({}) == 0)
	await _wait_until(func() -> bool: return not get_tree().get_nodes_in_group("bait").is_empty(), 15.0)
	var their_bait: Array = get_tree().get_nodes_in_group("bait")
	check("the partner's fool's gold lies here too (and lures here)", their_bait.size() == 1
		and (their_bait[0] as Node3D).global_position.distance_to(Vector3(40, 0, 40)) < 0.1 and their_bait[0].is_physics_processing())
	if not their_bait.is_empty():
		their_bait[0].queue_free()
	check("partner duel: a foul loses, the quicker draw wins", Coop.pvp_winner(-1.0, 0.4) == 1 and Coop.pvp_winner(0.3, 0.4) == 0
		and Coop.pvp_winner(99.0, 0.5) == 1 and Coop.pvp_winner(99.0, 99.0) == -1)
	check("payout: the catcher gets the odd dollars, or the lot", Coop.bribe_payout(1, 301, [1, 2, 3], 2) == {1: 100, 2: 101, 3: 100}
		and Coop.bribe_payout(2, 300, [1, 2], 2) == {2: 300} and Coop.bribe_payout(0, 300, [1, 2], 2).is_empty())
	# GDD §7: call the partner out. They face us and draw faster.
	var hp_duel: int = me.health.health
	Coop.call_out(multiplayer.get_peers()[0])
	await _wait_until(func() -> bool: return Coop.pvp != null and Coop.pvp.phase == Duel.Phase.DRAW, 20.0)
	check("the partner faces us: steady... DRAW!", Coop.pvp != null and Coop.pvp.phase == Duel.Phase.DRAW)
	await get_tree().create_timer(0.6).timeout  # slow on the draw
	Coop.pvp.player_shoots()
	await _wait_until(func() -> bool: return not Coop.pvp.remote, 10.0)
	check("they were faster: we take the bullet", not Coop.pvp.last_won and me.health.health < hp_duel, "%d -> %d" % [hp_duel, me.health.health])
	# GDD §7: the partner's had a few - we see them sway
	var tipsy := main.get_node_or_null("Player_%d" % id) as Node3D
	await _wait_until(func() -> bool: return tipsy != null and float(tipsy.get("drunk")) > 0.4, 10.0)
	var lean := 0.0
	var lean_t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - lean_t < 1200:
		await get_tree().process_frame
		lean = maxf(lean, absf(float(tipsy.get("stagger"))) if tipsy else 0.0)
	check("a drunk partner staggers on our screen too (GDD §7)", tipsy != null and float(tipsy.get("drunk")) > 0.4 and lean > 0.03, "%.2f" % lean)
	await get_tree().create_timer(1.0).timeout


func _client(main: Node, me: CharacterBody3D) -> void:
	me.global_position = CLIENT_POS
	check("join started", Coop.join("127.0.0.1", PORT) == OK)
	await _wait_until(func() -> bool: return Coop.is_online(), 20.0)
	check("connected to the host", Coop.is_client())
	if not Coop.is_client():
		return
	check("client player renamed", me.name == "Player_%d" % Coop.multiplayer.get_unique_id())
	await _wait_until(func() -> bool: return main.get_node_or_null("Player_1") != null, 5.0)
	var host_body := main.get_node_or_null("Player_1") as Node3D
	check("host body spawned", host_body != null)
	if host_body == null:
		return
	check("host body ignores our keys", not host_body.get_node("PlayerInput").is_local)
	check("host body shows its cowboy", host_body.get("avatar").visible)
	await _wait_until(func() -> bool: return host_body.global_position.distance_to(HOST_POS) < 0.5, 10.0)
	check("host is where the host stands", host_body.global_position.distance_to(HOST_POS) < 0.5,
		str(host_body.global_position))
	var deputy: Node3D = main.find_child("deputy_ruth", true, false)
	await _wait_until(func() -> bool: return deputy.global_position.distance_to(DEPUTY_POS) < 0.5, 10.0)
	check("deputy stands where the host has him", deputy.global_position.distance_to(DEPUTY_POS) < 0.5,
		str(deputy.global_position))
	check("our deputy is the host's puppet", deputy.puppet)
	var hp_before: int = deputy.health.health
	Coop.hit(host_body, 25)  # friendly fire: the host should refuse
	Coop.hit(deputy, 25)
	await _wait_until(func() -> bool: return deputy.health.health < hp_before, 6.0)
	check("deputy's wound shows up here too", deputy.health.health == hp_before - 25,
		"%d -> %d" % [hp_before, deputy.health.health])
	var money := Economy.cash
	await _wait_until(func() -> bool: return NpcDirector.find_npc("bounty_card_shark_0", true) != null, 10.0)
	var shark := NpcDirector.find_npc("bounty_card_shark_0", true)
	check("the host's bounty target shows up here", shark != null)
	await _wait_until(func() -> bool: return Bounties.modifier == "armed", 10.0)
	check("and the hunt's modifier is on our poster too (GDD §22)", Bounties.modifier == "armed" and Bounties.reward_bonus > 0, Bounties.modifier)
	var c_deer: Deer = Deer.herd(get_tree())[0]
	await _wait_until(func() -> bool: return c_deer.is_dead(), 10.0)
	check("a deer the host shoots drops here too (the host runs the herd)", c_deer.puppet and c_deer.is_dead())
	if shark:
		await _wait_until(func() -> bool: return shark.is_dead(), 10.0)
		check("and falls here when the host shoots him", shark.is_dead())
	await _wait_until(func() -> bool: return Economy.cash > money, 10.0)
	check("posse share paid to us", Economy.cash > money, "$%d -> $%d" % [money, Economy.cash])
	var biscuit: Node3D = main.find_child("Biscuit", true, false)
	if biscuit == null:
		for h in get_tree().get_nodes_in_group("horses"):
			if h.horse_name == "Biscuit":
				biscuit = h
	check("we mount Biscuit", biscuit != null and biscuit.mount(me))
	biscuit.global_position = Vector3(20, 0.05, 2)
	biscuit.reset_physics_interpolation()
	await get_tree().create_timer(4.0).timeout
	Coop.bounty_action("accept", "snake_oil")
	await _wait_until(func() -> bool: return Bounties.active != null, 10.0)
	check("our board shows the poster we took", Bounties.active != null and Bounties.active.id == "snake_oil")
	check("the card shark shows as done here too", Bounties.completed.has("card_shark"))
	await _wait_until(func() -> bool: return Bounties.clues.size() == 2, 5.0)
	check("the host's clues are out here too", Bounties.clues.size() == 2 and Bounties.hideout_pos != Vector3.INF)
	await get_tree().create_timer(0.3).timeout
	var found: String = (Bounties.clues[0] as TrackClue).examine() if Bounties.clues.size() == 2 else ""
	check("we read the campfire", found.contains("camped here") and Bounties.lead != Vector3.INF, found)
	await get_tree().create_timer(1.5).timeout
	Coop.bounty_action("abandon")
	await _wait_until(func() -> bool: return Bounties.active == null, 10.0)
	check("dropped on our board too", Bounties.active == null)
	check("the clues go with the poster", Bounties.clues.is_empty() and Bounties.lead == Vector3.INF)
	var revive := host_body.get_node("Revive") as Interactable
	await _wait_until(func() -> bool: return revive.enabled, 10.0)
	check("downed host can be helped up", revive.enabled)
	revive.action.call(null)
	await _wait_until(func() -> bool: return not revive.enabled, 6.0)
	check("host stands again on our screen", not revive.enabled)
	# Liar's Dice together: stand at the table and wait to be dealt in.
	var table: DiceTable = main.find_child("LiarsDiceTable", true, false)
	if biscuit and biscuit.rider == me:
		biscuit.dismount()
	me.global_position = table.global_position + Vector3(1.6, 0.2, 0)
	me.reset_physics_interpolation()
	await _wait_until(func() -> bool: return table._remote and table.game != null, 20.0)
	check("dealt in at the host's dice table", table._remote and table.game != null and table.game.names.size() == 4)
	await _wait_until(func() -> bool: return table.game != null and table.game.turn == 0 and table.game.bidder >= 0, 10.0)
	check("our five dice, our turn", table.game != null and table.game.dice[0].size() == 5 and table.game.turn == 0)
	if table.game:
		check("we raise the bid", table.player_bid(table.game.bid_quantity + 1, 2))
	await _wait_until(func() -> bool: return not table._remote, 15.0)
	check("host left: our game closes too", not table._remote and table.game == null)
	var poker: PokerTable = main.find_child("PokerTable", true, false)
	me.global_position = poker.global_position + Vector3(1.6, 0.2, 0)
	me.reset_physics_interpolation()
	await _wait_until(func() -> bool: return poker._remote and poker._stage == "draw", 20.0)
	check("dealt into the host's poker hand", poker._remote and poker.game.hands[0].size() == 5)
	poker.player_draw([0])
	await _wait_until(func() -> bool: return poker._stage == "bet", 10.0)
	check("our turn to bet", poker._stage == "bet")
	poker.player_bet(true)
	await _wait_until(func() -> bool: return poker._stage == "done", 10.0)
	check("we see the showdown", poker.last_text.contains("Hank") and poker.last_text.contains("pot"))
	await _wait_until(func() -> bool: return not poker._remote, 15.0)
	var wheel: RouletteSeat = main.find_child("RouletteTable", true, false).get_node("Game")
	await _wait_until(func() -> bool: return host_body.global_position.distance_to(wheel.global_position) < 3.0, 15.0)
	await get_tree().create_timer(1.5).timeout  # the host sits down and bets
	me.global_position = wheel.global_position + Vector3(1.2, 0.2, 1.4)
	me.reset_physics_interpolation()
	wheel.speed = 10.0
	check("we sit at the same wheel", wheel.sit() and wheel.bet_on("black", 5) == RouletteGame.Result.OK)
	var cash: int = Economy.cash
	wheel.spin()
	check("the host spins for the table", wheel.game.last_number < 0 and Economy.cash == cash)
	await _wait_until(func() -> bool: return wheel.game.last_number >= 0, 10.0)
	print("  partner wheel number: %d" % wheel.game.last_number)
	check("our bet rode on the host's number", wheel.game.last_number >= 0 and Economy.cash == cash - 5 + wheel.game.last_payout)
	await _wait_until(func() -> bool: return not wheel.busy, 15.0)
	wheel.stand_up()
	var bj: BlackjackSeat = main.find_child("BlackjackTable", true, false).get_node("Game")
	me.global_position = bj.global_position + Vector3(1.5, 0.2, 1.8)
	me.reset_physics_interpolation()
	await _wait_until(func() -> bool: return bj.last_news != "", 30.0)
	check("we hear how the host's blackjack round went", bj.last_news.contains("host") and bj.last_news.contains("wins"), bj.last_news)
	await _wait_until(func() -> bool: return Combat.pvp_enabled, 6.0)
	check("the host turned PvP on: it's on here too", Combat.pvp_enabled)
	await _wait_until(func() -> bool: return not Combat.pvp_enabled, 6.0)
	check("and off again", not Combat.pvp_enabled)
	Pings.ping(Vector3(33, 0, 44))
	var vote_cash: int = Economy.cash
	await _wait_until(func() -> bool: return Coop.vote_open, 20.0)
	check("the host's prisoner offers gold: we get a vote", Coop.vote_open)
	Coop.vote(1)
	await _wait_until(func() -> bool: return not Coop.vote_open, 25.0)
	check("our half of the bribe", Economy.cash == vote_cash + 150, str(Economy.cash - vote_cash))
	var sack := Bait.place(main, Vector3(40, 0, 40))  # we set down fool's gold
	Coop.share_bait(sack.global_position)
	await _wait_until(func() -> bool: return not is_instance_valid(sack), 10.0)
	check("the host's copy is done with: ours goes too", not is_instance_valid(sack))
	await _wait_until(func() -> bool: return Coop.pvp_asked != 0, 20.0)
	check("the host calls us out", Coop.pvp_asked == 1)
	Coop.answer_pvp(Coop.pvp_asked, true)
	await _wait_until(func() -> bool: return Coop.pvp != null and Coop.pvp.phase == Duel.Phase.DRAW, 10.0)
	Coop.pvp.player_shoots()  # quick
	await _wait_until(func() -> bool: return not Coop.pvp.remote, 10.0)
	check("we outdraw the host", Coop.pvp.last_won)
	me.drink(0.9, 0)  # a few whiskeys: the host should see us sway
	await get_tree().create_timer(4.0).timeout


func _wait_until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().create_timer(0.1).timeout
		t += 0.1


func check(what: String, ok: bool, detail := "") -> void:
	if ok:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what, "  ", detail)
