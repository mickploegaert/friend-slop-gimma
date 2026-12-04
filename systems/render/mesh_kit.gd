extends RefCounted
## Procedural low-poly meshes: flat shaded, coloured per face (vertex colours).
## Used by the builders in tools/ and by runtime visuals (casino tables, cards, chips). A "tris" list holds [a, b, c, color, facing_hint].


static func tri(tris: Array, a: Vector3, b: Vector3, c: Vector3, col: Color, hint: Vector3) -> void:
	tris.append([a, b, c, col, hint])


static func quad(tris: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, hint: Vector3) -> void:
	tri(tris, a, b, c, col, hint)
	tri(tris, a, c, d, col, hint)


## Builds an ArrayMesh; each triangle is flipped if needed so it faces its hint.
static func build(tris: Array, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var n := (c - a).cross(b - a)  # Godot: clockwise = front face
		if n.length_squared() < 1e-10:
			continue
		n = n.normalized()
		if n.dot(t[4]) < 0.0:
			var tmp := b
			b = c
			c = tmp
			n = -n
		st.set_color(t[3])
		st.set_normal(n)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## Re-shades a primitive mesh (cylinder, sphere...) with flat faces.
static func flat(primitive: PrimitiveMesh, mat: Material) -> ArrayMesh:
	var arr := primitive.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var tris := []
	for i in range(0, idx.size(), 3):
		var a := verts[idx[i]]
		var b := verts[idx[i + 1]]
		var c := verts[idx[i + 2]]
		tri(tris, a, b, c, Color.WHITE, (a + b + c) / 3.0)
	return build(tris, mat)


static func box(tris: Array, center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var f := n * h[axis]
			quad(tris, center + basis * (f - u - v), center + basis * (f + u - v),
				center + basis * (f + u + v), center + basis * (f - u + v), col, basis * n)


## Lumpy low-poly sphere (bushes, rocks, hills).
static func blob(tris: Array, center: Vector3, radius: float, scale: Vector3, jitter: float,
		col_a: Color, col_b: Color, rng: RandomNumberGenerator, segments := 7, rings := 4) -> void:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segments
	sm.rings = rings
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var offsets := {}
	var moved := PackedVector3Array()
	moved.resize(verts.size())
	for i in verts.size():
		var key := verts[i].snapped(Vector3.ONE * 0.001)  # seam vertices must move together
		if not offsets.has(key):
			offsets[key] = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)) * jitter * radius
		var p: Vector3 = verts[i] + offsets[key]
		moved[i] = center + p * scale
	for i in range(0, idx.size(), 3):
		var a := moved[idx[i]]
		var b := moved[idx[i + 1]]
		var c := moved[idx[i + 2]]
		tri(tris, a, b, c, col_a.lerp(col_b, rng.randf()), (a + b + c) / 3.0 - center)


## Cone with alternating face colours (parasols, thatched roofs).
static func cone(tris: Array, apex: Vector3, base_center: Vector3, radius: float, sides: int,
		col_a: Color, col_b: Color, rotation := 0.0) -> void:
	for i in sides:
		var a0 := rotation + TAU * i / sides
		var a1 := rotation + TAU * (i + 1) / sides
		var p0 := base_center + Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := base_center + Vector3(cos(a1), 0, sin(a1)) * radius
		var mid := (p0 + p1) * 0.5
		tri(tris, apex, p0, p1, col_a if i % 2 == 0 else col_b, (mid - base_center) + (apex - base_center) * 0.3)


