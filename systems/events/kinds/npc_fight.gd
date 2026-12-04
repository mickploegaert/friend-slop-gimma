extends WorldEvent
## Two NPCs start arguing, then one attacks. Knock out the aggressor and the
## victim rewards you; or let the police sort it out; or watch.

const R := NpcProfile.Role
const INSULTS := ["You took my spot at the hitching post!", "Your ma waters down her whiskey!", "That was MY chair on the porch!",
	"You couldn't hit a barn from inside it!", "My mule talks more sense than you!", "You touched my hat!"]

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
	title = tr("A Brawl!")
	description = tr("%s and %s are squaring off.") % [aggressor.npc_name, victim.npc_name]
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
		(aggressor if rng.randf() < 0.6 else victim).say(tr(pick(INSULTS)), Color(1, 0.6, 0.4), true)
	if _phase > 6.0 + rng.randf() * 3.0:
		_fighting = true
		description = tr("%s goes for %s! Step in?") % [aggressor.npc_name, victim.npc_name]
		release(victim)  # the victim's own fear takes over (flee, call for help)
		npcs.erase(victim)
		aggressor.combat_override = NpcProfile.Combat.MELEE
		aggressor.engage(victim)


func _on_knockout(npc: Node3D, by: Node3D) -> void:
	if npc == aggressor:
		if Players.is_player(by):
			Economy.earn(reward, "Reward from %s" % victim.npc_name, "event_fight")
			Progression.add_reputation(3)
			if not victim.is_dead():
				victim.say(tr("Thank you kindly! Here, for your trouble."), Color(0.6, 1, 0.6), true)
			finish("won", tr("%s thanks you with %s.") % [victim.npc_name, money(reward)], Notify.GOOD)
		else:
			finish("resolved", tr("%s is out cold.") % aggressor.npc_name)
	elif npc == victim:
		finish("lost", tr("%s is out cold. %s walks off whistling.") % [victim.npc_name, aggressor.npc_name], Notify.BAD)


func timeout() -> void:
	aggressor.say(tr("Aw... ain't worth it."), Color(0.85, 0.85, 0.85), true)
	finish("calmed", tr("They've settled it. For now."))


func _cleanup() -> void:
	NpcDirector.npc_knocked_out.disconnect(_on_knockout)
	if is_instance_valid(aggressor) and not aggressor.is_dead():
		aggressor.combat_override = -1
		aggressor.threat = null
		aggressor.set_behavior("routine")


func status() -> String:
	return description
