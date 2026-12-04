extends Node
## Businesses autoload: who owns what, stock, register and upgrades.
## Time is game hours from the day/night cycle (advance() for tests/saves).
## All money moves through Economy; stock comes from the player's inventory or
## is bought wholesale here.

signal business_changed(id: String)
signal raided(id: String, lost_stock: int, lost_cash: int)

const DIR := "res://data/businesses/"
const WHOLESALE_MARKUP := 1.25  ## ordering stock at the desk costs more than shopping yourself

var rng := RandomNumberGenerator.new()
var _data := {}  # id -> BusinessData (sorted by price)
var _state := {}  # id -> {owned, upgrades, stock, register, carry, sold, raids}
var _last_hour := -1.0


func _ready() -> void:
	rng.randomize()
	for f in ResourceLoader.list_directory(DIR):
		if f.ends_with(".tres"):
			var b: BusinessData = load(DIR + f)
			_data[b.id] = b
	var ids := _data.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _data[a].price < _data[b].price)
	var sorted := {}
	for id in ids:
		sorted[id] = _data[id]
	_data = sorted
	reset()


func _process(_delta: float) -> void:
	var h := NpcDirector.hour()
	if _last_hour < 0.0:
		_last_hour = h
		return
	var passed := fposmod(h - _last_hour, 24.0)
	if passed < 0.05:
		return
	_last_hour = h
	if passed < 3.0:  # bigger jumps are debug time-setting, not play
		advance(passed)


func all() -> Array:
	return _data.values()


func get_data(id: String) -> BusinessData:
	return _data.get(id)


func state(id: String) -> Dictionary:
	return _state[id]


func is_owned(id: String) -> bool:
	return _state.has(id) and _state[id].owned


func owned_count() -> int:
	return _state.values().filter(func(s: Dictionary) -> bool: return s.owned).size()


## What owned businesses are worth (purchase + upgrades): counts for net worth.
func total_value() -> int:
	var v := 0
	for id in _data:
		if is_owned(id):
			v += _data[id].price
			for i in _state[id].upgrades:
				v += _data[id].upgrades[i].cost
	return v


# ---------------------------------------------------------------- effective stats

func _bought(id: String) -> Array:
	return _data[id].upgrades.slice(0, _state[id].upgrades)


func customers_per_hour(id: String) -> float:
	var bonus := 0.0
	for u in _bought(id):
		bonus += u.customers_bonus
	return _data[id].customers_per_hour * (1.0 + bonus)


func stock_capacity(id: String) -> int:
	return _data[id].stock_capacity + _sum(id, "stock_bonus")


func register_capacity(id: String) -> int:
	return _data[id].register_capacity + _sum(id, "register_bonus")


func sale_price(id: String) -> int:
	return _data[id].sale_price + _sum(id, "price_bonus")


func passive_per_hour(id: String) -> int:
	return _data[id].passive_per_hour + _sum(id, "passive_bonus")


func raid_chance(id: String) -> float:
	var c: float = _data[id].raid_chance_per_hour
	for u in _bought(id):
		c *= u.raid_factor
	return c


## Rough $/hour while stocked, for the UI.
func income_per_hour(id: String) -> int:
	if _data[id].supply_item == null:
		return passive_per_hour(id)
	return int(customers_per_hour(id) * sale_price(id))


func wholesale_price(id: String) -> int:
	var item: ItemData = _data[id].supply_item
	return maxi(1, ceili(item.value * WHOLESALE_MARKUP)) if item else 0


func next_upgrade(id: String) -> BusinessUpgrade:
	var n: int = _state[id].upgrades
	return _data[id].upgrades[n] if n < _data[id].upgrades.size() else null


func _sum(id: String, field: String) -> int:
	var total := 0
	for u in _bought(id):
		total += u.get(field)
	return total


# ---------------------------------------------------------------- actions (return "" or an error)

func why_locked(id: String) -> String:
	var b: BusinessData = _data[id]
	return Progression.meets(b.min_level, b.contact, b.required_unlock)


func buy(id: String) -> String:
	if not _data.has(id):
		return "Onbekende zaak."
	if is_owned(id):
		return "Die is al van jou."
	var locked := why_locked(id)
	if locked != "":
		return locked
	var b: BusinessData = _data[id]
	if Economy.spend(b.price, "Gekocht: %s" % b.display_name, "business_" + id) != Economy.Result.OK:
		return Economy.message(Economy.Result.INSUFFICIENT_FUNDS)
	_state[id].owned = true
	Progression.add_stat("businesses_bought")
	Progression.add_reputation(b.reputation_on_buy)
	Notify.push("Zaak gekocht", "%s is van jou! Vul de voorraad aan en kom de kassa legen." % b.display_name, Notify.GOLD)
	business_changed.emit(id)
	return ""


