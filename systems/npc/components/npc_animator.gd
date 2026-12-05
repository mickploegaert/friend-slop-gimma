class_name NpcAnimator
extends RefCounted
## NPC component (A1 split of npc.gd): the body's walk cycle, the cower and
## phone poses, holding a gun up, and short arm gestures (dealers pushing chips),
## driven from the NPC's velocity every frame. npc.gd keeps _animate() and
## gesture() and forwards them here.

var npc: Node  ## the NPC (npcs/npc.gd) this animator moves
var _walk_phase := 0.0
var _gesture := 0.0
var _gesture_until := -1.0


func _init(owner_npc: Node) -> void:
	npc = owner_npc


## Reach out with the right arm (dealing a card, pushing chips). Negative = forward.
func gesture(angle: float, seconds: float) -> void:
	_gesture = angle
	_gesture_until = _now() + seconds


func animate(delta: float) -> void:
	if npc.far:
		return
	var body: Node3D = npc.body
	var pose: String = npc.pose
	if pose == "ride":  # in the saddle: sat up at saddle height, legs astride, no walk cycle
		body.position = body.position.lerp(Vector3(0, 0.82, -0.1), 1.0 - exp(-12.0 * delta))
		body.rotation.x = 0.0
		for leg in [["LegL", -1.0], ["LegR", 1.0]]:
			var n := body.get_node_or_null(leg[0]) as Node3D
			if n:
				n.rotation = Vector3(-1.1, 0.0, leg[1] * 0.35)
		return
	var v: Vector3 = npc.velocity
	var gun: Node3D = npc._gun
	var size: float = npc._size
	var speed := Vector2(v.x, v.z).length()
	_walk_phase += speed * delta * 3.2
	var bob := absf(sin(_walk_phase)) * 0.05 * clampf(speed / 1.4, 0.0, 1.5)
	var target_scale := (Vector3(1.1, 0.72, 1.1) if pose == "cower" else Vector3.ONE) * size
	body.scale = body.scale.lerp(target_scale, 1.0 - exp(-10.0 * delta))
	body.position.y = bob
	body.position.z = 0.0
	for leg in ["LegL", "LegR"]:  # back from the saddle
		var ln := body.get_node_or_null(leg) as Node3D
		if ln and ln.rotation.z != 0.0:
			ln.rotation.z = 0.0
	body.rotation.x = lerpf(body.rotation.x, 0.25 if speed > 3.0 else 0.0, 1.0 - exp(-8.0 * delta))
	if pose == "cower":
		body.position.x = sin(_now() * 40.0) * 0.012  # shivering
	else:
		body.position.x = 0.0
	var arm := body.get_node_or_null("ArmR") as Node3D
	if arm:
		var swing := sin(_walk_phase) * 0.6 * clampf(speed / 1.4, 0.0, 1.2)
		var raise := -2.4 if pose == "phone" else (-1.5 if gun and gun.visible else swing)
		if _now() < _gesture_until:
			raise = _gesture
		arm.rotation.x = lerpf(arm.rotation.x, raise, 1.0 - exp(-12.0 * delta))
		var arm_l := body.get_node_or_null("ArmL") as Node3D
		if arm_l:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -swing if pose == "" else -2.6 if pose == "cower" else 0.0, 1.0 - exp(-12.0 * delta))
		var stride := sin(_walk_phase) * 0.55 * clampf(speed / 1.4, 0.0, 1.3)
		for leg in [["LegL", stride], ["LegR", -stride]]:
			var n := body.get_node_or_null(leg[0]) as Node3D
			if n:
				n.rotation.x = lerpf(n.rotation.x, leg[1], 1.0 - exp(-14.0 * delta))


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
