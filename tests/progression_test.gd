extends Node
## Progression + businesses, and their link with Economy, PlayerInventory and
## the save-system groundwork (SaveGame).
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- progression_test

var failures := 0
var main: Node
var player: CharacterBody3D
var inv: Inventory
var levels := []


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	player.third_person = false  # these checks aim along the head line (first person)
	inv = get_tree().root.get_node("PlayerInventory")
	Progression.level_changed.connect(func(l: int, _t: String) -> void: levels.append(l))
	await secs(0.3)
	test_setup()
	test_contacts_and_locks()
	test_buying()
	test_trade_income()
	test_upgrades()
	test_illegal_route()
	test_levels()
	test_save()
	await test_desk_ui()
	print("PROGRESSION TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func fresh(cash := 500) -> void:
	Progression.reset()
	Businesses.reset()
	Missions.reset()
	inv.load_data([])
	Economy.load_data({"cash": cash})
	levels.clear()


func test_setup() -> void:
	fresh()
	check("5 levels Nobody..Island Legend", Progression.LEVELS.size() == 5 and Progression.title() == "Nobody"
		and Progression.title(4) == "Island Legend")
	var all: Array = Businesses.all()
	check("5 businesses loaded", all.size() == 5, str(all.size()))
	check("legal, illegal and passive routes", all.any(func(b: BusinessData) -> bool: return b.illegal)
		and all.any(func(b: BusinessData) -> bool: return not b.illegal and b.supply_item != null)
		and all.any(func(b: BusinessData) -> bool: return b.supply_item == null))
	check("every business can be upgraded", all.all(func(b: BusinessData) -> bool: return b.upgrades.size() >= 2))


func test_contacts_and_locks() -> void:
	fresh()
	var err := Businesses.buy("fruit_stand")
	check("fruit stand locked without Don Ramón contact", err.begins_with("Requires contact") and Economy.cash == 500, err)
	check("tiki bar needs level Hustler", Businesses.buy("tiki_bar").contains("Hustler"))
	check("ramon mission available", "ramon_order" in Missions.available())
	Missions.accept("ramon_order")
	inv.add_item(ItemData.find("sunscreen"), 3)
	var reply := Missions.on_talk(main.get_node("World/Npcs/DonRamon"))
	check("mission hand-in gives contact, cash, reputation", Progression.has_contact("ramon") and Economy.cash == 590
		and Progression.reputation == 3 and inv.count(ItemData.find("sunscreen")) == 0, "%s %d" % [reply, Economy.cash])
	check("contact unlocks the fruit stand", Businesses.why_locked("fruit_stand") == "")


func test_buying() -> void:
	Economy.load_data({"cash": 100})
	var err := Businesses.buy("fruit_stand")
	check("can't buy without money", err != "" and not Businesses.is_owned("fruit_stand") and Economy.cash == 100, err)
	Economy.load_data({"cash": 5000})
	var rep := Progression.reputation
	err = Businesses.buy("fruit_stand")
	check("buy business through Economy", err == "" and Businesses.is_owned("fruit_stand") and Economy.cash == 3800, err)
	check("buying gives reputation + milestone", Progression.reputation == rep + 5 and Progression.milestones.has("first_business"))
	check("can't buy twice", Businesses.buy("fruit_stand") != "" and Economy.cash == 3800)
	check("net worth counts the business", Progression.net_worth() == 3800 + 1200)
	check("own_boss mission available, counts business", "own_boss" in Missions.available())


func test_trade_income() -> void:
	var coconut := ItemData.find("coconut")
	inv.add_item(coconut, 30)
	var moved := Businesses.restock_from("fruit_stand", inv)
	check("restock from inventory", moved == 30 and inv.count(coconut) == 0 and Businesses.state("fruit_stand").stock == 30)
	Businesses.advance(1.0)
	var s := Businesses.state("fruit_stand")
	check("1 hour: 8 customers buy 8 coconuts at $9", s.stock == 22 and s.register == 72, "%d %d" % [s.stock, s.register])
	Businesses.advance(0.25)
	Businesses.advance(0.25)
	check("fractional hours add up (no lost customers)", s.stock == 18 and s.register == 108, "%d %d" % [s.stock, s.register])
	s.stock = 40
	Businesses.advance(100.0)
	check("register is capped: sales stop when full", s.register == 297 and s.stock == 40 - (297 - 108) / 9,
		"%d %d" % [s.stock, s.register])
	var before := Economy.cash
	var got := Businesses.collect("fruit_stand")
	var tx: Dictionary = Economy.history.back()
	check("collect pays through Economy", got == 297 and Economy.cash == before + 297 and tx.source == "business_fruit_stand")
	check("register empty after collect", s.register == 0 and Businesses.collect("fruit_stand") == 0)
	var empty_stock: int = Businesses.state("fruit_stand").stock
	Businesses.state("fruit_stand").stock = 0
	Businesses.advance(5.0)
	check("no stock = no income", s.register == 0)
	Businesses.state("fruit_stand").stock = empty_stock
	before = Economy.cash
	var ordered := Businesses.order_stock("fruit_stand", 10)
	check("wholesale order: 10 at $4", ordered == 10 and Economy.cash == before - 40)


func test_upgrades() -> void:
	var before := Economy.cash
	check("upgrade 1: +50% customers", Businesses.upgrade("fruit_stand") == "" and is_equal_approx(Businesses.customers_per_hour("fruit_stand"), 12.0)
		and Economy.cash == before - 400)
	check("upgrade 2: higher price + unlock", Businesses.upgrade("fruit_stand") == "" and Businesses.sale_price("fruit_stand") == 15
		and Progression.has_unlock("smoothies"))
	Economy.load_data({"cash": 100})
	check("upgrade without money fails", Businesses.upgrade("fruit_stand") != "" and Businesses.state("fruit_stand").upgrades == 2)
	Economy.load_data({"cash": 10000})
	Businesses.upgrade("fruit_stand")
	check("all upgrades bought", Businesses.next_upgrade("fruit_stand") == null and Businesses.upgrade("fruit_stand") != ""
		and Businesses.stock_capacity("fruit_stand") == 80 and Businesses.register_capacity("fruit_stand") == 700)
	check("upgrades raise net worth", Businesses.total_value() == 1200 + 400 + 1200 + 3000)


func test_illegal_route() -> void:
	Progression.load_data({"level": 1, "contacts": ["el_topo"]})
	Economy.load_data({"cash": 20000})
	check("smuggling route buyable with El Topo at Hustler", Businesses.buy("smuggling") == "")
	Businesses.order_stock("smuggling", 8)
	var raids := []
	Businesses.raided.connect(func(id: String, st: int, cash: int) -> void: raids.append([id, st, cash]))
	Businesses.rng.seed = 7
	var hours := 0
	while raids.is_empty() and hours < 500:
		if Businesses.state("smuggling").stock == 0:
			Businesses.state("smuggling").stock = 8
		Businesses.advance(1.0)
		hours += 1
	var s := Businesses.state("smuggling")
	check("illegal business gets raided eventually", not raids.is_empty() and s.stock == 0 and s.register == 0 and s.raids == 1,
		"after %d h" % hours)
	Businesses.upgrade("smuggling")
	check("bribe upgrade lowers raid chance", is_equal_approx(Businesses.raid_chance("smuggling"), 0.02))
	Businesses.rng.seed = 1
	Businesses.state("fruit_stand").stock = 10
	for i in 200:
		Businesses.advance(1.0)
	check("legal businesses are never raided", Businesses.state("fruit_stand").raids == 0)


func test_levels() -> void:
	fresh(500)
	Missions.accept("tito_coconuts")
	inv.add_item(ItemData.find("coconut"), 6)
	Missions.on_talk(main.get_node("World/Npcs/Tito"))
	Missions.accept("pepe_vision")
	Missions.complete("pepe_vision")
	check("2 missions, still Nobody", Progression.stat("missions_done") == 2 and Progression.level == 0)
	Progression.add_reputation(8)
	check("rep 15 but poor: still Nobody", Progression.reputation == 15 and Progression.level == 0, str(Progression.reputation))
	var reqs := Progression.next_requirements()
	check("requirements list shows what's missing", reqs.size() == 5 and reqs[0].have < reqs[0].need)
	Economy.earn(1000, "test", "test")
	check("money pushes you to Hustler", Progression.level == 1 and levels == [1], "%d %s" % [Progression.level, levels])
	check("level up notification", main.get_node("HUD/Notifications").history.any(
		func(n: Dictionary) -> bool: return n.title == "LEVEL UP: Hustler"))
	Economy.spend(1500, "test", "test")
	check("levels never drop", Progression.level == 1)
	check("Hustler opens tiki bar (with Tito)", Businesses.why_locked("tiki_bar") == "")
	Progression.load_data({"level": 0, "reputation": 1000, "stats": {"missions_done": 99}, "milestones": ["a", "b", "c", "d", "e", "f", "g", "h"]})
	Businesses.load_data({"fruit_stand": {}, "tiki_bar": {}, "smuggling": {}, "souvenir_shop": {}, "casino_share": {}})
	Economy.load_data({"cash": 300000})
	Progression.add_stat("noop", 0)
	check("all requirements met: Island Legend", Progression.level == 4 and Progression.title() == "Island Legend")


func test_save() -> void:
	fresh(1234)
	Progression.load_data({"level": 2, "reputation": 42, "contacts": ["tito", "ramon"], "unlocks": ["smoothies"],
		"milestones": ["first_k"], "stats": {"missions_done": 6}})
	Economy.load_data({"cash": 20000})
	Businesses.buy("fruit_stand")
	Businesses.upgrade("fruit_stand")
	Businesses.order_stock("fruit_stand", 7)
	Businesses.advance(0.5)
	inv.add_item(ItemData.find("coconut"), 13)
	inv.add_item(ItemData.find("pistol"), 1)
	Missions.accept("express_parcel")  # needs tito_coconuts done
	Missions.accept("gerrit_snack")
	Missions.load_data({"completed": {"tito_coconuts": 1}})
	Missions.accept("express_parcel")
	Missions.accept("esteban_luck")
	Economy.earn(5, "win", "casino_slots")
	var cycle := get_tree().get_first_node_in_group("day_night")
	cycle.hour = 19.5
	var data := SaveGame.collect()
	var json := JSON.stringify(data)
	var parsed: Dictionary = JSON.parse_string(json)
	var expect: Array = [Economy.cash, inv.save_data(), Progression.save_data(), Businesses.save_data(), Missions.save_data()]
	fresh(1)
	cycle.hour = 8.0
	check("state wiped before load", Economy.cash == 1 and not Businesses.is_owned("fruit_stand") and Progression.level == 0)
	check("load from JSON", SaveGame.apply(parsed))
	check("economy restored", Economy.cash == expect[0], "%d vs %d" % [Economy.cash, expect[0]])
	check("inventory restored", inv.save_data() == expect[1] and inv.count(ItemData.find("parcel")) == 1, str(inv.save_data()))
	var p := Progression.save_data()
	check("progression restored", p == expect[2] and p.level == 2 and Progression.has_contact("ramon")
		and Progression.has_unlock("smoothies") and Progression.stat("missions_done") == 6, "%s
%s" % [p, expect[2]])
	var b := Businesses.state("fruit_stand")
	check("business restored", Businesses.is_owned("fruit_stand") and b.upgrades == 1 and b.stock == expect[3].fruit_stand.stock
		and b.register == expect[3].fruit_stand.register, str(b))
	check("missions restored (active, progress, timer, done)", Missions.is_active("express_parcel") and Missions.progress("esteban_luck") == 1
		and Missions.times_completed("tito_coconuts") == 1 and absf(Missions.time_left("express_parcel") - expect[4].active.express_parcel.time_left) < 0.5)
	check("world time restored", is_equal_approx(cycle.hour, 19.5))
	check("file round trip", SaveGame.save_file("user://test_save.json") == OK and SaveGame.load_file("user://test_save.json")
		and Economy.cash == expect[0])
	check("wrong version rejected", not SaveGame.apply({"version": 999, "economy": {"cash": 5}}) and Economy.cash == expect[0])
	Businesses.load_data({"no_such_business": {"owned": true}, "fruit_stand": {"owned": true, "upgrades": 99, "stock": -5}})
	check("bad save data is sanitised", Businesses.state("fruit_stand").upgrades == 3 and Businesses.state("fruit_stand").stock == 0)
	inv.load_data([{"id": "no_such_item", "amount": 3}, {"id": "water", "amount": 2}])
	check("unknown items skipped", inv.count(ItemData.find("water")) == 2 and inv.slots.size() == 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))


func test_desk_ui() -> void:
	fresh(5000)
	Progression.add_contact("ramon")
	var ui: Control = main.get_node("Menus/BusinessUI")
	var desk: Node3D = main.get_node("World/Interactables/Desk_fruit_stand")
	await aim(desk.global_position + Vector3(0, 0.05, 2.0), desk.global_position + Vector3(0, 0.9, 0))
	var interactor: Interactor = player.get_node("Head/Camera3D/Interactor")
	check("desk prompt", interactor.target is BusinessDesk and interactor.target.get_prompt().contains("te koop"),
		interactor.target.get_prompt() if interactor.target else "<none>")
	await press_e()
	check("E opens the business screen", ui.visible and ui.business_id == "fruit_stand")
	var buy := find_button(ui, "Kopen")
	check("buy button enabled", buy != null and not buy.disabled)
	buy.pressed.emit()
	check("bought through the UI", Businesses.is_owned("fruit_stand") and Economy.cash == 3800)
	check("sign shows owner", (desk.get_node("Status") as Label3D).text.begins_with("EIGENDOM"))
	inv.add_item(ItemData.find("coconut"), 5)
	find_button(ui, "Bijvullen").pressed.emit()
	check("restock button", Businesses.state("fruit_stand").stock == 5 and inv.count(ItemData.find("coconut")) == 0)
	Businesses.advance(0.5)
	var b := find_button(ui, "Kassa legen")
	b.pressed.emit()
	check("collect button", Businesses.state("fruit_stand").register == 0 and Economy.cash == 3836, str(Economy.cash))
	find_button(ui, "Kopen (").pressed.emit()
	check("upgrade button", Businesses.state("fruit_stand").upgrades == 1)
	ui.close()
	check("closes", not ui.visible and GameManager.current_menu == null)


# ---------------------------------------------------------------- helpers

func find_button(root: Node, prefix: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if (n as Button).text.begins_with(prefix) and n.is_visible_in_tree():
			return n
	return null


func aim(from: Vector3, at: Vector3) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	var d := at - (from + Vector3(0, 1.62, 0))
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	player.reset_physics_interpolation()
	for i in 6:
		await get_tree().physics_frame
		await get_tree().process_frame  # the camera follows in _process


func press_e() -> void:  # an input event: the Interactor listens in _unhandled_input
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
