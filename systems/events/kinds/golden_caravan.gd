extends WorldEvent
## The Golden Caravan (GDD §16, $1,500+): a stagecoach with the silver mine's
## gold rolls down the trail to the bank. Halfway, bandits block the road.
##   protect: put the bandits down and the coach reaches the bank - the bank pays
##   rob: take the strongbox yourself ($1,500; the law won't forget)
##   both: save it from the bandits, then rob it anyway (the double-cross)
## If nobody helps, the bandits take the gold. Red Creek only.

const ESCORT_PAY := 300
const AMBUSH_AT := 0.5  ## share of the route before the bandits strike
const ROB_TIME := 5.0  ## seconds a bandit must be at the coach to take the box

var coach: Stagecoach
var bandits: Array[Node3D] = []
var _ambushed := false
var _rob_clock := 0.0
var _helped := false  ## a player shot a bandit
static var _runs := 0  ## unique NPC ids per caravan (the last one's may still be around)


func can_start(_d: Node) -> bool:
	return western() and director.get_tree().get_first_node_in_group("world_region") != null and Players.local() != null


func start() -> bool:
	_runs += 1
	cooldown = 600.0
	weight = 0.6
	time_left = 240.0
	var region: Node3D = director.get_tree().get_first_node_in_group("world_region")
	var mine := Vector3(-135, 0, -105)  # the silver mine's trail end
	var town_end: Vector3 = RedCreekTown.trail_from(mine)
	coach = Stagecoach.new()
	coach.name = "GoldenCaravan"
	coach.route = PackedVector3Array([town_end, Vector3(-16.5, 0, -1.5)])  # in along Main Street to the bank
	region.add_child(coach)
	coach.global_position = mine.lerp(town_end, 0.1)
	coach.look_at(town_end, Vector3.UP, true)
	coach.reset_physics_interpolation()
	coach.robbed.connect(_on_robbed)
	coach.arrived.connect(_on_arrived)
	driver_on(coach)
	title = tr("The Golden Caravan")
	description = tr("A stagecoach with the silver mine's gold is coming down the north-west trail to the bank. Escort it ($%d from the bank) - or take the strongbox ($%d).") % [ESCORT_PAY, coach.loot]
	Notify.push(title, description, Notify.EVENT)
	return true


func driver_on(c: Stagecoach) -> void:
	var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	var prof: NpcProfile = WesternBarks.profile("resident").duplicate()
	prof.bravery = 0.9  # ducks on the box when the shooting starts, doesn't run off
	prof.calls_help = false
	npc.profile = prof
	npc.npc_name = tr("Coach driver")
	npc.npc_id = "caravan_driver_%d" % _runs
	npc.stay_home = true
	npc.respawn_time = 1.0e9
	c.add_child(npc)
	npc.position = Vector3(0, 1.8, 1.3)
	npc.rotation.y = 0.0
	npc.set_behavior("scripted")
	npc.set_physics_process(false)  # sat on the box: rides with the coach, never walks off it
	c.driver = npc


func tick(dt: float) -> void:
	if not is_instance_valid(coach):
		finish("lost")
		return
	if not _ambushed and (coach.route_index >= 1 or _leg_progress() >= AMBUSH_AT):
		_ambush()
	if not _ambushed or coach.robbed_by != null:
		return
	var alive := bandits.filter(func(b: Node3D) -> bool: return is_instance_valid(b) and not b.is_dead())
	coach.held = not alive.is_empty() and alive.any(func(b: Node3D) -> bool: return b.global_position.distance_to(coach.global_position) < 30.0)
	if alive.is_empty():
		return
	var driver_dead: bool = not is_instance_valid(coach.driver) or coach.driver.is_dead()
	var at_box := alive.any(func(b: Node3D) -> bool: return b.global_position.distance_to(coach.global_position) < 4.5)
	_rob_clock = _rob_clock + dt if at_box or driver_dead else maxf(0.0, _rob_clock - dt)
	if _rob_clock >= ROB_TIME:  # the bandits take it
		coach.rob(alive[0])


