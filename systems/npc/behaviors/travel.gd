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
	_go(npc)


func tick(npc: Node, _dt: float) -> String:
	if npc.route_index >= npc.route.size():
		return _settle(npc)
	var seen: Node3D = null if npc.get_meta("fleeing", false) else Guard.spotted(npc, SIGHT, Guard.CONE, HEAR)
	if seen:
		npc.engage(seen)  # switches to "attack"; we come back here afterwards
		return ""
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


func _go(npc: Node) -> void:
	if npc.route_index < npc.route.size():
		npc.steer_to(npc.route[npc.route_index], true)  # at a lope: they're riding out


func _settle(npc: Node) -> String:
	if npc.has_meta("fleeing"):  # ran far enough: hides out here, breathing hard
		npc.remove_meta("fleeing")
		npc.speed_mult = 1.0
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
