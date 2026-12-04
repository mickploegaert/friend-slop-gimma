class_name RouletteSeat
extends CasinoSeat
## Roulette on the table itself. Click the felt to place chips: on a number,
## on a line between two numbers (split), on the outer edge of a row (street),
## on a crossing (corner) or on the outside boxes; right click takes them back.
## Space spins. RouletteGame decides the number and moves the money first; the
## ball then follows one continuous path (track, apron, diamonds, pockets) whose
## launch angle is solved so it comes to rest in exactly that pocket.
## Table-local: wheel at -X, layout at +X, player on +Z, croupier on -Z.

const RG := preload("res://systems/casino/roulette_game.gd")
const Kit := preload("res://systems/render/mesh_kit.gd")
const FELT_Y := 0.92
const WHEEL := Vector3(-0.98, FELT_Y, 0.0)
const TRACK_R := 0.405  ## ball track radius (against the bowl wall)
const TRACK_Y := 0.112
const APRON_R := 0.345  ## inner edge of the sloping apron
const RING_Y := 0.058  ## rotor: number ring height
const POCKET_R := 0.252
const POCKET_Y := 0.045
const BALL_R := 0.0105
const CELL := Vector2(0.085, 0.105)
const X0 := -0.15  ## centre x of the first number column (1, 2, 3)
const Z0 := -0.2  ## centre z of the far row (3, 6, 9 ...)
const DOZ_H := 0.085
const OUT_H := 0.09
const EDGE := 0.22  ## part of a cell that counts as "on the line"
const OUTSIDE := ["low", "even", "red", "black", "odd", "high"]
const OUTSIDE_TEXT := ["1-18", "EVEN", "", "", "ODD", "19-36"]
const CHIPS := [1, 5, 25, 100]
const SPIN_TIME := 9.0
const T_DROP := 5.4  ## ball leaves the track
const T_LAND := 6.5  ## ball reaches the pockets
const FELT := Color(0.05, 0.36, 0.2)
const NUM_RED := Color(0.72, 0.06, 0.1)
const NUM_BLACK := Color(0.07, 0.07, 0.08)
const NUM_GREEN := Color(0.05, 0.5, 0.28)
const LINE := Color(0.93, 0.9, 0.8)

var game := RouletteGame.new()
var chip := 5
var spinning := false
var last_bets := {}
var rotor: Node3D
var ball: MeshInstance3D
var wheel_speed := 0.35  ## rad/s; the rotor never fully stops
var croupier: Node
var _stacks := {}  # key -> chip stack node
var _hovers: Array[MeshInstance3D] = []
var _marker: Node3D
var _tote: Array[Label3D] = []
var _lock_pocket := -1  ## pocket index the ball rides in after a spin
var _roll: AudioStreamPlayer3D
var _hover_key := ""


func _init() -> void:
	game_name = "Roulette"
	view_position = Vector3(0.05, 1.72, 1.08)
	view_target = Vector3(-0.12, 0.84, -0.12)
	view_fov = 56.0


# ---------------------------------------------------------------- geometry helpers (tests use these too)

static func pocket_index(n: int) -> int:
	return RG.WHEEL.find(n)


static func pocket_angle(i: int) -> float:
	return i * TAU / 37.0


static func number_cell(n: int) -> Vector3:
	if n == 0:
		return Vector3(X0 - CELL.x, FELT_Y, Z0 + CELL.y)
	var col := (n - 1) / 3
	var row := 2 - (n - 1) % 3
	return Vector3(X0 + col * CELL.x, FELT_Y, Z0 + row * CELL.y)


static func _bottom() -> float:  # z of the near edge of the number grid
	return Z0 + 2.5 * CELL.y


## Centre and size of a printed box (numbers and outside bets).
static func box_rect(key: String) -> Rect2:
	var c := Vector3.ZERO
	var s := CELL
	if key.begins_with("n:"):
		c = number_cell(key.substr(2).to_int())
		if key == "n:0":
			s = Vector2(CELL.x, CELL.y * 3)
	elif key.begins_with("c"):
		var k := key.substr(1).to_int()  # c1 = near row (1, 4, 7 ..)
		c = Vector3(X0 + 12 * CELL.x, FELT_Y, Z0 + (3 - k) * CELL.y)
	elif key.begins_with("d"):
		var k := key.substr(1).to_int() - 1
		c = Vector3(X0 + (k * 4 + 1.5) * CELL.x, FELT_Y, _bottom() + DOZ_H / 2)
		s = Vector2(CELL.x * 4, DOZ_H)
	else:
		var k := OUTSIDE.find(key)
		c = Vector3(X0 + (k * 2 + 0.5) * CELL.x, FELT_Y, _bottom() + DOZ_H + OUT_H / 2)
		s = Vector2(CELL.x * 2, OUT_H)
	return Rect2(Vector2(c.x, c.z) - s / 2, s)


## Where the chips of a bet sit (on the box, or on the line for inside bets).
static func bet_position(key: String) -> Vector3:
	var p := RG.numbers(key)
	match key.get_slice(":", 0):
		"sp", "co":
			if p[0] == 0:
				return Vector3(X0 - CELL.x / 2, FELT_Y, number_cell(p[1]).z)
			var sum := Vector3.ZERO
			for n in p:
				sum += number_cell(n)
			return sum / p.size()
		"st":
			return Vector3(number_cell(p[0]).x, FELT_Y, _bottom())
	var r := box_rect(key)
	return Vector3(r.get_center().x, FELT_Y, r.get_center().y)


