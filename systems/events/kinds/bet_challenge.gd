extends WorldEvent
## An NPC walks up and challenges you: a coin flip, or a race to a place.

const R := NpcProfile.Role
const PLACES := {"pier": "het einde van de pier", "harbor": "de haven", "tiki_bar": "Tiki Loco", "market": "de markt",
	"plaza": "het casinoplein", "beach": "het strand", "alley": "het steegje"}
const OPENERS := ["Hé jij! Ja, jij. Zin in een gokje?", "Psst. Ik voel me gelukkig vandaag. Jij?",
	"Amigo! Ik wed dat je het niet durft.", "Mijn oma zegt dat ik niet mag gokken. Mijn oma is er niet."]

var npc: Node3D
var stake := 0
var variant := ""
var place_tag := ""
var place_pos := Vector3.ZERO
var race_time := 0.0
var racing := false
var _said := false


func can_start(d: Node) -> bool:
	npc = d.pick_npc([R.TOURIST, R.RESIDENT], 6.0, 30.0)
	return npc != null and Economy.cash >= 20


func start() -> bool:
	weight = 1.2
	stake = mini(pick([20, 30, 50, 75, 100, 150]), Economy.cash)
	variant = "coin"
	var p := player().global_position
	var tags := PLACES.keys()
	tags.shuffle()
	for tag in tags:
		for spot in NpcDirector.places(tag):
			var d: float = p.distance_to(spot)
			if d > 25.0 and d < 80.0 and rng.randf() < 0.6:
				variant = "race"
				place_tag = tag
				place_pos = spot
				race_time = snappedf(d / 6.5 + 6.0, 1.0)
				break
		if variant == "race":
			break
	claim(npc)
	title = "Weddenschap!"
	description = "%s wil met je wedden om %s." % [npc.npc_name, money(stake)]
	time_left = 45.0
	return true


func tick(_dt: float) -> void:
	if racing:
		if player().global_position.distance_to(place_pos) < 4.5:
			Economy.earn(stake * 2, "Weddenschap gewonnen", "event_bet")
			finish("won", "Gehaald! %s betaalt %s." % [npc.npc_name, money(stake * 2)], Notify.GOOD)
		return
	if npc.is_dead() or npc.state != "scripted":
		finish("cancelled")
		return
	if approach(npc) and not _said:
		_said = true
		npc.say(pick(OPENERS), Color(1, 0.85, 0.5), true)


func on_talk(n: Node3D) -> void:
	if racing or n != npc:
		return
	if variant == "coin":
		ask("%s gooit een munt op. Inzet: %s. Raad je goed, dan krijg je het dubbele." % [npc.npc_name, money(stake)],
			["Kop", "Munt", "Nee, dank je"], _coin)
	else:
		ask("\"Ik wed %s dat je niet binnen %d seconden bij %s bent.\" Win je, dan krijg je %s." % [money(stake), int(race_time), PLACES[place_tag], money(stake * 2)],
			["Deal! (%s)" % money(stake), "Nee, dank je"], _race)


func _coin(choice: int) -> void:
	if choice < 0 or choice > 1:
		_decline()
		return
	if Economy.spend(stake, "Weddenschap", "event_bet") != Economy.Result.OK:
		Notify.push(title, "Je hebt niet genoeg geld.", Notify.BAD)
		return
	var flip := rng.randi() % 2
	var side: String = ["Kop", "Munt"][flip]
	if flip == choice:
		Economy.earn(stake * 2, "Weddenschap gewonnen", "event_bet")
		npc.say("%s?! Dat kan niet!" % side, Color(1, 0.6, 0.5), true)
		finish("won", "%s! Je wint %s." % [side, money(stake * 2)], Notify.GOOD)
	else:
		npc.say("%s! Hahaha!" % side, Color(0.6, 1, 0.6), true)
		finish("lost", "%s. Je verliest %s." % [side, money(stake)], Notify.BAD)


func _race(choice: int) -> void:
	if choice != 0:
		_decline()
		return
	if Economy.spend(stake, "Weddenschap", "event_bet") != Economy.Result.OK:
		Notify.push(title, "Je hebt niet genoeg geld.", Notify.BAD)
		return
	racing = true
	time_left = race_time
	description = "Ren naar %s!" % PLACES[place_tag]
	npc.say("¡Vamos! De tijd loopt!", Color(1, 0.85, 0.5), true)


func _decline() -> void:
	npc.say(pick(["Lafaard!", "Pfff. Toerist.", "Ook goed. Meer geld voor mij."]), Color(0.85, 0.85, 0.85), true)
	finish("declined")


func timeout() -> void:
	if racing:
		finish("lost", "Te laat! %s houdt je %s." % [npc.npc_name, money(stake)], Notify.BAD)
	else:
		npc.say("Laat ook maar.", Color(0.85, 0.85, 0.85), true)
		finish("ignored")


func status() -> String:
	if racing:
		return "Naar %s: %d m" % [PLACES[place_tag], int(player().global_position.distance_to(place_pos))]
	return "Praat met %s" % npc.npc_name
