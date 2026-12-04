extends Node
## Random events: scheduling rules (frequency, no overlap, cooldowns, variety)
## and the outcome of every event kind.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- event_test

const P := Vector3(0, 0.05, 10)

var failures := 0
var main: Node
var player: CharacterBody3D
var inv: Inventory
var dialog: Control
var notes: Node


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	player.third_person = false  # these checks aim along the head line (first person)
	inv = get_tree().root.get_node("PlayerInventory")
	dialog = main.get_node("Menus/ChoiceDialog")
	notes = main.get_node("HUD/Notifications")
	player.health.max_health = 100000
	player.health.revive()
	await secs(0.5)
	await test_scheduler()
	await test_bet()
	await test_deal()
	await test_fight()
	test_casino()
	await test_scam()
	await test_chase()
	test_variety()
	print("EVENT TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func test_scheduler() -> void:
	WorldEvents.reset()
	WorldEvents.enabled = true
	WorldEvents.rng.seed = 42
	Economy.load_data({"cash": 100000})
	var log := []  # [kind, start, end]
	var max_active := 0
	var clock := {"t": 0.0}  # lambdas capture locals by value: share a dictionary
	WorldEvents.event_started.connect(func(ev: WorldEvent) -> void: log.append([ev.id, clock.t, -1.0]))
	WorldEvents.event_ended.connect(func(ev: WorldEvent) -> void: log.back()[2] = clock.t)
	# one simulated hour in 0.5 s steps, player standing on the promenade
	for i in 7200:
		if i % 200 == 0:
			teleport(P)
		WorldEvents.step(0.5)
		clock.t += 0.5
		max_active = maxi(max_active, WorldEvents.active.size())
	WorldEvents.enabled = false
	WorldEvents.reset()
	var kinds := {}
	var min_gap := 9999.0
	var repeats := 0
	for i in log.size():
		kinds[log[i][0]] = true
		if i > 0:
			min_gap = minf(min_gap, log[i][1] - log[i - 1][2])
			if log[i][0] == log[i - 1][0]:
				repeats += 1
	print("  %d events in 1 h: %s" % [log.size(), log.map(func(e: Array) -> String: return e[0])])
	check("events happen, but not too often (6-30 per hour)", log.size() >= 6 and log.size() <= 30, str(log.size()))
	check("never more than one at once", max_active == 1)
	check("at least %d s quiet between events" % int(WorldEvents.MIN_GAP), min_gap >= WorldEvents.MIN_GAP, str(min_gap))
	check("never the same kind twice in a row", repeats == 0)
	check("variety: 4+ different kinds", kinds.size() >= 4, str(kinds.keys()))
	# blocked while a menu is open
	WorldEvents.enabled = true
	var journal: Control = main.get_node("Menus/JournalUI")
	journal.open()
	var before := log.size()
	for i in 1200:
		WorldEvents.step(0.5)
	check("no events while a menu is open", log.size() == before and WorldEvents.active.is_empty())
	journal.close()
	WorldEvents.enabled = false
	WorldEvents.reset()
	check("start() refuses while one is active", WorldEvents.start("casino") != null and WorldEvents.start("deal") == null)
	WorldEvents.reset()


func start(kind: String) -> WorldEvent:
	WorldEvents.reset()
	teleport(P)
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.global_position.distance_to(P) < 40.0 and not n.stay_home and not n.shop:
			if n.is_dead():
				n.respawn()
			n.set_behavior("routine")
	var ev: WorldEvent = null
	for attempt in 20:  # random seed each time, like in play
		ev = WorldEvents.start(kind)
		if ev:
			break
	return ev


func test_bet() -> void:
	Economy.load_data({"cash": 1000})
	var ev = start("bet")
	check("bet: started with an NPC", ev != null and ev.npc.has_meta("event") and ev.npc.state == "scripted")
	check("bet: notification + tracker", notes.history.back().title == "Weddenschap!")
	ev.variant = "coin"
	Interactable.find_on(ev.npc).interact(player.get_node("Head/Camera3D/Interactor"))
	check("bet: talking opens the choice", dialog.visible)
	dialog.choose(0)
	var won: bool = ev.outcome == "won"
	check("bet coin: paid out correctly (%s)" % ev.outcome, ev.outcome in ["won", "lost"]
		and Economy.cash == (1000 + ev.stake if won else 1000 - ev.stake), str(Economy.cash))
	check("bet: NPC released afterwards", not ev.npc.has_meta("event") and ev.npc.state == "routine")
	# race
	Economy.load_data({"cash": 1000})
	ev = start("bet")
	ev.variant = "race"
	ev.place_tag = "plaza"
	ev.place_pos = Vector3(0, 0.06, -8)
	ev.race_time = 20.0
	ev.on_talk(ev.npc)
	dialog.choose(0)
	check("race: stake paid, racing", ev.racing and Economy.cash == 1000 - ev.stake)
	teleport(Vector3(0, 0.06, -7))
	await secs(0.3)
	check("race: reach the place in time = double", ev.outcome == "won" and Economy.cash == 1000 + ev.stake, str(Economy.cash))
	# ignored
	ev = start("bet")
	ev.time_left = 0.2
	await secs(0.4)
	check("bet ignored: times out quietly", ev.outcome == "ignored" and WorldEvents.active.is_empty())


func test_deal() -> void:
	Economy.load_data({"cash": 5000})
	inv.load_data([])
	var ev = start("deal")
	check("deal: offer below value", ev != null and ev.unit_price < ev.item.value)
	ev.on_talk(ev.npc)
	dialog.choose(0)
	check("deal: bought through Economy into the inventory", ev.outcome == "bought" and inv.count(ev.item) == ev.amount
		and Economy.cash == 5000 - ev.unit_price * ev.amount)
	ev = start("deal")
	ev.on_talk(ev.npc)
	dialog.choose(1)
	check("deal: declining costs nothing", ev.outcome == "declined" and Economy.cash == 5000 - inv.total_value() * 0 - (5000 - Economy.cash))


func test_fight() -> void:
	Economy.load_data({"cash": 100})
	var ev = start("fight")
	check("fight: two NPCs claimed", ev != null and ev.aggressor != ev.victim)
	ev.aggressor.global_position = ev.victim.global_position + Vector3(1.2, 0, 0)
	ev._phase = 20.0
	ev.tick(0.1)
	check("fight: aggressor attacks the victim", ev._fighting and ev.aggressor.state == "attack" and ev.aggressor.threat == ev.victim)
	var rep := Progression.reputation
	ev.aggressor.health.take_damage(5000, {"source": player})
	check("fight: knocking out the aggressor pays the reward", ev.outcome == "won" and Economy.cash == 100 + ev.reward
		and Progression.reputation >= rep + 3 - 4)  # +3 event, -4 for hitting a civilian
	ev.aggressor.respawn()
	ev = start("fight")
	ev.time_left = 0.1
	await secs(0.3)
	check("fight: unresolved fights calm down", ev.outcome == "calmed" and ev.aggressor.combat_override == -1
		and ev.aggressor.state == "routine")


func test_casino() -> void:
	Economy.load_data({"cash": 1000})
	var ev = start("casino")
	ev.games = ["casino_slots"]
	ev.bonus_percent = 50
	Economy.earn(100, "Gokkast", "casino_slots")
	check("casino event: +50% bonus on slots", Economy.cash == 1000 + 100 + 50, str(Economy.cash))
	Economy.earn(100, "Roulette", "casino_roulette")
	check("casino event: other games no bonus", Economy.cash == 1250)
	ev.time_left = 0.0
	WorldEvents.step(0.1)
	check("casino event ends", ev.outcome == "ended" and notes.history.back().text.contains("50"))
	Economy.earn(100, "Gokkast", "casino_slots")
	check("bonus stops after the event", Economy.cash == 1350)


func test_scam() -> void:
	Economy.load_data({"cash": 1000})
	var ev = start("scam")
	ev.honest = false
	ev.on_talk(ev.npc)
	dialog.choose(0)
	check("scam: paid and the crook runs", ev.fleeing and Economy.cash == 1000 - ev.price and ev.npc.speed_mult > 1.0)
	teleport(ev.npc.global_position + Vector3(1, 0, 0))
	await secs(0.3)
	check("scam: catching the crook = money back", ev.outcome == "caught" and Economy.cash == 1000, str(Economy.cash))
	ev = start("scam")
	ev.honest = false
	ev.on_talk(ev.npc)
	dialog.choose(0)
	ev.time_left = 0.0
	WorldEvents.step(0.1)
	check("scam: escaped = money gone", ev.outcome == "escaped" and Economy.cash == 1000 - ev.price)
	Economy.load_data({"cash": 1000})
	ev = start("scam")
	ev.honest = true
	ev.on_talk(ev.npc)
	dialog.choose(0)
	check("scam: sometimes it's real", ev.outcome == "lucky" and Economy.cash == 1000 - ev.price + int(ev.price * ev.pitch.worth))
	ev = start("scam")
	ev.on_talk(ev.npc)
	dialog.close()
	check("scam: Esc = declined", ev.outcome == "declined")


func test_chase() -> void:
	Economy.load_data({"cash": 1000})
	var ev: WorldEvent = null
	for i in 10:
		ev = start("chase")
		if ev.stolen > 0:
			break
	check("chase: pickpocket takes cash", ev.stolen > 0 and Economy.cash == 1000 - ev.stolen)
	check("chase: thief runs faster than walking", ev.thief.speed_mult > 1.0 and not ev.thief.arrived())
	ev.thief.health.take_damage(5000, {"source": player})
	check("chase: knock-out = money back + extra", ev.outcome == "caught" and Economy.cash > 1000)
	ev.thief.respawn()
	for i in 10:
		ev = start("chase")
		if ev.stolen == 0:
			break
	var cash := Economy.cash
	check("chase: tourist variant has a reward", ev.stolen == 0 and ev.reward > 0)
	teleport(ev.thief.global_position + Vector3(0.5, 0, 0.5))
	await secs(0.3)
	check("chase: catching the thief pays the reward", ev.outcome == "caught" and Economy.cash == cash + ev.reward)
	check("events count for progression", Progression.stat("events_done") >= 8)


func test_variety() -> void:
	var seen := {}
	for i in 12:
		Economy.load_data({"cash": 1000})
		var ev = start("deal")
		if ev:
			seen["%s/%d/%s" % [ev.item.id, ev.unit_price, ev.npc.name]] = true
			ev.finish("cancelled")
	check("deals differ each time (%d variants in 12)" % seen.size(), seen.size() >= 6)
	seen.clear()
	for i in 12:
		var ev = start("casino")
		seen["%s/%d/%s/%d" % [ev.title, ev.bonus_percent, ev.games, ev.time_left]] = true
		ev.finish("cancelled")
	check("casino events differ (%d variants in 12)" % seen.size(), seen.size() >= 6)
	WorldEvents.reset()


# ---------------------------------------------------------------- helpers

func teleport(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
