class_name Stagecoach
extends AnimatableBody3D
## A horse-drawn stagecoach (GDD: travel by wagon; The Golden Caravan). Rolls
## along `route` at a trot, a driver up on the box and a strongbox on the roof.
## Stops while it's held up (`held`). E on it: rob the strongbox. Kinematic,
## like the train cars: you can climb on and ride the roof.

signal arrived
signal robbed(by: Node3D)

const SPEED := 4.5
const GOLD := Color(0.85, 0.66, 0.25)

var route: PackedVector3Array = []
var route_index := 0
var held := false  ## bandits in the road: the driver reins in
var robbed_by: Node3D = null
var done := false
var loot := 1500
var driver: Node3D
var _legs: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _phase := 0.0
var _moving := false


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1
	_build()
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Rob the strongbox ($%d)") % loot
	it.action = func(i: Interactor) -> void: rob(i.get_player())
	add_child(it)


## Takes the strongbox. True if there was one to take.
func rob(by: Node3D) -> bool:
	if robbed_by != null or done:
		return false
	robbed_by = by
	held = true
	(get_node("Interactable") as Interactable).enabled = false
	var box := get_node_or_null("Strongbox")
	if box:
		box.visible = false
	if is_instance_valid(driver) and not driver.is_dead():
		driver.say(tr("Thieves! That's the bank's gold!"), Color(1, 0.5, 0.4), true)
	robbed.emit(by)
	return true


func _physics_process(delta: float) -> void:
	_moving = false
	if done or held or route_index >= route.size():
		_animate(delta)
		return
	var wp: Vector3 = route[route_index]
	var to := wp - global_position
	to.y = 0.0
	if to.length() < 1.0:
		route_index += 1
		if route_index >= route.size():
			done = true
			arrived.emit()
		_animate(delta)
		return
	var step := minf(SPEED * delta, to.length())
	var p := global_position + to.normalized() * step
	p.y = _ground(p)
	var yaw := atan2(to.x, to.z)
	global_transform = Transform3D(Basis(Vector3.UP, lerp_angle(rotation.y, yaw, 1.0 - exp(-3.0 * delta))), p)
	_moving = true
	_animate(delta)


## How far along the route (0..1, by waypoint).
func progress() -> float:
	return float(route_index) / maxf(1.0, route.size())


func _ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p + Vector3(0, -6, 0))
	q.exclude = [get_rid()]
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if hit else p.y


func _animate(delta: float) -> void:
	if _moving:
		_phase += delta * 9.0
	for i in _legs.size():
		_legs[i].rotation.x = sin(_phase + [0.0, PI, PI * 0.5, PI * 1.5][i % 4]) * (0.5 if _moving else 0.0)
	for w in _wheels:
		w.rotation.x += (SPEED * delta / 0.55) if _moving else 0.0


# ------------------------------------------------------------------ model
func _build() -> void:
	var wood := NpcModel.mat(Color(0.38, 0.2, 0.1), 0.85)
	var trim := NpcModel.mat(Color(0.75, 0.55, 0.2), 0.5, 0.4)
	var dark := NpcModel.mat(Color(0.1, 0.09, 0.08), 0.7)
	var p := NpcModel.Parts.new()
	p.box(wood, Vector3(0, 1.5, -0.6), Vector3(1.7, 1.5, 2.6))  # the cabin
	p.box(trim, Vector3(0, 2.3, -0.6), Vector3(1.8, 0.1, 2.7))  # roof edge
	p.box(dark, Vector3(0, 0.75, -0.2), Vector3(1.2, 0.15, 4.2))  # chassis
	p.box(wood, Vector3(0, 1.35, 1.2), Vector3(1.4, 0.6, 0.9))  # driver's box
	p.box(dark, Vector3(0, 1.75, 1.35), Vector3(1.2, 0.1, 0.5))  # bench
	for s in [-1.0, 1.0]:
		p.box(NpcModel.mat(Color(0.95, 0.8, 0.45), 0.4), Vector3(s * 0.86, 1.65, -0.6), Vector3(0.04, 0.5, 0.8))  # windows
		p.box(dark, Vector3(s * 0.3, 0.75, 2.6), Vector3(0.08, 0.08, 2.4))  # shafts to the team
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	add_child(mi)
	var box := MeshInstance3D.new()  # the strongbox, roped on the roof
	box.name = "Strongbox"
	var bp := NpcModel.Parts.new()
	bp.box(NpcModel.mat(Color(0.22, 0.2, 0.18), 0.5, 0.5), Vector3(0, 2.55, -0.6), Vector3(0.9, 0.45, 0.6))
	bp.box(NpcModel.mat(GOLD, 0.3, 0.8), Vector3(0, 2.55, -0.29), Vector3(0.2, 0.2, 0.04))
	box.mesh = bp.commit()
	add_child(box)
	for k in 2:  # wheels
		for s in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(s * 0.95, 0.55, -1.6 if k == 0 else 1.0)
			add_child(w)
			var wp := NpcModel.Parts.new()
			wp.loft(dark, [[-0.06, 0.55, 0.55], [0.06, 0.55, 0.55]], 12, true, true)
			var wm := MeshInstance3D.new()
			wm.mesh = wp.commit()
			wm.rotation.z = PI / 2
			w.add_child(wm)
			_wheels.append(w)
	for s in [-1.0, 1.0]:  # the team: two horses in harness
		_horse(Vector3(s * 0.5, 0, 3.4), Color(0.35, 0.22, 0.12) if s < 0 else Color(0.2, 0.14, 0.1))
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 1.9, 3.0)
	cs.shape = shape
	cs.position = Vector3(0, 1.45, -0.4)
	add_child(cs)
	var seat := CollisionShape3D.new()  # the driver's box (he sits on it)
	var seat_shape := BoxShape3D.new()
	seat_shape.size = Vector3(1.4, 1.05, 0.9)
	seat.shape = seat_shape
	seat.position = Vector3(0, 1.3, 1.25)
	add_child(seat)


func _horse(at: Vector3, coat: Color) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var c := NpcModel.mat(coat, 0.8)
	var p := NpcModel.Parts.new()
	p.box(c, Vector3(0, 1.25, 0), Vector3(0.5, 0.55, 1.5))  # barrel
	p.box(c, Vector3(0, 1.6, 0.8), Vector3(0.28, 0.6, 0.35), Basis(Vector3.RIGHT, -0.6))  # neck
	p.box(c, Vector3(0, 1.85, 1.1), Vector3(0.24, 0.26, 0.55))  # head
	p.box(NpcModel.mat(Color(0.1, 0.08, 0.06)), Vector3(0, 1.55, -0.8), Vector3(0.1, 0.5, 0.12))  # tail
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	root.add_child(mi)
	for z in [0.55, -0.55]:
		for x in [-0.17, 0.17]:
			var leg := Node3D.new()
			leg.position = Vector3(x, 1.0, z)
			root.add_child(leg)
			var lp := NpcModel.Parts.new()
			lp.box(c, Vector3(0, -0.5, 0), Vector3(0.12, 1.0, 0.12))
			var lm := MeshInstance3D.new()
			lm.mesh = lp.commit()
			leg.add_child(lm)
			_legs.append(leg)
