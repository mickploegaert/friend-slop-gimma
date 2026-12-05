extends WorldEvent
## Rival hunters (GDD §12: "rival hunters chase your target"). The Cobb
## brothers have read the same poster. They saddle up at the edge of town and
## ride for your target's hideout: get there first and bring the target in, or
## stop them on the trail. If they reach the target before you, they take the
## bounty and the poster comes down. Red Creek only.

const SADDLE_UP := 20.0  ## seconds at the edge of town before they ride
const TAKE := 9.0  ## this close to the target and they've got them
const NAMES := ["Amos Cobb", "Virgil Cobb", "Lyle Cobb"]

var poster: BountyData
var rivals: Array[Node3D] = []
var _riding := false
var _t := 0.0


func can_start(_d: Node) -> bool:
	if not western() or Bounties.active == null or Bounties.status != "hunting" or not is_instance_valid(Bounties.target):
		return false
	var b: BountyData = Bounties.active
	if b.story_act > 0 or b.hideout in ["HighNoon", "LastTrain"] or b.hostages > 0 or Bounties.target.has_meta("on_train"):
		return false
	return Players.distance_to_nearest(Bounties.target.global_position) > 80.0


func start() -> bool:
	cooldown = 900.0
	weight = 0.7
	time_left = 240.0
	poster = Bounties.active
	var goal: Vector3 = Bounties.target.home
	var edge: Vector3 = RedCreekTown.trail_from(goal)
	var trail: Array = RedCreekTown.trail_to(goal)
	for i in 2:
		var npc := spawn_npc("criminal", tr(NAMES[i]), edge + Vector3(-2.0 if edge.x < 0 else 2.0, 0, -1.5 + i * 3.0))
		npc.profile = npc.profile.duplicate()
		npc.profile.title = tr("bounty hunter")
		npc.lines = PackedStringArray([tr("Ain't your business, friend.")])
		npc.set_meta("rides", true)
		npc.route = PackedVector3Array([trail[1], goal]) if (trail[1] as Vector3).distance_to(goal) > 15.0 else PackedVector3Array([goal])
		npc.route_index = 0
		npc.arrive_behavior = "guard"
		npc.set_meta("fleeing", true)  # set on the target: they don't stop to pick fights on the way
		npc.set_behavior("scripted")  # saddling up first
		npc.face(Players.nearest(npc.global_position), 3.0)
		rivals.append(npc)
	rivals[0].say(tr("%s? That one's ours. We'll have 'em by sundown.") % poster.target_name, Color(1, 0.8, 0.5), true)
	title = tr("Rival Hunters")
	description = tr("The Cobb brothers are after %s too. They ride from the edge of town soon - beat them to %s, or stop them.") % [poster.target_name, Bounties.destination()]
	Notify.push(title, description, Notify.EVENT)
	return true


func standing() -> Array:
	return rivals.filter(func(r: Node3D) -> bool: return is_instance_valid(r) and not r.is_dead())


func tick(dt: float) -> void:
	_t += dt
	if Bounties.active != poster or Bounties.status != "hunting":  # you got there first (or gave up)
		finish("beaten", tr("The Cobb brothers rode back empty-handed.") if Bounties.status != "" else tr("The Cobb brothers lost interest."), Notify.GOOD)
		return
	var left := standing()
	if left.is_empty():
		finish("stopped", tr("The Cobb brothers won't be collecting on %s.") % poster.target_name, Notify.GOOD)
		return
	if not _riding and _t >= SADDLE_UP:
		_riding = true
		for r: Node3D in left:
			r.set_behavior("travel")
		Notify.push(title, tr("The Cobb brothers are riding out for %s!") % Bounties.destination(), Notify.EVENT)
	var target: Node3D = Bounties.target
	if _riding and is_instance_valid(target):
		for r: Node3D in left:
			if r.global_position.distance_to(target.global_position) < TAKE:
				_take()
				return


## They got there first: the target is theirs.
func _take() -> void:
	var name_: String = poster.target_name
	Bounties.release_target("rivals", tr("The Cobb brothers brought %s in before you. The poster's down.") % name_)
	finish("lost", tr("The Cobb brothers got to %s first.") % name_, Notify.BAD)


func timeout() -> void:
	finish("ended", tr("The Cobb brothers gave up the chase."))


func _cleanup() -> void:
	free_later(rivals, 30.0)


func status() -> String:
	return tr("The Cobb brothers are after %s") % (poster.target_name if poster else "")
