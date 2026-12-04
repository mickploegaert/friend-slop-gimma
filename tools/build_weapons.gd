extends RefCounted
## Weapon models (first-person viewmodels; NPCs reuse the pistol). Called by
## build_palm_bay.gd. Low-poly but built from real parts: chamfered slides,
## sights, trigger guards, grip texture, a gloved-free right hand around the grip
## and, for long guns, a support hand. Parts that move in animations are their
## own nodes: Slide, Magazine, Cylinder, Hammer, Pump, Bolt (see WeaponHolder).
## Forward = -Z, up = +Y, origin = where the right hand holds the grip.

const Kit := preload("res://systems/render/mesh_kit.gd")

const STEEL := Color(0.15, 0.16, 0.18)
const STEEL_HI := Color(0.32, 0.34, 0.38)
const BLUED := Color(0.1, 0.11, 0.15)
const POLY := Color(0.09, 0.09, 0.1)
const POLY_HI := Color(0.16, 0.16, 0.17)
const WOOD := Color(0.42, 0.22, 0.1)
const WOOD_DARK := Color(0.28, 0.14, 0.06)
const BRASS := Color(0.85, 0.65, 0.25)
const WHITE_DOT := Color(0.95, 0.95, 0.9)
const SKIN := Color(0.68, 0.42, 0.27)  ## vertex colours are linear here: this reads as a tanned skin
const SKIN_DARK := Color(0.56, 0.33, 0.2)
const SLEEVE := Color(0.95, 0.55, 0.25)  ## the player's Hawaiian shirt

var b: Object  ## the palm bay builder (add/save_scene/M)
var metal: StandardMaterial3D
var matte: StandardMaterial3D


func _init(builder: Object) -> void:
	b = builder
	metal = builder.mat("vc_metal", Color.WHITE, 0.45, {"vertex_color_use_as_albedo": true, "metallic": 0.25})
	matte = builder.M.vertex_color


func build_all() -> void:
	pistol()
	revolver()
	smg()
	shotgun()
	machete()
	bat()


# ---------------------------------------------------------------- helpers

