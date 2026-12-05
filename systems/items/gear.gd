class_name Gear
extends RefCounted
## Equipment (GDD: armour, hats, saddlebags): gear works while you carry it -
## the best piece for each slot counts, the rest is just spare. No equip screen
## to fiddle with in a gunfight.
##   hat  -> head_armor: takes the sting out of headshots
##   body -> armor: a share of every hit soaked up
##   bag  -> extra_slots: more room in the saddlebags

const SLOTS := ["hat", "body", "bag"]
const BASE_CAPACITY := 24


## The piece that counts for `slot` in `inv` (highest protection / room), or null.
static func worn(inv: Inventory, slot: String) -> ItemData:
	var best: ItemData = null
	for s in inv.slots:
		var it: ItemData = s.item
		if it.gear_slot == slot and (best == null or _score(it) > _score(best)):
			best = it
	return best


static func _score(it: ItemData) -> float:
	return it.armor + it.head_armor + it.extra_slots * 0.01 + it.value * 0.000001  # (ties: the finer piece)


## Applies what `inv` holds to `player`: armour on its Health, bag room on `inv`.
## Returns {"hat": item or null, "body": ..., "bag": ...}.
static func apply(player: Node, inv: Inventory) -> Dictionary:
	var on := {}
	for slot in SLOTS:
		on[slot] = worn(inv, slot)
	var h: Health = player.get("health")
	if h:
		h.armor = (on.body as ItemData).armor if on.body else 0.0
		h.head_armor = (on.hat as ItemData).head_armor if on.hat else 0.0
	var room: int = BASE_CAPACITY + ((on.bag as ItemData).extra_slots if on.bag else 0)
	inv.capacity = maxi(room, inv.slots.size())  # never strand what's already packed
	return on


## One line for the inventory detail panel.
static func describe(it: ItemData) -> String:
	if it.armor > 0.0:
		return TranslationServer.translate("Stops %d%% of every hit while you carry it.") % roundi(it.armor * 100)
	if it.head_armor > 0.0:
		return TranslationServer.translate("Headshots hurt %d%% less while you carry it.") % roundi(it.head_armor / 2.0 * 100)
	if it.extra_slots > 0:
		return TranslationServer.translate("+%d slots while you carry it.") % it.extra_slots
	return ""
