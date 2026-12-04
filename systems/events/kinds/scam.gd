extends WorldEvent
## Someone offers something too good to be true. Usually it is. If you were
## scammed, catch the crook (get close or knock them out) for your money back.

const R := NpcProfile.Role
const PITCHES := [
	{"id": "ticket", "text": "\"Ik heb een winnend lot, maar mijn boot vertrekt NU. %s en hij is van jou. Hij is %s waard!\"", "worth": 3.0},
	{"id": "watch", "text": "\"Echte Rolex. Ro-lex. Met een streepje. Voor jou maar %s. In de winkel %s!\"", "worth": 2.5},
	{"id": "map", "text": "\"Een schatkaart van de piraten van San Cordoba. %s. De schat is %s waard. Minstens.\"", "worth": 5.0},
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
	title = "Een buitenkansje?"
	description = "%s heeft een aanbod dat te mooi lijkt om waar te zijn." % npc.npc_name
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
		npc.say("Psst! Vriend! Heb je even?", Color(1, 0.85, 0.5), true)


func on_talk(n: Node3D) -> void:
	if fleeing or n != npc:
		return
	ask(pitch.text % [money(price), money(int(price * pitch.worth))], ["Kopen (%s)" % money(price), "Nee"], _answer)


func _answer(choice: int) -> void:
	if choice != 0:
		Progression.add_reputation(1 if not honest else 0)
		npc.say("Jouw verlies!" if honest else "Tsk. Slimme toerist.", Color(0.85, 0.85, 0.85), true)
		finish("declined", "Je liep weg." + ("" if honest else " Goed gezien: het was oplichterij."))
		return
	if Economy.spend(price, "Aankoop van %s" % npc.npc_name, "event_scam") != Economy.Result.OK:
		Notify.push(title, "Niet genoeg geld.", Notify.BAD)
		return
	if honest:
		var win := int(price * pitch.worth)
		Economy.earn(win, "Het was echt!", "event_scam")
		finish("lucky", "Ongelofelijk: het was echt! Je verdient %s." % money(win), Notify.GOOD)
		return
	fleeing = true
	npc.speed_mult = 1.5
	time_left = 35.0
	title = "Opgelicht!"
	description = "%s gaat ervandoor met je %s! Pak hem!" % [npc.npc_name, money(price)]
	Notify.push(title, description, Notify.BAD)
	npc.say(pick(["Hasta luego, sucker!", "Bedankt voor je donatie!", "Nooit meer terugkomen? Prima!"]), Color(1, 0.5, 0.4), true)
	run_from_player(npc)


func _caught() -> void:
	Economy.earn(price, "Geld terug van %s" % npc.npc_name, "event_scam")
	Progression.add_reputation(3)
	npc.say("Au! Oké oké, hier!", Color(1, 0.7, 0.4), true)
	finish("caught", "Gepakt! Je krijgt je %s terug." % money(price), Notify.GOOD)


func _on_knockout(n: Node3D, by: Node3D) -> void:
	if n == npc and fleeing and by and by.is_in_group("player"):
		_caught()


func timeout() -> void:
	if fleeing:
		finish("escaped", "%s is ontsnapt met je %s." % [npc.npc_name, money(price)], Notify.BAD)
	else:
		finish("ignored")


func _cleanup() -> void:
	NpcDirector.npc_knocked_out.disconnect(_on_knockout)


func status() -> String:
	if fleeing:
		return "Pak %s: %d m" % [npc.npc_name, int(player().global_position.distance_to(npc.global_position))]
	return "Praat met %s" % npc.npc_name
