extends WorldEvent
## A thief! Either your own pocket gets picked, or a tourist's camera.
## Catch them (get close or knock them out) before they get away.

const R := NpcProfile.Role
const LOOT := ["camera", "handtas", "zonnebril", "selfiestick", "souvenirhoed"]

var thief: Node3D
var victim: Node3D
var stolen := 0
var reward := 0
var loot := ""


func can_start(d: Node) -> bool:
	thief = d.pick_npc([R.CRIMINAL, R.RESIDENT], 3.0, 25.0)
	return thief != null


func start() -> bool:
	weight = 1.1
	claim(thief)
	thief.speed_mult = 1.55
	time_left = float(rng.randi_range(35, 50))
	var pocket := mini(rng.randi_range(3, 15) * 10, Economy.cash)
	if pocket >= 20 and rng.randf() < 0.55:
		stolen = pocket
		Economy.spend(stolen, "Zakkenroller!", "event_chase")
		title = "Zakkenroller!"
		description = "%s heeft %s uit je zak gerold! Achterna!" % [thief.npc_name, money(stolen)]
		thief.say(pick(["Gracias, gringo!", "Lekker zakgeld!", "Hehehe!"]), Color(1, 0.5, 0.4), true)
	else:
		victim = director.pick_npc([R.TOURIST, R.RESIDENT], 0.0, 40.0, Vector3.INF, [thief])
		loot = pick(LOOT)
		reward = rng.randi_range(6, 20) * 10
		title = "Houd de dief!"
		var who: String = victim.npc_name if victim else "Een toerist"
		description = "%s's %s is gestolen door %s! Beloning: %s." % [who, loot, thief.npc_name, money(reward)]
		if victim:
			victim.say("¡LADRÓN! Mijn %s!" % loot, Color(1, 0.5, 0.4), true)
	run_from_player(thief)
	NpcDirector.npc_knocked_out.connect(_on_knockout)
	return true


func tick(_dt: float) -> void:
	if thief.is_dead():
		return
	if player().global_position.distance_to(thief.global_position) < 2.2:
		_caught()
	elif thief.arrived() or rng.randf() < 0.15:
		run_from_player(thief)


func _caught() -> void:
	thief.say(pick(["Oké! Oké! Neem maar!", "Au! Ik deed het voor mijn moeder!"]), Color(1, 0.7, 0.4), true)
	Progression.add_reputation(3)
	if stolen > 0:
		var bonus := 10 + rng.randi_range(0, 3) * 10
		Economy.earn(stolen + bonus, "Teruggepakt (+ wat extra)", "event_chase")
		finish("caught", "Gepakt! Je krijgt je %s terug, plus %s 'excuses'." % [money(stolen), money(bonus)], Notify.GOOD)
	else:
		Economy.earn(reward, "Beloning voor de %s" % loot, "event_chase")
		finish("caught", "Gepakt! De %s is terug. Beloning: %s." % [loot, money(reward)], Notify.GOOD)


func _on_knockout(n: Node3D, by: Node3D) -> void:
	if n == thief and by and by.is_in_group("player"):
		_caught()


func timeout() -> void:
	finish("escaped", "%s is ontsnapt." % thief.npc_name, Notify.BAD)


func _cleanup() -> void:
	NpcDirector.npc_knocked_out.disconnect(_on_knockout)


func status() -> String:
	return "Pak %s: %d m" % [thief.npc_name, int(player().global_position.distance_to(thief.global_position))]
