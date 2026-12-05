class_name Backyard
extends RefCounted
## What stands behind a frontier building: the kit only has fronts and street
## clutter, so these are built from boxes. Outhouse, a cord of firewood and its
## chopping block, washing on the line, hay, a vegetable patch with its
## scarecrow, a hand pump. Each piece's mesh is built once and shared, so the
## SceneryInstancer draws every copy with one MultiMesh.

const PLANK := Color(0.5, 0.36, 0.23)
const PLANK_DARK := Color(0.34, 0.24, 0.16)
const BARK := Color(0.4, 0.27, 0.16)
const END := Color(0.8, 0.64, 0.43)  # the cut face of a log
const IRON := Color(0.16, 0.16, 0.17)
const STRAW := Color(0.86, 0.72, 0.38)
const SOIL := Color(0.3, 0.2, 0.13)
const LEAF := Color(0.34, 0.55, 0.22)

## Collision per piece: [centre, size] boxes in the piece's frame.
const SHAPES := {
	"outhouse": [[Vector3(0, 1.05, 0), Vector3(1.3, 2.1, 1.3)]],
	"woodpile": [[Vector3(0, 0.45, 0), Vector3(2.7, 0.9, 0.6)]],
	"chopping_block": [[Vector3(0, 0.23, 0), Vector3(0.5, 0.46, 0.5)]],
	"washline": [[Vector3(-1.6, 0.95, 0), Vector3(0.12, 1.9, 0.12)], [Vector3(1.6, 0.95, 0), Vector3(0.12, 1.9, 0.12)]],
	"washline_b": [[Vector3(-1.6, 0.95, 0), Vector3(0.12, 1.9, 0.12)], [Vector3(1.6, 0.95, 0), Vector3(0.12, 1.9, 0.12)]],
	"haystack": [[Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 1.0)], [Vector3(0, 1.1, 0), Vector3(1.0, 0.45, 0.5)]],
	"garden": [[Vector3(0, 0.3, -1.1), Vector3(3.2, 0.6, 0.06)], [Vector3(-1.6, 0.3, 0), Vector3(0.06, 0.6, 2.2)],
		[Vector3(1.6, 0.3, 0), Vector3(0.06, 0.6, 2.2)], [Vector3(-1.05, 0.3, 1.1), Vector3(1.1, 0.6, 0.06)],
		[Vector3(1.05, 0.3, 1.1), Vector3(1.1, 0.6, 0.06)]],
	"pump": [[Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 1.2)]],
	"coop": [[Vector3(0, 0.6, 0), Vector3(1.3, 1.2, 1.0)]],
}

static var _meshes := {}


