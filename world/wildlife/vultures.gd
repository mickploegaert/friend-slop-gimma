class_name Vultures
extends Node3D
## A few buzzards wheeling high over open country (Dustfall, the canyon): wide,
## slow circles, banked into the turn, a lazy wingbeat now and then. Just for
## looks: no collision, nothing to shoot.

var count := 4
var _birds: Array[Node3D] = []
var _orbit := []  ## per bird: [radius, height, speed, phase]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(name)
	var feather := NpcModel.mat(Color(0.12, 0.1, 0.1), 0.9)
	var head := NpcModel.mat(Color(0.62, 0.3, 0.27), 0.9)
	for i in count:
		var p := NpcModel.Parts.new()
		p.box(feather, Vector3(0, 0, 0), Vector3(0.28, 0.18, 0.75))  # body, beak toward +z
		p.box(head, Vector3(0, 0.04, 0.45), Vector3(0.1, 0.1, 0.16))  # the bald red head
		p.box(feather, Vector3(0, 0, -0.45), Vector3(0.36, 0.04, 0.22))  # tail
		var bird := Node3D.new()
		bird.name = "Vulture%d" % i
		add_child(bird)
		var body := MeshInstance3D.new()
		body.mesh = p.commit()
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(body)
		for s in [-1.0, 1.0]:  # long, fingered wings
			var wing := Node3D.new()
			wing.name = "Wing" if s < 0 else "Wing2"
			wing.position = Vector3(s * 0.12, 0.02, 0.02)
			bird.add_child(wing)
			var w := NpcModel.Parts.new()
			w.box(feather, Vector3(s * 0.8, 0, 0), Vector3(1.6, 0.04, 0.5))
			for k in 3:
				w.box(feather, Vector3(s * (1.62 + k * 0.04), 0, 0.15 - k * 0.15), Vector3(0.3, 0.03, 0.09))
			var wm := MeshInstance3D.new()
			wm.mesh = w.commit()
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wing.add_child(wm)
		_birds.append(bird)
		_orbit.append([_rng.randf_range(10.0, 22.0), _rng.randf_range(26.0, 40.0), _rng.randf_range(0.16, 0.26), _rng.randf() * TAU])


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in _birds.size():
		var o: Array = _orbit[i]
		var a: float = o[3] + t * float(o[2])
		var r: float = o[0]
		var bird := _birds[i]
		bird.position = Vector3(cos(a) * r, float(o[1]) + sin(t * 0.3 + i) * 1.5, sin(a) * r)
		bird.rotation = Vector3(0, atan2(-sin(a), cos(a)), 0.35)  # nose along the circle, banked into it
		var flap := sin(t * 7.0 + i) * 0.35 if fmod(t + i * 2.3, 9.0) < 1.2 else 0.08  # glide, a few beats, glide
		bird.get_node("Wing").rotation.z = -flap
		bird.get_node("Wing2").rotation.z = flap