## Which bet lies under a table-local point ("" = none).
static func key_at(p: Vector3) -> String:
	var gx := (p.x - (X0 - CELL.x / 2)) / CELL.x
	var gz := (p.z - (Z0 - CELL.y / 2)) / CELL.y
	if gx >= 0.0 and gx < 12.0 and gz >= 0.0 and gz < 3.0 + EDGE:
		var col := floori(gx)
		var row := mini(floori(gz), 2)
		var fx := gx - col
		var fz := gz - row
		var n := col * 3 + 3 - row
		var left := fx < EDGE and col > 0
		var right := fx > 1.0 - EDGE and col < 11
		var up := fz < EDGE and row > 0
		var down := fz > 1.0 - EDGE and row < 2
		if row == 2 and fz > 1.0 - EDGE:  # outer edge of the near row: street
			return "st:%d" % (col * 3 + 1)
		if fx < EDGE and col == 0 and not up and not down:
			return "sp:0-%d" % n
		if (left or right) and (up or down):
			var a := n - (3 if left else 0) - (0 if up else 1)
			return "co:%d" % a
		if left or right:
			return "sp:%d-%d" % [n - 3, n] if left else "sp:%d-%d" % [n, n + 3]
		if up or down:
			return "sp:%d-%d" % [n, n + 1] if up else "sp:%d-%d" % [n - 1, n]
		return "n:%d" % n
	var all: Array[String] = ["n:0", "c1", "c2", "c3", "d1", "d2", "d3"]
	all.append_array(OUTSIDE)
	for k in all:
		if box_rect(k).has_point(Vector2(p.x, p.z)):
			return k
	return ""


## The number whose pocket is closest to the ball right now (what a player would read).
func number_under_ball() -> int:
	var rel := ball.position - Vector3(WHEEL.x, 0, WHEEL.z)
	var parent_angle := atan2(rel.z, rel.x)
	var local := wrapf(parent_angle + rotor.rotation.y, 0.0, TAU)  # pocket angle = parent angle + rotor angle
	return RG.WHEEL[int(round(local / (TAU / 37.0))) % 37]


# ---------------------------------------------------------------- build

func _setup() -> void:
	_build_table()
	_build_wheel()
	_build_layout()
	_build_tote()
	var hover_mat := CasinoProps.glow(Color(1, 0.88, 0.45), 0.9)
	hover_mat.albedo_color.a = 0.32
	hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	for i in 19:
		var h := mesh_node(self, plane, hover_mat, Vector3.ZERO, "Hover")
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.visible = false
		_hovers.append(h)
	# the dolly: a crystal marker the croupier sets on the winning number
	_marker = Node3D.new()
	_marker.name = "Dolly"
	add_child(_marker)
	mesh_node(_marker, Kit.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.022, 0.0), Vector2(0.024, 0.01), Vector2(0.012, 0.045), Vector2(0.016, 0.055), Vector2(0.0, 0.06)]),
		[Color(0.85, 0.85, 0.9)], 10, CasinoProps.glow(Color(0.85, 0.92, 1.0), 0.6)), null)
	_marker.visible = false
	_roll = AudioStreamPlayer3D.new()
	_roll.stream = Sfx.get_stream("ball_roll")
	_roll.bus = &"SFX"
	_roll.unit_size = 3.0
	_roll.position = WHEEL + Vector3(0, 0.1, 0)
	add_child(_roll)


## Mahogany table with a padded leather rail, felt, apron and turned legs.
func _build_table() -> void:
	var t := []
	var wood := Color(0.32, 0.15, 0.07)
	var wood_hi := Color(0.45, 0.22, 0.1)
	var leather := Color(0.16, 0.07, 0.05)
	Kit.bevel_box(t, Vector3(0, FELT_Y - 0.06, 0), Vector3(3.0, 0.1, 1.5), 0.02, wood)  # top slab
	Kit.box(t, Vector3(0.2, FELT_Y - 0.004, 0), Vector3(2.48, 0.008, 1.32), FELT)  # felt (stops at the wheel well)
	for side in [-1.0, 1.0]:  # padded rail (long sides + right end)
		Kit.bevel_box(t, Vector3(0.05, FELT_Y + 0.02, side * 0.7), Vector3(2.9, 0.06, 0.1), 0.025, leather)
	Kit.bevel_box(t, Vector3(1.45, FELT_Y + 0.02, 0), Vector3(0.1, 0.06, 1.5), 0.025, leather)
	Kit.bevel_box(t, Vector3(-1.45, FELT_Y + 0.02, 0), Vector3(0.1, 0.06, 1.5), 0.025, leather)
	Kit.bevel_box(t, Vector3(0, FELT_Y - 0.16, 0), Vector3(2.85, 0.12, 1.36), 0.02, wood.darkened(0.15))  # apron
	for i in 14:  # brass studs along the apron
		Kit.box(t, Vector3(-1.3 + i * 0.2, FELT_Y - 0.16, 0.685), Vector3(0.012, 0.012, 0.006), Color(0.95, 0.75, 0.35))
	for x in [-1.25, 1.25]:
		for z in [-0.55, 0.55]:
			Kit.bevel_box(t, Vector3(x, 0.38, z), Vector3(0.1, 0.62, 0.1), 0.015, wood)
			Kit.bevel_box(t, Vector3(x, 0.06, z), Vector3(0.14, 0.12, 0.14), 0.02, wood_hi)
			Kit.box(t, Vector3(x, 0.01, z), Vector3(0.12, 0.02, 0.12), Color(0.9, 0.72, 0.35))
	Kit.bevel_box(t, Vector3(0, 0.22, 0), Vector3(2.5, 0.05, 0.06), 0.01, wood)  # stretcher
	# the wheel well: a dark wood plinth around the bowl
	Kit.bevel_box(t, Vector3(WHEEL.x, FELT_Y - 0.005, 0), Vector3(1.08, 0.03, 1.1), 0.01, wood_hi.darkened(0.3))
	mesh_node(self, Kit.build(t, CasinoProps.vc(0.55)), null, Vector3.ZERO, "TableBody")
	# stools on the player side
	var stool := []
	for x in [-0.35, 0.35, 1.0]:
		var sp := Vector3(x, 0, 1.12)
		stool_tris(stool, sp)
	mesh_node(self, Kit.build(stool, CasinoProps.vc(0.5, 0.2)), null, Vector3.ZERO, "Stools")


