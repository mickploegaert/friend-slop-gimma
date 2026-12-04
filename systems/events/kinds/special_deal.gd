extends WorldEvent
## A trader offers goods below value. Each time other goods, price and pitch.

const R := NpcProfile.Role
const ISLAND_OFFERS := [["gold_watch", 1], ["parrot", 1], ["loaded_dice", 1], ["cerveza", 12], ["sunscreen", 6], ["coconut", 20], ["flashlight", 3]]
const WESTERN_OFFERS := [["gold_watch", 1], ["loaded_dice", 1], ["whiskey", 4], ["tobacco", 6], ["coffee", 5], ["jerky", 10], ["dynamite", 2]]
const PITCHES := ["Special for you, friend. Today only. Right now only. Right here only.",
	"Fell off a wagon. A very respectable wagon.", "My cousin's got too many. Don't ask why.",
	"I'm movin' on. Out of the territory. Quick."]

var npc: Node3D
var item: ItemData
var amount := 1
var unit_price := 1
var _said := false


func can_start(d: Node) -> bool:
	npc = d.pick_npc([R.RESIDENT, R.TOURIST, R.CRIMINAL], 6.0, 30.0)
	return npc != null


func start() -> bool:
	var offer: Array = pick(WESTERN_OFFERS if western() else ISLAND_OFFERS)
	item = ItemData.find(offer[0])
	if item == null:
		return false
	amount = offer[1]
	unit_price = maxi(1, int(item.value * rng.randf_range(0.35, 0.7)))
	claim(npc)
	title = tr("A Special Deal")
	description = tr("%s offers %d× %s for %s.") % [npc.npc_name, amount, item.display_name, money(unit_price * amount)]
	time_left = 50.0
	return true


func tick(_dt: float) -> void:
	if npc.is_dead() or npc.state != "scripted":
		finish("cancelled")
	elif approach(npc) and not _said:
		_said = true
		npc.say(tr("Psst, partner! Take a look at this!"), Color(1, 0.85, 0.5), true)


func on_talk(n: Node3D) -> void:
	if n == npc:
		ask(tr("\"%s\"\n\n%d× %s (usually %s) for %s.") % [tr(pick(PITCHES)), amount, item.display_name,
			money(item.value * amount), money(unit_price * amount)], [tr("Buy"), tr("No")], _answer)


func _answer(choice: int) -> void:
	if choice != 0:
		npc.say(tr("Your loss, partner."), Color(0.85, 0.85, 0.85), true)
		finish("declined")
		return
	var r: Economy.Result = Economy.buy_item(item, amount, unit_price, PlayerInventory, "event_deal")
	if r != Economy.Result.OK:
		Notify.push(title, Economy.message(r), Notify.BAD)
		return
	npc.say(tr("A pleasure! I never saw you."), Color(0.6, 1, 0.6), true)
	finish("bought", tr("Bought: %d× %s for %s.") % [amount, item.display_name, money(unit_price * amount)], Notify.GOOD)


func status() -> String:
	return tr("%s is waiting for your answer") % npc.npc_name