## Palm tree: curved ringed trunk into `trunk`, drooping folded fronds into `crown`.
## Returns the crown position.
static func palm(trunk: Array, crown: Array, height: float, lean: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var segs := 8
	var sides := 6
	var centers: Array[Vector3] = []
	var rings: Array = []
	for s in segs + 1:
		var t := float(s) / segs
		var c := lean * t * t + Vector3.UP * height * t
		var r := lerpf(0.23, 0.15, t) + 0.12 * maxf(0.0, 1.0 - t * 6.0)
		var ring: Array[Vector3] = []
		for k in sides:
			var a := s * 0.35 + TAU * k / sides
			ring.append(c + Vector3(cos(a), 0, sin(a)) * r)
		centers.append(c)
		rings.append(ring)
	for s in segs:
		var col := Color(0.62, 0.47, 0.32) if s % 2 == 0 else Color(0.5, 0.37, 0.25)
		for k in sides:
			var a0: Vector3 = rings[s][k]
			var a1: Vector3 = rings[s][(k + 1) % sides]
			var b0: Vector3 = rings[s + 1][k]
			var b1: Vector3 = rings[s + 1][(k + 1) % sides]
			quad(trunk, a0, a1, b1, b0, col, (a0 + a1 + b0 + b1) * 0.25 - (centers[s] + centers[s + 1]) * 0.5)
	var top := centers[segs]
	var count := rng.randi_range(8, 10)
	for i in count:
		_frond(crown, top, TAU * i / count + rng.randf_range(-0.2, 0.2), rng.randf_range(2.4, 3.1), rng.randf_range(1.3, 1.8), 0.5, rng)
	for i in 3:
		_frond(crown, top, rng.randf() * TAU, 1.5, 0.3, 0.9, rng)
	return top


static func _frond(tris: Array, top: Vector3, angle: float, length: float, droop: float, lift: float, rng: RandomNumberGenerator) -> void:
	var d := Vector3(cos(angle), 0, sin(angle))
	var side := d.cross(Vector3.UP).normalized()
	var base_col := Color(0.13, 0.4, 0.19).lerp(Color(0.2, 0.5, 0.2), rng.randf())
	var tip_col := Color(0.38, 0.72, 0.28).lerp(Color(0.55, 0.78, 0.28), rng.randf())
	var steps := 6
	var pc := top
	var pl := top
	var pr := top
	for s in range(1, steps + 1):
		var u := float(s) / steps
		var c := top + d * length * u + Vector3.UP * (lift * u - droop * u * u)
		var w := 0.55 * sin(PI * clampf(u * 1.08, 0.0, 1.0)) * length / 3.0
		var fold := Vector3.DOWN * w * 0.35
		var l := c + side * w + fold
		var r := c - side * w + fold
		var col := base_col.lerp(tip_col, u)
		quad(tris, pc, c, l, pl, col, Vector3.UP)
		quad(tris, pc, pr, r, c, col.darkened(0.1), Vector3.UP)
		pc = c
		pl = l
		pr = r


## Simple boat hull, bow towards -z. Two-tone sides, flat deck.
static func hull(tris: Array, length: float, width: float, height: float, col_hull: Color, col_stripe: Color, col_deck: Color) -> void:
	var zs := [length * 0.5, 0.0, -length * 0.3, -length * 0.5 - 0.3]
	var deck_w := [width * 0.45, width * 0.5, width * 0.38, 0.0]
	var bot_w := [width * 0.32, width * 0.3, width * 0.15, 0.0]
	var bot_y := [0.0, 0.0, height * 0.1, height * 0.45]
	var bot_z := [length * 0.48, 0.0, -length * 0.3, -length * 0.5 + 0.15]
	for sgn in [1.0, -1.0]:
		for i in 3:
			var d0 := Vector3(deck_w[i] * sgn, height, zs[i])
			var d1 := Vector3(deck_w[i + 1] * sgn, height, zs[i + 1])
			var b0 := Vector3(bot_w[i] * sgn, bot_y[i], bot_z[i])
			var b1 := Vector3(bot_w[i + 1] * sgn, bot_y[i + 1], bot_z[i + 1])
			var m0 := b0.lerp(d0, 0.7)
			var m1 := b1.lerp(d1, 0.7)
			var out := Vector3(sgn, 0, 0)
			quad(tris, b0, b1, m1, m0, col_hull, out)
			quad(tris, m0, m1, d1, d0, col_stripe, out)
	for i in 3:
		var l0 := Vector3(-deck_w[i], height, zs[i])
		var r0 := Vector3(deck_w[i], height, zs[i])
		var l1 := Vector3(-deck_w[i + 1], height, zs[i + 1])
		var r1 := Vector3(deck_w[i + 1], height, zs[i + 1])
		quad(tris, l0, r0, r1, l1, col_deck, Vector3.UP)
		var bl0 := Vector3(-bot_w[i], bot_y[i], bot_z[i])
		var br0 := Vector3(bot_w[i], bot_y[i], bot_z[i])
		var bl1 := Vector3(-bot_w[i + 1], bot_y[i + 1], bot_z[i + 1])
		var br1 := Vector3(bot_w[i + 1], bot_y[i + 1], bot_z[i + 1])
		quad(tris, bl0, br0, br1, bl1, col_hull.darkened(0.3), Vector3.DOWN)
	# transom (stern)
	quad(tris, Vector3(-deck_w[0], height, zs[0]), Vector3(deck_w[0], height, zs[0]),
		Vector3(bot_w[0], 0, bot_z[0]), Vector3(-bot_w[0], 0, bot_z[0]), col_hull, Vector3.BACK)


## Box with chamfered edges and corners: catches light on every edge, so
## furniture and machines read as built objects instead of bricks.
static func bevel_box(tris: Array, center: Vector3, size: Vector3, bevel: float, col: Color, basis := Basis.IDENTITY, edge_col := Color(0, 0, 0, 0)) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.95)
	var ec := edge_col if edge_col.a > 0.0 else col.lightened(0.07)
	# p(s, axis): the point of corner s that lies on the face of `axis`
	var p := func(s: Vector3, axis: int) -> Vector3:
		var v := Vector3(s.x * (h.x - b), s.y * (h.y - b), s.z * (h.z - b))
		v[axis] = s[axis] * h[axis]
		return center + basis * v
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var c := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var s := Vector3.ZERO
				s[axis] = sgn
				s[u] = k[0]
				s[w] = k[1]
				c.append(p.call(s, axis))
			quad(tris, c[0], c[1], c[2], c[3], col, basis * n)
	# edges: between faces a and b (axis pair), for the 4 sign combos
	for pair in [[0, 1], [1, 2], [0, 2]]:
		var a: int = pair[0]
		var bb: int = pair[1]
		var other := 3 - a - bb
		for sa in [-1.0, 1.0]:
			for sb in [-1.0, 1.0]:
				var s0 := Vector3.ZERO
				s0[a] = sa
				s0[bb] = sb
				s0[other] = -1.0
				var s1 := s0
				s1[other] = 1.0
				var n := Vector3.ZERO
				n[a] = sa
				n[bb] = sb
				quad(tris, p.call(s0, a), p.call(s1, a), p.call(s1, bb), p.call(s0, bb), ec, basis * n)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				tri(tris, p.call(s, 0), p.call(s, 1), p.call(s, 2), ec, basis * s)