static func stool_tris(t: Array, p: Vector3) -> void:
	var seat := Color(0.62, 0.08, 0.14)
	var brass := Color(0.9, 0.7, 0.32)
	Kit.bevel_box(t, p + Vector3(0, 0.74, 0), Vector3(0.36, 0.07, 0.36), 0.03, seat)
	Kit.box(t, p + Vector3(0, 0.7, 0), Vector3(0.3, 0.02, 0.3), brass)
	Kit.box(t, p + Vector3(0, 0.36, 0), Vector3(0.05, 0.68, 0.05), brass)
	Kit.bevel_box(t, p + Vector3(0, 0.28, 0), Vector3(0.3, 0.02, 0.3), 0.008, brass)  # foot ring
	Kit.bevel_box(t, p + Vector3(0, 0.015, 0), Vector3(0.34, 0.03, 0.34), 0.01, Color(0.15, 0.13, 0.12))


func _build_wheel() -> void:
	var wood := Color(0.36, 0.16, 0.07)
	var polish := Color(0.55, 0.28, 0.12)
	var track := Color(0.62, 0.36, 0.16)
	var apron := Color(0.26, 0.11, 0.05)
	# bowl (fixed): outside, rounded rim, ball track wall, sloping apron
	var bowl := PackedVector2Array([Vector2(0.5, -0.01), Vector2(0.5, 0.09), Vector2(0.49, 0.118), Vector2(0.47, 0.128),
		Vector2(0.43, 0.128), Vector2(0.418, 0.12), Vector2(0.414, 0.1), Vector2(APRON_R, 0.06), Vector2(APRON_R - 0.004, 0.045)])
	mesh_node(self, Kit.lathe(bowl, [wood, wood, polish, polish, polish, track, track, apron], 64, CasinoProps.vc(0.3)), null, WHEEL, "Bowl")
	mesh_node(self, Kit.lathe(PackedVector2Array([Vector2(0.43, 0.1285), Vector2(0.47, 0.1285)]), [Color(0.95, 0.76, 0.35)], 64, CasinoProps.vc(0.25, 0.8)), null, WHEEL + Vector3(0, 0.0005, 0), "BrassRim")
	# diamonds (deflectors) on the apron, alternately upright and flat
	var dia := []
	for k in 8:
		var a := k * TAU / 8 + 0.2
		var r := 0.38
		var y := lerpf(0.06, 0.1, (r - APRON_R) / (0.414 - APRON_R)) + 0.006
		var bas := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.62)
		var size := Vector3(0.012, 0.012, 0.034) if k % 2 == 0 else Vector3(0.03, 0.01, 0.012)
		Kit.bevel_box(dia, Vector3(cos(a) * r, y, sin(a) * r), size, 0.004, Color(0.88, 0.88, 0.92), bas)
	mesh_node(self, Kit.build(dia, CasinoProps.vc(0.2, 0.9)), null, WHEEL, "Diamonds")
	# rotor: number ring, pockets with frets, cone, turret
	rotor = Node3D.new()
	rotor.name = "Rotor"
	rotor.position = WHEEL
	add_child(rotor)
	var t := []
	var half := TAU / 74.0
	for i in 37:
		var n: int = RG.WHEEL[i]
		var c := NUM_GREEN if n == 0 else (NUM_RED if RG.is_red(n) else NUM_BLACK)
		var a := pocket_angle(i)
		_ring(t, a - half, a + half, 0.29, APRON_R - 0.006, RING_Y - 0.004, RING_Y, c)  # number ring
		_ring(t, a - half, a + half, 0.215, 0.29, POCKET_Y - 0.008, POCKET_Y - 0.008, c.darkened(0.2))  # pocket floor
		_ring(t, a - half, a + half, 0.288, 0.292, POCKET_Y - 0.008, RING_Y - 0.004, Color(0.75, 0.72, 0.65))  # pocket back wall
	mesh_node(rotor, Kit.build(t, CasinoProps.vc(0.35)), null, Vector3.ZERO, "Ring")
	var frets := []
	for i in 37:
		var a := pocket_angle(i) + half
		var bas := Basis(Vector3.UP, -a)
		Kit.bevel_box(frets, Vector3(cos(a) * 0.252, POCKET_Y + 0.002, sin(a) * 0.252), Vector3(0.076, 0.016, 0.004), 0.0015, Color(0.86, 0.86, 0.9), bas)
	var cone := PackedVector2Array([Vector2(0.216, POCKET_Y - 0.008), Vector2(0.2, POCKET_Y + 0.006), Vector2(0.09, POCKET_Y + 0.045), Vector2(0.05, POCKET_Y + 0.05), Vector2(0.0, POCKET_Y + 0.05)])
	mesh_node(rotor, Kit.lathe(cone, [polish, wood, polish, polish], 48, CasinoProps.vc(0.3)), null, Vector3.ZERO, "Cone")
	var brass := Color(0.95, 0.76, 0.35)
	var turret := PackedVector2Array([Vector2(0.03, POCKET_Y + 0.05), Vector2(0.022, POCKET_Y + 0.07), Vector2(0.01, POCKET_Y + 0.12), Vector2(0.016, POCKET_Y + 0.13), Vector2(0.0, POCKET_Y + 0.14)])
	var tur := Kit.lathe(turret, [brass], 16, CasinoProps.vc(0.2, 0.9))
	mesh_node(rotor, tur, null, Vector3.ZERO, "Turret")
	for k in 4:  # cross arms with ball ends
		var a := k * PI / 2
		Kit.bevel_box(frets, Vector3(cos(a) * 0.05, POCKET_Y + 0.1, sin(a) * 0.05), Vector3(0.1, 0.008, 0.008), 0.002, brass, Basis(Vector3.UP, -a))
		Kit.bevel_box(frets, Vector3(cos(a) * 0.1, POCKET_Y + 0.1, sin(a) * 0.1), Vector3(0.016, 0.016, 0.016), 0.006, brass)
	mesh_node(rotor, Kit.build(frets, CasinoProps.vc(0.2, 0.9)), null, Vector3.ZERO, "Frets")
	for i in 37:  # numbers on the ring, reading outwards
		var a2 := pocket_angle(i)
		var l := Label3D.new()
		l.text = str(RG.WHEEL[i])
		l.font_size = 48
		l.pixel_size = 0.00042
		l.outline_size = 0
		l.modulate = Color(0.98, 0.95, 0.86)
		l.position = Vector3(cos(a2) * 0.318, RING_Y + 0.0012, sin(a2) * 0.318)
		l.basis = Basis(Vector3.UP, -a2 - PI / 2) * Basis(Vector3.RIGHT, -PI / 2 + 0.06)
		l.double_sided = false
		rotor.add_child(l)
	var bm := SphereMesh.new()
	bm.radius = BALL_R
	bm.height = BALL_R * 2
	bm.radial_segments = 16
	bm.rings = 8
	var ball_mat := StandardMaterial3D.new()
	ball_mat.albedo_color = Color(0.98, 0.98, 0.96)
	ball_mat.roughness = 0.12
	ball_mat.clearcoat_enabled = true
	ball = mesh_node(self, bm, ball_mat, WHEEL + Vector3(TRACK_R, TRACK_Y, 0), "Ball")


