extends NpcBehavior
## Crosses open country along a route (Phase 4, "travel"): an outlaw riding out
## to the hideout, say. Trails run outside the town's navmesh, so the NPC goes
## straight from waypoint to waypoint (npc.steer_to). On the way it keeps an
## eye out like a sentry; after a fight it picks the route up again
## (npc.rest_behavior stays "travel" until the last waypoint). At the end it
## settles there: home = the last point, then npc.arrive_behavior.

const Guard := preload("res://systems/npc/behaviors/guard.gd")
const SIGHT := 20.0
const HEAR := 8.0
const ARRIVE := 1.5  ## close enough to a waypoint
const SKIP_IF_ALONE := 45.0  ## stuck with no player this close: hop to the waypoint

var _fails := 0
var _side_step := false


func enter(npc: Node) -> void:
	_fails = 0
	_side_step = false
	npc.rest_behavior = "travel"
	if npc.get_meta("rides", false):
		mount(npc)
	_go(npc)


func tick(npc: Node, _dt: float) -> String:
	if npc.route_index >= npc.route.size():
		return _settle(npc)
	var seen: Node3D = null if npc.get_meta("fleeing", false) or npc.get_meta("walking_out", false) else Guard.spotted(npc, SIGHT, Guard.CONE, HEAR)  # (walking out: only a shot stops him)
	if seen:
		npc.engage(seen)  # switches to "attack"; we come back here afterwards
		return ""
	var horse := npc.get_node_or_null("Mount") as Horse
	if horse:
		horse.puppet_speed = Vector2(npc.velocity.x, npc.velocity.z).length()
	var wp: Vector3 = npc.route[npc.route_index]
	if Vector2(wp.x - npc.global_position.x, wp.z - npc.global_position.z).length() <= ARRIVE:
		npc.route_index += 1
		_fails = 0
		if npc.route_index >= npc.route.size():
			return _settle(npc)
		_go(npc)
		return ""
	if not npc.arrived():
		return ""
	if _side_step:  # stepped aside: head for the waypoint again
		_side_step = false
		_go(npc)
		return ""
	# stopped short of the waypoint: blocked (a rock, a fence). Back off and step
	# round it - left, then right, wider each time - and retry.
	_fails += 1
	if _fails >= 5 and _nobody_near(npc):
		npc.global_position = wp + Vector3(0, 0.3, 0)
		npc.reset_physics_interpolation()
		return ""
	_side_step = true
	var to: Vector3 = wp - npc.global_position
	to.y = 0.0
	var dir: Vector3 = to.normalized() if to.length() > 0.1 else Vector3.FORWARD
	var side: Vector3 = dir.cross(Vector3.UP) * (1.0 if _fails % 2 == 1 else -1.0)
	npc.steer_to(npc.global_position - dir * 1.0 + side * (2.5 + _fails * 1.5), false)
	return ""


func exit(npc: Node) -> void:
	npc.stop()
	dismount(npc)


## NPC riders (Phase 8): the outlaw rides the trail. Their horse goes under
## them; a lope is twice their running pace.
static func mount(npc: Node) -> void:
	var horse: Horse = npc.get_meta("horse") if npc.has_meta("horse") and is_instance_valid(npc.get_meta("horse")) else null
	if horse and (horse.rider != null or horse.global_position.distance_to(npc.global_position) > 20.0):
		return  # someone took it, or it's left far behind: on foot then
	if horse == null:
		horse = Horse.new()
		horse.horse_name = TranslationServer.translate("%s's horse") % npc.npc_name
		horse.name = "Mount"
		npc.add_child(horse)
		npc.set_meta("horse", horse)
	else:
		horse.reparent(npc)
		horse.name = "Mount"
	horse.position = Vector3.ZERO
	horse.rotation = Vector3.ZERO
	horse.puppet = true
	horse.collision_layer = 0
	horse.collision_mask = 0
	(horse.get_node("Interactable") as Interactable).enabled = false
	npc.pose = "ride"
	npc.speed_mult = maxf(npc.speed_mult, 2.0)


## Off the horse (a fight, or the end of the trail): it stays where it stands -
## anybody's to take.
static func dismount(npc: Node) -> void:
	var horse := npc.get_node_or_null("Mount") as Horse
	if horse == null:
		return
	var at: Vector3 = horse.global_position + npc.global_basis.x * 1.4
	var yaw: float = npc.global_rotation.y
	horse.reparent(npc.get_parent())
	horse.name = "%sHorse" % npc.name
	horse.global_position = at
	horse.rotation = Vector3(0, yaw, 0)
	horse.puppet = false
	horse.puppet_speed = 0.0
	horse.halt()  # it doesn't gallop on without him
	horse.collision_layer = 2
	horse.collision_mask = 1
	(horse.get_node("Interactable") as Interactable).enabled = true
	if npc.pose == "ride":
		npc.pose = ""
	if npc.speed_mult == 2.0:
		npc.speed_mult = 1.0


func _go(npc: Node) -> void:
	if npc.route_index >= npc.route.size():
		return
	var wp: Vector3 = npc.route[npc.route_index]
	# In town (he and the waypoint both on the navmesh) go round the buildings;
	# out on the trail, straight there. At a lope either way: they're riding out.
	if on_navmesh(npc, wp) and on_navmesh(npc, npc.global_position):
		npc.move_to(wp, true)
	else:
		npc.steer_to(wp, true)


## True when `p` is on the walkable navmesh (false where there's none baked).
static func on_navmesh(npc: Node3D, p: Vector3) -> bool:
	var map := npc.get_world_3d().navigation_map
	if NavigationServer3D.map_get_regions(map).is_empty():
		return false
	var q := NavigationServer3D.map_get_closest_point(map, p)
	return Vector2(q.x - p.x, q.z - p.z).length() < 1.5 and absf(q.y - p.y) < 2.0


func _settle(npc: Node) -> String:
	if npc.has_meta("fleeing"):  # ran far enough: hides out here, breathing hard
		npc.remove_meta("fleeing")
		npc.speed_mult = 1.0
	if npc.has_meta("walking_out"):  # with his gang now: himself again
		npc.remove_meta("walking_out")
	npc.home = npc.global_position
	npc.route = PackedVector3Array()
	npc.route_index = 0
	npc.rest_behavior = npc.arrive_behavior
	return npc.arrive_behavior


func _nobody_near(npc: Node) -> bool:
	for p in Players.all():
		if p.global_position.distance_to(npc.global_position) < SKIP_IF_ALONE:
			return false
	return true
