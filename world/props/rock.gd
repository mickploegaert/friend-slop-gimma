class_name Rock
extends RefCounted
## Low-poly desert rock (GDD §14: "a dusty desert with stylized rock
## formations"). The asset kit has cacti and tumbleweeds but no rocks, so the
## formations are built here: a stack of jittered rings, flat-shaded, in banded
## sandstone (the strata come from a small world-space shader, so a mesa, a
## hoodoo and the mine's cliff all share the same layers). One mesh and one
## convex collider per formation.
##   Rock.build("mesa" | "butte" | "hoodoo" | "spire" | "boulder", size, rng)
##   Rock.arch(width, height, rng)      Rock.dead_tree(height, rng)
##   Rock.material(color)               (for anything else made of rock)

## Ring profiles, bottom to top: [height 0..1, radius 0..1].
const PROFILES := {
	"mesa": [[0.0, 1.08], [0.1, 1.0], [0.55, 0.95], [0.88, 0.9], [1.0, 0.86]],
	"butte": [[0.0, 1.12], [0.18, 0.95], [0.6, 0.82], [0.92, 0.74], [1.0, 0.7]],
	"hoodoo": [[0.0, 1.0], [0.3, 0.72], [0.55, 0.55], [0.78, 0.62], [0.8, 1.15], [0.94, 1.08], [1.0, 0.82]],
	"spire": [[0.0, 1.0], [0.35, 0.7], [0.7, 0.42], [1.0, 0.12]],
	"boulder": [[0.0, 0.75], [0.25, 1.0], [0.7, 0.88], [1.0, 0.38]],
}

const SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec3 base_color : source_color = vec3(0.7, 0.4, 0.25);
uniform float band = 1.6;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float wob = sin(wpos.x * 0.19 + wpos.z * 0.13) * 0.7 + sin(wpos.z * 0.31) * 0.3;
	float b = fract((wpos.y + wob) / band);
	float strata = 0.9 + step(0.55, b) * 0.1 + step(0.85, b) * 0.08 - step(b, 0.08) * 0.1;
	float foot = mix(0.86, 1.0, clamp(wpos.y * 0.25, 0.0, 1.0));  // a little darker where it meets the sand
	ALBEDO = base_color * strata * foot;
	ROUGHNESS = 1.0;
}
"""

static var _shader: Shader
static var _materials := {}
static var _points := PackedVector3Array()  ## every ring point of the last mesh() (its convex hull)


## The banded sandstone material for `color` (shared per colour).
static func material(color := Color(0.7, 0.4, 0.25)) -> ShaderMaterial:
	var key := color.to_html()
	if _materials.has(key):
		return _materials[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base_color", color)
	_materials[key] = m
	return m


## A rock formation `size` big (x, height, z) standing on its origin.
static func build(kind: String, size: Vector3, rng: RandomNumberGenerator, color := Color(0.7, 0.4, 0.25)) -> StaticBody3D:
	var m := mesh(kind, size, rng)
	var body := StaticBody3D.new()
	body.name = kind.capitalize()
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material(color)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()  # the ring points are already the hull's corners: no mesh simplifying at load
	hull.points = _points
	cs.shape = hull
	body.add_child(cs)
	return body


## Just the mesh of a formation (for decoration with no collider: fire-ring stones).
static func mesh(kind: String, size: Vector3, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # flat faces: the low-poly look
	_points = PackedVector3Array()
	var jitter := 0.22 if kind == "boulder" else 0.13
	_stack(st, PROFILES.get(kind, PROFILES["mesa"]), rng.randi_range(7, 10), size, jitter, rng, Transform3D.IDENTITY)
	st.generate_normals()
	return st.commit()


## Two weathered pillars and a span of rock across them.
static func arch(width: float, height: float, rng: RandomNumberGenerator, color := Color(0.74, 0.42, 0.26)) -> StaticBody3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var leg := Vector3(width * 0.22, height * 0.85, width * 0.26)
	var pillar := [[0.0, 1.1], [0.4, 0.85], [0.8, 0.9], [1.0, 1.0]]
	_stack(st, pillar, 7, leg, 0.12, rng, Transform3D(Basis.IDENTITY, Vector3(-width * 0.4, 0, 0)))
	_stack(st, pillar, 7, leg, 0.12, rng, Transform3D(Basis.IDENTITY, Vector3(width * 0.4, 0, 0)))
	var span := Basis(Vector3.FORWARD, PI / 2)  # a slab on its side (its length along +x), bridging the gap
	var lintel := [[0.0, 0.75], [0.15, 1.0], [0.85, 1.0], [1.0, 0.75]]
	_stack(st, lintel, 8, Vector3(height * 0.3, width * 1.1, width * 0.3), 0.1, rng,
		Transform3D(span, Vector3(-width * 0.55, height * 0.8, 0)))
	var body := StaticBody3D.new()
	body.name = "Arch"
	var mi := MeshInstance3D.new()
	st.generate_normals()
	mi.mesh = st.commit()
	mi.material_override = material(color)
	body.add_child(mi)
	for x in [-width * 0.4, width * 0.4]:  # the legs block; the span is out of reach
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(leg.x * 1.6, leg.y, leg.z * 1.6)
		cs.shape = box
		cs.position = Vector3(x, leg.y / 2.0, 0)
		body.add_child(cs)
	return body


## A dead, bleached tree: a crooked trunk and a few bare branches. No collider.
static func dead_tree(height: float, rng: RandomNumberGenerator) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var trunk := [[0.0, 1.0], [0.5, 0.7], [1.0, 0.35]]
	var lean := Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12))
	_stack(st, trunk, 5, Vector3(0.36, height, 0.36), 0.08, rng, Transform3D(lean, Vector3.ZERO))
	for i in rng.randi_range(3, 5):
		var at := height * rng.randf_range(0.45, 0.9)
		var yaw := rng.randf() * TAU
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, rng.randf_range(0.7, 1.2))
		_stack(st, trunk, 4, Vector3(0.14, height * rng.randf_range(0.3, 0.5), 0.14), 0.05, rng,
			Transform3D(lean * b, lean * Vector3(0, at, 0)))
	var mi := MeshInstance3D.new()
	mi.name = "DeadTree"
	st.generate_normals()
	mi.mesh = st.commit()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.56, 0.5)
	wood.roughness = 1.0
	mi.material_override = wood
	return mi


## Appends a ring stack (`profile`) with `sides` sides, `size` big, to `st`.
static func _stack(st: SurfaceTool, profile: Array, sides: int, size: Vector3, jitter: float,
		rng: RandomNumberGenerator, xf: Transform3D) -> void:
	var rings: Array = []
	var twist := rng.randf() * TAU
	for r: Array in profile:
		var ring := PackedVector3Array()
		var y: float = float(r[0]) * size.y + (rng.randf_range(-0.03, 0.03) * size.y if r[0] > 0.0 and r[0] < 1.0 else 0.0)
		for i in sides:
			var a := twist + TAU * i / sides
			var k: float = float(r[1]) * (1.0 + rng.randf_range(-jitter, jitter))
			ring.append(xf * Vector3(cos(a) * size.x * 0.5 * k, y, sin(a) * size.z * 0.5 * k))
		rings.append(ring)
		_points.append_array(ring)
	for j in rings.size() - 1:
		var lo: PackedVector3Array = rings[j]
		var hi: PackedVector3Array = rings[j + 1]
		for i in sides:
			var n := (i + 1) % sides
			_tri(st, lo[i], hi[i], hi[n])
			_tri(st, lo[i], hi[n], lo[n])
	var top: PackedVector3Array = rings[rings.size() - 1]
	var centre := Vector3.ZERO
	for p in top:
		centre += p
	centre /= sides
	for i in sides:
		_tri(st, top[i], centre, top[(i + 1) % sides])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)  # (Godot's front faces wind clockwise: a, c, b for the rings as built)
	st.add_vertex(c)
	st.add_vertex(b)
