extends Node
## Missions: every kind, progress, rewards, time limits, availability, UI.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- mission_test

var failures := 0
var main: Node
var player: CharacterBody3D
var inv: Inventory
var npcs: Node
var interactor: Interactor
var messages: Array[String] = []
var notes: Node


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	player.third_person = false  # these checks aim along the head line (first person)
	npcs = main.get_node("World/Npcs")
	notes = main.get_node("HUD/Notifications")
	inv = get_tree().root.get_node("PlayerInventory")
	interactor = player.get_node("Head/Camera3D/Interactor")
	interactor.message.connect(func(t: String) -> void: messages.append(t))
	for n in get_tree().get_nodes_in_group("npcs"):
		n.set_physics_process(false)  # keep NPCs where the test expects them
	await secs(0.3)
	test_catalogue()
	test_availability()
	await test_trade_and_request()
	await test_delivery()
	await test_time_limit()
	test_casino()
	test_combat()
	await test_discovery()
	test_talk_and_business()
	await test_ui()
	print("MISSION TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func test_catalogue() -> void:
	var kinds := {}
	var ok := true
	for m in Missions.all():
		kinds[m.kind] = true
		ok = ok and m.title != "" and m.objective != "" and m.description != "" and (m.reward_cash > 0 or m.reward_reputation > 0)
	check("%d missions, all 7 kinds" % Missions.all().size(), Missions.all().size() >= 15 and kinds.size() == 7)
	check("each has objective, description and reward", ok)


func test_availability() -> void:
	var av := Missions.available()
	check("starter missions offered", "tito_coconuts" in av and "pepe_vision" in av and "esteban_luck" in av and "own_boss" in av)
	check("chain: express parcel after Tito", not "express_parcel" in av and Missions.why_unavailable("express_parcel").begins_with("First"))
	check("contact-gated: El Topo's crate", Missions.why_unavailable("topo_crate").contains("El Topo"))
	check("level-gated: high roller", Missions.why_unavailable("high_roller").contains("Established"))
	check("accept", Missions.accept("tito_coconuts") == "" and Missions.is_active("tito_coconuts") and Missions.tracked == "tito_coconuts")
	check("no double accept", Missions.accept("tito_coconuts") != "")
	Missions.accept("pepe_vision")
	Missions.accept("gerrit_snack")
	check("max 3 active", Missions.accept("lupe_wallet").begins_with("You already have 3"))
	Missions.abandon("gerrit_snack")
	check("abandon frees a slot", not Missions.is_active("gerrit_snack") and Missions.accept("lupe_wallet") == "")
	Missions.abandon("pepe_vision")
	check("notification on start", notes.history.any(func(n: Dictionary) -> bool: return n.title.begins_with("Mission started")))


func test_trade_and_request() -> void:
	var tito: Node = npcs.get_node("Tito")
	var talk: Interactable = Interactable.find_on(tito)
	inv.add_item(ItemData.find("coconut"), 4)
	check("progress follows the inventory (4/6)", Missions.progress("tito_coconuts") == 4 and Missions.progress_text("tito_coconuts").begins_with("Coconut: 4/6"),
		Missions.progress_text("tito_coconuts"))
	check("NPC prompt shows the hand-in", talk.get_prompt().begins_with("Hand over") and talk.get_prompt().contains("(4/6)"), talk.get_prompt())
	talk.interact(interactor)
	check("not enough: NPC says what's missing", Missions.is_active("tito_coconuts") and messages.back().contains("6"), messages.back())
	inv.add_item(ItemData.find("coconut"), 3)
	var cash := Economy.cash
	var rep := Progression.reputation
	talk.interact(interactor)
	check("TRADE done: 6 coconuts handed over", not Missions.is_active("tito_coconuts") and inv.count(ItemData.find("coconut")) == 1)
	check("reward: cash, reputation, contact", Economy.cash == cash + 60 and Progression.reputation == rep + 4 and Progression.has_contact("tito"))
	check("completion notification", notes.history.back().title.begins_with("MISSION COMPLETE") or notes.history.any(
		func(n: Dictionary) -> bool: return n.title == "MISSION COMPLETE: Kokosnoten voor Tito"))
	check("tracking moves to the next active mission", Missions.tracked == "lupe_wallet")
	# REQUEST: Lupe's wallet, picked up from the bench next to her
	var wallet: Node = main.get_node("World/Interactables/PickupWallet")
	Interactable.find_on(wallet).interact(interactor)
	check("wallet picked up", inv.count(ItemData.find("wallet")) == 1)
	Interactable.find_on(npcs.get_node("SenoraLupe")).interact(interactor)
	check("REQUEST done: Lupe has her wallet back", Missions.times_completed("lupe_wallet") == 1 and inv.count(ItemData.find("wallet")) == 0
		and Progression.has_contact("lupe"))


func test_delivery() -> void:
	check("chain opened express parcel", Missions.accept("express_parcel") == "")
	var parcel := ItemData.find("parcel")
	check("package handed out on accept (not sellable)", inv.count(parcel) == 1 and not parcel.sellable)
	Missions.track("express_parcel")
	await secs(0.4)
	var beacon: Node3D = main.get_node_or_null("MissionBeacon")
	var target: Vector3 = Missions.target_position("express_parcel")
	check("world beacon on the target", beacon != null and beacon.visible and beacon.global_position.distance_to(target) < 0.1)
	check("tracker shows the mission", notes._mission_box.visible and notes._m_title.text == "Spoedlevering" and notes._m_progress.text.contains("m"),
		notes._m_progress.text)
	var cash := Economy.cash
	teleport(target + Vector3(1, 0, 1))
	await secs(0.5)
	check("DELIVERY done at the apartment", Missions.times_completed("express_parcel") == 1 and inv.count(parcel) == 0 and Economy.cash == cash + 140)
	check("beacon hidden without target", not beacon.visible)


func test_time_limit() -> void:
	teleport(Vector3(0, 0.1, 10))
	check("repeatable delivery can be taken again", Missions.accept("express_parcel") == "")
	Missions._active.express_parcel.time_left = 0.3
	var failed := []
	Missions.mission_failed.connect(func(id: String, r: String) -> void: failed.append([id, r]), CONNECT_ONE_SHOT)
	await secs(0.6)
	check("time limit fails the mission", not Missions.is_active("express_parcel") and failed.size() == 1 and failed[0][1].contains("Time"))
	check("failed: package taken back, no reward", inv.count(ItemData.find("parcel")) == 0 and Missions.times_completed("express_parcel") == 1)


func test_casino() -> void:
	Missions.accept("esteban_luck")
	Economy.earn(50, "test", "mission_test")
	check("non-casino income doesn't count", Missions.progress("esteban_luck") == 0)
	var cash := Economy.cash
	for i in 3:
		Economy.earn(20, "Gokkast", "casino_slots")
	check("CASINO done after 3 wins", Missions.times_completed("esteban_luck") == 1 and Progression.has_contact("esteban")
		and Economy.cash == cash + 60 + 150)


func test_combat() -> void:
	Progression.load_data({"level": 2, "reputation": 50, "contacts": Progression.contacts.keys(), "stats": Progression.stats})
	check("combat mission at Hustler+", Missions.accept("ruiz_manny") == "")
	var manny: Node = npcs.get_node("Manny")
	var chucho: Node = npcs.get_node("Chucho")
	manny.health.take_damage(1000, {"source": chucho})
	check("KO by someone else doesn't count", Missions.is_active("ruiz_manny"))
	manny.respawn()
	var cash := Economy.cash
	manny.health.take_damage(1000, {"source": player})
	check("COMBAT done: Manny knocked out", Missions.times_completed("ruiz_manny") == 1 and Economy.cash == cash + 350 and Progression.has_contact("ruiz"))
	Missions.accept("gang_war")
	chucho.health.take_damage(1000, {"source": player})
	check("progress counts per profile (1/3)", Missions.progress("gang_war") == 1 and Missions.progress_text("gang_war") == "Knocked out: 1/3")
	Missions.abandon("gang_war")
	manny.respawn()
	chucho.respawn()


func test_discovery() -> void:
	Missions.accept("pepe_vision")
	var target: Vector3 = Missions.target_position("pepe_vision")
	check("discovery target = a pier spot", target != null and target.x > 40.0)
	teleport(target + Vector3(0, 0.3, 0))
	await secs(0.5)
	check("DISCOVERY done at the pier", Missions.times_completed("pepe_vision") == 1 and Progression.has_contact("pepe"))
	check("follow-up discovery unlocked", "alley_secret" in Missions.available())
	teleport(Vector3(0, 0.1, 10))


func test_talk_and_business() -> void:
	check("Lupe's message unlocked by her wallet", Missions.accept("lupe_message") == "")
	var pepe: Node = npcs.get_node("Pepe")
	check("talk prompt", Interactable.find_on(pepe).get_prompt() == "Talk (mission)")
	Interactable.find_on(pepe).interact(interactor)
	check("TALK done", Missions.times_completed("lupe_message") == 1)
	Missions.accept("own_boss")
	Progression.add_contact("ramon")
	Economy.load_data({"cash": 5000})
	Businesses.buy("fruit_stand")
	check("BUSINESS done: own a business", Missions.times_completed("own_boss") == 1)
	var done := Progression.stat("missions_done")
	check("missions counted for progression (%d)" % done, done >= 8 and Progression.milestones.has("errand"))
	Progression.add_contact("el_topo")
	Missions.accept("topo_crate")
	Missions.complete("topo_crate")
	check("illegal jobs counted", Progression.stat("illegal_jobs") == 1)


func test_ui() -> void:
	var ui: Control = main.get_node("Menus/JournalUI")
	var ev := InputEventAction.new()
	ev.action = "journal"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	check("J opens the journal", ui.visible and GameManager.current_menu == ui)
	ui.selected = "gerrit_snack"
	ui.refresh()
	var accept := find_button(ui, "Accept")
	check("detail shows accept", accept != null and not accept.disabled)
	accept.pressed.emit()
	check("accepted from the journal", Missions.is_active("gerrit_snack"))
	check("detail shows progress + stop", find_button(ui, "Stoppen") != null)
	ui.tabs.current_tab = 1
	check("career tab lists level and requirements", ui._career.get_child_count() > 10)
	ui.tabs.current_tab = 2
	check("business tab lists 5 businesses", ui._business.get_child_count() == 6)
	ui.tabs.current_tab = 0
	ui.close()
	check("journal closes", not ui.visible and GameManager.current_menu == null)


# ---------------------------------------------------------------- helpers

func teleport(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func find_button(root: Node, prefix: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if (n as Button).text.begins_with(prefix) and n.is_visible_in_tree():
			return n
	return null


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
