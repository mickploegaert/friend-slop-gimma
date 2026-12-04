extends NpcBehavior
## Outlaw sentry at a hideout (Phase 4, "guard"): holds its post, looks around,
## and opens fire on a player who walks into its sight cone - or who gets close
## enough to be heard. After a fight it comes back here (npc.rest_behavior).

const SIGHT := 26.0  ## metres it can spot a player at
const CONE := 0.5  ## cos of the half-angle of its view (60 degrees each side)
const HEAR := 7.0  ## any player this close is noticed, seen or not
const SCAN := 1.1  ## how far (radians) it turns to look around

var _post := Vector3.ZERO
var _post_yaw := 0.0
var _scan_at := 0.0
var _look := 0.0


func enter(npc: Node) -> void:
	_post = npc.home
	_post_yaw = npc.rotation.y
	_scan_at = randf_range(1.0, 3.0)
	if npc.global_position.distance_to(_post) > 1.5:
		npc.move_to(_post)  # walk back after a chase
	else:
		npc.stop()


func tick(npc: Node, dt: float) -> String:
	_scan_at -= dt
	if _scan_at <= 0.0 and npc.arrived():
		_scan_at = randf_range(2.5, 4.5)
		_look = randf_range(-SCAN, SCAN)
		npc.rotation.y = _post_yaw + _look
	var seen := spotted(npc, SIGHT, CONE, HEAR)
	if seen:
		npc.engage(seen)  # switches to "attack"
	return ""


## The first living player `npc` notices: in its sight cone with a clear line,
## or close enough to hear. null if none. (Also used by "travel".)
static func spotted(npc: Node, sight: float, cone: float, hear: float) -> Node3D:
	for p in Players.all():
		if p.get("dead"):
			continue
		var to: Vector3 = p.global_position - npc.global_position
		to.y = 0.0
		var d: float = to.length()
		if d > sight:
			continue
		var facing: Vector3 = npc.global_basis.z  # NPC models face +z
		facing.y = 0.0
		var in_cone: bool = d > 0.01 and facing.normalized().dot(to / d) > cone
		if d < hear or (in_cone and npc.can_see(p)):
			return p
	return null
