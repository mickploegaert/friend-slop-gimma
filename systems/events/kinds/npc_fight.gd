extends WorldEvent
## Two NPCs start arguing, then one attacks. Knock out the aggressor and the
## victim rewards you; or let the police sort it out; or watch.

const R := NpcProfile.Role
const INSULTS := ["Jij hebt mijn parkeerplek gestolen!", "Je moeder verkoopt nep-kokosnoten!", "Dat was MIJN ligbed!",
	"Je bent een toerist in je eigen land!", "Mijn haan kraait beter dan jij praat!", "Je hebt mijn empanada aangeraakt!"]

var aggressor: Node3D
var victim: Node3D
var reward := 0
var _phase := 0.0
var _fighting := false


func can_start(d: Node) -> bool:
	aggressor = d.pick_npc([R.RESIDENT, R.CRIMINAL, R.TOURIST], 5.0, 35.0)
	if aggressor == null:
		return false
	victim = d.pick_npc([R.RESIDENT, R.TOURIST], 0.5, 14.0, aggressor.global_position, [aggressor])
	return victim != null


func start() -> bool:
	weight = 0.9
	reward = rng.randi_range(4, 15) * 10
	claim(aggressor)
	claim(victim)
	aggressor.move_to(victim.global_position)
	title = "Ruzie!"
	description = "%s en %s krijgen ruzie." % [aggressor.npc_name, victim.npc_name]
	time_left = 50.0
	NpcDirector.npc_knocked_out.connect(_on_knockout)
	return true


func tick(dt: float) -> void:
	_phase += dt
	if _fighting:
		return
	if aggressor.global_position.distance_to(victim.global_position) > 2.0 and _phase < 8.0:
		if aggressor.arrived():
			aggressor.move_to(victim.global_position)
		return
	aggressor.stop()
	aggressor.face(victim, 1.0)
	victim.face(aggressor, 1.0)
	if int(_phase * 2.0) % 3 == 0:
		(aggressor if rng.randf() < 0.6 else victim).say(pick(INSULTS), Color(1, 0.6, 0.4), true)
	if _phase > 6.0 + rng.randf() * 3.0:
		_fighting = true
		description = "%s valt %s aan! Grijp in?" % [aggressor.npc_name, victim.npc_name]
		release(victim)  # the victim's own fear takes over (flee, call for help)
		npcs.erase(victim)
		aggressor.combat_override = NpcProfile.Combat.MELEE
		aggressor.engage(victim)


func _on_knockout(npc: Node3D, by: Node3D) -> void:
	if npc == aggressor:
		if by and by.is_in_group("player"):
			Economy.earn(reward, "Beloning van %s" % victim.npc_name, "event_fight")
			Progression.add_reputation(3)
			if not victim.is_dead():
				victim.say("¡Gracias! Hier, voor jou.", Color(0.6, 1, 0.6), true)
			finish("won", "%s bedankt je met %s." % [victim.npc_name, money(reward)], Notify.GOOD)
		else:
			finish("resolved", "%s is uitgeschakeld." % aggressor.npc_name)
	elif npc == victim:
		finish("lost", "%s ligt knock-out. %s loopt fluitend weg." % [victim.npc_name, aggressor.npc_name], Notify.BAD)


func timeout() -> void:
	aggressor.say("Ach... laat ook maar.", Color(0.85, 0.85, 0.85), true)
	finish("calmed", "Ze hebben het bijgelegd. Voor nu.")


func _cleanup() -> void:
	NpcDirector.npc_knocked_out.disconnect(_on_knockout)
	if is_instance_valid(aggressor) and not aggressor.is_dead():
		aggressor.combat_override = -1
		aggressor.threat = null
		aggressor.set_behavior("routine")


func status() -> String:
	return description
