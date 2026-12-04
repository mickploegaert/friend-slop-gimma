class_name Inventory
extends Node
## Slot-based inventory with stacking. The player's inventory is the autoload
## "PlayerInventory"; the same class can be reused for stashes, NPCs, etc.

signal changed

@export var capacity := 24

## Each slot: {"item": ItemData, "amount": int}. Read-only from outside: use the methods.
var slots: Array[Dictionary] = []
## Ammo units (ItemData.rounds > 0) each keep their own fill:
## item id -> Array of rounds per unit, fullest first. Size always == count(item).
var fills := {}
## Old saves sold loose rounds; they load as full units + one partial.
const LEGACY_AMMO := {"ammo_9mm": "mag_pistol", "shells": "shell_box"}


## How many of `amount` would fit right now.
func space_for(item: ItemData, amount: int) -> int:
	if item == null or amount <= 0:
		return 0
	var room := 0
	for s in slots:
		if s.item == item:
			room += item.max_stack - s.amount
	room += (capacity - slots.size()) * item.max_stack
	return mini(room, amount)


func can_add(item: ItemData, amount: int) -> bool:
	return amount > 0 and space_for(item, amount) == amount


## Adds as many as fit; returns how many were added.
func add_item(item: ItemData, amount := 1) -> int:
	var to_add := space_for(item, amount)
	var left := to_add
	for s in slots:
		if left == 0:
			break
		if s.item == item and s.amount < item.max_stack:
			var n := mini(left, item.max_stack - s.amount)
			s.amount += n
			left -= n
	while left > 0:
		var n := mini(left, item.max_stack)
		slots.append({"item": item, "amount": n})
		left -= n
	if item.rounds > 0:  # new units come full
		var f: Array = fills.get(item.id, [])
		for i in to_add:
			f.push_front(item.rounds)
		fills[item.id] = f
	if to_add > 0:
		changed.emit()
	return to_add


## Removes exactly `amount` or nothing at all.
func remove_item(item: ItemData, amount := 1) -> bool:
	if amount <= 0 or count(item) < amount:
		return false
	var left := amount
	for i in range(slots.size() - 1, -1, -1):  # take from the last stacks first
		if slots[i].item != item:
			continue
		var n := mini(left, slots[i].amount)
		slots[i].amount -= n
		left -= n
		if slots[i].amount == 0:
			slots.remove_at(i)
		if left == 0:
			break
	if item.rounds > 0:  # the emptiest units go first
		var f: Array = fills.get(item.id, [])
		f.resize(maxi(0, f.size() - amount))
		fills[item.id] = f
	changed.emit()
	return true


func count(item: ItemData) -> int:
	var total := 0
	for s in slots:
		if s.item == item:
			total += s.amount
	return total


func has(item: ItemData, amount := 1) -> bool:
	return count(item) >= amount


## Distinct items with total amounts, in slot order: [{"item", "amount"}].
func totals() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var index := {}
	for s in slots:
		if index.has(s.item):
			result[index[s.item]].amount += s.amount
		else:
			index[s.item] = result.size()
			result.append({"item": s.item, "amount": s.amount})
	return result


func total_value() -> int:
	var v := 0
	for s in slots:
		v += s.item.value * s.amount
	return v


# ---------------------------------------------------------------- ammo units

## Rounds in each unit of an ammo item, fullest first (a copy).
func rounds_in(item: ItemData) -> Array:
	return (fills.get(item.id, []) as Array).duplicate() if item else []


func total_rounds(item: ItemData) -> int:
	var t := 0
	for r in rounds_in(item):
		t += r
	return t


## Takes the fullest unit out (a magazine swap); returns its rounds, -1 if none.
func take_unit(item: ItemData) -> int:
	var f := rounds_in(item)
	if f.is_empty():
		return -1
	var r: int = f[0]
	f.remove_at(0)
	fills[item.id] = f
	_remove_slot_amount(item, 1)
	return r


## Puts one unit holding `rounds` back (an ejected magazine). false if no room.
func add_unit(item: ItemData, rounds: int) -> bool:
	if not can_add(item, 1):
		return false
	add_item(item, 1)
	var f: Array = fills[item.id]
	f.remove_at(0)
	f.append(clampi(rounds, 0, item.rounds))
	f.sort()
	f.reverse()
	changed.emit()
	return true


## Takes loose rounds (shells loaded one by one), emptiest unit first;
## a unit that runs empty is thrown away. Returns how many were taken.
func take_rounds(item: ItemData, amount: int) -> int:
	var f := rounds_in(item)
	var taken := 0
	while taken < amount and not f.is_empty():
		var n := mini(amount - taken, f[-1])
		f[-1] -= n
		taken += n
		if f[-1] == 0:
			f.pop_back()
			_remove_slot_amount(item, 1)
	fills[item.id] = f
	if taken > 0:
		changed.emit()
	return taken


## Puts loose rounds back: tops up partial units, then new ones. Returns rounds that fit.
func add_rounds(item: ItemData, amount: int) -> int:
	var f := rounds_in(item)
	var left := amount
	for i in range(f.size() - 1, -1, -1):
		var n := mini(left, item.rounds - int(f[i]))
		f[i] += n
		left -= n
	f.sort()
	f.reverse()
	fills[item.id] = f
	while left > 0 and add_unit(item, mini(left, item.rounds)):
		left -= mini(left, item.rounds)
	changed.emit()
	return amount - left


func _remove_slot_amount(item: ItemData, amount: int) -> void:
	var left := amount
	for i in range(slots.size() - 1, -1, -1):
		if slots[i].item != item or left == 0:
			continue
		var n := mini(left, slots[i].amount)
		slots[i].amount -= n
		left -= n
		if slots[i].amount == 0:
			slots.remove_at(i)
	changed.emit()


# ---------------------------------------------------------------- save

func save_data() -> Array:
	return totals().map(func(t: Dictionary) -> Dictionary:
		var d := {"id": t.item.id, "amount": t.amount}
		if t.item.rounds > 0:
			d["fills"] = rounds_in(t.item)
		return d)


## Unknown item ids (removed from the game) are skipped.
func load_data(list: Array) -> void:
	slots.clear()
	fills.clear()
	for e in list:
		var id := str(e.get("id", ""))
		var item := ItemData.find(id)
		if item == null and LEGACY_AMMO.has(id):  # loose rounds -> units
			add_rounds(ItemData.find(LEGACY_AMMO[id]), int(e.get("amount", 0)))
			continue
		if item == null:
			continue
		var added := add_item(item, int(e.get("amount", 0)))
		if item.rounds > 0 and e.has("fills"):
			var f: Array = []
			for r in e.fills:
				f.append(clampi(int(r), 0, item.rounds))
			f.resize(added)  # entries missing from the save count as full units
			for i in f.size():
				if f[i] == null:
					f[i] = item.rounds
			f.sort()
			f.reverse()
			fills[item.id] = f
	changed.emit()