func upgrade(id: String) -> String:
	if not is_owned(id):
		return "Koop de zaak eerst."
	var u := next_upgrade(id)
	if u == null:
		return "Alles is al verbeterd."
	if Economy.spend(u.cost, "Verbetering: %s" % u.title, "business_" + id) != Economy.Result.OK:
		return Economy.message(Economy.Result.INSUFFICIENT_FUNDS)
	_state[id].upgrades += 1
	for unlock_id in u.unlocks:
		Progression.unlock(unlock_id)
	Progression.add_stat("upgrades")
	Notify.push("Verbeterd: %s" % u.title, _data[id].display_name, Notify.GOOD)
	business_changed.emit(id)
	return ""


## Moves supply items from `inventory` into stock. Returns how many moved.
func restock_from(id: String, inventory: Inventory) -> int:
	var b: BusinessData = _data.get(id)
	if b == null or b.supply_item == null or not is_owned(id):
		return 0
	var n := mini(inventory.count(b.supply_item), stock_capacity(id) - _state[id].stock)
	if n <= 0 or not inventory.remove_item(b.supply_item, n):
		return 0
	_state[id].stock += n
	business_changed.emit(id)
	return n


## Orders up to `amount` units at the wholesale price. Returns how many arrived.
func order_stock(id: String, amount: int) -> int:
	var b: BusinessData = _data.get(id)
	if b == null or b.supply_item == null or not is_owned(id):
		return 0
	var n := mini(amount, stock_capacity(id) - _state[id].stock)
	if n <= 0:
		return 0
	n = mini(n, Economy.cash / wholesale_price(id))
	if n <= 0 or Economy.spend(n * wholesale_price(id), "Voorraad %dx %s" % [n, b.supply_item.display_name], "business_" + id) != Economy.Result.OK:
		return 0
	_state[id].stock += n
	business_changed.emit(id)
	return n


## Empties the register into the player's cash. Returns the amount.
func collect(id: String) -> int:
	if not is_owned(id):
		return 0
	var amount: int = _state[id].register
	if amount <= 0:
		return 0
	_state[id].register = 0
	Economy.earn(amount, "Opbrengst %s" % _data[id].display_name, "business_" + id)
	business_changed.emit(id)
	return amount


## Simulates `hours` of trade for every owned business.
func advance(hours: float) -> void:
	for id in _data:
		if not is_owned(id) or hours <= 0.0:
			continue
		var s: Dictionary = _state[id]
		var b: BusinessData = _data[id]
		var before: int = s.register
		var room: int = register_capacity(id) - s.register
		if b.supply_item:
			var demand: float = s.carry + customers_per_hour(id) * hours
			var customers := int(demand)
			s.carry = demand - customers
			var sold := mini(mini(customers, s.stock), room / maxi(1, sale_price(id)))
			s.stock -= sold
			s.sold += sold
			s.register += sold * sale_price(id)
		else:
			var earned: float = s.carry + passive_per_hour(id) * hours
			var whole := mini(int(earned), room)
			s.carry = earned - int(earned)
			s.register += whole
		if b.illegal and (s.stock > 0 or s.register > 0) and rng.randf() < 1.0 - pow(1.0 - raid_chance(id), hours):
			_raid(id)
		elif s.register != before:
			business_changed.emit(id)


func _raid(id: String) -> void:
	var s: Dictionary = _state[id]
	var lost_stock: int = s.stock
	var lost_cash: int = s.register
	s.stock = 0
	s.register = 0
	s.raids += 1
	Notify.push("INVAL: %s" % _data[id].display_name,
		"De politie nam %d stuks en %s mee. Verbeteringen verkleinen de kans." % [lost_stock, Economy.format_money(lost_cash)], Notify.BAD)
	raided.emit(id, lost_stock, lost_cash)
	business_changed.emit(id)


# ---------------------------------------------------------------- save

func save_data() -> Dictionary:
	var out := {}
	for id in _state:
		if _state[id].owned:
			out[id] = _state[id].duplicate()
	return out


func load_data(d: Dictionary) -> void:
	reset()
	for id in d:
		if not _data.has(id):
			continue  # business removed from the game: ignore
		var s: Dictionary = d[id]
		_state[id] = {"owned": bool(s.get("owned", true)),
			"upgrades": clampi(int(s.get("upgrades", 0)), 0, _data[id].upgrades.size()),
			"stock": clampi(int(s.get("stock", 0)), 0, 100000), "register": maxi(0, int(s.get("register", 0))),
			"carry": float(s.get("carry", 0.0)), "sold": int(s.get("sold", 0)), "raids": int(s.get("raids", 0))}
		business_changed.emit(id)


func reset() -> void:
	for id in _data:
		_state[id] = {"owned": false, "upgrades": 0, "stock": 0, "register": 0, "carry": 0.0, "sold": 0, "raids": 0}