func part(r: Node, name: String, tris: Array, shiny := true, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.build(tris, metal if shiny else matte)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return b.add(r, mi, name)


## Box with its top long edges chamfered (reads as machined steel, not a brick).
static func chamfer_box(t: Array, c: Vector3, s: Vector3, col: Color, top_col := Color(0, 0, 0, 0)) -> void:
	var ch := minf(s.x, s.y) * 0.28
	Kit.box(t, c - Vector3(0, ch / 2, 0), Vector3(s.x, s.y - ch, s.z), col)
	Kit.box(t, c + Vector3(0, s.y / 2 - ch / 2, 0), Vector3(s.x - ch * 2, ch, s.z), top_col if top_col.a > 0 else col.lightened(0.12))
	for sx in [-1.0, 1.0]:  # the 45° bevels
		var e := c + Vector3(sx * (s.x / 2 - ch / 2), s.y / 2 - ch / 2, 0)
		Kit.box(t, e, Vector3(ch * 1.41, ch * 0.6, s.z), col.lightened(0.06), Basis(Vector3.BACK, sx * PI / 4))


## Cylinder from a to b (any axis).
static func tube(t: Array, a: Vector3, bb: Vector3, r: float, col: Color, sides := 8, cap_col := Color(0, 0, 0, 0)) -> void:
	var axis := (bb - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis)
	var ring_a := []
	var ring_b := []
	for i in sides:
		var ang := TAU * (i + 0.5) / sides
		var off := (side * cos(ang) + up * sin(ang)) * r
		ring_a.append(a + off)
		ring_b.append(bb + off)
	for i in sides:
		var j := (i + 1) % sides
		var mid: Vector3 = (ring_a[i] + ring_a[j]) / 2 - a
		var shade := col.lightened(0.1) if mid.dot(up) > 0 else col
		Kit.quad(t, ring_a[i], ring_a[j], ring_b[j], ring_b[i], shade, mid)
		Kit.tri(t, a, ring_a[j], ring_a[i], cap_col if cap_col.a > 0 else col.darkened(0.2), -axis)
		Kit.tri(t, bb, ring_b[i], ring_b[j], cap_col if cap_col.a > 0 else col.darkened(0.2), axis)


## A flat plate from a convex outline in the YZ plane (blades), x = thickness.
static func plate(t: Array, outline: PackedVector2Array, x: float, col: Color, edge_col: Color) -> void:
	var n := outline.size()
	for sx in [-1.0, 1.0]:
		for i in range(1, n - 1):
			Kit.tri(t, Vector3(sx * x / 2, outline[0].y, outline[0].x), Vector3(sx * x / 2, outline[i].y, outline[i].x),
				Vector3(sx * x / 2, outline[i + 1].y, outline[i + 1].x), col if sx > 0 else col.darkened(0.08), Vector3(sx, 0, 0))
	for i in n:
		var p := outline[i]
		var q := outline[(i + 1) % n]
		var mid := (p + q) / 2
		var centre := Vector2.ZERO
		for o in outline:
			centre += o / n
		var out := Vector3(0, mid.y - centre.y, mid.x - centre.x)
		Kit.quad(t, Vector3(-x / 2, p.y, p.x), Vector3(x / 2, p.y, p.x), Vector3(x / 2, q.y, q.x), Vector3(-x / 2, q.y, q.x), edge_col, out)


## Trigger guard loop + trigger under a frame (bottom of the frame at y0).
static func trigger_guard(t: Array, z: float, y0: float, col: Color) -> void:
	Kit.box(t, Vector3(0, y0 - 0.028, z - 0.012), Vector3(0.012, 0.006, 0.05), col)
	Kit.box(t, Vector3(0, y0 - 0.014, z - 0.037), Vector3(0.012, 0.03, 0.006), col)
	Kit.box(t, Vector3(0, y0 - 0.012, z - 0.002), Vector3(0.006, 0.02, 0.006), col.lightened(0.2), Basis(Vector3.RIGHT, 0.3))


## Box from a to b (its length runs along a->b), `w` wide and `h` high.
static func seg(t: Array, a: Vector3, bb: Vector3, w: float, h: float, col: Color, up := Vector3.UP) -> void:
	var z := (bb - a).normalized()
	var x := up.cross(z).normalized()
	if x.length() < 0.5:
		x = Vector3.RIGHT
	var y := z.cross(x)
	Kit.bevel_box(t, (a + bb) / 2, Vector3(w, h, a.distance_to(bb)), minf(w, h) * 0.3, col, Basis(x, y, z))


## Tapered round limb from a (radius r0) to b (radius r1).
static func limb(t: Array, a: Vector3, bb: Vector3, r0: float, r1: float, col: Color, sides := 8, cap := true) -> void:
	var axis := (bb - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := side * cos(a0) + up * sin(a0)
		var d1 := side * cos(a1) + up * sin(a1)
		var shade := col.lightened(0.05) if (d0 + d1).dot(up) > 0 else col.darkened(0.04)
		Kit.quad(t, a + d0 * r0, a + d1 * r0, bb + d1 * r1, bb + d0 * r1, shade, d0 + d1)
		if cap:
			Kit.tri(t, a, a + d1 * r0, a + d0 * r0, col, -axis)


## A hand wrapped round a grip, in its own frame: the grip axis is local +Y
## (radius `r`), the palm on +X (on -X when side = -1), the fingers curl round
## the front (-Z) to the far side. trigger: the index finger lies straight
## along the frame. thumb_axis: thumb runs along the grip axis (support hand on
## a handguard) instead of pointing forward (-Z, pistol grip).
static func wrap_hand(t: Array, r: float, side: float, trigger := false, thumb_axis := false) -> void:
	var m := func(v: Vector3) -> Vector3: return Vector3(v.x * side, v.y, v.z)
	Kit.bevel_box(t, m.call(Vector3(r + 0.012, -0.006, 0.008)), Vector3(0.024, 0.09, 0.064), 0.009, SKIN)  # palm
	Kit.bevel_box(t, m.call(Vector3(r * 0.35, -0.01, r + 0.013)), Vector3(0.044, 0.078, 0.026), 0.01, SKIN)  # heel + web
	var rows := [0.03, 0.008, -0.015, -0.037]
	var widths := [0.019, 0.02, 0.019, 0.016]
	var angles := [-0.2, -0.95, -1.7, -2.35]  # knuckle joints, radians from +X round the front
	for i in 4:
		var y: float = rows[i]
		var w: float = widths[i]
		if i == 0 and trigger:
			seg(t, m.call(Vector3(r + 0.008, y + 0.004, -0.012)), m.call(Vector3(r * 0.55, y + 0.004, -r - 0.045)), 0.016, 0.016, SKIN)
			continue
		var rr := r + w * 0.5
		for k in 3:
			var a0: float = angles[k]
			var a1: float = angles[k + 1] if k < 2 else angles[k + 1] + 0.15 * (3 - i)  # little finger curls less far
			var p0: Vector3 = m.call(Vector3(cos(a0) * rr, y, sin(a0) * rr))
			var p1: Vector3 = m.call(Vector3(cos(a1) * rr, y, sin(a1) * rr))
			seg(t, p0, p1, w * (1.0 - k * 0.08), w * 0.92, SKIN if k != 1 else SKIN.darkened(0.04))
	if thumb_axis:  # along the far side, pointing up the axis
		seg(t, m.call(Vector3(-r * 0.2, 0.0, r + 0.01)), m.call(Vector3(-r - 0.006, 0.03, r * 0.3)), 0.02, 0.019, SKIN)
		seg(t, m.call(Vector3(-r - 0.006, 0.03, r * 0.3)), m.call(Vector3(-r - 0.008, 0.075, r * 0.1)), 0.018, 0.017, SKIN)
	else:  # high on the far side, pointing forward
		seg(t, m.call(Vector3(r * 0.2, 0.04, r + 0.012)), m.call(Vector3(-r - 0.007, 0.046, r * 0.1)), 0.02, 0.019, SKIN)
		seg(t, m.call(Vector3(-r - 0.007, 0.046, r * 0.1)), m.call(Vector3(-r - 0.006, 0.05, -r - 0.03)), 0.018, 0.017, SKIN)


## An arm: hand (see wrap_hand) at `pos`/`bas` in the weapon, forearm to the
## elbow (weapon coordinates, below and outside the view), short shirt sleeve
## at the elbow. The node is what animations move (ArmR stays, ArmL reloads).
func arm(r: Node3D, name: String, pos: Vector3, bas: Basis, elbow: Vector3, side: float, grip_r: float,
		trigger := false, thumb_axis := false) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.basis = bas
	b.add(r, n, name)
	var t := []
	wrap_hand(t, grip_r, side, trigger, thumb_axis)
	var parent_xf := Transform3D.IDENTITY
	var p := r
	while p and p.get_parent() is Node3D and p.name != "Root":
		parent_xf = Transform3D(p.basis, p.position) * parent_xf
		p = p.get_parent() as Node3D
	var to_local := (parent_xf * Transform3D(bas, pos)).affine_inverse()
	var wrist := Vector3((grip_r * 0.5 + 0.01) * side, -0.07, grip_r * 0.7)
	var e := to_local * elbow
	var cuff := wrist.lerp(e, 0.82)
	limb(t, wrist, cuff, 0.024, 0.034, SKIN, 8)
	limb(t, cuff, e, 0.042, 0.046, SLEEVE, 8, false)  # short sleeve (Hawaiian shirt)
	for k in 6:  # flower print on the sleeve
		var d := (e - cuff).normalized()
		var around := d.cross(Vector3.UP).normalized().rotated(d, k * TAU / 6.0)
		Kit.box(t, cuff.lerp(e, 0.35 + (k % 2) * 0.3) + around * 0.044, Vector3(0.014, 0.014, 0.014), Color(1, 0.92, 0.55) if k % 2 == 0 else Color(0.2, 0.62, 0.55))
	if side < 0:  # a cheap diver's watch on the left wrist
		var wb := wrist.lerp(e, 0.07)
		limb(t, wb, wrist.lerp(e, 0.12), 0.027, 0.027, Color(0.12, 0.12, 0.14), 8, false)
		var face_dir := (e - wrist).normalized().cross(Vector3.RIGHT).normalized()
		Kit.bevel_box(t, wrist.lerp(e, 0.095) + face_dir * 0.026, Vector3(0.026, 0.008, 0.026), 0.003, Color(0.85, 0.85, 0.88))
	part(n, "Mesh", t, false)
	return n


## Basis for a support hand under a handguard/pump that points forward (-Z).
const UNDER := Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))
## Basis for a hand round a forward-pointing handle (melee).
const HANDLE := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const ELBOW_R := Vector3(0.1, -0.36, 0.62)
const ELBOW_L := Vector3(-0.46, -0.36, 0.5)


