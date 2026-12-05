extends Node
## The Steam demo gate (Demo, docs/LAUNCH_PLAN.md §3): five posters, no secret
## names, the story stops after Act II with a "to be continued" card, PvP hidden.
## Switching the flag back gives the full game.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- demo_test

var failures := 0


func _ready() -> void:
	get_tree().root.set_meta("instant_ai", true)
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	Bounties.travel_chance = 0.0
	await secs(1.5)

	check("full game by default (no demo feature tag)", not Demo.on())
	var full := ids(Bounties.available())
	Demo.forced = 1
	check("demo on", Demo.on())

	# Posters
	var demo := ids(Bounties.available())
	check("only demo posters on the board", demo.size() > 0 and demo.all(func(id: String) -> bool: return id in Demo.POSTERS), str(demo))
	check("fewer posters than the full game", demo.size() < full.size(), "%d vs %d" % [demo.size(), full.size()])
	check("no secret names for sale", Bounties.secrets_left().is_empty())
	check("can't take a full-game poster", not Bounties.accept("bank_robber") and Bounties.active == null)
	check("can take a demo poster", Bounties.accept("card_shark") and Bounties.active != null and Bounties.active.id == "card_shark")
	Bounties.abandon()
	await frames(3)
	check("dropped it again", Bounties.active == null)

	# Board
	var board: BountyBoard = main.get_node("World/Bounty/BountyBoard")
	board.open()
	await frames(2)
	var texts := labels(board.ui)
	check("board says DEMO", texts.any(func(t: String) -> bool: return "[DEMO]" in t), str(texts.slice(0, 1)))
	board.close()
	await frames(2)
	for id in Demo.POSTERS:
		Bounties.completed[id] = "alive"
	check("all demo posters done", Demo.posters_done() and Bounties.available().is_empty())
	board.open()
	await frames(2)
	texts = labels(board.ui)
	check("board thanks you once the demo posters are in", texts.any(func(t: String) -> bool: return "every poster in the demo" in t))
	board.close()
	await frames(2)
	for id in Demo.POSTERS:
		Bounties.completed.erase(id)

	# Story stops after Act II
	Story.set_flag("act", 2)
	Story.set_flag("beat_posters", 1)
	Story.set_flag("beat_ledger", 1)
	Story.set_flag("beat_pike", 1)
	var ended := [false]
	Story.demo_ended.connect(func() -> void: ended[0] = true)
	Story._maybe_act3()
	await frames(3)
	check("no Act III in the demo", Story.act() == 2)
	check("to be continued", ended[0] and Story.flag("demo_end") == 1)
	check("journal says the demo is over", "end of the demo" in Story.objective())
	var card: DemoEndCard = null
	for c in get_tree().root.get_children():
		if c is DemoEndCard:
			card = c
	check("end card shows", card != null and card.visible and GameManager.current_menu == card.panel)
	if card:
		await secs(2.6)
		check("card fades in", card.panel.modulate.a > 0.9, str(card.panel.modulate.a))
		card.close()
		await frames(2)
	check("keep riding gives the controls back", GameManager.current_menu == null)
	Story._maybe_act3()
	await frames(2)
	check("the card only comes once", get_tree().root.get_children().filter(func(c: Node) -> bool: return c is DemoEndCard).is_empty())

	# Co-op without PvP
	Coop.set_pvp(true)
	check("PvP can't be switched on", not Combat.pvp_enabled)
	var menu := Coop.open_menu()
	await frames(2)
	var pvp_shown := false
	for b in menu.find_children("*", "CheckButton", true, false):
		pvp_shown = pvp_shown or (b as CheckButton).visible
	check("PvP switch hidden in the co-op window", menu != null and not pvp_shown)
	GameManager.close_menu(menu)
	menu.get_parent().queue_free()
	await frames(2)

	# Back to the full game
	Demo.forced = 0
	Story.set_flag("demo_end", 0)
	Story._maybe_act3()
	check("full game: Act III follows", Story.act() == 3)
	check("full game: the whole board again", ids(Bounties.available()).size() >= full.size())
	Coop.set_pvp(true)
	check("full game: PvP switch works", Combat.pvp_enabled)
	Coop.set_pvp(false)
	Demo.forced = -1

	print("DEMO TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func ids(list: Array) -> Array:
	return list.map(func(b: BountyData) -> String: return b.id)


func labels(root: Node) -> Array:
	return root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