## The printed layout: numbers, columns, dozens, outside boxes and the lines.
func _build_layout() -> void:
	var t := []
	var y := FELT_Y + 0.0006
	var keys: Array[String] = ["n:0", "c1", "c2", "c3", "d1", "d2", "d3"]
	for n in range(1, 37):
		keys.append("n:%d" % n)
	keys.append_array(OUTSIDE)
	for k in keys:
		var r := box_rect(k)
		var col := FELT
		if k.begins_with("n:"):
			var n := k.substr(2).to_int()
			col = NUM_GREEN if n == 0 else (NUM_RED if RG.is_red(n) else NUM_BLACK)
		_rect(t, Vector3(r.get_center().x, y, r.get_center().y), r.size - Vector2(0.006, 0.006), col)
		var txt := ""
		var size := 64
		if k.begins_with("n:"):
			txt = k.substr(2)
			size = 70
		elif k.begins_with("c"):
			txt = "2 : 1"
			size = 40
		elif k.begins_with("d"):
			txt = ["1e 12", "2e 12", "3e 12"][k.substr(1).to_int() - 1]
			size = 52
		else:
			txt = OUTSIDE_TEXT[OUTSIDE.find(k)]
			size = 50
		if k in ["red", "black"]:  # the classic red and black diamonds
			var c := Vector3(r.get_center().x, y + 0.0004, r.get_center().y)
			Kit.quad(t, c + Vector3(-0.055, 0, 0), c + Vector3(0, 0, -0.03), c + Vector3(0.055, 0, 0), c + Vector3(0, 0, 0.03), LINE, Vector3.UP)
			var inner := NUM_RED if k == "red" else NUM_BLACK
			Kit.quad(t, c + Vector3(-0.047, 0.0002, 0), c + Vector3(0, 0.0002, -0.025), c + Vector3(0.047, 0.0002, 0), c + Vector3(0, 0.0002, 0.025), inner, Vector3.UP)
		if txt != "":
			var l := flat_text(self, txt, Vector3(r.get_center().x, y + 0.001, r.get_center().y), size, LINE)
			l.pixel_size = 0.0004
			if k.begins_with("c"):
				l.rotation.y = PI / 2
	# white lines between all boxes: one outline around the whole layout + the grid
	var x_left := X0 - 1.5 * CELL.x
	var x_right := X0 + 12.5 * CELL.x
	var z_top := Z0 - CELL.y / 2
	var z_bot := _bottom() + DOZ_H + OUT_H
	_line(t, Vector3(x_left, y + 0.0003, z_top), Vector3(x_right, y + 0.0003, z_top))
	_line(t, Vector3(x_left, y + 0.0003, _bottom()), Vector3(x_right, y + 0.0003, _bottom()))
	_line(t, Vector3(X0 - CELL.x / 2, y + 0.0003, _bottom() + DOZ_H), Vector3(X0 + 11.5 * CELL.x, y + 0.0003, _bottom() + DOZ_H))
	_line(t, Vector3(X0 - CELL.x / 2, y + 0.0003, z_bot), Vector3(X0 + 11.5 * CELL.x, y + 0.0003, z_bot))
	_line(t, Vector3(x_left, y + 0.0003, z_top), Vector3(x_left, y + 0.0003, _bottom()))
	_line(t, Vector3(x_right, y + 0.0003, z_top), Vector3(x_right, y + 0.0003, _bottom()))
	for i in 13:
		var x := X0 - CELL.x / 2 + i * CELL.x
		_line(t, Vector3(x, y + 0.0003, z_top), Vector3(x, y + 0.0003, _bottom()))
		if i % 4 == 0:
			_line(t, Vector3(x, y + 0.0003, _bottom()), Vector3(x, y + 0.0003, _bottom() + DOZ_H))
		if i % 2 == 0:
			_line(t, Vector3(x, y + 0.0003, _bottom() + DOZ_H), Vector3(x, y + 0.0003, z_bot))
	for r in [1, 2]:
		var z: float = z_top + r * CELL.y
		_line(t, Vector3(X0 - CELL.x / 2, y + 0.0003, z), Vector3(x_right, y + 0.0003, z))
	var board := mesh_node(self, Kit.build(t, CasinoProps.vc(0.95)), null, Vector3.ZERO, "Layout")
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rules := flat_text(self, tr("Number 35:1  ·  Split 17:1  ·  Street 11:1  ·  Corner 8:1  ·  Dozen / column 2:1  ·  Red, black, even, odd, 1-18, 19-36  1:1  ·  Max $1,000"),
		Vector3(X0 + 5.0 * CELL.x, y + 0.001, z_bot + 0.045), 30, Color(1, 0.86, 0.5))
	rules.pixel_size = 0.00042


