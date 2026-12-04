class_name Lasso
extends Node3D
## The lasso (GDD MVP kit: revolver, lasso, knife). Q throws it along the
## crosshair up to `reach` metres. A roped NPC is held still for a few seconds;
## a bounty target that's already hurt (below `capture_health`) is hogtied on
## the spot, which pays the full alive reward.
## Child of the Player; the rope is drawn from the avatar's hand to the target.

signal roped(target: Node3D)

@export var reach := 16.0
@export var hold_time := 3.5
@export var cooldown := 1.2
@export var capture_health := 0.6

var _cool := 0.0
var _rope: MeshInstance3D
var _rope_target: Node3D
var _rope_time := 0.0
@onready var player: CharacterBody3D = get_parent()


func _ready() -> void:
	_rope = MeshInstance3D.new()
	_rope.mesh = ImmediateMesh.new()
	_rope.top_level = true
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.58, 0.36)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rope.material_override = m
	add_child(_rope)


func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	var input: PlayerInput = player.input
	if input and player.controls_enabled and GameManager.current_menu == null and input.pressed("lasso"):
		throw()
	_draw_rope(delta)


## Throws along the crosshair. Returns what was caught (or null).
func throw() -> Node3D:
	if _cool > 0.0 or player.dead:
		return null
	_cool = cooldown
	Sfx.play("swing", 0.15)
	var from: Vector3 = player.aim_origin()
	var q := PhysicsRayQueryParameters3D.create(from, from + player.aim_direction() * reach)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var npc: Node3D = null
	if hit and hit.collider is Node3D and (hit.collider as Node).is_in_group("npcs"):
		npc = hit.collider
	if npc == null:  # a loop is wide: anyone close to the crosshair line counts
		npc = _nearest_in_cone(from, player.aim_direction(), hit.get("position", from + player.aim_direction() * reach))
	if npc == null or npc.is_dead():
		_rope_target = null
		_rope_time = 0.35  # the loop falls short
		return null
	_rope_target = npc
	_rope_time = 0.9
	if Bounties.target == npc and Bounties.status == "hunting" \
			and float(npc.health.health) / npc.health.max_health <= capture_health:
		npc.set_meta("surrendered", true)
		npc.set_behavior("scripted")
		npc.stop()
		Bounties.hogtie()
	elif not npc.get_meta("hogtied", false):
		npc.set_behavior("scripted")
		npc.stop()
		npc.pose = "cower"
		npc.say(tr("Hey! Get this rope off me!"), Color(1, 0.8, 0.6), true)
		get_tree().create_timer(hold_time).timeout.connect(_release.bind(npc))
	roped.emit(npc)
	return npc


func _nearest_in_cone(from: Vector3, dir: Vector3, blocked_at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var limit := from.distance_to(blocked_at) + 0.5
	for n in get_tree().get_nodes_in_group("npcs"):
		var npc := n as Node3D
		if npc == null or npc.is_dead():
			continue
		var to := npc.global_position + Vector3(0, 1.0, 0) - from
		var d := to.length()
		if d > minf(reach, limit) or d < 0.5:
			continue
		var off := (to - dir * to.dot(dir)).length()  # distance from the crosshair line
		if to.dot(dir) > 0.0 and off < 0.6 + d * 0.06 and d < best_d:
			best = npc
			best_d = d
	return best


func _release(npc: Node3D) -> void:
	if is_instance_valid(npc) and not npc.is_dead() and not npc.get_meta("hogtied", false) and not npc.get_meta("surrendered", false):
		npc.pose = ""
		npc.set_behavior("routine")


func _draw_rope(delta: float) -> void:
	var im := _rope.mesh as ImmediateMesh
	im.clear_surfaces()
	if _rope_time <= 0.0:
		return
	_rope_time -= delta
	var hand: Vector3 = player.global_position + Vector3(0, 1.4, 0)
	var end: Vector3
	if is_instance_valid(_rope_target):
		end = _rope_target.global_position + Vector3(0, 1.1, 0)
	else:
		end = player.aim_origin() + player.aim_direction() * reach * 0.5
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 13:  # a sagging rope
		var k := i / 12.0
		im.surface_add_vertex(hand.lerp(end, k) + Vector3(0, -sin(k * PI) * 0.4, 0))
	im.surface_end()
