class_name WeaponFx
extends RefCounted
## Short-lived combat effects: muzzle flash, tracers, impacts and bullet holes.
## All nodes free themselves; bullet holes are capped at MAX_HOLES.

const MAX_HOLES := 48

static var _holes: Array[Node] = []
static var _flash_mat: StandardMaterial3D
static var _tracer_mat: StandardMaterial3D
static var _hole_tex: Texture2D
static var _quad: QuadMesh
static var _smoke_mesh: QuadMesh


## Static caches must be dropped before engine shutdown (GameManager calls this).
static func clear_cache() -> void:
	_holes.clear()
	_flash_mat = null
	_tracer_mat = null
	_hole_tex = null
	_quad = null
	_smoke_mesh = null


static func _setup() -> void:
	if _flash_mat:
		return
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flash_mat.albedo_texture = _radial(Color(1, 0.85, 0.45), Color(1, 0.45, 0.1, 0.0))
	_flash_mat.albedo_color = Color(1.6, 1.2, 0.7)
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.albedo_color = Color(1, 0.85, 0.5, 0.7)
	_hole_tex = _radial(Color(0.05, 0.04, 0.04, 0.95), Color(0.1, 0.08, 0.07, 0.0), 0.45)
	_quad = QuadMesh.new()
	_smoke_mesh = QuadMesh.new()
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _radial(Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0), 0.05)
	_smoke_mesh.material = sm


static func _parent(tree: SceneTree) -> Node:
	return tree.current_scene if tree.current_scene else tree.root


static func _radial(inner: Color, outer: Color, mid := 0.15) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	g.add_point(mid, inner)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


## Star-shaped flash + light on the muzzle marker for ~1 frame.
static func muzzle_flash(muzzle: Node3D, size := 0.22) -> void:
	_setup()
	var root := Node3D.new()
	muzzle.add_child(root)
	root.rotation.z = randf() * TAU
	muzzle.set_meta("flashes", int(muzzle.get_meta("flashes", 0)) + 1)
	var s := size * randf_range(0.8, 1.25)
	for r in [Vector3.ZERO, Vector3(0, PI / 2, 0), Vector3(PI / 2, 0, 0)]:
		var q := MeshInstance3D.new()
		q.mesh = _quad
		q.material_override = _flash_mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.rotation = r
		q.scale = Vector3(s, s, s) * (1.6 if r.x == 0 and r.y != 0 else 1.0)
		q.position.z = -s * 0.35
		root.add_child(q)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.7, 0.35)
	light.light_energy = 2.5
	light.omni_range = 5.0
	root.add_child(light)
	root.get_tree().create_timer(0.045).timeout.connect(root.queue_free)


static func tracer(tree: SceneTree, from: Vector3, to: Vector3) -> void:
	_setup()
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, length)
	m.mesh = box
	m.material_override = _tracer_mat.duplicate()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent(tree).add_child(m)
	m.look_at_from_position((from + to) / 2, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var t := m.create_tween()
	t.tween_property(m.material_override, "albedo_color:a", 0.0, 0.07)
	t.tween_callback(m.queue_free)


## Soft puffs that grow and fade (muzzle smoke, impact dust).
static func _puffs(parent: Node, pos: Vector3, dir: Vector3, amount: int, size: float, col: Color, life: float, speed: float) -> void:
	_setup()
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = life
	p.mesh = _smoke_mesh
	p.direction = dir
	p.spread = 25.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed * 1.5
	p.damping_max = speed * 2.5
	p.gravity = Vector3(0, 0.25, 0)
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(col.r, col.g, col.b, col.a))
	fade.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = fade
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## A wisp of smoke from the muzzle after a shot (stays in the world, drifts up).
static func muzzle_smoke(muzzle: Node3D, strength := 0.3) -> void:
	if not muzzle.is_inside_tree():
		return
	var fwd := -muzzle.global_basis.z.normalized()
	_puffs(_parent(muzzle.get_tree()), muzzle.global_position + fwd * 0.05, fwd, int(3 + strength * 6), 0.12 + strength * 0.1, Color(0.8, 0.8, 0.8, 0.35), 0.9, 1.2)


## Particles (sparks/dust, or red puffs on flesh) and a bullet hole on surfaces.
static func impact(tree: SceneTree, pos: Vector3, normal: Vector3, flesh: bool, melee := false) -> void:
	_setup()
	var parent := _parent(tree)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 14 if flesh else 10
	p.lifetime = 0.45
	p.direction = normal
	p.spread = 35.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * (0.04 if flesh else 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.05, 0.08) if flesh else Color(1, 0.8, 0.4)
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.global_position = pos + normal * 0.02
	p.emitting = true
	tree.create_timer(1.0).timeout.connect(p.queue_free)
	if flesh:
		_puffs(parent, pos + normal * 0.03, normal, 4, 0.12, Color(0.6, 0.05, 0.07, 0.55), 0.5, 1.0)
	else:
		_puffs(parent, pos + normal * 0.03, normal, 6, 0.22, Color(0.72, 0.68, 0.6, 0.6), 1.1, 1.6)  # dust
		if not melee:
			_bullet_hole(parent, pos, normal)


static func _bullet_hole(parent: Node, pos: Vector3, normal: Vector3) -> void:
	var d := Decal.new()
	d.texture_albedo = _hole_tex
	d.size = Vector3(0.09, 0.1, 0.09)
	d.cull_mask = 1
	parent.add_child(d)
	# Decal projects along its -Y: point -Y into the surface
	var up := normal.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	d.global_transform = Transform3D(Basis(side, up, side.cross(up)).rotated(up, randf() * TAU), pos)
	_holes.append(d)
	while _holes.size() > MAX_HOLES:
		var old: Node = _holes.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var t := d.create_tween()
	t.tween_interval(14.0)
	t.tween_property(d, "albedo_mix", 0.0, 2.0)
	t.tween_callback(func() -> void:
		_holes.erase(d)
		d.queue_free())


## Floating text above a point (damage barks, "AY!").
static func float_text(tree: SceneTree, pos: Vector3, text: String, color := Color.WHITE) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.pixel_size = 0.004
	l.outline_size = 12
	l.modulate = color
	l.no_depth_test = true
	_parent(tree).add_child(l)
	l.global_position = pos
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "global_position:y", pos.y + 0.7, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	t.chain().tween_callback(l.queue_free)