## Surface of revolution around +Y. `profile` = [Vector2(radius, y), ...] from
## the inside/bottom outwards; `cols` = one colour per profile segment.
## Smooth around the axis, crisp between profile segments (turned wood, metal).
static func lathe(profile: PackedVector2Array, cols: Array, segments: int, mat: Material,
		a0 := 0.0, a1 := TAU, outward := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var p0 := profile[i]
		var p1 := profile[i + 1]
		var d := p1 - p0
		if d.length() < 1e-6:
			continue
		var n2 := Vector2(d.y, -d.x).normalized() * (1.0 if outward else -1.0)  # (radial, y)
		var col: Color = cols[mini(i, cols.size() - 1)]
		for k in segments:
			var t0 := lerpf(a0, a1, float(k) / segments)
			var t1 := lerpf(a0, a1, float(k + 1) / segments)
			var dir0 := Vector3(cos(t0), 0, sin(t0))
			var dir1 := Vector3(cos(t1), 0, sin(t1))
			var v00 := dir0 * p0.x + Vector3.UP * p0.y
			var v01 := dir1 * p0.x + Vector3.UP * p0.y
			var v10 := dir0 * p1.x + Vector3.UP * p1.y
			var v11 := dir1 * p1.x + Vector3.UP * p1.y
			var nn0 := (dir0 * n2.x + Vector3.UP * n2.y).normalized()
			var nn1 := (dir1 * n2.x + Vector3.UP * n2.y).normalized()
			for tr in [[v00, v01, v11, nn0, nn1, nn1], [v00, v11, v10, nn0, nn1, nn0]]:
				var a: Vector3 = tr[0]
				var b: Vector3 = tr[1]
				var c: Vector3 = tr[2]
				var na: Vector3 = tr[3]
				var nb: Vector3 = tr[4]
				var nc: Vector3 = tr[5]
				if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:  # Godot: clockwise = front
					var tv := b
					b = c
					c = tv
					var tn := nb
					nb = nc
					nc = tn
				for v in [[a, na], [b, nb], [c, nc]]:
					st.set_color(col)
					st.set_normal(v[1])
					st.add_vertex(v[0])
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## Rounded rectangle slab in XZ (cards, screens, felt). Top at y = h/2.
static func rounded_slab(tris: Array, center: Vector3, w: float, d: float, h: float, r: float, col: Color, side_col := Color(0, 0, 0, 0), steps := 3, basis := Basis.IDENTITY) -> void:
	var outline: Array[Vector2] = []
	for c in [[1, 1], [-1, 1], [-1, -1], [1, -1]]:
		var cc := Vector2(c[0] * (w / 2 - r), c[1] * (d / 2 - r))
		var start := atan2(c[1], c[0]) - PI / 4
		for k in steps + 1:
			var a := start + (PI / 2) * k / steps
			outline.append(cc + Vector2(cos(a), sin(a)) * r)
	var sc := side_col if side_col.a > 0.0 else col.darkened(0.15)
	var n := outline.size()
	for sy in [-1.0, 1.0]:
		var y: float = sy * h / 2
		for i in range(1, n - 1):
			tri(tris, center + basis * Vector3(outline[0].x, y, outline[0].y), center + basis * Vector3(outline[i].x, y, outline[i].y),
				center + basis * Vector3(outline[i + 1].x, y, outline[i + 1].y), col if sy > 0 else sc, basis * Vector3(0, sy, 0))
	for i in n:
		var a := outline[i]
		var b2 := outline[(i + 1) % n]
		var mid := (a + b2) / 2
		quad(tris, center + basis * Vector3(a.x, -h / 2, a.y), center + basis * Vector3(b2.x, -h / 2, b2.y),
			center + basis * Vector3(b2.x, h / 2, b2.y), center + basis * Vector3(a.x, h / 2, a.y), sc, basis * Vector3(mid.x, 0, mid.y))
