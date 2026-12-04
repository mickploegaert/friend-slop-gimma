class_name PlayingCard
extends Node3D
## A 3D playing card built in code: rounded corners, real pip layouts (suit
## shapes are geometry, not text), corner indices, framed court cards and a
## patterned back. Face = +Y, back = -Y, local -Z is the top of the face.
## Meshes are cached per card id; only the two corner indices are labels.

const Kit := preload("res://systems/render/mesh_kit.gd")
const BJ := preload("res://systems/casino/blackjack_game.gd")
const W := 0.08
const L := 0.112
const T := 0.0016
const SIZE := Vector3(W, T, L)
const RED := Color(0.78, 0.07, 0.12)
const BLACK := Color(0.08, 0.08, 0.1)
const PAPER := Color(0.98, 0.97, 0.94)
## Pip positions (x across, z down the card, both -1..1) per rank 2..10.
const PIPS := {
	2: [[0, -0.62], [0, 0.62]],
	3: [[0, -0.62], [0, 0], [0, 0.62]],
	4: [[-0.42, -0.62], [0.42, -0.62], [-0.42, 0.62], [0.42, 0.62]],
	5: [[-0.42, -0.62], [0.42, -0.62], [0, 0], [-0.42, 0.62], [0.42, 0.62]],
	6: [[-0.42, -0.62], [0.42, -0.62], [-0.42, 0], [0.42, 0], [-0.42, 0.62], [0.42, 0.62]],
	7: [[-0.42, -0.62], [0.42, -0.62], [0, -0.31], [-0.42, 0], [0.42, 0], [-0.42, 0.62], [0.42, 0.62]],
	8: [[-0.42, -0.62], [0.42, -0.62], [0, -0.31], [-0.42, 0], [0.42, 0], [0, 0.31], [-0.42, 0.62], [0.42, 0.62]],
	9: [[-0.42, -0.62], [0.42, -0.62], [-0.42, -0.2], [0.42, -0.2], [0, 0], [-0.42, 0.2], [0.42, 0.2], [-0.42, 0.62], [0.42, 0.62]],
	10: [[-0.42, -0.62], [0.42, -0.62], [0, -0.42], [-0.42, -0.2], [0.42, -0.2], [-0.42, 0.2], [0.42, 0.2], [0, 0.42], [-0.42, 0.62], [0.42, 0.62]],
}

static var _faces := {}
static var _back: Mesh
static var _face_mat: StandardMaterial3D
static var _back_mat: StandardMaterial3D

var card := 0


static func make(card_id: int) -> PlayingCard:
	var c := PlayingCard.new()
	c.card = card_id
	c.name = "Card"
	var face := MeshInstance3D.new()
	face.mesh = _face_mesh(card_id)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(face)
	var back := MeshInstance3D.new()
	back.mesh = _back_mesh()
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(back)
	var rank: String = BJ.RANKS[card_id % 13]
	var col := RED if BJ.is_red(card_id) else BLACK
	var top := T / 2 + 0.0003
	for k in [-1.0, 1.0]:  # corner index, the second one upside down
		var l := _text(c, rank, Vector3(-k * (W / 2 - 0.0095), top, -k * (L / 2 - 0.012)), 62 if rank != "10" else 52, col)
		if k < 0:
			l.rotate_y(PI)
	if rank in ["J", "Q", "K"]:
		_text(c, rank, Vector3(0, top, -0.004), 210, Color(0.98, 0.86, 0.4))
	return c


