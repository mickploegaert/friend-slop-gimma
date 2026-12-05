class_name ShopData
extends Resource
## Reusable shop definition (one .tres per shop in data/shops/).
## All money goes through the Economy autoload; this only adds shop rules
## (prices, stock, what the shop buys back).

const Result := preload("res://systems/economy/economy.gd").Result

@export var id := ""
@export var display_name := ""
@export var tagline := ""
@export var accent_color := Color(0.13, 0.62, 0.6)
@export var entries: Array[ShopEntry] = []
@export var buys_from_player := true
## Item categories this shop buys (ItemData.Category). Empty = everything sellable.
@export var buy_categories: Array[int] = []
## Fraction of an item's value paid when buying from the player. Keep it below 1
## so buy-then-sell can never make money.
@export_range(0.0, 0.95) var sell_ratio := 0.5

var _stock := {}  # runtime stock per entry (session only)


func price_of(entry: ShopEntry) -> int:
	var base: int = entry.price if entry.price > 0 else entry.item.value
	return maxi(1, roundi(base * Fame.buy_mult())) if base > 0 else base  # fame: heroes get a discount


func stock_of(entry: ShopEntry) -> int:
	if entry.stock < 0:
		return -1
	if not _stock.has(entry):
		_stock[entry] = entry.stock
	return _stock[entry]


func accepts(item: ItemData) -> bool:
	return buys_from_player and item != null and item.sellable \
		and (buy_categories.is_empty() or buy_categories.has(item.category))


func sell_price(item: ItemData) -> int:
	return maxi(1, int(floor(item.value * sell_ratio * Fame.sell_mult())))  # fame: outlaws get a fence's respect


## Held back until you're famous enough (GDD §8 unlocks).
func locked(entry: ShopEntry) -> bool:
	return entry != null and Progression.reputation < entry.min_fame


func purchase(entry: ShopEntry, quantity: int, inventory: Inventory) -> Result:
	if entry == null or not entries.has(entry) or quantity <= 0:
		return Result.INVALID_AMOUNT
	if locked(entry):
		return Result.LOCKED
	var stock := stock_of(entry)
	if stock >= 0 and quantity > stock:
		return Result.OUT_OF_STOCK
	var result: Result = Economy.buy_item(entry.item, quantity, price_of(entry), inventory, id)
	if result == Result.OK and stock >= 0:
		_stock[entry] = stock - quantity
	return result


func sell(item: ItemData, quantity: int, inventory: Inventory) -> Result:
	if not accepts(item):
		return Result.NOT_SELLABLE
	return Economy.sell_item(item, quantity, sell_price(item), inventory, id)