## A piece as a static body under `parent`, at `pos` turned `rot` about y.
static func piece(kind: String, parent: Node3D, pos: Vector3, rot := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = kind.to_pascal_case()
	body.position = pos
	body.rotation.y = rot
	parent.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(kind)
	body.add_child(mi)
	for b: Array in SHAPES[kind]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[1]
		cs.shape = box
		cs.position = b[0]
		body.add_child(cs)
	return body


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		var p := NpcModel.Parts.new()
		match kind:
			"outhouse": _outhouse(p)
			"woodpile": _woodpile(p)
			"chopping_block": _chopping_block(p)
			"washline": _washline(p, [Color(0.95, 0.93, 0.86), Color(0.72, 0.16, 0.13), Color(0.4, 0.5, 0.7)])
			"washline_b": _washline(p, [Color(0.9, 0.9, 0.84), Color(0.93, 0.91, 0.85), Color(0.55, 0.42, 0.3)])
			"haystack": _haystack(p)
			"garden": _garden(p)
			"pump": _pump(p)
			"coop": _coop(p)
		_meshes[kind] = p.commit()
	return _meshes[kind]


## A plank privy: shed roof falling to the back, the moon cut in the door
## (+z is the door side).
static func _outhouse(p: NpcModel.Parts) -> void:
	var wood := NpcModel.mat(Color(0.58, 0.42, 0.27), 0.95)
	var dark := NpcModel.mat(PLANK_DARK, 0.95)
	var door := NpcModel.mat(Color(0.66, 0.55, 0.4), 0.95)  # weathered
	var seam := NpcModel.mat(Color(0.3, 0.2, 0.13), 1.0)
	for k in [-0.3, 0.0, 0.3]:  # the gaps between the boards
		p.box(seam, Vector3(k, 0.98, -0.635), Vector3(0.025, 1.8, 0.012))
		for s in [-1.0, 1.0]:
			p.box(seam, Vector3(s * 0.635, 1.0, k), Vector3(0.012, 1.85, 0.025))
	var black := NpcModel.mat(Color(0.05, 0.04, 0.04), 1.0)
	p.box(dark, Vector3(0, 0.05, 0), Vector3(1.32, 0.1, 1.32))
	p.box(wood, Vector3(0, 1.0, -0.6), Vector3(1.2, 1.9, 0.06))
	for s in [-1.0, 1.0]:
		p.box(wood, Vector3(s * 0.6, 1.02, 0), Vector3(0.06, 1.95, 1.2))
		p.box(wood, Vector3(s * 0.49, 1.07, 0.6), Vector3(0.22, 2.05, 0.06))  # beside the door
		for z in [-0.6, 0.6]:
			p.box(dark, Vector3(s * 0.6, 1.03, z), Vector3(0.1, 2.06, 0.1))
	p.box(wood, Vector3(0, 1.98, 0.6), Vector3(0.78, 0.2, 0.06))  # over the door
	p.box(door, Vector3(0, 0.95, 0.63), Vector3(0.74, 1.75, 0.05))
	for y in [0.45, 1.45]:  # the door's battens
		p.box(dark, Vector3(0, y, 0.665), Vector3(0.7, 0.08, 0.03))
	var moon := Basis(Vector3.BACK, PI / 4)
	p.box(black, Vector3(0, 1.66, 0.66), Vector3(0.13, 0.13, 0.03), moon)
	p.box(door, Vector3(0.045, 1.68, 0.675), Vector3(0.12, 0.12, 0.03), moon)  # covers half: a crescent
	p.box(dark, Vector3(0.27, 1.0, 0.68), Vector3(0.04, 0.14, 0.05))  # the latch
	p.box(dark, Vector3(0, 2.1, 0.02), Vector3(1.5, 0.07, 1.6), Basis(Vector3.RIGHT, -0.13))  # the roof


## A cord of split firewood between two pairs of stakes, cut ends out (±z).
static func _woodpile(p: NpcModel.Parts) -> void:
	var bark := NpcModel.mat(BARK, 0.95)
	var end := NpcModel.mat(END, 0.9)
	var stake := NpcModel.mat(PLANK_DARK, 0.95)
	var r := 0.105
	for row in 4:
		var n := 11 - (row % 2)
		var x0 := -(n - 1) * r
		for i in n:
			var wobble := sin(i * 12.9898 + row * 78.233) * 0.03  # not every log the same length
			_log(p, bark, end, Vector3(x0 + i * 2.0 * r, r + row * 0.19, wobble), r, 0.5 + wobble)
	for x in [-1.25, 1.25]:
		for z in [-0.2, 0.2]:
			p.box(stake, Vector3(x, 0.5, z), Vector3(0.07, 1.0, 0.07))
	p.box(stake, Vector3(0, 0.02, 0), Vector3(2.6, 0.04, 0.55))  # the rails it's stacked on


## A stump with the axe left in it and a couple of split pieces about.
static func _chopping_block(p: NpcModel.Parts) -> void:
	var bark := NpcModel.mat(BARK, 0.95)
	var end := NpcModel.mat(END, 0.9)
	p.loft(bark, [[0.0, 0.26, 0.26], [0.42, 0.23, 0.23]], 8, false, false)
	p.loft(end, [[0.42, 0.23, 0.23], [0.45, 0.22, 0.22]], 8, true, false)
	var tilt := Basis(Vector3.BACK, 0.5)
	p.box(NpcModel.mat(Color(0.6, 0.45, 0.28), 0.8), Vector3(0.22, 0.72, 0), Vector3(0.05, 0.7, 0.05), tilt)  # handle
	p.box(NpcModel.mat(IRON, 0.5, 0.6), Vector3(0.02, 0.45, 0), Vector3(0.2, 0.08, 0.05), tilt)  # the head, bitten in
	_log(p, bark, end, Vector3(-0.45, 0.06, 0.25), 0.06, 0.4)
	_log(p, bark, end, Vector3(0.4, 0.06, -0.35), 0.06, 0.36)


## Two T-posts and a pair of lines, the wash pegged out along them (x).
static func _washline(p: NpcModel.Parts, cloth: Array) -> void:
	var post := NpcModel.mat(PLANK_DARK, 0.95)
	var line := NpcModel.mat(Color(0.82, 0.78, 0.7), 1.0)
	for x in [-1.6, 1.6]:
		p.box(post, Vector3(x, 0.95, 0), Vector3(0.09, 1.9, 0.09))
		p.box(post, Vector3(x, 1.86, 0), Vector3(0.07, 0.07, 0.6))
	for z in [-0.25, 0.25]:
		p.box(line, Vector3(0, 1.84, z), Vector3(3.2, 0.015, 0.015))
	var sheet := NpcModel.mat(cloth[0], 1.0)
	var red := NpcModel.mat(cloth[1], 1.0)
	var shirt := NpcModel.mat(cloth[2], 1.0)
	p.box(sheet, Vector3(-0.85, 1.34, 0.25), Vector3(1.0, 1.0, 0.02))  # a sheet
	p.box(sheet, Vector3(0.45, 1.42, -0.25), Vector3(0.8, 0.84, 0.02))
	p.box(red, Vector3(0.55, 1.55, 0.25), Vector3(0.42, 0.56, 0.02))  # long johns: body and legs
	for s in [-1.0, 1.0]:
		p.box(red, Vector3(0.55 + s * 0.11, 1.0, 0.25), Vector3(0.17, 0.56, 0.02))
		p.box(red, Vector3(0.55 + s * 0.3, 1.6, 0.25), Vector3(0.18, 0.12, 0.02))  # arms out along the line
	p.box(shirt, Vector3(-0.8, 1.55, -0.25), Vector3(0.48, 0.56, 0.02))  # a shirt
	for s in [-1.0, 1.0]:
		p.box(shirt, Vector3(-0.8 + s * 0.33, 1.6, -0.25), Vector3(0.2, 0.36, 0.02))


## Six bales in a pyramid, bound with twine (x is the long side).
static func _haystack(p: NpcModel.Parts) -> void:
	var straw := NpcModel.mat(STRAW, 1.0)
	var twine := NpcModel.mat(STRAW.darkened(0.45), 1.0)
	var bales := [[-1.0, 0, 0.0], [0.0, 0, 0.04], [1.0, 0, -0.03], [-0.5, 1, 0.02], [0.5, 1, -0.02], [0.0, 2, 0.0]]
	for b in bales:
		var c := Vector3(b[0], 0.22 + b[1] * 0.44, b[2])
		var turn := Basis(Vector3.UP, b[2] * 2.0)
		p.box(straw, c, Vector3(0.96, 0.43, 0.5), turn)
		for x in [-0.25, 0.25]:
			p.box(twine, c + turn * Vector3(x, 0, 0), Vector3(0.03, 0.445, 0.515), turn)
	for k in 5:  # loose straw at the foot
		p.box(straw, Vector3(-1.4 + k * 0.7, 0.01, 0.5 + sin(k * 3.1) * 0.1), Vector3(0.45, 0.02, 0.3), Basis(Vector3.UP, k * 0.9))


## A vegetable patch inside a picket fence (gap in the middle of the +z side),
## with a scarecrow keeping the crows off.
static func _garden(p: NpcModel.Parts) -> void:
	var soil := NpcModel.mat(SOIL, 1.0)
	var leaf := NpcModel.mat(LEAF, 0.9)
	var picket := NpcModel.mat(Color(0.82, 0.78, 0.7), 0.95)
	p.box(soil, Vector3(0, 0.04, 0), Vector3(3.1, 0.08, 2.1))
	for row in 4:
		var z := -0.75 + row * 0.5
		p.box(NpcModel.mat(SOIL.darkened(0.2), 1.0), Vector3(0, 0.1, z), Vector3(2.8, 0.06, 0.22))
		for i in 8:
			var x := -1.2 + i * 0.34
			var h := 0.16 + 0.08 * absf(sin(i * 1.7 + row))
			p.box(leaf, Vector3(x, 0.13 + h / 2.0, z), Vector3(0.18, h, 0.18), Basis(Vector3.UP, i + row))
	# the fence: pickets every 0.25 m on rails
	var sides := [[Vector3(0, 0, -1.1), Vector3.RIGHT, 3.2], [Vector3(-1.6, 0, 0), Vector3.BACK, 2.2],
		[Vector3(1.6, 0, 0), Vector3.BACK, 2.2], [Vector3(-1.05, 0, 1.1), Vector3.RIGHT, 1.1], [Vector3(1.05, 0, 1.1), Vector3.RIGHT, 1.1]]
	for s in sides:
		var c: Vector3 = s[0]
		var along: Vector3 = s[1]
		var length: float = s[2]
		var n := int(length / 0.25)
		for i in n + 1:
			p.box(picket, c + along * (-length / 2.0 + i * length / n) + Vector3(0, 0.3, 0), Vector3(0.07, 0.6, 0.07))
		for y in [0.18, 0.45]:
			var size := Vector3(length, 0.05, 0.03) if along == Vector3.RIGHT else Vector3(0.03, 0.05, length)
			p.box(picket, c + Vector3(0, y, 0), size)
	# the scarecrow, at the back of the patch
	var pole := NpcModel.mat(PLANK_DARK, 0.95)
	var coat := NpcModel.mat(Color(0.45, 0.35, 0.5), 1.0)
	var sack := NpcModel.mat(Color(0.78, 0.66, 0.46), 1.0)
	var at := Vector3(0.6, 0, -0.6)
	p.box(pole, at + Vector3(0, 0.9, 0), Vector3(0.07, 1.8, 0.07))
	p.box(pole, at + Vector3(0, 1.4, 0), Vector3(1.2, 0.06, 0.06))
	p.box(coat, at + Vector3(0, 1.2, 0), Vector3(0.45, 0.55, 0.2))
	for s in [-1.0, 1.0]:
		p.box(coat, at + Vector3(s * 0.42, 1.38, 0), Vector3(0.4, 0.14, 0.16))
		p.box(straw_mat(), at + Vector3(s * 0.65, 1.36, 0), Vector3(0.08, 0.1, 0.1))  # straw out of the cuffs
	p.box(sack, at + Vector3(0, 1.72, 0), Vector3(0.26, 0.28, 0.24))
	p.box(pole, at + Vector3(0, 1.88, 0), Vector3(0.44, 0.03, 0.44))  # hat brim
	p.box(pole, at + Vector3(0, 1.96, 0), Vector3(0.24, 0.14, 0.24))


static func straw_mat() -> Material:
	return NpcModel.mat(STRAW, 1.0)


## A cast-iron hand pump on a plank platform, a bucket under the spout.
static func _pump(p: NpcModel.Parts) -> void:
	var iron := NpcModel.mat(IRON, 0.5, 0.6)
	var plank := NpcModel.mat(PLANK, 0.95)
	p.box(plank, Vector3(0, 0.06, 0), Vector3(1.2, 0.12, 1.2))
	for x in [-0.4, 0.0, 0.4]:  # plank seams
		p.box(NpcModel.mat(PLANK_DARK, 0.95), Vector3(x + 0.2, 0.121, 0), Vector3(0.02, 0.005, 1.2))
	p.loft(iron, [[0.12, 0.09, 0.09], [0.9, 0.07, 0.07], [0.98, 0.09, 0.09], [1.02, 0.05, 0.05]], 8)
	p.box(iron, Vector3(0, 0.78, 0.16), Vector3(0.06, 0.06, 0.26))  # spout
	p.box(iron, Vector3(0, 0.71, 0.27), Vector3(0.06, 0.08, 0.05))
	p.box(iron, Vector3(0, 1.06, -0.2), Vector3(0.04, 0.04, 0.5), Basis(Vector3.RIGHT, -0.45))  # the handle, up
	var pail := NpcModel.mat(Color(0.45, 0.32, 0.2), 0.9)
	p.loft(pail, [[0.12, 0.12, 0.12, 0.34], [0.38, 0.15, 0.15, 0.34]], 8, false, true)


## A hen house on short legs, a ramp down from its hatch (+z), a nesting
## box on the side and a shingle roof.
static func _coop(p: NpcModel.Parts) -> void:
	var wood := NpcModel.mat(Color(0.6, 0.44, 0.28), 0.95)
	var dark := NpcModel.mat(PLANK_DARK, 0.95)
	var roof := NpcModel.mat(Color(0.45, 0.3, 0.2), 0.95)
	for x in [-0.5, 0.5]:
		for z in [-0.35, 0.35]:
			p.box(dark, Vector3(x, 0.18, z), Vector3(0.07, 0.36, 0.07))
	p.box(wood, Vector3(0, 0.62, 0), Vector3(1.1, 0.55, 0.8))
	for x in [-0.25, 0.0, 0.25]:
		p.box(dark, Vector3(x + 0.12, 0.62, 0.405), Vector3(0.02, 0.5, 0.01))
	p.box(NpcModel.mat(Color(0.08, 0.06, 0.05), 1.0), Vector3(-0.25, 0.56, 0.405), Vector3(0.22, 0.26, 0.012))  # the hatch
	p.box(dark, Vector3(-0.25, 0.22, 0.75), Vector3(0.24, 0.03, 0.75), Basis(Vector3.RIGHT, 0.62))  # the ramp
	for k in 4:
		p.box(dark, Vector3(-0.25, 0.12 + k * 0.08, 0.98 - k * 0.12), Vector3(0.24, 0.02, 0.02))  # its cleats
	p.box(wood, Vector3(0.7, 0.55, 0), Vector3(0.3, 0.35, 0.6))  # nesting box
	p.box(roof, Vector3(0.7, 0.76, 0), Vector3(0.36, 0.04, 0.66), Basis(Vector3.BACK, -0.35))
	for s in [-1.0, 1.0]:  # pitched roof
		p.box(roof, Vector3(0, 1.0, s * 0.24), Vector3(1.25, 0.04, 0.56), Basis(Vector3.RIGHT, s * 0.55))
	p.box(dark, Vector3(0, 1.15, 0), Vector3(1.27, 0.05, 0.05))


## A log lying along z: a hexagonal prism, flat side down so they stack.
static func _log(p: NpcModel.Parts, bark: Material, end: Material, c: Vector3, r: float, length: float) -> void:
	var a := []
	var b := []
	for i in 6:
		var ang := TAU * i / 6.0
		var off := Vector3(cos(ang) * r, sin(ang) * r, 0)
		a.append(c + off + Vector3(0, 0, -length / 2.0))
		b.append(c + off + Vector3(0, 0, length / 2.0))
	for i in 6:
		var j := (i + 1) % 6
		var out: Vector3 = (a[i] + a[j]) / 2.0 - Vector3(c.x, c.y, (a[i] as Vector3).z)
		p.quad(bark, a[i], a[j], b[j], b[i], out)
		p.tri(end, c + Vector3(0, 0, -length / 2.0), a[i], a[j], Vector3.FORWARD)
		p.tri(end, c + Vector3(0, 0, length / 2.0), b[i], b[j], Vector3.BACK)
