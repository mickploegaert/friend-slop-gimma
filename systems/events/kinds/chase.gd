extends WorldEvent
## A thief! Either your own pocket gets picked, or a tourist's camera.
## Catch them (get close or knock them out) before they get away.

const R := NpcProfile.Role
const ISLAND_LOOT := ["camera", "handbag", "sunglasses", "selfie stick", "souvenir hat"]
const WESTERN_LOOT := ["pocket watch", "purse", "saddlebag", "Sunday hat", "silver locket"]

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
		Economy.spend(stolen, "Pickpocket!", "event_chase")
		title = tr("Pickpocket!")
		description = tr("%s lifted %s from your pocket! After 'em!") % [thief.npc_name, money(stolen)]
		thief.say(tr(pick(["Much obliged, stranger!", "Easy money!", "Hehehe!"])), Color(1, 0.5, 0.4), true)
	else:
		victim = director.pick_npc([R.TOURIST, R.RESIDENT], 0.0, 40.0, Vector3.INF, [thief])
		loot = tr(pick(WESTERN_LOOT if western() else ISLAND_LOOT))
		reward = rng.randi_range(6, 20) * 10
		title = tr("Stop, thief!")
		var who: String = victim.npc_name if victim else tr("A visitor")
		description = tr("%s's %s was stolen by %s! Reward: %s.") % [who, loot, thief.npc_name, money(reward)]
		if victim:
			victim.say(tr("THIEF! My %s!") % loot, Color(1, 0.5, 0.4), true)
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
	thief.say(tr(pick(["Okay! Okay! Take it!", "Ow! I did it for my ma!"])), Color(1, 0.7, 0.4), true)
	Progression.add_reputation(3)
	if stolen > 0:
		var bonus := 10 + rng.randi_range(0, 3) * 10
		Economy.earn(stolen + bonus, "Got it back (+ a little extra)", "event_chase")
		finish("caught", tr("Caught 'em! You get your %s back, plus %s in 'apologies'.") % [money(stolen), money(bonus)], Notify.GOOD)
	else:
		Economy.earn(reward, "Reward for the %s" % loot, "event_chase")
		finish("caught", tr("Caught 'em! The %s is back. Reward: %s.") % [loot, money(reward)], Notify.GOOD)


func _on_knockout(n: Node3D, by: Node3D) -> void:
	if n == thief and Players.is_player(by):
		_caught()


func timeout() -> void:
	finish("escaped", tr("%s got away.") % thief.npc_name, Notify.BAD)


func _cleanup() -> void:
	NpcDirector.npc_knocked_out.disconnect(_on_knockout)


func status() -> String:
	return tr("Catch %s: %d m") % [thief.npc_name, int(player().global_position.distance_to(thief.global_position))]
