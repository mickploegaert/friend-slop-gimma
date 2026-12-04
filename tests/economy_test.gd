extends Node
## Economy + inventory test:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- economy_test

const R := preload("res://systems/economy/economy.gd").Result

var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var eco: Node = get_tree().root.get_node("Economy")
	var inv: Inventory = get_tree().root.get_node("PlayerInventory")
	var water: ItemData = load("res://data/items/water.tres")
	var pistol: ItemData = load("res://data/items/pistol.tres")
	var lottery: ItemData = load("res://data/items/lottery.tres")
	var tx_count := [0]
	eco.transaction_recorded.connect(func(_t: Dictionary) -> void: tx_count[0] += 1)

	check("starting cash 500", eco.cash == 500)
	check("earn 0 rejected", eco.earn(0, "test") == R.INVALID_AMOUNT)
	check("earn negative rejected", eco.earn(-50, "test") == R.INVALID_AMOUNT)
	check("spend negative rejected", eco.spend(-50, "test") == R.INVALID_AMOUNT)
	check("spend too much rejected", eco.spend(501, "test") == R.INSUFFICIENT_FUNDS and eco.cash == 500)
	check("huge amount rejected", eco.earn(eco.MAX_TRANSACTION + 1, "test") == R.INVALID_AMOUNT)
	check("can_afford", eco.can_afford(500) and not eco.can_afford(501) and not eco.can_afford(-1))
	check("spend ok", eco.spend(100, "test", "unit") == R.OK and eco.cash == 400)
	check("history records spend", eco.history.back().type == "spend" and eco.history.back().amount == 100 and eco.history.back().balance == 400)
	check("earn ok", eco.earn(50, "test") == R.OK and eco.cash == 450)
	eco.cash = 99999  # must be refused (prints an error by design)
	check("cash is read-only", eco.cash == 450)

	check("buy unaffordable rejected", eco.buy_item(pistol, 1, 450 + 1, inv) == R.INSUFFICIENT_FUNDS and inv.count(pistol) == 0 and eco.cash == 450)
	check("buy negative quantity rejected", eco.buy_item(water, -3, 5, inv) == R.INVALID_AMOUNT and eco.cash == 450)
	check("buy negative price rejected", eco.buy_item(water, 3, -5, inv) == R.INVALID_AMOUNT and eco.cash == 450)
	check("buy overflow rejected", eco.buy_item(water, 1000000, 1000000, inv) == R.INVALID_AMOUNT and eco.cash == 450)
	check("buy 3 water", eco.buy_item(water, 3, 5, inv) == R.OK and inv.count(water) == 3 and eco.cash == 435)
	check("buy logged with item", eco.history.back().type == "buy" and eco.history.back().item_id == "water" and eco.history.back().quantity == 3)

	inv.add_item(water, 25)
	check("stacks split at max_stack", inv.count(water) == 28 and inv.slots.size() == 3 and inv.slots[0].amount == 10 and inv.slots[2].amount == 8)
	var old_capacity := inv.capacity
	inv.capacity = 3
	check("space_for respects stacks", inv.space_for(water, 10) == 2)
	check("buy without space rolls back", eco.buy_item(pistol, 1, 10, inv) == R.NO_SPACE and eco.cash == 435 and inv.count(pistol) == 0)
	check("add_item adds only what fits", inv.add_item(water, 5) == 2 and inv.count(water) == 30)
	inv.capacity = old_capacity

	check("sell 5 water", eco.sell_item(water, 5, 2, inv) == R.OK and inv.count(water) == 25 and eco.cash == 445)
	check("sell more than owned rejected", eco.sell_item(water, 26, 2, inv) == R.NOT_ENOUGH_ITEMS and inv.count(water) == 25 and eco.cash == 445)
	check("sell not owned rejected", eco.sell_item(pistol, 1, 300, inv) == R.NOT_ENOUGH_ITEMS and eco.cash == 445)
	inv.add_item(lottery, 1)
	check("unsellable item rejected", eco.sell_item(lottery, 1, 2, inv) == R.NOT_SELLABLE and inv.count(lottery) == 1)
	check("sell negative quantity rejected", eco.sell_item(water, -1, 2, inv) == R.INVALID_AMOUNT)

	check("remove more than owned does nothing", not inv.remove_item(water, 99) and inv.count(water) == 25)
	check("remove across stacks", inv.remove_item(water, 15) and inv.count(water) == 10)
	check("remove all clears slots", inv.remove_item(water, 10) and inv.count(water) == 0 and not inv.has(water))
	check("totals groups items", inv.totals().size() == 1 and inv.totals()[0].item == lottery)
	check("every transaction signalled", tx_count[0] == 4, "count=%d" % tx_count[0])
	check("money format", eco.format_money(1234567) == "$ 1.234.567" and eco.format_money(-5) == "-$ 5")

	print("ECONOMY TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
