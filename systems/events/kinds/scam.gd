extends WorldEvent
## Someone offers something too good to be true. Usually it is. If you were
## scammed, catch the crook (get close or knock them out) for your money back.

const R := NpcProfile.Role
const PITCHES := [
	{"id": "ticket", "text": "\"I got a winning ticket, but my stage leaves NOW. %s and it's yours. It's worth %s!\"", "worth": 3.0},
	{"id": "watch", "text": "\"Genuine railroad-grade gold watch. Genuine. For you, just %s. Back East it's %s!\"", "worth": 2.5},
	{"id": "map", "text": "\"A map to the Lost Dutchman's silver. %s. The silver's worth %s. At least.\"", "worth": 5.0},
	{"id": "claim", "text": "\"Deed to a gold claim up in the hills. Gotta sell quick, family trouble. %s. It'll pay out %s.\"", "worth": 4.0},
]

var npc: Node3D
var pitch: Dictionary
var price := 0
var honest := false
var fleeing := false
var _said := false


func can_start(d: Node) -> bool:
	npc = d.pick_npc([R.RESIDENT, R.CRIMINAL, R.TOURIST], 6.0, 30.0)
	return npc != null and Economy.cash >= 30


func start() -> bool:
	pitch = pick(PITCHES)
	price = mini(rng.randi_range(3, 15) * 10, Economy.cash)
	honest = rng.randf() < 0.25
	claim(npc)
	title = tr("A Golden Opportunity?")
	description = tr("%s has an offer that sounds too good to be true.") % npc.npc_name
	time_left = 45.0
	NpcDirector.npc_knocked_out.connect(_on_knockout)
	return true


func tick(_dt: float) -> void:
	if fleeing:
		if npc.is_dead():
			return
		if player().global_position.distance_to(npc.global_position) < 2.2:
			_caught()
		elif npc.arrived() or rng.randf() < 0.2:
			run_from_player(npc)
		return
	if npc.is_dead() or npc.state != "scripted":
		finish("cancelled")
	elif approach(npc) and not _said:
		_said = true
		npc.say(tr("Psst! Friend! Got a minute?"), Color(1, 0.85, 0.5), true)


func on_talk(n: Node3D) -> void:
	if fleeing or n != npc:
		return
	ask(tr(pitch.text) % [money(price), money(int(price * pitch.worth))], [tr("Buy (%s)") % money(price), tr("No")], _answer)


func _answer(choice: int) -> void:
	if choice != 0:
		Progression.add_reputation(1 if not honest else 0)
		npc.say(tr("Your loss!") if honest else tr("Tsk. Sharp one, ain't ya."), Color(0.85, 0.85, 0.85), true)
		finish("declined", tr("You walked away.") + ("" if honest else " " + tr("Good call: it was a swindle.")))
		return
	if Economy.spend(price, "Bought from %s" % npc.npc_name, "event_scam") != Economy.Result.OK:
		Notify.push(title, tr("Not enough money."), Notify.BAD)
		return
	if honest:
		var win := int(price * pitch.worth)
		Economy.earn(win, "It was real!", "event_scam")
		finish("lucky", tr("Unbelievable: it was real! You make %s.") % money(win), Notify.GOOD)
		return
	fleeing = true
	npc.speed_mult = 1.5
	time_left = 35.0
	title = tr("Swindled!")
	description = tr("%s is running off with your %s! Get after 'em!") % [npc.npc_name, money(price)]
	Notify.push(title, description, Notify.BAD)
	npc.say(tr(pick(["So long, sucker!", "Much obliged for the donation!", "Pleasure doin' business!"])), Color(1, 0.5, 0.4), true)
	run_from_player(npc)


func _caught() -> void:
	Economy.earn(price, "Money back from %s" % npc.npc_name, "event_scam")
	Progression.add_reputation(3)
	npc.say(tr("Ow! Okay, okay, here!"), Color(1, 0.7, 0.4), true)
	finish("caught", tr("Caught 'em! You get your %s back.") % money(price), Notify.GOOD)


func _on_knockout(n: Node3D, by: Node3D) -> void:
	if n == npc and fleeing and Players.is_player(by):
		_caught()


func timeout() -> void:
	if fleeing:
		finish("escaped", tr("%s got away with your %s.") % [npc.npc_name, money(price)], Notify.BAD)
	else:
		finish("ignored")


func _cleanup() -> void:
	NpcDirector.npc_knocked_out.disconnect(_on_knockout)


func status() -> String:
	if fleeing:
		return tr("Catch %s: %d m") % [npc.npc_name, int(player().global_position.distance_to(npc.global_position))]
	return tr("Talk to %s") % npc.npc_name
