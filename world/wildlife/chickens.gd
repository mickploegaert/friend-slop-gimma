class_name Chickens
extends Node3D
## A few hens scratching about a backyard: they potter and peck round their
## coop, and scatter with their wings going when somebody walks up. Just for
## looks: no collision, nothing to shoot, and not synced (each player's hens
## are their own).

const WALK := 0.5
const RUN := 2.8
const SHY := 2.4  ## metres: closer than this and they scatter
const COLORS := [Color(0.95, 0.93, 0.88), Color(0.62, 0.36, 0.18), Color(0.95, 0.93, 0.88), Color(0.2, 0.18, 0.17)]

var count := 4
var radius := 1.8  ## how far from home they wander when nobody bothers them

var _hens: Array[Node3D] = []
var _goal: Array[Vector3] = []
var _wait: Array[float] = []
var _scared: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
static var _bodies := {}  # Color -> Mesh


func _ready() -> void:
	_rng.seed = hash(name)
	for i in count:
		var hen := _hen(COLORS[i % COLORS.size()])
		hen.name = "Hen%d" % i
		add_child(hen)
		hen.position = _spot()
		hen.rotation.y = _rng.randf() * TAU
		_hens.append(hen)
		_goal.append(hen.position)
		_wait.append(_rng.randf_range(0.0, 3.0))
		_scared.append(0.0)


func _process(delta: float) -> void:
	_t += delta
	var riders := Players.all()
	for i in _hens.size():
		var hen := _hens[i]
		var head := hen.get_node("Head") as Node3D
		var run := false
		for p: Node3D in riders:
			var away := hen.global_position - p.global_position
			away.y = 0.0
			if away.length() < SHY:  # off, the other way, and a bit to the side
				var dir := global_basis.inverse() * (away.normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)))
				_goal[i] = _clamp_home(hen.position + dir * 2.2, radius * 1.8)
				_scared[i] = 1.2
				break
		if _scared[i] > 0.0:
			_scared[i] -= delta
			run = true
		var to := _goal[i] - hen.position
		to.y = 0.0
		if not run and to.length() < 0.08:
			_wait[i] -= delta
			head.rotation.x = 1.0 * maxf(0.0, sin(_t * 7.0 + i * 1.3)) if fmod(_t + i, 3.0) < 1.6 else 0.0  # peck, peck
			hen.get_node("Body").position.y = 0.0
			if _wait[i] <= 0.0:
				_wait[i] = _rng.randf_range(1.5, 4.5)
				_goal[i] = _spot()
		else:
			var step := minf(to.length(), (RUN if run else WALK) * delta)
			hen.position += to.normalized() * step
			hen.rotation.y = lerp_angle(hen.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 10.0))
			head.rotation.x = 0.25 * sin(_t * (16.0 if run else 9.0) + i)  # the head-bob of a walking hen
			(hen.get_node("Body") as Node3D).position.y = absf(sin(_t * (22.0 if run else 12.0) + i)) * 0.02
		var flap := sin(_t * 32.0 + i) * 0.7 if run else 0.0
		(hen.get_node("Wing") as Node3D).rotation.z = -0.1 - maxf(0.0, flap)
		(hen.get_node("Wing2") as Node3D).rotation.z = 0.1 + maxf(0.0, flap)


func _spot() -> Vector3:
	var a := _rng.randf() * TAU
	var r := sqrt(_rng.randf()) * radius
	return Vector3(cos(a) * r, 0, sin(a) * r)


func _clamp_home(p: Vector3, limit: float) -> Vector3:
	p.y = 0.0
	return p.limit_length(limit)


## A hen, beak toward +z: body, tail, head with comb and beak, two wings, legs.
func _hen(color: Color) -> Node3D:
	var hen := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _body_mesh(color)
	hen.add_child(body)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.3, 0.12)
	hen.add_child(head)
	var hm := MeshInstance3D.new()
	hm.mesh = _head_mesh(color)
	head.add_child(hm)
	for s in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.name = "Wing" if s < 0 else "Wing2"
		wing.position = Vector3(s * 0.12, 0.24, 0.0)
		hen.add_child(wing)
		var w := NpcModel.Parts.new()
		w.box(NpcModel.mat(color.darkened(0.12), 0.95), Vector3(s * 0.03, -0.03, -0.02), Vector3(0.04, 0.14, 0.24))
		var wm := MeshInstance3D.new()
		wm.mesh = w.commit()
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wing.add_child(wm)
	return hen


static func _body_mesh(color: Color) -> Mesh:
	var key := "b" + color.to_html()
	if not _bodies.has(key):
		var p := NpcModel.Parts.new()
		var feather := NpcModel.mat(color, 0.95)
		var leg := NpcModel.mat(Color(0.9, 0.62, 0.2), 0.8)
		p.box(feather, Vector3(0, 0.23, 0), Vector3(0.22, 0.2, 0.32))
		p.box(feather, Vector3(0, 0.3, -0.17), Vector3(0.16, 0.18, 0.1), Basis(Vector3.RIGHT, -0.5))  # the tail, cocked up
		for s in [-1.0, 1.0]:
			p.box(leg, Vector3(s * 0.05, 0.07, 0.02), Vector3(0.025, 0.14, 0.025))
			p.box(leg, Vector3(s * 0.05, 0.005, 0.05), Vector3(0.05, 0.01, 0.08))  # foot
		_bodies[key] = p.commit()
	return _bodies[key]


static func _head_mesh(color: Color) -> Mesh:
	var key := "h" + color.to_html()
	if not _bodies.has(key):
		var p := NpcModel.Parts.new()
		p.box(NpcModel.mat(color, 0.95), Vector3(0, 0.04, 0.03), Vector3(0.1, 0.13, 0.1))
		p.box(NpcModel.mat(Color(0.8, 0.1, 0.08), 0.8), Vector3(0, 0.13, 0.03), Vector3(0.025, 0.06, 0.08))  # comb
		p.box(NpcModel.mat(Color(0.8, 0.1, 0.08), 0.8), Vector3(0, -0.02, 0.08), Vector3(0.025, 0.05, 0.03))  # wattle
		p.box(NpcModel.mat(Color(0.95, 0.72, 0.2), 0.7), Vector3(0, 0.04, 0.1), Vector3(0.04, 0.03, 0.06))  # beak
		_bodies[key] = p.commit()
	return _bodies[key]