func _line(t: Array, a: Vector3, b: Vector3, w := 0.004) -> void:
	var d := (b - a).normalized()
	var side := Vector3(-d.z, 0, d.x) * w / 2
	Kit.quad(t, a - side - d * w / 2, b - side + d * w / 2, b + side + d * w / 2, a + side - d * w / 2, LINE, Vector3.UP)


## Tote board: brass post with a screen of the last numbers in their colours.
func _build_tote() -> void:
	var t := []
	var base := Vector3(-1.38, FELT_Y, -0.62)
	Kit.box(t, base + Vector3(0, 0.28, 0), Vector3(0.03, 0.56, 0.03), Color(0.9, 0.7, 0.32))
	Kit.bevel_box(t, base + Vector3(0, 0.78, 0), Vector3(0.18, 0.46, 0.05), 0.012, Color(0.08, 0.08, 0.1), Basis(Vector3.UP, 0.6))
	mesh_node(self, Kit.build(t, CasinoProps.vc(0.4, 0.4)), null, Vector3.ZERO, "Tote")
	var screen := mesh_node(self, _plane(Vector2(0.15, 0.42)), CasinoProps.glow(Color(0.02, 0.03, 0.06), 0.2), base + Vector3(0, 0.78, 0) + Basis(Vector3.UP, 0.6) * Vector3(0, 0, 0.0262), "ToteScreen")
	screen.basis = Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, PI / 2)
	for i in 8:
		var l := Label3D.new()
		l.font_size = 64
		l.pixel_size = 0.0007
		l.outline_size = 0
		l.shaded = false
		l.position = base + Vector3(0, 0.96 - i * 0.05, 0) + Basis(Vector3.UP, 0.6) * Vector3(0, 0, 0.028)
		l.rotation.y = 0.6
		l.double_sided = false
		add_child(l)
		_tote.append(l)
	_update_tote()


# ---------------------------------------------------------------- input

func status() -> Array:
	var parts: PackedStringArray = []
	for k in game.bets:
		parts.append("%s %s" % [key_name(k), Economy.format_money(game.bets[k])])
	var info := tr("Click the felt (right click = take back)  ·  on a line = split, edge = street, crossing = corner")
	if _hover_key != "" and not busy:
		info = tr("%s  ·  pays %d:1  ·  chip %s") % [key_name(_hover_key), 36 / RG.numbers(_hover_key).size() - 1, Economy.format_money(chip)]
	if not parts.is_empty():
		info += "\n" + tr("Bets: ") + ", ".join(parts)
	return ["ROULETTE", info, tr("Total %s") % Economy.format_money(game.total_bet())]


func _actions() -> Array:
	var a: Array = []
	for i in CHIPS.size():
		a.append(action("chip%d" % i, [KEY_1, KEY_2, KEY_3, KEY_4][i], str(i + 1), ("● " if chip == CHIPS[i] else "") + Economy.format_money(CHIPS[i])))
	a.append(action("clear", KEY_BACKSPACE, "⌫", tr("Clear"), not game.bets.is_empty()))
	a.append(action("repeat", KEY_R, "R", tr("Repeat"), game.bets.is_empty() and not last_bets.is_empty()))
	a.append(action("spin", KEY_SPACE, tr("Space"), tr("Spin"), game.total_bet() > 0))
	return a