static func _text(parent: Node3D, text: String, pos: Vector3, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0001
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.x = -PI / 2
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	parent.add_child(l)
	return l


static func _face_mesh(card_id: int) -> Mesh:
	if _faces.has(card_id):
		return _faces[card_id]
	if _face_mat == null:
		_face_mat = StandardMaterial3D.new()
		_face_mat.vertex_color_use_as_albedo = true
		_face_mat.roughness = 0.35
	var t := []
	Kit.rounded_slab(t, Vector3.ZERO, W, L, T, 0.006, PAPER, Color(0.9, 0.89, 0.85), 3)
	var rank := card_id % 13 + 1  # 1 = ace .. 13 = king
	var suit := card_id / 13
	var col := RED if BJ.is_red(card_id) else BLACK
	var y := T / 2 + 0.0002
	for k in [-1.0, 1.0]:  # small suit under each corner index
		suit_shape(t, Vector3(-k * (W / 2 - 0.0095), y, -k * (L / 2 - 0.027)), 0.0075, suit, col, k > 0)
	if rank == 1:
		suit_shape(t, Vector3(0, y, 0), 0.03, suit, col, false)
	elif rank <= 10:
		for p in PIPS[rank]:
			suit_shape(t, Vector3(p[0] * W * 0.29, y, p[1] * L * 0.32), 0.0115, suit, col, p[1] > 0.05)
	else:  # court card: gold frame, coloured panel, suit in two corners
		var panel := Color(0.16, 0.3, 0.62) if rank == 11 else (Color(0.62, 0.12, 0.2) if rank == 12 else Color(0.12, 0.38, 0.26))
		Kit.rounded_slab(t, Vector3(0, y - 0.0001, 0), W * 0.66, L * 0.66, 0.0002, 0.004, Color(0.86, 0.68, 0.28), Color(0.86, 0.68, 0.28), 2)
		Kit.rounded_slab(t, Vector3(0, y + 0.0001, 0), W * 0.6, L * 0.6, 0.0002, 0.003, panel, panel, 2)
		suit_shape(t, Vector3(-W * 0.2, y + 0.0003, -L * 0.22), 0.009, suit, Color(0.98, 0.9, 0.6), false)
		suit_shape(t, Vector3(W * 0.2, y + 0.0003, L * 0.22), 0.009, suit, Color(0.98, 0.9, 0.6), true)
	var m := Kit.build(t, _face_mat)
	_faces[card_id] = m
	return m


## Flat suit symbol on the plane y = c.y (seen from +Y). s = half height.
static func suit_shape(t: Array, c: Vector3, s: float, suit: int, col: Color, flip: bool) -> void:
	var f := -1.0 if flip else 1.0
	var p := func(x: float, z: float) -> Vector3: return c + Vector3(x * s * f, 0, z * s * f)
	match suit:
		2:  # diamond
			Kit.quad(t, p.call(0, -1), p.call(0.72, 0), p.call(0, 1), p.call(-0.72, 0), col, Vector3.UP)
		1, 0:  # heart (point down) / spade (point up + stem)
			var dir := 1.0 if suit == 1 else -1.0
			for sx in [-1.0, 1.0]:
				_disc(t, p.call(sx * 0.48, -0.3 * dir), 0.52 * s, col)
			Kit.tri(t, p.call(-0.98, -0.18 * dir), p.call(0.98, -0.18 * dir), p.call(0, 1.0 * dir), col, Vector3.UP)
			if suit == 0:
				Kit.tri(t, p.call(0, 0.2), p.call(-0.35, 1.0), p.call(0.35, 1.0), col, Vector3.UP)
		3:  # club: three leaves + stem
			_disc(t, p.call(0, -0.45), 0.46 * s, col)
			_disc(t, p.call(-0.5, 0.15), 0.46 * s, col)
			_disc(t, p.call(0.5, 0.15), 0.46 * s, col)
			Kit.tri(t, p.call(0, -0.1), p.call(-0.35, 1.0), p.call(0.35, 1.0), col, Vector3.UP)


static func _disc(t: Array, c: Vector3, r: float, col: Color) -> void:
	var n := 10
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		Kit.tri(t, c, c + Vector3(cos(a0), 0, sin(a0)) * r, c + Vector3(cos(a1), 0, sin(a1)) * r, col, Vector3.UP)


## Red back with a white border and a diamond lattice (a small generated texture).
static func _back_mesh() -> Mesh:
	if _back:
		return _back
	var img := Image.create(96, 134, true, Image.FORMAT_RGBA8)
	var red := Color(0.66, 0.07, 0.13)
	var dark := Color(0.5, 0.04, 0.09)
	for yy in img.get_height():
		for xx in img.get_width():
			var c := Color(0.98, 0.97, 0.94)
			var bx := mini(xx, img.get_width() - 1 - xx)
			var by := mini(yy, img.get_height() - 1 - yy)
			if bx >= 7 and by >= 7:
				c = red if (int((xx + yy) / 6.0) + int((xx - yy + 200) / 6.0)) % 2 == 0 else dark
				if bx < 9 or by < 9:
					c = Color(0.95, 0.8, 0.45)
			img.set_pixel(xx, yy, c)
	img.generate_mipmaps()
	_back_mat = StandardMaterial3D.new()
	_back_mat.albedo_texture = ImageTexture.create_from_image(img)
	_back_mat.roughness = 0.4
	_back_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := W / 2 - 0.001
	var hz := L / 2 - 0.001
	var y := -T / 2 - 0.0002
	var q := [[Vector3(-hx, y, -hz), Vector2(0, 0)], [Vector3(hx, y, -hz), Vector2(1, 0)], [Vector3(hx, y, hz), Vector2(1, 1)], [Vector3(-hx, y, hz), Vector2(0, 1)]]
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = q[tri[0]][0]
		var order: Array = tri
		if (q[tri[2]][0] - a).cross(q[tri[1]][0] - a).dot(Vector3.DOWN) < 0.0:  # clockwise = front, facing -Y
			order = [tri[0], tri[2], tri[1]]
		for i in order:
			st.set_normal(Vector3.DOWN)
			st.set_uv(q[i][1])
			st.add_vertex(q[i][0])
	var out := st.commit()
	out.surface_set_material(0, _back_mat)
	_back = out
	return out


static func clear_cache() -> void:
	_faces.clear()
	_back = null
	_face_mat = null
	_back_mat = null
