extends Node
## Shop test: purchase/sell rules, exploits, and the shop UI opened via interaction.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- shop_test

const R := preload("res://systems/economy/economy.gd").Result
const SHOP_FILES := ["general_store", "weapon_shop", "black_market", "tiki_loco"]

var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	var eco: Node = get_tree().root.get_node("Economy")
	var inv: Inventory = get_tree().root.get_node("PlayerInventory")
	var shops := {}
	for f in SHOP_FILES:
		shops[f] = load("res://data/shops/%s.tres" % f)
	var general: ShopData = shops.general_store
	var weapons: ShopData = shops.weapon_shop
	var black: ShopData = shops.black_market
	var tiki: ShopData = shops.tiki_loco
	var item := func(id: String) -> ItemData: return load("res://data/items/%s.tres" % id)
	var entry := func(shop: ShopData, id: String) -> ShopEntry:
		for e in shop.entries:
			if e.item.id == id:
				return e
		return null

	# --- assortments
	check("each shop has its own assortment", general.entries.size() >= 6 and weapons.entries.size() >= 6 and black.entries.size() >= 5)
	check("weapon shop sells weapons + ammo only", weapons.entries.all(func(e: ShopEntry) -> bool: return e.item.category in [ItemData.Category.WEAPON, ItemData.Category.AMMO]))
	check("general store sells no weapons", general.entries.all(func(e: ShopEntry) -> bool: return e.item.category in [ItemData.Category.GENERAL, ItemData.Category.FOOD]))

	# --- buying
	var cash0: int = eco.cash
	var water: ShopEntry = entry.call(general, "water")
	check("buy 4 water", general.purchase(water, 4, inv) == R.OK and inv.count(water.item) == 4 and eco.cash == cash0 - 20)
	check("buy 0 rejected", general.purchase(water, 0, inv) == R.INVALID_AMOUNT and eco.cash == cash0 - 20)
	check("buy entry of another shop rejected", general.purchase(entry.call(weapons, "pistol"), 1, inv) == R.INVALID_AMOUNT)
	var shotgun: ShopEntry = entry.call(weapons, "shotgun")
	check("shotgun too expensive", weapons.purchase(shotgun, 1, inv) == R.INSUFFICIENT_FUNDS and inv.count(shotgun.item) == 0 and weapons.stock_of(shotgun) == 2)
	eco.earn(5000, "test money")
	var cash1: int = eco.cash
	check("buy shotgun", weapons.purchase(shotgun, 1, inv) == R.OK and eco.cash == cash1 - 900 and weapons.stock_of(shotgun) == 1)
	check("buy beyond stock rejected", weapons.purchase(shotgun, 2, inv) == R.OUT_OF_STOCK and weapons.stock_of(shotgun) == 1 and eco.cash == cash1 - 900)
	check("buy last one", weapons.purchase(shotgun, 1, inv) == R.OK and weapons.stock_of(shotgun) == 0)
	check("sold out", weapons.purchase(shotgun, 1, inv) == R.OUT_OF_STOCK)
	var ammo: ShopEntry = entry.call(weapons, "mag_pistol")
	check("buy 15 full magazines (stacks of 10)", weapons.purchase(ammo, 15, inv) == R.OK and inv.count(ammo.item) == 15 and inv.total_rounds(ammo.item) == 180)
	check("weapon shop sells a unit for every gun", entry.call(weapons, "mag_smg") != null and entry.call(weapons, "speedloader") != null and entry.call(weapons, "shell_box") != null)
	var parrot: ShopEntry = entry.call(black, "parrot")
	check("black market custom price", black.price_of(parrot) == 400 and black.price_of(parrot) > parrot.item.value)
	var old_cap := inv.capacity
	inv.capacity = inv.slots.size()
	var cash2: int = eco.cash
	check("full inventory: no money taken", black.purchase(parrot, 1, inv) == R.NO_SPACE and eco.cash == cash2 and black.stock_of(parrot) == 1)
	inv.capacity = old_cap

	# --- selling
	var cash3: int = eco.cash
	check("sell shotgun at weapon shop (50%)", weapons.sell(shotgun.item, 1, inv) == R.OK and eco.cash == cash3 + 450)
	check("weapon shop refuses water", weapons.sell(water.item, 1, inv) == R.NOT_SELLABLE and inv.count(water.item) == 4)
	check("tiki bar buys nothing", tiki.sell(water.item, 1, inv) == R.NOT_SELLABLE)
	check("cannot sell what you don't have", general.sell(item.call("coconut"), 1, inv) == R.NOT_ENOUGH_ITEMS)
	inv.add_item(item.call("lottery"), 1)
	check("unsellable lottery ticket", general.sell(item.call("lottery"), 1, inv) == R.NOT_SELLABLE)
	inv.add_item(item.call("wallet"), 1)
	var cash4: int = eco.cash
	check("black market buys found wallet (70%)", black.sell(item.call("wallet"), 1, inv) == R.OK and eco.cash == cash4 + 42)

	# --- exploit: no shop may buy an item for more than any shop sells it
	var arbitrage := []
	for s in shops.values():
		for e in s.entries:
			for buyer in shops.values():
				if buyer.accepts(e.item) and buyer.sell_price(e.item) >= s.price_of(e):
					arbitrage.append("%s %s->%s" % [e.item.id, s.id, buyer.id])
	check("no buy-low-sell-high loop", arbitrage.is_empty(), str(arbitrage))
	check("all transactions logged with shop id", eco.history.back().source == "black_market")

	# --- UI via the world: weapon shop hatch
	var player: CharacterBody3D = main.get_node("Player")
	player.third_person = false
	var interactor: Interactor = player.get_node("Head/Camera3D/Interactor")
	var ui: Control = main.get_node("Menus/ShopUI")
	await aim(player, Vector3(-20.6, 0.1, -23.4), Vector3(-22.4, 1.6, -23.4))
	check("weapon shop hatch targeted", interactor.target is ShopCounter, interactor.target.get_prompt() if interactor.target else "<none>")
	await press("interact")
	check("shop UI opens", ui.visible and ui.shop == weapons and get_tree().root.get_node("GameManager").current_menu == ui)
	check("player frozen in shop", not player.controls_enabled)
	ui.request_buy(entry.call(weapons, "machete"))
	ui.set_quantity(2)
	var cash5: int = eco.cash
	check("confirm buys 2 machetes", ui.confirm() == R.OK and eco.cash == cash5 - 240 and inv.count(item.call("machete")) == 2)
	eco.spend(eco.cash, "empty wallet for test")
	ui.request_buy(entry.call(weapons, "pistol"))
	check("UI reports insufficient funds", ui.confirm() == R.INSUFFICIENT_FUNDS and ui._feedback.text == "Not enough money.")
	ui.selling = true
	ui._refresh()
	ui.request_sell(item.call("machete"))
	ui.set_quantity(99)
	check("sell quantity clamped to owned", ui._qty == 2)
	check("confirm sells 2 machetes", ui.confirm() == R.OK and eco.cash == 120 and inv.count(item.call("machete")) == 0)
	await press("pause")
	check("Esc closes shop, controls back", not ui.visible and player.controls_enabled and get_tree().root.get_node("GameManager").current_menu == null)

	await aim(player, Vector3(53.8, 0.1, 12.2), Vector3(55.5, 1.3, 12.4))
	await press("interact")
	check("El Topo opens black market", ui.visible and ui.shop == black)
	ui.close()

	print("SHOP TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func aim(player: CharacterBody3D, from: Vector3, at: Vector3) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	var d := at - (from + Vector3(0, 1.62, 0))
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	for i in 6:
		await get_tree().process_frame


func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 2:
		await get_tree().process_frame
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await get_tree().process_frame


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