func _do(id: String) -> void:
	if id.begins_with("chip"):
		chip = CHIPS[id.substr(4).to_int()]
		Sfx.play("chip")
	elif id == "clear":
		game.clear_bets()
		Sfx.play("chips", 0.1)
		_sync_stacks()
	elif id == "repeat":
		for k in last_bets:
			if game.place_bet(k, last_bets[k]) != Result.OK:
				message(tr("Not enough money to repeat every bet."), LOSE)
				break
		Sfx.play("chips", 0.1)
		_sync_stacks()
	elif id == "spin":
		spin()


func _wheel(dir: int) -> void:
	var i := clampi(CHIPS.find(chip) + dir, 0, CHIPS.size() - 1)
	do_action("chip%d" % i)


func _mouse(event: InputEventMouse) -> void:
	var p: Variant = mouse_on_plane(event.position, FELT_Y)
	var key := key_at(p) if p != null else ""
	if key != _hover_key:
		_hover_key = key
		_show_hover(key)
		refresh_ui()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and key != "":
		if mb.button_index == MOUSE_BUTTON_LEFT:
			bet_on(key)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and game.remove_bet(key) > 0:
			Sfx.play("chips", 0.1)
			_sync_stacks()
			refresh_ui()


## Highlights every number a bet covers (and the outside box itself).
func _show_hover(key: String) -> void:
	for h in _hovers:
		h.visible = false
	if key == "" or busy:
		return
	var rects: Array[Rect2] = []
	if not key.begins_with("n:") and not (key.begins_with("sp:") or key.begins_with("st:") or key.begins_with("co:")):
		rects.append(box_rect(key))
	for n in RG.numbers(key):
		rects.append(box_rect("n:%d" % n))
	for i in mini(rects.size(), _hovers.size()):
		_hovers[i].visible = true
		_hovers[i].position = Vector3(rects[i].get_center().x, FELT_Y + 0.0025, rects[i].get_center().y)
		_hovers[i].scale = Vector3(rects[i].size.x - 0.006, 1, rects[i].size.y - 0.006)


func bet_on(key: String, amount := -1) -> Result:
	var r: Result = game.place_bet(key, chip if amount < 0 else amount)
	if r == Result.OK:
		Sfx.play("chip", 0.15)
		_sync_stacks()
	else:
		message(tr("At most %s in total.") % Economy.format_money(RG.MAX_TOTAL_BET) if r == Result.INVALID_AMOUNT else Economy.message(r), LOSE)
		Sfx.play("error")
	refresh_ui()
	return r


# ---------------------------------------------------------------- the spin

## Co-op: one wheel for the whole table. The host picks every number and sends
## it to all partners; whoever is seated with bets down plays that spin (each
## from their own wallet). A forced number (tests, events) stays local.
func spin(forced := -1) -> Result:
	if busy:
		return Result.INVALID_AMOUNT
	if forced < 0 and Coop.is_online() and game.total_bet() > 0:
		if not multiplayer.is_server():
			_request_spin.rpc_id(1)
			message(tr("The croupier spins for the whole table..."))
			return Result.OK
		forced = game.rng.roll(37)
		_shared_spin.rpc(forced)
	return _spin_local(forced)


@rpc("any_peer", "reliable")
func _request_spin() -> void:
	if not multiplayer.is_server():
		return
	var n := game.rng.roll(37)
	_shared_spin.rpc(n)
	_join_spin(n)


@rpc("authority", "reliable")
func _shared_spin(n: int) -> void:
	_join_spin(n)


## Someone at the table spun: if we're seated with bets down, they ride on it.
func _join_spin(n: int) -> void:
	if active and not busy and game.total_bet() > 0 and n >= 0 and n <= 36:
		_spin_local(n)


func _spin_local(forced: int) -> Result:
	var bets := game.bets.duplicate()
	var r: Result = game.spin(forced)
	if r != Result.OK:
		message(Economy.message(r), LOSE)
		Sfx.play("error")
		return r
	last_bets = bets
	_run_spin(game.last_number, bets, game.last_payout)
	return r


## Rotor angle (rad) after `time` s of a spin that starts at w0 with speed v0.
static func rotor_angle(w0: float, v0: float, time: float) -> float:
	var tw := SPIN_TIME * 1.6
	return w0 + v0 * (time - time * time / (2.0 * tw))


## Ball angle travelled on the track (rad, negative = against the rotor).
static func ball_travel(time: float) -> float:
	const S0 := 15.5
	const TAU_B := 3.4
	return -S0 * TAU_B * (1.0 - exp(-time / TAU_B))


