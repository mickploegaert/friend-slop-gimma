extends Node
## Central economy (autoload "Economy"). The ONLY place the player's cash changes.
## Shops, casino, missions etc. call earn/spend/buy_item/sell_item and get a
## Result code back; amounts are validated here, never by the callers.
## Money is whole dollars (int) so there are no rounding exploits.

signal cash_changed(cash: int, delta: int)
signal transaction_recorded(transaction: Dictionary)

enum Result { OK, INVALID_AMOUNT, INSUFFICIENT_FUNDS, NO_SPACE, NOT_ENOUGH_ITEMS, NOT_SELLABLE, OUT_OF_STOCK, LOCKED }

const MESSAGES := {
	Result.OK: "Done.",
	Result.INVALID_AMOUNT: "Invalid amount.",
	Result.INSUFFICIENT_FUNDS: "Not enough money.",
	Result.NO_SPACE: "Your saddlebags are full.",
	Result.NOT_ENOUGH_ITEMS: "You don't have enough of that.",
	Result.NOT_SELLABLE: "You can't sell that here.",
	Result.OUT_OF_STOCK: "Sold out.",
	Result.LOCKED: "Not to a nobody. Make a name for yourself first.",
}
const MAX_TRANSACTION := 10_000_000
const HISTORY_SIZE := 200

@export var starting_cash := 500

## Read-only for everyone else.
var cash: int:
	get:
		return _cash
	set(_value):
		push_error("Economy.cash is read-only: use earn() / spend().")

## Newest last. Each: {type, amount, balance, reason, source, item_id, quantity, time}
var history: Array[Dictionary] = []

var _cash := 0


func _ready() -> void:
	_cash = starting_cash


static func message(result: Result) -> String:
	return TranslationServer.translate(MESSAGES[result])


## "$ 12.500" (dot as thousands separator).
static func format_money(amount: int) -> String:
	var s := str(absi(amount))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-$ " if amount < 0 else "$ ") + s + out


func can_afford(amount: int) -> bool:
	return _valid(amount) and _cash >= amount


func earn(amount: int, reason: String, source := "") -> Result:
	if not _valid(amount):
		return Result.INVALID_AMOUNT
	_apply(amount, "earn", reason, source)
	return Result.OK


func spend(amount: int, reason: String, source := "") -> Result:
	if not _valid(amount):
		return Result.INVALID_AMOUNT
	if _cash < amount:
		return Result.INSUFFICIENT_FUNDS
	_apply(-amount, "spend", reason, source)
	return Result.OK


## Pays `unit_price * quantity` and adds the items; all or nothing.
func buy_item(item: ItemData, quantity: int, unit_price: int, inventory: Inventory, source := "") -> Result:
	if item == null or quantity <= 0 or unit_price < 0 or not _valid_or_zero(unit_price * quantity):
		return Result.INVALID_AMOUNT
	var total := unit_price * quantity
	if _cash < total:
		return Result.INSUFFICIENT_FUNDS
	if not inventory.can_add(item, quantity):
		return Result.NO_SPACE
	inventory.add_item(item, quantity)
	_apply(-total, "buy", "%dx %s" % [quantity, item.display_name], source, item.id, quantity)
	return Result.OK


## Removes the items and pays `unit_price * quantity`; all or nothing.
func sell_item(item: ItemData, quantity: int, unit_price: int, inventory: Inventory, source := "") -> Result:
	if item == null or quantity <= 0 or unit_price < 0 or not _valid_or_zero(unit_price * quantity):
		return Result.INVALID_AMOUNT
	if not item.sellable:
		return Result.NOT_SELLABLE
	if not inventory.has(item, quantity):
		return Result.NOT_ENOUGH_ITEMS
	inventory.remove_item(item, quantity)
	_apply(unit_price * quantity, "sell", "%dx %s" % [quantity, item.display_name], source, item.id, quantity)
	return Result.OK


# ---------------------------------------------------------------- save

func save_data() -> Dictionary:
	return {"cash": _cash}


## Loading is not a transaction: no history entry, but listeners hear the new balance.
func load_data(d: Dictionary) -> void:
	var before := _cash
	_cash = clampi(int(d.get("cash", starting_cash)), 0, MAX_TRANSACTION * 100)
	history.clear()
	cash_changed.emit(_cash, _cash - before)


func _valid(amount: int) -> bool:
	return amount > 0 and amount <= MAX_TRANSACTION


func _valid_or_zero(amount: int) -> bool:
	return amount >= 0 and amount <= MAX_TRANSACTION


func _apply(delta: int, type: String, reason: String, source: String, item_id := "", quantity := 0) -> void:
	_cash += delta
	var tx := {"type": type, "amount": absi(delta), "balance": _cash, "reason": reason, "source": source,
		"item_id": item_id, "quantity": quantity, "time": Time.get_unix_time_from_system()}
	history.append(tx)
	if history.size() > HISTORY_SIZE:
		history.pop_front()
	transaction_recorded.emit(tx)
	if delta != 0:
		cash_changed.emit(_cash, delta)
