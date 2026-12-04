class_name Train
extends Node3D
## The Red Creek line (GDD: trains, later train robberies). A steam locomotive
## with tender and two cars shuttles along the rail north of town and halts at
## the station. Cars are AnimatableBody3D, so you can jump aboard and ride
## the roof. The passenger coach is hollow: jump up onto the end platforms and
## walk through it between the benches (and the "Last Train" bounty rides in
## it). Phase 9 hooks robberies into `arrived` / `departed`.

signal arrived(station: String)
signal departed(station: String)

@export var rail_z := -48.0
@export var from_x := -110.0
@export var to_x := 110.0
@export var station_x := 0.0
@export var speed := 11.0
@export var stop_time := 12.0

var x := 0.0
var direction := 1.0
var state := "running"  ## running / stopped
var _wait := 0.0
var _cars: Array[AnimatableBody3D] = []
var _wheels: Array[Node3D] = []
var _smoke: CPUParticles3D
var _stopped_here := false

const CAR_GAP := 9.5


func _ready() -> void:
	x = from_x
	_cars.append(_car("Locomotive", true))
	_cars.append(_car("Tender", false, Color(0.15, 0.14, 0.13), 5.0))
	_cars.append(_car("Coach", false, Color(0.45, 0.16, 0.12), 8.5, true))
	_cars.append(_car("Freight", false, Color(0.38, 0.28, 0.18)))
	_place()


func _physics_process(delta: float) -> void:
	match state:
		"running":
			var near_station := absf(x - station_x) < 0.4 and not _stopped_here
			if near_station:
				state = "stopped"
				_wait = stop_time
				_stopped_here = true
				arrived.emit("Red Creek")
				return
			# slow into and out of the station
			var k := clampf(absf(x - station_x) / 30.0, 0.25, 1.0) if not _stopped_here or absf(x - station_x) < 30.0 else 1.0
			x += direction * speed * k * delta
			if absf(x - station_x) > 40.0:
				_stopped_here = false
			if x > to_x or x < from_x:  # end of the line: run back (a shuttle)
				direction = -direction
				x = clampf(x, from_x, to_x)
		"stopped":
			_wait -= delta
			if _wait <= 0.0:
				state = "running"
				departed.emit("Red Creek")
	_place()
	for w in _wheels:
		w.rotation.x -= direction * speed * delta / 0.5 * (1.0 if state == "running" else 0.0)
	if _smoke:
		_smoke.emitting = state == "running"


func _place() -> void:
	for i in _cars.size():
		var cx := x - direction * i * CAR_GAP
		_cars[i].global_transform = Transform3D(Basis(Vector3.UP, PI / 2 if direction > 0 else -PI / 2), Vector3(cx, 0.35, rail_z))


## The passenger coach (Last Train's target rides in here).
func coach() -> AnimatableBody3D:
	return get_node_or_null("Coach") as AnimatableBody3D