func _run_spin(n: int, bets: Dictionary, payout: int) -> void:
	busy = true
	spinning = true
	_show_hover("")
	_marker.visible = false
	refresh_ui()
	message("Rien ne va plus!", GOLD)
	if croupier and croupier.has_method("say"):
		croupier.say("Rien ne va plus!", Color.WHITE, true)
	if croupier and croupier.has_method("gesture"):
		croupier.gesture(-1.3, 0.5 / speed)
	look(WHEEL + Vector3(0.5, 0.62, 0.62), WHEEL + Vector3(0, 0.04, 0), 0.9)
	_lock_pocket = -1
	var i := pocket_index(n)
	var w0 := rotor.rotation.y
	var v0 := 2.4
	var hops_left := 2.0 + randf() * 1.5  # pockets the ball still bounces over
	var a_target := pocket_angle(i)
	var a_land := a_target + hops_left * TAU / 37.0  # it lands "behind" and runs forward (negative)
	# solve the launch angle so the free flight ends exactly at a_land (pocket frame)
	var theta0 := a_land - rotor_angle(w0, v0, T_LAND) - ball_travel(T_LAND)
	var state := {"tick": 0, "hit": false}
	_roll.pitch_scale = 1.0
	_roll.play()
	Sfx.play("ball_clack")
	var t := create_tween()
	t.tween_method(func(u: float) -> void:
		var time := u * SPIN_TIME
		rotor.rotation.y = rotor_angle(w0, v0, time)
		var pos := Vector3.ZERO
		if time < T_LAND:
			var ang := theta0 + ball_travel(time)  # parent frame
			var k := smoothstep(T_DROP, T_LAND, time)
			var r := lerpf(TRACK_R, 0.3, k)
			var y := lerpf(TRACK_Y, RING_Y + BALL_R, k * k)
			if r < APRON_R and r > 0.33:  # crossing a diamond zone: a small hop
				y += sin((APRON_R - r) / 0.015 * PI) * 0.008
			if time > T_DROP and not state.hit and k > 0.45:
				state.hit = true
				Sfx.play("ball_clack", 0.2)
			pos = Vector3(cos(ang) * r, y, sin(ang) * r)
			_roll.pitch_scale = clampf(0.6 + absf(ball_travel(time + 0.05) - ball_travel(time)) * 0.35, 0.5, 1.6)
		else:
			_roll.stop()
			var tau := (time - T_LAND) / (SPIN_TIME - T_LAND)
			var ease := 1.0 - pow(1.0 - clampf(tau / 0.82, 0.0, 1.0), 3.0)
			var a := lerpf(a_land, a_target, ease)  # pocket frame
			var hop := absf(sin(ease * hops_left * PI)) * 0.016 * pow(1.0 - ease, 1.2)
			var r := lerpf(0.3, POCKET_R, smoothstep(0.0, 0.35, tau))
			var ang := a - rotor.rotation.y
			var y := lerpf(RING_Y + BALL_R, POCKET_Y + BALL_R - 0.004, smoothstep(0.0, 0.3, tau))
			pos = Vector3(cos(ang) * r, y + hop, sin(ang) * r)
			var tick := int(ease * hops_left)
			if tick != state.tick and tau < 0.9:
				state.tick = tick
				Sfx.play("ball_clack", 0.25)
		ball.position = WHEEL + pos, 0.0, 1.0, SPIN_TIME / speed)
	await t.finished
	_roll.stop()
	wheel_speed = v0 * (1.0 - SPIN_TIME / (SPIN_TIME * 1.6))
	_lock_pocket = i
	spinning = false
	await _show_result(n, bets, payout)
	look(view_position, view_target, 0.8)
	busy = false
	refresh_ui()


