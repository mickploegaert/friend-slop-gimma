class_name CasinoProps
extends RefCounted
## Shared casino visuals built in code: chips with edge spots, chip stacks,
## shared materials. Meshes are cached (static) and reused by every table.

const Kit := preload("res://systems/render/mesh_kit.gd")
const CHIP_R := 0.02
const CHIP_H := 0.0065
## Denominations, high to low: value -> [body colour, spot colour]
const CHIPS := {
	500: [Color(0.42, 0.16, 0.6), Color(1, 0.85, 0.35)],
	100: [Color(0.08, 0.08, 0.1), Color(0.95, 0.95, 0.9)],
	25: [Color(0.1, 0.5, 0.28), Color(0.97, 0.96, 0.9)],
	5: [Color(0.78, 0.1, 0.13), Color(0.97, 0.96, 0.9)],
	1: [Color(0.93, 0.92, 0.88), Color(0.2, 0.45, 0.8)],
}

static var _chip_meshes := {}
static var _mats := {}


static func clear_cache() -> void:
	_chip_meshes.clear()
	_mats.clear()


## Vertex-colour material (shared). rough/metal tune the look per use.
static func vc(rough := 0.6, metal := 0.0, double := false) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [rough, metal, double]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.metallic = metal
		if double:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


## One casino chip: coloured body, 6 white edge spots, inlay ring on both faces.
static func chip_mesh(value: int) -> Mesh:
	if _chip_meshes.has(value):
		return _chip_meshes[value]
	var body: Color = CHIPS[value][0]
	var spot: Color = CHIPS[value][1]
	var t := []
	var n := 24
	var h := CHIP_H / 2
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var edge := spot if i % 4 == 0 else body
		Kit.quad(t, d0 * CHIP_R + Vector3(0, -h, 0), d1 * CHIP_R + Vector3(0, -h, 0), d1 * CHIP_R + Vector3(0, h, 0), d0 * CHIP_R + Vector3(0, h, 0), edge, (d0 + d1) / 2)
		for sy in [-1.0, 1.0]:
			var y := Vector3(0, sy * h, 0)
			var r_in := CHIP_R * 0.62
			var r_ring := CHIP_R * 0.72
			Kit.quad(t, d0 * r_ring + y, d1 * r_ring + y, d1 * CHIP_R + y, d0 * CHIP_R + y, edge if i % 4 == 0 else body, Vector3(0, sy, 0))
			Kit.quad(t, d0 * r_in + y, d1 * r_in + y, d1 * r_ring + y, d0 * r_ring + y, spot.lerp(body, 0.35), Vector3(0, sy, 0))
			Kit.tri(t, y, d0 * r_in + y, d1 * r_in + y, body.lightened(0.08), Vector3(0, sy, 0))
	var m := Kit.build(t, vc(0.45))
	_chip_meshes[value] = m
	return m


## Splits an amount into chips, biggest first (max `limit` chips).
static func breakdown(amount: int, limit := 14) -> Array[int]:
	var out: Array[int] = []
	var left := amount
	for v: int in CHIPS:
		while left >= v and out.size() < limit:
			out.append(v)
			left -= v
	return out


## A stack of chips worth `amount`; tall stacks split into two columns.
static func chip_stack(parent: Node, amount: int, pos: Vector3, seed := 0) -> Node3D:
	var s := Node3D.new()
	s.name = "Chips"
	s.position = pos
	s.set_meta("amount", amount)
	parent.add_child(s)
	var chips := breakdown(amount)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + amount
	var per_col := 8
	for i in chips.size():
		var col := i / per_col
		var k := i % per_col
		var mi := MeshInstance3D.new()
		mi.mesh = chip_mesh(chips[i])
		mi.position = Vector3(col * CHIP_R * 2.1 + rng.randf_range(-0.0012, 0.0012), CHIP_H * (k + 0.5), -col * CHIP_R * 0.4 + rng.randf_range(-0.0012, 0.0012))
		mi.rotation.y = rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(mi)
	return s