func _car(car_name: String, engine: bool, color := Color(0.1, 0.1, 0.11), length := 8.5, walkable := false) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = car_name
	body.sync_to_physics = false
	add_child(body)
	var p := NpcModel.Parts.new()
	var dark := NpcModel.mat(Color(0.08, 0.08, 0.09), 0.5, 0.6)
	var brass := NpcModel.mat(Color(0.8, 0.62, 0.28), 0.35, 0.8)
	var red := NpcModel.mat(Color(0.6, 0.1, 0.08), 0.7)
	p.box(dark, Vector3(0, 0.55, 0), Vector3(2.4, 0.3, length))  # frame
	if engine:
		p.loft(dark, [[-3.0, 0.85, 0.85], [2.6, 0.85, 0.85], [2.9, 0.7, 0.7]], 10, true, true)  # boiler (along y, turned below)
	elif walkable:
		_coach_shell(body, p, NpcModel.mat(color, 0.8), dark, length)
	else:
		var wall := NpcModel.mat(color, 0.8)
		p.box(wall, Vector3(0, 1.9, 0), Vector3(2.5, 2.4, length - 0.4))
		p.box(dark, Vector3(0, 3.15, 0), Vector3(2.8, 0.12, length))  # roof you can stand on
		for s in [-1.0, 1.0]:
			for k in int(length / 2.2):
				p.box(NpcModel.mat(Color(0.95, 0.8, 0.45), 0.4), Vector3(s * 1.26, 2.2, -length / 2.0 + 1.4 + k * 2.2), Vector3(0.04, 0.6, 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	body.add_child(mi)
	if engine:
		var boiler := NpcModel.Parts.new()
		boiler.loft(dark, [[-2.8, 0.8, 0.8], [2.4, 0.8, 0.8], [2.7, 0.65, 0.65]], 10, true, true)
		boiler.loft(dark, [[3.0, 0.22, 0.22], [3.9, 0.3, 0.3], [4.3, 0.45, 0.45]], 8, true, false)  # smokestack
		boiler.box(brass, Vector3(0, 1.0, 0), Vector3(0.3, 0.3, 0.3))
		var bm := MeshInstance3D.new()
		bm.mesh = boiler.commit()
		bm.rotation.x = PI / 2  # y-loft -> along z (front +z)
		bm.position = Vector3(0, 1.6, 0.4)
		body.add_child(bm)
		var stack := NpcModel.Parts.new()
		stack.loft(dark, [[0.0, 0.22, 0.22], [0.9, 0.3, 0.3], [1.3, 0.48, 0.48]], 8, true, false)
		var sm := MeshInstance3D.new()
		sm.mesh = stack.commit()
		sm.position = Vector3(0, 2.3, 2.6)
		body.add_child(sm)
		var cab := NpcModel.Parts.new()
		cab.box(red, Vector3(0, 2.1, -3.2), Vector3(2.5, 2.4, 2.0))
		cab.box(dark, Vector3(0, 3.4, -3.2), Vector3(2.8, 0.15, 2.4))
		cab.box(red, Vector3(0, 0.6, 4.3), Vector3(2.2, 0.6, 0.6))  # cow catcher
		var cm := MeshInstance3D.new()
		cm.mesh = cab.commit()
		body.add_child(cm)
		_smoke = CPUParticles3D.new()
		_smoke.amount = 40
		_smoke.lifetime = 2.5
		_smoke.direction = Vector3(0, 1, 0)
		_smoke.initial_velocity_min = 2.0
		_smoke.initial_velocity_max = 3.5
		_smoke.gravity = Vector3(0, 0.5, 0)
		_smoke.scale_amount_min = 0.6
		_smoke.scale_amount_max = 1.6
		var puff := SphereMesh.new()
		puff.radius = 0.4
		puff.height = 0.8
		puff.material = NpcModel.mat(Color(0.8, 0.78, 0.75), 1.0)
		_smoke.mesh = puff
		_smoke.position = Vector3(0, 3.8, 2.6)
		body.add_child(_smoke)
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(0, 2.6, 4.4)
		lamp.light_energy = 3.0
		lamp.spot_range = 30.0
		body.add_child(lamp)
	for k in 3:  # wheels
		for s in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(s * 1.1, 0.25, -length / 2.0 + 1.3 + k * (length - 2.6) / 2.0)
			body.add_child(w)
			var wp := NpcModel.Parts.new()
			wp.loft(red if engine else dark, [[-0.08, 0.5, 0.5], [0.08, 0.5, 0.5]], 10, true, true)
			var wm := MeshInstance3D.new()
			wm.mesh = wp.commit()
			wm.rotation.z = PI / 2
			w.add_child(wm)
			_wheels.append(w)
	if walkable:
		return body  # _coach_shell gave it its own walls, floor and roof
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 3.0, length)
	cs.shape = box
	cs.position.y = 1.7
	body.add_child(cs)
	return body


## A hollow passenger car: end platforms (jump up), doors at both ends, an
## aisle between wooden benches, and a roof you can still stand on.
func _coach_shell(body: AnimatableBody3D, p: NpcModel.Parts, wall: Material, dark: Material, length: float) -> void:
	var wood := NpcModel.mat(Color(0.42, 0.28, 0.16), 0.9)
	var seat := NpcModel.mat(Color(0.5, 0.12, 0.1), 0.9)
	var half := length / 2.0
	var shapes: Array = []  # [center, size]
	shapes.append([Vector3(0, 0.55, 0), Vector3(2.6, 0.3, length + 0.9)])  # floor + end platforms
	shapes.append([Vector3(0, 3.15, 0), Vector3(2.8, 0.12, length)])  # roof
	for s in [-1.0, 1.0]:
		shapes.append([Vector3(s * 1.2, 1.9, 0), Vector3(0.1, 2.4, length - 0.4)])  # side walls
		var ez: float = s * (half - 0.25)
		for side in [-1.0, 1.0]:  # end walls either side of the door
			shapes.append([Vector3(side * 0.85, 1.9, ez), Vector3(0.8, 2.4, 0.1)])
		shapes.append([Vector3(0, 2.85, ez), Vector3(0.9, 0.5, 0.1)])  # over the door
		p.box(dark, Vector3(0, 0.55, s * (half + 0.2)), Vector3(2.2, 0.3, 0.5))  # end platform
		for rail in [-1.0, 1.0]:
			p.box(dark, Vector3(rail * 1.05, 1.2, s * (half + 0.3)), Vector3(0.06, 0.06, 0.5))  # handrail
	for sh in shapes:
		if sh[0].y > 1.0 and sh[0].y < 3.0:  # the walls (floor and roof are drawn below)
			p.box(wall, sh[0], sh[1])
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = sh[1]
		cs.shape = box
		cs.position = sh[0]
		body.add_child(cs)
	p.box(dark, Vector3(0, 3.15, 0), Vector3(2.8, 0.12, length))  # roof you can stand on
	p.box(wood, Vector3(0, 0.72, 0), Vector3(2.3, 0.04, length - 0.6))  # floorboards
	var rows := int((length - 1.6) / 1.4)
	for k in rows:  # benches either side of the aisle
		var z := -half + 1.3 + k * 1.4
		for s in [-1.0, 1.0]:
			p.box(seat, Vector3(s * 0.75, 1.05, z), Vector3(0.75, 0.12, 0.55))
			p.box(wood, Vector3(s * 0.75, 1.4, z - 0.3), Vector3(0.75, 0.6, 0.08))
			p.box(wood, Vector3(s * 0.75, 0.88, z), Vector3(0.6, 0.3, 0.1))
	for s in [-1.0, 1.0]:  # windows
		for k in int(length / 2.2):
			p.box(NpcModel.mat(Color(0.95, 0.8, 0.45), 0.4), Vector3(s * 1.26, 2.2, -half + 1.4 + k * 2.2), Vector3(0.04, 0.6, 0.9))
	var lamp := OmniLight3D.new()  # a lamp inside, so you can see who's sitting there
	lamp.position = Vector3(0, 2.7, 0)
	lamp.light_energy = 0.8
	lamp.omni_range = 5.0
	body.add_child(lamp)
	var camp := Node3D.new()  # the Last Train bounty's seats (Bounties spawns at Spawn0..2)
	camp.name = "LastTrain"
	camp.add_to_group("train_camps")
	body.add_child(camp)
	for i in 3:
		var m := Marker3D.new()
		m.name = "Spawn%d" % i
		m.position = [Vector3(0.0, 0.8, 1.2), Vector3(0.0, 0.8, -1.6), Vector3(0.0, 0.8, 3.0)][i]
		camp.add_child(m)
