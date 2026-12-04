class_name NpcCover
extends RefCounted
## Finds cover for a gunfighter (Phase 4, "take_cover"): a spot close by where
## something solid - a crate, rock, wagon or wall - stands between the threat's
## eyes and a ducked head. Works anywhere there is collision, navmesh or not:
## the NPC runs there in a straight line (npc.steer_to), so the run itself
## must be clear too.

const RADII := [1.5, 2.5, 4.0, 6.0, 8.0]  ## rings searched, nearest first
const DIRS := 16
const DUCK_Y := 0.9  ## height the cover has to hide (a crouching head)
const NEAR_COVER := 2.5  ## the blocking object must be this close to the spot


## A covered spot near `npc` against `threat`, or Vector3.INF if there is none.
static func find(npc: CharacterBody3D, threat: Node3D) -> Vector3:
	var space := npc.get_world_3d().direct_space_state
	var me := npc.global_position
	var eye := threat.global_position + Vector3(0, 1.5, 0)
	var exclude: Array[RID] = [npc.get_rid()]
	if threat is CollisionObject3D:
		exclude.append((threat as CollisionObject3D).get_rid())
	for r in RADII:
		var best := Vector3.INF
		var best_score := INF
		for i in DIRS:
			var a := TAU * i / DIRS
			var p: Vector3 = me + Vector3(cos(a), 0.0, sin(a)) * r
			if _blocked(space, me + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0), exclude):
				continue  # can't run there in a straight line
			var ground := _ray(space, p + Vector3(0, 1.4, 0), p + Vector3(0, -1.5, 0), exclude)
			if ground.is_empty():
				continue  # off a ledge
			p.y = ground.position.y
			var hit := _ray(space, eye, p + Vector3(0, DUCK_Y, 0), exclude)
			if hit.is_empty() or hit.collider is CharacterBody3D or (hit.position as Vector3).distance_to(p) > NEAR_COVER:
				continue  # in the open, or only "hidden" behind someone
			var score: float = me.distance_to(p) - 0.2 * p.distance_to(threat.global_position)
			if score < best_score:
				best_score = score
				best = p
		if best != Vector3.INF:
			return best
	return Vector3.INF


## True if `threat` can't see a ducked head at `p` (still covered after moving).
static func covered(npc: CharacterBody3D, threat: Node3D, p: Vector3) -> bool:
	var exclude: Array[RID] = [npc.get_rid()]
	if threat is CollisionObject3D:
		exclude.append((threat as CollisionObject3D).get_rid())
	var hit := _ray(npc.get_world_3d().direct_space_state, threat.global_position + Vector3(0, 1.5, 0), p + Vector3(0, DUCK_Y, 0), exclude)
	return not hit.is_empty() and not hit.collider is CharacterBody3D


static func _blocked(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> bool:
	return not _ray(space, a, b, exclude).is_empty()


static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = exclude
	return space.intersect_ray(q)
