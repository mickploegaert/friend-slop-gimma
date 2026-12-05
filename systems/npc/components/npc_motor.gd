class_name NpcMotor
extends RefCounted
## NPC component (A1 split of npc.gd): getting about. Navmesh walking
## (move_to), straight-line runs off the navmesh (steer_to: cover, trails),
## following a captor on a rope or lying slung over their horse, facing
## someone, and the physics step that turns all that into velocity.
## The NPC keeps the state (_moving, _steer, lead...); npc.gd forwards here.

var npc: CharacterBody3D


func _init(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc


func closest_walkable(p: Vector3) -> Vector3:
	var map := npc.get_world_3d().navigation_map
	if NavigationServer3D.map_get_regions(map).is_empty():
		return p
	return NavigationServer3D.map_get_closest_point(map, p)


func move_to(p: Vector3, run: bool) -> void:
	npc._steer = Vector3.INF
	if npc.global_position.distance_to(p) < 0.6:
		stop()  # already there
		return
	npc.agent.target_position = p
	npc._speed = (npc.profile.run_speed if run else npc.profile.walk_speed) * npc.speed_mult
	npc._moving = true
	npc._stuck = 0.0


## Walks (or runs) straight to `p`, ignoring the navmesh: for short dashes the
## caller has checked are clear (cover) and the open country (trails).
func steer_to(p: Vector3, run: bool) -> void:
	npc._moving = false
	npc._stuck = 0.0
	npc._steer = p
	npc._speed = (npc.profile.run_speed if run else npc.profile.walk_speed) * npc.speed_mult


func stop() -> void:
	npc._moving = false
	npc._steer = Vector3.INF
	npc.velocity.x = 0.0
	npc.velocity.z = 0.0


func arrived() -> bool:
	return not npc._moving and npc._steer == Vector3.INF


func face(target: Node3D, seconds: float) -> void:
	npc._face = target
	npc._face_time = seconds


## One physics tick: rope, sling, straight run or navmesh path -> velocity,
## gravity, move_and_slide, and turning to face where we go (or who we watch).
func step(delta: float) -> void:
	var v := Vector3.ZERO
	var lead: Node3D = npc.lead if is_instance_valid(npc.lead) else null
	var horse: Node3D = lead.get("mount") if lead else null
	if horse != npc._slung_on:
		sling(horse)
	if npc._slung_on:  # thrown over the hunter's horse, behind the saddle
		npc.global_transform = Transform3D(npc._slung_on.global_basis * Basis(Vector3(0, 0, 1), PI / 2),
			npc._slung_on.global_transform * Vector3(0.9, 1.3, -0.6))
		return
	if lead:  # led on a rope: keep a couple of metres behind
		var pull := lead.global_position - npc.global_position
		pull.y = 0.0
		var gap := pull.length()
		if gap > 20.0:  # left behind (the rider galloped off): dragged along
			npc.global_position = lead.global_position - pull.normalized() * 3.0
			npc.reset_physics_interpolation()
		elif gap > 2.6:
			v = pull.normalized() * (4.5 if gap > 6.0 else 1.8)
	elif npc._steer != Vector3.INF:  # straight run (to cover, down a trail): no path, just go
		var to: Vector3 = npc._steer - npc.global_position
		to.y = 0.0
		if to.length() < 0.45:
			npc._steer = Vector3.INF
		else:
			v = to.normalized() * npc._speed
			npc._stuck = npc._stuck + delta if npc.global_position.distance_to(npc._last_pos) < npc._speed * delta * 0.25 else 0.0
			if npc._stuck > 1.2:
				npc._steer = Vector3.INF
	elif npc._moving:
		var agent: NavigationAgent3D = npc.agent
		if agent.is_navigation_finished():
			npc._moving = false
		else:
			var to := agent.get_next_path_position() - npc.global_position
			to.y = 0.0
			if to.length() > 0.05:
				v = to.normalized() * npc._speed
			# stuck (blocked by the player, a bad path): give up, the behaviour picks again
			npc._stuck = npc._stuck + delta if npc.global_position.distance_to(npc._last_pos) < npc._speed * delta * 0.25 else 0.0
			if npc._stuck > 1.5:
				npc._moving = false
	npc._last_pos = npc.global_position
	npc.velocity.x = v.x
	npc.velocity.z = v.z
	npc.velocity.y = 0.0 if npc.is_on_floor() else npc.velocity.y - 20.0 * delta
	if v.length() > 0.1 or npc.velocity.y != 0.0 or not npc.is_on_floor():
		npc.move_and_slide()
		_step_up(v)
	var look := v
	npc._face_time -= delta
	if look.length() < 0.1 and npc._face_time > 0.0 and is_instance_valid(npc._face):
		look = npc._face.global_position - npc.global_position
	if Vector2(look.x, look.z).length() > 0.05:
		npc.rotation.y = lerp_angle(npc.rotation.y, atan2(look.x, look.z), 1.0 - exp(-10.0 * delta))


## Walked into a low edge (a boardwalk, a step, a sill: the navmesh climbs 0.3 m,
## a capsule alone doesn't): up onto it. A wall touches the capsule at its
## widest, 0.3 m up or higher, so walls still stop you.
func _step_up(v: Vector3) -> void:
	if not npc.is_on_wall() or Vector2(v.x, v.z).length() < 0.5:
		return
	for i in npc.get_slide_collision_count():
		var c := npc.get_slide_collision(i)
		var rise: float = c.get_position().y - npc.global_position.y
		if rise > 0.03 and rise < 0.25 and c.get_normal().y < 0.7 and c.get_normal().dot(v) < 0.0:
			npc.global_position.y += rise + 0.02
			npc.global_position += Vector3(v.x, 0, v.z).normalized() * 0.05
			return


## Put a rope-led captive over `horse`'s back (null: lift them down again).
func sling(horse: Node3D) -> void:
	var lead: Node3D = npc.lead if is_instance_valid(npc.lead) else null
	if npc._slung_on and is_instance_valid(npc._slung_on):
		npc.remove_collision_exception_with(npc._slung_on)
	if horse:
		npc.add_collision_exception_with(horse)
		if lead is PhysicsBody3D:
			npc.add_collision_exception_with(lead)
	elif npc._slung_on:  # lifted down behind the horse, back on their feet
		var off: Vector3 = npc._slung_on.global_transform * Vector3(0, 0, -2.2) if is_instance_valid(npc._slung_on) else npc.global_position
		npc.global_transform = Transform3D(Basis(Vector3.UP, npc.rotation.y), off + Vector3(0, 0.1, 0))
		if lead is PhysicsBody3D:
			npc.remove_collision_exception_with(lead)
		npc.reset_physics_interpolation()
	npc._slung_on = horse
	npc.velocity = Vector3.ZERO