func muzzle(r: Node, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.position = pos
	b.add(r, m, "Muzzle")


func root(name: String) -> Node3D:
	var r := Node3D.new()
	r.name = name
	return r


# ---------------------------------------------------------------- guns

func pistol() -> void:
	var r := root("Pistol")
	var f := []  # polymer frame + grip
	Kit.bevel_box(f, Vector3(0, 0.02, -0.06), Vector3(0.028, 0.02, 0.15), 0.004, POLY)
	Kit.box(f, Vector3(0, 0.008, -0.12), Vector3(0.022, 0.006, 0.05), POLY_HI)  # accessory rail
	var gb := Basis(Vector3.RIGHT, -0.26)  # grip rakes back at the bottom
	var g := Vector3(0, -0.038, 0.018)
	Kit.bevel_box(f, g, Vector3(0.03, 0.105, 0.048), 0.007, POLY, gb)
	for i in 5:  # grip texture
		for sx in [-1.0, 1.0]:
			Kit.box(f, g + gb * Vector3(sx * 0.0152, 0.03 - i * 0.016, 0.0), Vector3(0.002, 0.008, 0.034), POLY_HI, gb)
	Kit.bevel_box(f, Vector3(0, 0.022, 0.044), Vector3(0.026, 0.012, 0.022), 0.004, POLY)  # beaver tail
	trigger_guard(f, -0.02, 0.01, POLY)
	part(r, "Frame", f, false)
	var s := []  # slide
	chamfer_box(s, Vector3(0, 0.046, -0.062), Vector3(0.03, 0.03, 0.19), STEEL)
	for i in 6:  # rear serrations
		for sx in [-1.0, 1.0]:
			Kit.box(s, Vector3(sx * 0.0152, 0.044, 0.01 + i * 0.006), Vector3(0.002, 0.02, 0.003), BLUED)
	Kit.box(s, Vector3(0.0152, 0.05, -0.05), Vector3(0.002, 0.012, 0.04), BLUED)  # ejection port
	Kit.box(s, Vector3(0, 0.066, -0.15), Vector3(0.005, 0.01, 0.008), STEEL)  # front sight
	Kit.box(s, Vector3(0, 0.0705, -0.15), Vector3(0.004, 0.003, 0.004), WHITE_DOT)
	for sx in [-1.0, 1.0]:  # rear sight notch with white dots
		Kit.box(s, Vector3(sx * 0.007, 0.066, 0.022), Vector3(0.007, 0.01, 0.008), STEEL)
		Kit.box(s, Vector3(sx * 0.006, 0.0705, 0.018), Vector3(0.003, 0.003, 0.002), WHITE_DOT)
	tube(s, Vector3(0, 0.046, -0.157), Vector3(0, 0.046, -0.16), 0.007, BLUED, 8, Color(0.02, 0.02, 0.02))
	part(r, "Slide", s)
	magazine(r, g + gb * Vector3(0, -0.0525, 0), gb, Vector3(0.022, 0.1, 0.036), Vector3(0.028, 0.01, 0.05))
	arm(r, "ArmR", g, gb, ELBOW_R, 1.0, 0.02, true)
	arm(r, "ArmL", g + gb * Vector3(0, -0.014, 0.002), gb, ELBOW_L, -1.0, 0.041)
	muzzle(r, Vector3(0, 0.046, -0.17))
	b.save_scene(r, "res://world/weapons/pistol.tscn")


## Magazine node at the bottom of the well (`at`, axis `bas`): body inside the
## gun along local +Y, base plate below. Reloads slide it out along local -Y.
func magazine(r: Node3D, at: Vector3, bas: Basis, body: Vector3, plate: Vector3, curve := 0.0) -> void:
	var m := []
	Kit.box(m, Vector3(0, body.y / 2, 0), body, BLUED, Basis(Vector3.RIGHT, curve))
	Kit.box(m, Vector3(0, body.y + 0.003, -body.z * 0.15), Vector3(body.x * 0.55, 0.008, body.z * 0.5), BRASS)  # top round
	Kit.bevel_box(m, Vector3(0, -plate.y / 2, body.z * 0.05), plate, 0.003, POLY_HI)
	var n := part(r, "Magazine", m, true, at)
	n.basis = bas


func revolver() -> void:
	var r := root("Revolver")
	var f := []
	tube(f, Vector3(0, 0.058, -0.03), Vector3(0, 0.058, -0.2), 0.012, STEEL_HI, 8, Color(0.02, 0.02, 0.02))  # barrel
	Kit.box(f, Vector3(0, 0.072, -0.115), Vector3(0.01, 0.008, 0.17), STEEL)  # top rib
	tube(f, Vector3(0, 0.04, -0.04), Vector3(0, 0.04, -0.15), 0.006, STEEL, 6)  # ejector rod shroud
	Kit.box(f, Vector3(0, 0.08, -0.196), Vector3(0.004, 0.012, 0.012), STEEL)  # blade sight
	Kit.bevel_box(f, Vector3(0, 0.05, 0.02), Vector3(0.026, 0.05, 0.06), 0.005, STEEL)  # frame behind the cylinder
	Kit.box(f, Vector3(0, 0.072, -0.02), Vector3(0.022, 0.01, 0.05), STEEL)  # top strap
	Kit.box(f, Vector3(0, 0.02, -0.015), Vector3(0.02, 0.012, 0.06), STEEL)  # bottom strap
	trigger_guard(f, 0.0, 0.026, STEEL)
	part(r, "Frame", f)
	var gb := Basis(Vector3.RIGHT, -0.35)
	var gc := Vector3(0, -0.03, 0.055)
	var g := []
	Kit.bevel_box(g, gc, Vector3(0.03, 0.1, 0.044), 0.01, WOOD, gb)
	Kit.bevel_box(g, gc + gb * Vector3(0, -0.045, 0.004), Vector3(0.032, 0.03, 0.05), 0.01, WOOD_DARK, gb)  # flared butt
	for sx in [-1.0, 1.0]:
		Kit.box(g, gc + gb * Vector3(sx * 0.0155, 0.006, 0), Vector3(0.002, 0.008, 0.008), BRASS, gb)  # grip screw
	part(r, "Grip", g, false)
	var c := []  # cylinder around its own axis, six chambers with brass at the back
	tube(c, Vector3(0, 0, 0.028), Vector3(0, 0, -0.028), 0.026, STEEL_HI, 12)
	for i in 6:
		var a := TAU * i / 6.0
		Kit.box(c, Vector3(cos(a) * 0.024, sin(a) * 0.024, 0), Vector3(0.006, 0.006, 0.04), BLUED, Basis(Vector3.BACK, a))  # flutes
		tube(c, Vector3(cos(a + PI / 6) * 0.015, sin(a + PI / 6) * 0.015, 0.0285), Vector3(cos(a + PI / 6) * 0.015, sin(a + PI / 6) * 0.015, 0.03), 0.0055, BRASS, 6)
	part(r, "Cylinder", c, true, Vector3(0, 0.045, -0.015))
	var h := []
	Kit.box(h, Vector3(0, 0.012, 0.004), Vector3(0.008, 0.026, 0.012), STEEL)
	Kit.box(h, Vector3(0, 0.026, 0.012), Vector3(0.012, 0.006, 0.016), STEEL_HI)
	part(r, "Hammer", h, true, Vector3(0, 0.07, 0.04))
	arm(r, "ArmR", gc, gb, ELBOW_R, 1.0, 0.02, true)
	var left := arm(r, "ArmL", gc + gb * Vector3(0, -0.014, 0.002), gb, ELBOW_L, -1.0, 0.041)
	var l := []  # speedloader, shown in the left hand while reloading
	tube(l, Vector3(0, 0, 0.012), Vector3(0, 0, -0.004), 0.024, Color(0.12, 0.12, 0.14), 12)
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6
		tube(l, Vector3(cos(a) * 0.015, sin(a) * 0.015, -0.004), Vector3(cos(a) * 0.015, sin(a) * 0.015, -0.03), 0.005, BRASS, 6)
	tube(l, Vector3(0, 0, 0.012), Vector3(0, 0, 0.028), 0.008, STEEL_HI, 8)  # knob
	var loader := part(left, "Loader", l, true, Vector3(-0.045, 0.02, -0.03))
	loader.visible = false
	muzzle(r, Vector3(0, 0.058, -0.21))
	b.save_scene(r, "res://world/weapons/revolver.tscn")


func smg() -> void:
	var r := root("Smg")
	var f := []
	chamfer_box(f, Vector3(0, 0.04, -0.07), Vector3(0.044, 0.06, 0.25), STEEL)
	Kit.box(f, Vector3(0, 0.074, -0.07), Vector3(0.02, 0.008, 0.22), BLUED)  # top rail
	for i in 10:
		Kit.box(f, Vector3(0, 0.08, -0.17 + i * 0.022), Vector3(0.022, 0.004, 0.008), STEEL_HI)
	Kit.box(f, Vector3(0, 0.03, -0.235), Vector3(0.05, 0.05, 0.09), POLY)  # handguard
	for i in 3:
		for sx in [-1.0, 1.0]:
			Kit.box(f, Vector3(sx * 0.0255, 0.03, -0.26 + i * 0.025), Vector3(0.002, 0.03, 0.012), POLY_HI)
	tube(f, Vector3(0, 0.04, -0.28), Vector3(0, 0.04, -0.33), 0.011, BLUED, 8)
	tube(f, Vector3(0, 0.04, -0.33), Vector3(0, 0.04, -0.37), 0.016, STEEL, 6, Color(0.02, 0.02, 0.02))  # muzzle device
	Kit.box(f, Vector3(0, 0.098, -0.17), Vector3(0.006, 0.03, 0.01), STEEL)  # front sight post
	Kit.box(f, Vector3(0, 0.094, 0.03), Vector3(0.024, 0.022, 0.016), STEEL)  # rear aperture
	Kit.box(f, Vector3(0, 0.094, 0.03), Vector3(0.01, 0.01, 0.018), Color(0.02, 0.02, 0.02))
	var gb := Basis(Vector3.RIGHT, -0.3)
	Kit.bevel_box(f, Vector3(0, -0.03, 0.02), Vector3(0.032, 0.1, 0.046), 0.007, POLY, gb)  # pistol grip
	trigger_guard(f, -0.02, 0.01, POLY)
	Kit.bevel_box(f, Vector3(0, 0.035, 0.07), Vector3(0.036, 0.05, 0.03), 0.008, POLY)  # end cap (stock removed)
	Kit.box(f, Vector3(0, 0.035, 0.087), Vector3(0.02, 0.02, 0.006), STEEL_HI)  # sling loop
	part(r, "Frame", f)
	magazine(r, Vector3(0, -0.11, -0.104), Basis(Vector3.RIGHT, -0.12), Vector3(0.026, 0.125, 0.034), Vector3(0.03, 0.01, 0.04))
	var bolt := []
	Kit.box(bolt, Vector3(-0.026, 0.05, 0), Vector3(0.014, 0.01, 0.014), STEEL_HI)
	part(r, "Bolt", bolt, true, Vector3(0, 0, -0.06))
	arm(r, "ArmR", Vector3(0, -0.03, 0.02), gb, ELBOW_R, 1.0, 0.021, true)
	arm(r, "ArmL", Vector3(0, 0.03, -0.2), UNDER, ELBOW_L + Vector3(0.06, 0.04, -0.06), -1.0, 0.028, false, true)
	muzzle(r, Vector3(0, 0.04, -0.375))
	b.save_scene(r, "res://world/weapons/smg.tscn")


func shotgun() -> void:
	var r := root("Shotgun")
	var f := []
	tube(f, Vector3(0, 0.062, -0.08), Vector3(0, 0.062, -0.56), 0.013, STEEL, 8, Color(0.02, 0.02, 0.02))  # barrel
	tube(f, Vector3(0, 0.032, -0.08), Vector3(0, 0.032, -0.5), 0.012, BLUED, 8)  # magazine tube
	Kit.box(f, Vector3(0, 0.047, -0.52), Vector3(0.012, 0.03, 0.016), STEEL)  # barrel clamp
	Kit.box(f, Vector3(0, 0.05, -0.01), Vector3(0.046, 0.07, 0.16), STEEL)  # receiver
	Kit.box(f, Vector3(0.0235, 0.06, -0.02), Vector3(0.002, 0.024, 0.06), Color(0.02, 0.02, 0.02))  # ejection port
	trigger_guard(f, 0.035, 0.015, STEEL)
	part(r, "Frame", f)
	var s := []  # stock: wrist, comb, butt, recoil pad
	Kit.box(s, Vector3(0, 0.025, 0.1), Vector3(0.036, 0.05, 0.09), WOOD, Basis(Vector3.RIGHT, 0.25))
	Kit.box(s, Vector3(0, 0.02, 0.22), Vector3(0.044, 0.1, 0.18), WOOD, Basis(Vector3.RIGHT, 0.12))
	Kit.box(s, Vector3(0, 0.052, 0.22), Vector3(0.038, 0.02, 0.17), WOOD.lightened(0.08), Basis(Vector3.RIGHT, 0.12))
	Kit.box(s, Vector3(0, 0.014, 0.315), Vector3(0.046, 0.115, 0.02), Color(0.06, 0.06, 0.06), Basis(Vector3.RIGHT, 0.12))
	part(r, "Stock", s, false)
	var p := []
	Kit.box(p, Vector3(0, 0.032, 0), Vector3(0.044, 0.042, 0.14), WOOD)
	for i in 6:  # grooves
		for sx in [-1.0, 1.0]:
			Kit.box(p, Vector3(sx * 0.0225, 0.032, -0.055 + i * 0.022), Vector3(0.002, 0.034, 0.006), WOOD_DARK)
	var pump := part(r, "Pump", p, false, Vector3(0, 0, -0.26))
	var left := arm(pump, "ArmL", Vector3(0, 0.032, 0.0), UNDER, ELBOW_L + Vector3(0.1, 0.04, -0.12), -1.0, 0.026, false, true)
	var sh := []  # a shell in the left hand while loading
	tube(sh, Vector3(0, 0, 0.0), Vector3(0, 0, -0.05), 0.0095, Color(0.8, 0.15, 0.12), 8)
	tube(sh, Vector3(0, 0, 0.0), Vector3(0, 0, 0.012), 0.0098, BRASS, 8)
	var shell := part(left, "Shell", sh, true, Vector3(0.0, 0.05, -0.04))
	shell.basis = Basis(Vector3.RIGHT, PI / 2)
	shell.visible = false
	var bead := []
	Kit.box(bead, Vector3(0, 0.078, -0.55), Vector3(0.006, 0.006, 0.006), BRASS)
	part(r, "Bead", bead)
	arm(r, "ArmR", Vector3(0, 0.016, 0.1), Basis(Vector3.RIGHT, -0.9), ELBOW_R, 1.0, 0.024, true)
	muzzle(r, Vector3(0, 0.062, -0.57))
	b.save_scene(r, "res://world/weapons/shotgun.tscn")


func machete() -> void:
	var r := root("Machete")
	var h := []
	Kit.box(h, Vector3(0, -0.004, 0.0), Vector3(0.026, 0.034, 0.13), Color(0.2, 0.12, 0.07))
	for z in [-0.03, 0.03]:
		for sx in [-1.0, 1.0]:
			Kit.box(h, Vector3(sx * 0.0135, -0.004, z), Vector3(0.002, 0.008, 0.008), BRASS)  # rivets
	Kit.box(h, Vector3(0, 0.0, -0.07), Vector3(0.03, 0.05, 0.01), STEEL)  # guard
	part(r, "Handle", h, false)
	var blade := []
	var outline := PackedVector2Array([Vector2(-0.075, 0.018), Vector2(-0.5, 0.03), Vector2(-0.53, 0.012),
		Vector2(-0.5, -0.03), Vector2(-0.3, -0.03), Vector2(-0.075, -0.018)])
	plate(blade, outline, 0.005, Color(0.72, 0.74, 0.76), Color(0.88, 0.9, 0.92))
	var edge := PackedVector2Array([Vector2(-0.08, -0.012), Vector2(-0.3, -0.022), Vector2(-0.5, -0.022), Vector2(-0.52, -0.004), Vector2(-0.5, -0.03), Vector2(-0.3, -0.03), Vector2(-0.08, -0.018)])
	plate(blade, edge, 0.0058, Color(0.9, 0.92, 0.95), Color(0.95, 0.96, 0.98))  # bright sharpened edge
	part(r, "Blade", blade)
	arm(r, "ArmR", Vector3(0, -0.004, 0.01), HANDLE, ELBOW_R + Vector3(0.05, 0.0, -0.05), 1.0, 0.016)
	muzzle(r, Vector3(0, 0.0, -0.5))
	b.save_scene(r, "res://world/weapons/machete.tscn")


func bat() -> void:
	var r := root("Bat")
	var t := []
	tube(t, Vector3(0, 0, 0.075), Vector3(0, 0, 0.085), 0.026, WOOD_DARK, 10)  # knob
	tube(t, Vector3(0, 0, 0.075), Vector3(0, 0, -0.12), 0.017, Color(0.1, 0.1, 0.12), 10)  # grip tape
	for i in 5:
		tube(t, Vector3(0, 0, 0.06 - i * 0.04), Vector3(0, 0, 0.055 - i * 0.04), 0.0175, Color(0.2, 0.2, 0.24), 10)
	var segs := [[-0.12, 0.018], [-0.3, 0.026], [-0.45, 0.036], [-0.64, 0.04]]
	for i in range(segs.size() - 1):  # tapered barrel in segments
		var z0: float = segs[i][0]
		var z1: float = segs[i + 1][0]
		var n := 10
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var r0: float = segs[i][1]
			var r1: float = segs[i + 1][1]
			var p0 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p1 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var q0 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var q1 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			Kit.quad(t, p0, p1, q1, q0, WOOD.lightened(0.15 if k % 2 == 0 else 0.1), Vector3(cos((a0 + a1) / 2), sin((a0 + a1) / 2), 0))
	tube(t, Vector3(0, 0, -0.64), Vector3(0, 0, -0.655), 0.034, WOOD.lightened(0.12), 10)
	Kit.box(t, Vector3(0, 0.037, -0.5), Vector3(0.004, 0.006, 0.08), Color(0.1, 0.1, 0.12))  # branded stripe
	part(r, "Bat", t, false)
	arm(r, "ArmR", Vector3(0, 0, 0.02), HANDLE, ELBOW_R + Vector3(0.05, 0.0, -0.05), 1.0, 0.018)
	muzzle(r, Vector3(0, 0, -0.65))
	b.save_scene(r, "res://world/weapons/bat.tscn")