## 0..1 along the trail leg from the mine to town.
func _leg_progress() -> float:
	var start := Vector3(-135, 0, -105).lerp(RedCreekTown.trail_from(Vector3(-135, 0, -105)), 0.1)
	var end_: Vector3 = coach.route[0]
	return clampf(1.0 - Vector2(end_.x - coach.global_position.x, end_.z - coach.global_position.z).length() / Vector2(end_.x - start.x, end_.z - start.z).length(), 0.0, 1.0)


func _ambush() -> void:
	_ambushed = true
	var fwd: Vector3 = coach.global_basis.z  # the coach faces +z, where it's heading
	var side := fwd.cross(Vector3.UP)
	var me := player()
	for i in 3:
		var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
		npc.profile = WesternBarks.profile("criminal")
		npc.npc_name = tr("Road agent")
		npc.npc_id = "caravan_bandit_%d_%d" % [_runs, i]
		npc.stay_home = true
		npc.respawn_time = 1.0e9
		npc.lines = PackedStringArray([tr("Throw down the box!")])
		coach.get_parent().add_child(npc)
		var at: Vector3 = coach.global_position + fwd * (12.0 + i * 2.0) + side * [-6.0, 6.0, 0.0][i]
		at.y = coach._ground(at) + 0.2
		npc.global_position = at
		npc.home = at
		npc.combat_override = NpcProfile.Combat.RANGED
		npc.add_to_group("outlaws")
		npc.health.damaged.connect(func(_a: int, info: Dictionary) -> void:
			if Players.is_player(info.get("source")):
				_helped = true)
		bandits.append(npc)
		# they go for anyone riding guard, otherwise for the driver
		var foe: Node3D = me if me and me.global_position.distance_to(at) < 40.0 else coach.driver
		if foe:
			npc.engage(foe)
	coach.held = true
	coach.driver.say(tr("Road agents! Whoa, whoa!"), Color(1, 0.6, 0.4), true)
	description = tr("Road agents have stopped the gold coach! Drive them off - or take the box yourself.")
	Notify.push(title, description, Notify.EVENT)


func _on_robbed(by: Node3D) -> void:
	if Players.is_player(by):
		Economy.earn(coach.loot, "The Golden Caravan's strongbox", "event_caravan")
		Bounties.honor -= 2
		Factions.change(Factions.LAW, -5)
		Factions.change(Factions.RAILROAD, -2)
		Factions.change(Factions.OUTLAWS, 3)
		var cross := _helped and bandits.all(func(b: Node3D) -> bool: return not is_instance_valid(b) or b.is_dead())
		if cross:
			finish("double_cross", tr("You saved the gold from the road agents - then took it yourself. %s richer, and the bank wants your hide.") % money(coach.loot), Notify.GOLD)
		else:
			finish("robbed", tr("You took the strongbox. %s richer. The law won't forget.") % money(coach.loot), Notify.GOLD)
	else:
		finish("lost", tr("The road agents rode off with the gold."), Notify.BAD)


func _on_arrived() -> void:
	if not _helped and _ambushed:
		finish("arrived", tr("The gold coach made it to the bank."))
		return
	Economy.earn(ESCORT_PAY, "Escorted the gold coach", "event_caravan")
	Progression.add_reputation(10, tr("Escorted the Golden Caravan"))
	Factions.change(Factions.LAW, 2)
	Factions.change(Factions.RAILROAD, 1)
	finish("escorted", tr("The gold coach reached the bank. The bank pays you %s.") % money(ESCORT_PAY), Notify.GOOD)


func timeout() -> void:
	finish("ended", tr("The gold coach has gone on its way."))


func _cleanup() -> void:
	var tree := director.get_tree() if director else null
	var leftovers: Array = bandits.duplicate()
	leftovers.append(coach)
	for n in leftovers + (coach.find_children("*", "CharacterBody3D", true, false) if is_instance_valid(coach) else []):
		if is_instance_valid(n):
			n.set_meta("leaving", true)  # gone in a moment: other events mustn't pick the driver
	if tree:  # let the dust settle before the coach and the bodies go
		tree.create_timer(20.0).timeout.connect(func() -> void:
			for n in leftovers:
				if is_instance_valid(n):
					n.queue_free())


func status() -> String:
	return description
