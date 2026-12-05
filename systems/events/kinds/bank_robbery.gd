extends WorldEvent
## Bank robbery (GDD §12: "the sheriff asks for help with a robbery"). Robbers
## burst out of the Red Creek bank with the takings and run for the west trail.
## The deputy shouts for help: every robber you put down before they're out of
## town brings back their share (the bank pays a reward for it, the law
## remembers). Let them go and the money's gone. Red Creek only.

const BANK := Vector3(-16.5, 0, -4.0)  ## out front of the bank, on Main Street
const SHARE := 90  ## reward per robber stopped
const GONE := 115.0  ## this far from the bank and they've got away
const SHOUTS := ["Nobody move!", "Go, go, go!", "To the horses!"]

var robbers: Array[Node3D] = []
var stopped := 0
var escaped := 0


func can_start(_d: Node) -> bool:
	if not western() or director.get_tree().get_first_node_in_group("world_region") == null:
		return false
	var p := player()
	return p != null and p.global_position.distance_to(BANK) < 90.0


func start() -> bool:
	cooldown = 600.0
	weight = 0.8
	time_left = 120.0
	var count := 3 + mini(Players.all().size() - 1, 2)
	var trail: Array = RedCreekTown.trail_to(Vector3(-135, 0, -105))  # out west, toward the silver mine
	for i in count:
		var npc := spawn_npc("criminal", tr("Bank robber"), BANK + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-0.5, 1.5)))
		npc.add_to_group("outlaws")
		npc.set_meta("fleeing", true)  # running for it: they only fight when you make them
		npc.lines = PackedStringArray([tr("Get out of my way!")])
		npc.route = PackedVector3Array([trail[0] + Vector3(0, 0, rng.randf_range(-3.0, 3.0)), trail[1]])
		npc.route_index = 0
		npc.arrive_behavior = "guard"
		npc.set_behavior("travel")
		robbers.append(npc)
	robbers[0].say(tr(pick(SHOUTS)), Color(1, 0.45, 0.35), true)
	Sfx.play("shot_revolver", 0.05)
	NpcDirector.report("gunshot", BANK, robbers[0], 30.0)
	var deputy := _lawman()
	if deputy:
		deputy.say(tr("They've hit the bank! Stop them!"), Color(0.6, 0.8, 1), true)
	title = tr("Bank Robbery!")
	description = tr("Robbers are running from the bank with the takings, heading for the west trail. The bank pays %s for each one you stop.") % money(SHARE)
	Notify.push(title, description, Notify.EVENT)
	return true


func _lawman() -> Node3D:
	var best: Node3D = null
	for n in director.get_tree().get_nodes_in_group("npcs"):
		if not n.is_dead() and n.profile.role == NpcProfile.Role.POLICE and (best == null or n.global_position.distance_to(BANK) < best.global_position.distance_to(BANK)):
			best = n
	return best


func running() -> Array:
	return robbers.filter(func(r: Node3D) -> bool: return is_instance_valid(r) and not r.is_dead() and not r.has_meta("got_away"))


func tick(_dt: float) -> void:
	for r: Node3D in running():
		var flat := Vector2(r.global_position.x - BANK.x, r.global_position.z - BANK.z).length()
		if flat > GONE or (r.route.is_empty() and r.state != "attack"):
			r.set_meta("got_away", true)
			r.visible = false
			r.collision_layer = 0
			r.set_process(false)
			r.set_physics_process(false)
	stopped = robbers.filter(func(r: Node3D) -> bool: return is_instance_valid(r) and r.is_dead()).size()
	escaped = robbers.filter(func(r: Node3D) -> bool: return is_instance_valid(r) and r.has_meta("got_away")).size()
	if running().is_empty():
		_settle()


func _settle() -> void:
	if stopped == 0:
		finish("escaped", tr("The robbers got clean away with the bank's money."), Notify.BAD)
		return
	var pay := stopped * SHARE
	Economy.earn(pay, "Bank robbery reward", "event_robbery")
	Factions.change(Factions.LAW, stopped)
	Progression.add_reputation(5 * stopped, tr("Stopped bank robbers"))
	var word := tr("all of them") if escaped == 0 else tr("%d of %d") % [stopped, robbers.size()]
	finish("stopped", tr("You stopped %s. The bank pays you %s.") % [word, money(pay)], Notify.GOOD)


func timeout() -> void:
	for r: Node3D in running():
		r.set_meta("got_away", true)
	stopped = robbers.filter(func(r: Node3D) -> bool: return is_instance_valid(r) and r.is_dead()).size()
	escaped = robbers.size() - stopped
	_settle()


func _cleanup() -> void:
	free_later(robbers)


func status() -> String:
	return tr("Robbers on the run: %d") % running().size()