func _show_result(n: int, bets: Dictionary, payout: int) -> void:
	var g := _gen
	_update_tote()
	var color := tr("green") if n == 0 else (tr("red") if RG.is_red(n) else tr("black"))
	var stake := 0
	for k in bets:
		stake += bets[k]
	if croupier and croupier.has_method("say"):
		croupier.say("%d, %s." % [n, color], Color.WHITE, true)
	await wait(0.8)
	if g != _gen:
		return
	look(view_position, view_target, 0.8)
	await wait(0.5)
	_marker.position = number_cell(n) + Vector3(0, 0.0, 0)
	_marker.visible = true
	_marker.scale = Vector3.ONE * 0.01
	create_tween().tween_property(_marker, "scale", Vector3.ONE, 0.3 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash_winners(n)
	if payout > 0:
		message("%d %s  ·  %s" % [n, color, (tr("Won: +%s") % Economy.format_money(payout - stake)) if payout > stake else tr("Back: %s") % Economy.format_money(payout)], WIN)
		Sfx.play("jackpot" if payout >= stake * 10 else "win")
	else:
		message(tr("%d %s  ·  Nothing won.") % [n, color], LOSE)
		Sfx.play("lose")
	await wait(1.0)
	# the croupier sweeps losing chips, then pays the winners next to their stack
	for k in _stacks.keys():
		var s: Node3D = _stacks[k]
		if RG.multiplier(k, n) == 0:
			var t := create_tween()
			t.tween_property(s, "position", Vector3(s.position.x * 0.5 - 0.5, FELT_Y, -0.62), 0.5 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_callback(s.queue_free)
			_stacks.erase(k)
	if croupier and croupier.has_method("gesture"):
		croupier.gesture(-1.1, 0.6 / speed)
	Sfx.play("chips", 0.1)
	await wait(0.7)
	for k in _stacks.keys():
		var s: Node3D = _stacks[k]
		var won: int = bets[k] * (RG.multiplier(k, n) - 1)
		var w := CasinoProps.chip_stack(self, won, Vector3(-0.4, FELT_Y, -0.62), hash(k))
		create_tween().tween_property(w, "position", s.position + Vector3(0.042, 0, 0.0), 0.45 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_float_label(s.position + Vector3(0, 0.08, 0), "+%s" % Economy.format_money(won))
		Sfx.play("chip", 0.1)
		var t := create_tween()
		t.tween_interval(1.4 / speed)
		t.tween_property(s, "position", s.position + Vector3(0, 0, 0.75), 0.45 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(w, "position", s.position + Vector3(0.042, 0, 0.75), 0.45 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(w.queue_free)
		t.tween_callback(s.queue_free)
	_stacks.clear()
	await wait(2.0)
	_show_hover("")


## Every box that won lights up for a moment.
func _flash_winners(n: int) -> void:
	var keys: Array[String] = ["n:%d" % n]
	for k in ["c1", "c2", "c3", "d1", "d2", "d3"] + OUTSIDE:
		if RG.multiplier(k, n) > 0:
			keys.append(k)
	for h in _hovers:
		h.visible = false
	for i in mini(keys.size(), _hovers.size()):
		var r := box_rect(keys[i])
		_hovers[i].visible = true
		_hovers[i].position = Vector3(r.get_center().x, FELT_Y + 0.0025, r.get_center().y)
		_hovers[i].scale = Vector3(r.size.x - 0.006, 1, r.size.y - 0.006)


func _float_label(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.0009
	l.outline_size = 10
	l.modulate = Color(0.5, 1, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "position:y", pos.y + 0.12, 1.6 / speed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.6 / speed).set_delay(1.0 / speed)
	t.tween_callback(l.queue_free)


func _process(delta: float) -> void:
	if spinning or rotor == null:
		return
	wheel_speed = move_toward(wheel_speed, 0.35, delta * 0.08)
	rotor.rotation.y += wheel_speed * delta
	if _lock_pocket >= 0:
		var b := pocket_angle(_lock_pocket) - rotor.rotation.y
		ball.position = WHEEL + Vector3(cos(b) * POCKET_R, POCKET_Y + BALL_R - 0.004, sin(b) * POCKET_R)


# ---------------------------------------------------------------- visuals

func _on_sit() -> void:
	croupier = _find_staff("Croupier")


func _sync_stacks() -> void:
	for k in _stacks.keys():
		if not game.bets.has(k):
			_stacks[k].queue_free()
			_stacks.erase(k)
	for k in game.bets:
		if _stacks.has(k):
			if _stacks[k].get_meta("amount") == game.bets[k]:
				continue
			_stacks[k].queue_free()
		_stacks[k] = CasinoProps.chip_stack(self, game.bets[k], bet_position(k) + Vector3(0, 0.0008, 0), hash(k))


func _update_tote() -> void:
	for i in _tote.size():
		var l := _tote[i]
		if i >= game.history.size():
			l.text = "·" if i > 0 or not game.history.is_empty() else "-"
			l.modulate = Color(0.4, 0.4, 0.45)
			continue
		var n: int = game.history[i]
		l.text = str(n)
		l.modulate = Color(0.3, 1.6, 0.6) if n == 0 else (Color(2.0, 0.35, 0.35) if RG.is_red(n) else Color(1.4, 1.4, 1.5))
		l.font_size = 74 if i == 0 else 60
		l.position.x = _tote[0].position.x + (0.0 if n == 0 else (-0.03 if RG.is_red(n) else 0.03)) * cos(0.6)
		l.position.z = _tote[0].position.z - (0.0 if n == 0 else (-0.03 if RG.is_red(n) else 0.03)) * sin(0.6)


func _on_leave() -> void:
	_show_hover("")
	_hover_key = ""
	_marker.visible = false


static func key_name(k: String) -> String:
	match k.get_slice(":", 0):
		"n":
			return k.substr(2)
		"sp":
			return "Split " + k.substr(3).replace("-", "/")
		"st":
			var a := k.substr(3).to_int()
			return "Street %d-%d" % [a, a + 2]
		"co":
			var a := k.substr(3).to_int()
			return "Corner %d/%d/%d/%d" % [a, a + 1, a + 3, a + 4]
	match k:
		"d1", "d2", "d3":
			return TranslationServer.translate(["1st 12", "2nd 12", "3rd 12"][k.substr(1).to_int() - 1])
		"c1", "c2", "c3":
			return TranslationServer.translate("Column %s") % k.substr(1)
		"red":
			return TranslationServer.translate("Red")
		"black":
			return TranslationServer.translate("Black")
		"even":
			return "Even"
		"odd":
			return TranslationServer.translate("Odd")
		"low":
			return "1-18"
		"high":
			return "19-36"
	return k


static func _ring(t: Array, a0: float, a1: float, r0: float, r1: float, y0: float, y1: float, c: Color) -> void:
	var p0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
	var p1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
	var p2 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
	var p3 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
	var mid := (a0 + a1) / 2
	var hint := Vector3.UP if absf(y1 - y0) < 0.5 * absf(r1 - r0) else -Vector3(cos(mid), 0, sin(mid))
	Kit.quad(t, p0, p1, p2, p3, c, hint)


static func _rect(t: Array, c: Vector3, size: Vector2, col: Color) -> void:
	var hx := size.x / 2
	var hz := size.y / 2
	Kit.quad(t, c + Vector3(-hx, 0, -hz), c + Vector3(hx, 0, -hz), c + Vector3(hx, 0, hz), c + Vector3(-hx, 0, hz), col, Vector3.UP)


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p
