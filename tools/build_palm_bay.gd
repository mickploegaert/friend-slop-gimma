extends SceneTree
## Generates Palm Bay: palette materials, prop scenes, building scenes, the NPC
## scene and the town scene (world/palm_bay/palm_bay.tscn).
## WARNING: overwrites those generated files (hand edits in them are lost). Run:
##   Godot_console.exe --headless --path . --script res://tools/build_palm_bay.gd

const Kit := preload("res://systems/render/mesh_kit.gd")
const SignFit := preload("res://world/props/sign_fit.gd")

# Loaded at runtime: scripts using autoloads cannot be preloaded in --script mode.
var DayNight: GDScript
var Bob: GDScript
var SignScript: GDScript
var NpcScript: GDScript
var DoorI: GDScript
var ShopI: GDScript
var TalkI: GDScript
var PickupI: GDScript
var CasinoI: GDScript
var NpcPlaceScript: GDScript
var SwitchI: GDScript
var DeskI: GDScript

const P := "res://world/props/"
const B := "res://world/buildings/"

var M := {}
var cache := {}
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DayNight = load("res://systems/day_night_cycle.gd")
	Bob = load("res://world/props/bob.gd")
	SignScript = load("res://world/props/sign.gd")
	NpcScript = load("res://npcs/npc.gd")
	DoorI = load("res://systems/interaction/interactables/door.gd")
	ShopI = load("res://systems/interaction/interactables/shop_counter.gd")
	TalkI = load("res://systems/interaction/interactables/npc_talk.gd")
	PickupI = load("res://systems/interaction/interactables/pickup.gd")
	CasinoI = load("res://systems/interaction/interactables/casino_table.gd")
	NpcPlaceScript = load("res://systems/npc/npc_place.gd")
	DeskI = load("res://systems/interaction/interactables/business_desk.gd")
	SwitchI = load("res://systems/interaction/interactables/toggle_switch.gd")
	for dir in ["res://world/weapons", "res://world/props", "res://world/buildings", "res://world/palm_bay", "res://npcs"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	make_materials()
	make_props()
	make_weapons()
	make_npc()
	make_buildings()
	await make_palm_bay()
	print("Palm Bay built.")
	quit()


# ---------------------------------------------------------------- materials

func mat(name: String, color: Color, rough := 0.85, extra := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	for k in extra:
		m.set(k, extra[k])
	var path := "res://materials/%s.tres" % name
	ResourceSaver.save(m, path)
	m.take_over_path(path)  # scenes must reference the shared .tres, not embed a copy
	M[name] = m
	return m


func glow(c: Color, energy: float) -> Dictionary:
	return {"emission_enabled": true, "emission": c, "emission_energy_multiplier": energy}


func make_materials() -> void:
	mat("sand", Color(0.96, 0.84, 0.6), 0.95)
	mat("grass", Color(0.37, 0.62, 0.29), 0.9)
	mat("ocean", Color(0.1, 0.62, 0.78), 0.15)
	mat("rock", Color(0.55, 0.52, 0.5), 0.9)
	mat("wood", Color(0.55, 0.36, 0.22), 0.85)
	mat("palm_leaf", Color(0.2, 0.62, 0.3), 0.8)
	mat("accent_pink", Color(0.96, 0.36, 0.55), 0.6)
	mat("accent_teal", Color(0.16, 0.78, 0.72), 0.6)
	mat("accent_yellow", Color(1, 0.8, 0.22), 0.6)
	mat("seabed", Color(0.8, 0.7, 0.5), 1.0)
	mat("asphalt", Color(0.25, 0.26, 0.29), 0.95)
	mat("sidewalk", Color(0.8, 0.78, 0.74), 0.9)
	mat("paving", Color(0.9, 0.77, 0.6), 0.9)
	mat("concrete", Color(0.62, 0.62, 0.6), 0.95)
	mat("road_paint", Color(0.97, 0.97, 0.92), 0.8)
	mat("plaster_white", Color(0.96, 0.94, 0.89))
	mat("plaster_yellow", Color(0.99, 0.83, 0.46))
	mat("plaster_mint", Color(0.62, 0.88, 0.76))
	mat("plaster_coral", Color(0.98, 0.58, 0.5))
	mat("plaster_blue", Color(0.58, 0.78, 0.96))
	mat("plaster_pink", Color(0.98, 0.7, 0.78))
	mat("plaster_teal", Color(0.2, 0.66, 0.66))
	mat("plaster_lilac", Color(0.78, 0.66, 0.9))
	mat("stone_wall", Color(0.82, 0.72, 0.56), 0.95)
	mat("street_blue", Color(0.08, 0.2, 0.55), 0.5)
	mat("fountain_water", Color(0.3, 0.72, 0.82, 0.75), 0.05, {"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "metallic": 0.15})
	mat("fountain_sheet", Color(0.75, 0.92, 1.0, 0.35), 0.05, {"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	mat("fountain_drop", Color(0.85, 0.95, 1.0, 0.8), 0.1, {"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
	mat("roof_terracotta", Color(0.78, 0.36, 0.22))
	mat("roof_metal", Color(0.5, 0.58, 0.62), 0.5, {"metallic": 0.4})
	mat("wood_dark", Color(0.36, 0.23, 0.15))
	mat("wood_light", Color(0.8, 0.62, 0.42))
	mat("straw", Color(0.86, 0.7, 0.4), 0.95)
	mat("metal_dark", Color(0.2, 0.23, 0.24), 0.45, {"metallic": 0.6})
	mat("lamp_green", Color(0.13, 0.32, 0.27), 0.5, {"metallic": 0.3})
	mat("gold", Color(1, 0.76, 0.3), 0.35, {"metallic": 0.35})
	mat("glass", Color(0.32, 0.47, 0.58), 0.08, {"metallic": 0.2})
	mat("window_glass", Color(0.3, 0.45, 0.56), 0.1, glow(Color(1, 0.76, 0.45), 1.3).merged({"metallic": 0.2}))
	mat("lamp_glow", Color(1, 0.95, 0.8), 0.5, glow(Color(1, 0.8, 0.5), 5.0))
	mat("neon_pink", Color(1, 0.3, 0.65), 0.5, glow(Color(1, 0.2, 0.6), 3.0))
	mat("neon_yellow", Color(1, 0.85, 0.3), 0.5, glow(Color(1, 0.8, 0.25), 3.0))
	mat("neon_teal", Color(0.3, 1, 0.9), 0.5, glow(Color(0.2, 1, 0.85), 2.5))
	mat("marquee", Color(1, 0.9, 0.6), 0.5, glow(Color(1, 0.85, 0.5), 3.0))
	mat("fabric_red", Color(0.88, 0.2, 0.22))
	mat("fabric_white", Color(0.96, 0.95, 0.92))
	mat("fabric_teal", Color(0.15, 0.7, 0.7))
	mat("fabric_yellow", Color(1, 0.8, 0.25))
	mat("felt_green", Color(0.08, 0.45, 0.25), 0.95)
	mat("blade", Color(0.82, 0.84, 0.86), 0.3, {"metallic": 0.7})
	mat("gun_metal", Color(0.16, 0.17, 0.19), 0.4, {"metallic": 0.5})
	mat("carpet", Color(0.42, 0.07, 0.2), 1.0)
	mat("casino_wall", Color(0.17, 0.12, 0.3), 0.8)
	mat("ceiling_dark", Color(0.1, 0.07, 0.16), 0.9)
	mat("skin", Color(0.85, 0.62, 0.45))
	mat("black", Color(0.05, 0.05, 0.06), 0.9)
	mat("vertex_color", Color.WHITE, 0.85, {"vertex_color_use_as_albedo": true})
	mat("vertex_matte", Color.WHITE, 1.0, {"vertex_color_use_as_albedo": true, "specular_mode": BaseMaterial3D.SPECULAR_DISABLED, "metallic_specular": 0.1})  # roofs: no grazing sun glare
	mat("vertex_color_double", Color.WHITE, 0.85, {"vertex_color_use_as_albedo": true, "cull_mode": BaseMaterial3D.CULL_DISABLED})
	make_water()


func make_water() -> void:
	var wm := ShaderMaterial.new()
	wm.shader = load("res://world/water/water.gdshader")
	for p in [["normal_a", 3, 0.012], ["normal_b", 7, 0.02]]:
		var tex := NoiseTexture2D.new()
		tex.width = 512
		tex.height = 512
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 3.0
		var n := FastNoiseLite.new()
		n.seed = p[1]
		n.frequency = p[2]
		tex.noise = n
		wm.set_shader_parameter(p[0], tex)
	var foam := NoiseTexture2D.new()
	foam.width = 256
	foam.height = 256
	foam.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.04
	foam.noise = fn
	wm.set_shader_parameter("foam_noise", foam)
	ResourceSaver.save(wm, "res://materials/water.tres")
	wm.take_over_path("res://materials/water.tres")
	M["water"] = wm


# ---------------------------------------------------------------- node helpers

func add(parent: Node, child: Node, name: String) -> Node:
	child.name = name
	parent.add_child(child, true)
	return child


func mesh(parent: Node, m: Mesh, pos: Vector3, rot := Vector3.ZERO, name := "Mesh", scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	return add(parent, mi, name)


func bmesh(size: Vector3, m: Material) -> Mesh:
	var key := "box%s%s" % [size, m.resource_path]
	if not cache.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = m
		cache[key] = bm
	return cache[key]


func cmesh(rt: float, rb: float, h: float, sides: int, m: Material) -> Mesh:
	var key := "cyl%s_%s_%s_%s%s" % [rt, rb, h, sides, m.resource_path]
	if not cache.has(key):
		var cm := CylinderMesh.new()
		cm.top_radius = rt
		cm.bottom_radius = rb
		cm.height = h
		cm.radial_segments = sides
		cm.rings = 1
		cache[key] = Kit.flat(cm, m)
	return cache[key]


func smesh(r: float, m: Material, seg := 8, rings := 5) -> Mesh:
	var key := "sph%s_%s_%s%s" % [r, seg, rings, m.resource_path]
	if not cache.has(key):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = seg
		sm.rings = rings
		cache[key] = Kit.flat(sm, m)
	return cache[key]


func collider(body: Node, shape: Shape3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	add(body, cs, "Collision")


func col_box(body: Node, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var s := BoxShape3D.new()
	s.size = size
	collider(body, s, pos, rot)


func col_cyl(body: Node, r: float, h: float, pos: Vector3) -> void:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	collider(body, s, pos)


func box(body: Node, size: Vector3, pos: Vector3, m: Material, collide := true, rot := Vector3.ZERO, name := "Box") -> MeshInstance3D:
	var mi := mesh(body, bmesh(size, m), pos, rot, name)
	if collide:
		col_box(body, size, pos, rot)
	return mi


func cyl(body: Node, rt: float, rb: float, h: float, sides: int, pos: Vector3, m: Material, collide := false, name := "Cylinder", rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := mesh(body, cmesh(rt, rb, h, sides, m), pos, rot, name)
	if collide:
		col_cyl(body, maxf(rt, rb), h, pos)
	return mi


func sph(body: Node, r: float, pos: Vector3, m: Material, name := "Sphere", scl := Vector3.ONE, seg := 8, rings := 5) -> MeshInstance3D:
	return mesh(body, smesh(r, m, seg, rings), pos, Vector3.ZERO, name, scl)


func vmesh(parent: Node, tris: Array, double := false, name := "Mesh", pos := Vector3.ZERO) -> MeshInstance3D:
	return mesh(parent, Kit.build(tris, M.vertex_color_double if double else M.vertex_color), pos, Vector3.ZERO, name)


func label(parent: Node, text: String, pos: Vector3, size: int, col: Color, unshaded := false, rot := Vector3.ZERO, name := "Label3D") -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.outline_size = maxi(4, size / 8)
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.55)
	l.shaded = not unshaded
	l.double_sided = false
	l.position = pos
	l.rotation = rot
	return add(parent, l, name)


func place(parent: Node, path: String, pos: Vector3, rot_y := 0.0, s := 1.0, name := "") -> Node3D:
	var n: Node3D = load(path).instantiate()
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return add(parent, n, name if name != "" else path.get_file().get_basename().to_pascal_case())


func interactable(parent: Node, script: GDScript, props: Dictionary) -> Node:
	var it: Node = script.new()
	for k in props:
		it.set(k, props[k])
	return add(parent, it, "Interactable")


func save_scene(root: Node, path: String) -> void:
	_own(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	assert(err == OK, "pack failed: " + path)
	ResourceSaver.save(ps, path, ResourceSaver.FLAG_CHANGE_PATH)
	root.free()
	cache.clear()  # meshes are embedded per scene; never share them between files


func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path.is_empty():
			_own(c, root)


## Swinging door on the wall plane z = pos.z (front faces +z). pos = bottom centre.
func door(b: Node, pos: Vector3, w: float, h: float, m: Material, locked: bool, msg := "Op slot.", hinge_right := false, walk_through := false) -> void:
	if not walk_through:
		box(b, Vector3(w + 0.3, h + 0.15, 0.1), pos + Vector3(0, (h + 0.15) / 2, 0.01), M.plaster_white, false, Vector3.ZERO, "DoorFrame")
		box(b, Vector3(w, h, 0.06), pos + Vector3(0, h / 2, 0.04), M.black, false, Vector3.ZERO, "Doorway")
	var side := 1.0 if hinge_right else -1.0
	var pivot: Node3D = add(b, Node3D.new(), "DoorPivot")
	pivot.position = pos + Vector3(side * w / 2, 0, 0.1)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 2  # not baked into the navmesh: NPCs path through doorways
	body.position = Vector3(-side * w / 2, h / 2, 0)
	add(pivot, body, "Door")
	box(body, Vector3(w - 0.04, h - 0.04, 0.08), Vector3.ZERO, m, true, Vector3.ZERO, "Panel")
	sph(body, 0.05, Vector3(-side * (w / 2 - 0.15), -0.05, 0.07), M.gold, "Knob")
	interactable(body, DoorI, {"locked": locked, "locked_message": msg, "open_angle_degrees": 95.0 if hinge_right else -95.0})


func orient(size: Vector3, normal: Vector3) -> Vector3:
	return Vector3(size.z, size.y, size.x) if absf(normal.x) > 0.5 else size


func window(b: Node, pos: Vector3, normal: Vector3, w: float, h: float, shutter: Material = null) -> void:
	var tangent := Vector3.UP.cross(normal)
	box(b, orient(Vector3(w + 0.2, h + 0.2, 0.08), normal), pos + normal * 0.02, M.plaster_white, false, Vector3.ZERO, "WindowFrame")
	box(b, orient(Vector3(w, h, 0.1), normal), pos + normal * 0.04, M.window_glass, false, Vector3.ZERO, "WindowGlass")
	box(b, orient(Vector3(0.06, h, 0.06), normal), pos + normal * 0.1, M.plaster_white, false, Vector3.ZERO, "Mullion")
	box(b, orient(Vector3(w, 0.06, 0.06), normal), pos + normal * 0.1, M.plaster_white, false, Vector3.ZERO, "Mullion")
	box(b, orient(Vector3(w + 0.35, 0.08, 0.22), normal), pos + Vector3(0, -h / 2 - 0.06, 0) + normal * 0.1, M.plaster_white, false, Vector3.ZERO, "Sill")
	if shutter:
		for s in [-1.0, 1.0]:
			box(b, orient(Vector3(w * 0.5, h + 0.1, 0.05), normal), pos + tangent * s * (w * 0.75 + 0.12) + normal * 0.05, shutter, false, Vector3.ZERO, "Shutter")


# ---------------------------------------------------------------- props

# ---------------------------------------------------------------- weapons
# Viewmodels: origin at the grip, barrel along -Z, "Muzzle" marker at the barrel end.

func weapon_root(name: String) -> Node3D:
	var r := Node3D.new()
	r.name = name
	return r


func muzzle(r: Node3D, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.position = pos
	add(r, m, "Muzzle")


func hand(r: Node3D, pos: Vector3) -> void:
	box(r, Vector3(0.07, 0.075, 0.1), pos, M.skin, false, Vector3.ZERO, "Hand")
	box(r, Vector3(0.075, 0.06, 0.14), pos + Vector3(0, -0.01, 0.1), M.fabric_white, false, Vector3.ZERO, "Sleeve")


const ALONG_Z := Vector3(PI / 2, 0, 0)


func make_weapons() -> void:
	preload("res://tools/build_weapons.gd").new(self).build_all()


func make_props() -> void:
	palm("palm_tree_a", 6.0, Vector3(0.8, 0, 0.3), 11)
	palm("palm_tree_b", 7.2, Vector3(-1.2, 0, 0.6), 23)
	palm("palm_tree_c", 5.0, Vector3(0.3, 0, -0.9), 37)
	bush("bush", 41, false)
	bush("bush_flowers", 53, true)
	rock("rock_a", 61, 1.0)
	rock("rock_b", 67, 1.7)
	street_lamp()
	bench()
	trash_bin()
	parasol("parasol_red", Color(0.9, 0.22, 0.24))
	parasol("parasol_teal", Color(0.12, 0.68, 0.7))
	lounger()
	fence()
	bollard()
	crate()
	barrel()
	planter()
	sign_prop()
	boat("boat_small", 4.5, 1.4, 0.8, Color(0.95, 0.95, 0.92), Color(0.12, 0.6, 0.7), false)
	boat("fishing_boat", 9.0, 2.6, 1.5, Color(0.78, 0.2, 0.18), Color(0.96, 0.95, 0.9), true)
	for c in [["container_red", Color(0.75, 0.22, 0.18)], ["container_blue", Color(0.2, 0.4, 0.7)], ["container_yellow", Color(0.95, 0.72, 0.2)]]:
		container(c[0], c[1])
	hydrant()
	bus_stop()
	surfboard()
	casino_table()
	casino_table("blackjack_table", "Blackjack", "De dealer schudt zes kaartspellen tegelijk.")
	roulette_table()
	slot_machine()
	slot_machine("slot_flamingo", "flamingo", "Flamingo Fever", "Hij ruikt naar zonnebrand en wanhoop.")
	slot_machine("slot_tiki", "tiki", "Tiki Treasure", "De tiki kijkt je aan. Je kijkt terug. Je verliest.")
	party_button()
	car("car_teal", Color(0.02, 0.36, 0.38))
	car("car_red", Color(0.55, 0.04, 0.03))
	car("car_cream", Color(0.8, 0.68, 0.42))
	car("taxi", Color(0.95, 0.62, 0.02), "taxi")
	car("pickup_blue", Color(0.06, 0.16, 0.42), "pickup")
	flame_tree()
	dumpster()
	lifeguard_tower()
	pickup("pickup_coconut", "coconut")
	pickup("pickup_wallet", "wallet")
	pickup("pickup_bottle", "empty_bottle")


func palm(name: String, h: float, lean: Vector3, seed: int) -> void:
	rng.seed = seed
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	var trunk := []
	var crown := []
	var top := Kit.palm(trunk, crown, h, lean, rng)
	for i in 3:
		var a := TAU * i / 3 + 0.4
		Kit.blob(trunk, top + Vector3(cos(a) * 0.22, -0.28, sin(a) * 0.22), 0.14, Vector3.ONE, 0.1, Color(0.42, 0.3, 0.15), Color(0.5, 0.38, 0.2), rng, 6, 4)
	vmesh(b, trunk, false, "Trunk")
	for t in crown:  # crown vertices around its centre, for the sway shader
		for k in 3:
			t[k] -= top
	if not M.has("palm_sway"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://materials/palm_sway.gdshader")
		ResourceSaver.save(sm, "res://materials/palm_sway.tres")
		sm.take_over_path("res://materials/palm_sway.tres")
		M["palm_sway"] = sm
	mesh(b, Kit.build(crown, M.palm_sway), top, Vector3.ZERO, "Crown")
	col_cyl(b, 0.28, 3.0, Vector3(0, 1.5, 0))
	save_scene(b, P + name + ".tscn")


func bush(name: String, seed: int, flowers: bool) -> void:
	rng.seed = seed
	var b := Node3D.new()
	b.name = name.to_pascal_case()
	var t := []
	var g1 := Color(0.18, 0.47, 0.2)
	var g2 := Color(0.32, 0.62, 0.25)
	Kit.blob(t, Vector3(0, 0.45, 0), 0.6, Vector3(1.1, 0.8, 1.0), 0.25, g1, g2, rng)
	Kit.blob(t, Vector3(0.5, 0.35, 0.2), 0.45, Vector3.ONE, 0.25, g1, g2, rng)
	Kit.blob(t, Vector3(-0.45, 0.3, -0.1), 0.42, Vector3.ONE, 0.25, g1, g2, rng)
	if flowers:
		for i in 12:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a) * 0.6, 0.4 + rng.randf() * 0.4, sin(a) * 0.5)
			Kit.blob(t, p, 0.08, Vector3.ONE, 0.1, Color(1, 0.4, 0.6), Color(1, 0.8, 0.3), rng, 5, 3)
	vmesh(b, t)
	save_scene(b, P + name + ".tscn")


func rock(name: String, seed: int, size: float) -> void:
	rng.seed = seed
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	var t := []
	Kit.blob(t, Vector3(0, size * 0.3, 0), size, Vector3(1.3, 0.75, 1.0), 0.3, Color(0.5, 0.48, 0.46), Color(0.64, 0.61, 0.57), rng, 7, 4)
	var mi := vmesh(b, t)
	collider(b, mi.mesh.create_convex_shape(), Vector3.ZERO)
	save_scene(b, P + name + ".tscn")


func street_lamp() -> void:
	var b := StaticBody3D.new()
	b.name = "StreetLamp"
	cyl(b, 0.2, 0.24, 0.5, 8, Vector3(0, 0.25, 0), M.lamp_green, false, "Base")
	cyl(b, 0.07, 0.1, 4.2, 8, Vector3(0, 2.1, 0), M.lamp_green, false, "Pole")
	box(b, Vector3(0.07, 0.07, 0.95), Vector3(0, 4.15, 0.45), M.lamp_green, false, Vector3.ZERO, "Arm")
	cyl(b, 0.1, 0.34, 0.28, 8, Vector3(0, 4.05, 0.9), M.lamp_green, false, "Shade")
	sph(b, 0.15, Vector3(0, 3.88, 0.9), M.lamp_glow, "Bulb")
	col_cyl(b, 0.2, 4.2, Vector3(0, 2.1, 0))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 3.6, 0.9)
	light.light_color = Color(1, 0.78, 0.5)
	light.light_energy = 1.8
	light.omni_range = 11.0
	light.visible = false
	add(b, light, "Light")
	light.add_to_group("night_lights", true)
	save_scene(b, P + "street_lamp.tscn")


func bench() -> void:
	var b := StaticBody3D.new()
	b.name = "Bench"
	for z in [-0.12, 0.04, 0.2]:
		box(b, Vector3(1.8, 0.05, 0.13), Vector3(0, 0.46, z), M.wood_light, false, Vector3.ZERO, "Slat")
	for y in [0.68, 0.84]:
		box(b, Vector3(1.8, 0.12, 0.04), Vector3(0, y, -0.27), M.wood_light, false, Vector3(-0.2, 0, 0), "BackSlat")
	for x in [-0.75, 0.75]:
		box(b, Vector3(0.06, 0.45, 0.5), Vector3(x, 0.22, 0.0), M.metal_dark, false, Vector3.ZERO, "Leg")
		box(b, Vector3(0.06, 0.5, 0.06), Vector3(x, 0.72, -0.28), M.metal_dark, false, Vector3(-0.2, 0, 0), "BackLeg")
		box(b, Vector3(0.07, 0.05, 0.45), Vector3(x, 0.62, 0.0), M.metal_dark, false, Vector3.ZERO, "Armrest")
	col_box(b, Vector3(1.9, 0.9, 0.6), Vector3(0, 0.45, -0.03))
	save_scene(b, P + "bench.tscn")


func trash_bin() -> void:
	var b := StaticBody3D.new()
	b.name = "TrashBin"
	cyl(b, 0.27, 0.24, 0.8, 8, Vector3(0, 0.4, 0), M.lamp_green, true, "Bin")
	cyl(b, 0.3, 0.3, 0.06, 8, Vector3(0, 0.82, 0), M.metal_dark, false, "Rim")
	cyl(b, 0.05, 0.22, 0.12, 8, Vector3(0, 0.91, 0), M.metal_dark, false, "Lid")
	save_scene(b, P + "trash_bin.tscn")


func parasol(name: String, col: Color) -> void:
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	cyl(b, 0.03, 0.03, 2.5, 6, Vector3(0, 1.25, 0), M.fabric_white, false, "Pole")
	var t := []
	Kit.cone(t, Vector3(0, 2.6, 0), Vector3(0, 2.15, 0), 1.5, 8, col, Color(0.97, 0.96, 0.92))
	vmesh(b, t, true, "Canopy")
	sph(b, 0.06, Vector3(0, 2.63, 0), M.fabric_white, "Finial")
	col_cyl(b, 0.06, 2.5, Vector3(0, 1.25, 0))
	save_scene(b, P + name + ".tscn")


func lounger() -> void:
	var b := StaticBody3D.new()
	b.name = "Lounger"
	box(b, Vector3(0.7, 0.07, 1.3), Vector3(0, 0.3, 0.25), M.fabric_white, false, Vector3.ZERO, "Seat")
	box(b, Vector3(0.7, 0.07, 0.7), Vector3(0, 0.52, -0.62), M.fabric_white, false, Vector3(-0.65, 0, 0), "Back")
	box(b, Vector3(0.62, 0.04, 1.2), Vector3(0, 0.35, 0.25), M.fabric_teal, false, Vector3.ZERO, "Cushion")
	for x in [-0.3, 0.3]:
		for z in [-0.35, 0.8]:
			box(b, Vector3(0.05, 0.28, 0.05), Vector3(x, 0.14, z), M.fabric_white, false, Vector3.ZERO, "Leg")
	col_box(b, Vector3(0.7, 0.6, 1.9), Vector3(0, 0.3, 0.0))
	save_scene(b, P + "lounger.tscn")


func fence() -> void:
	var b := StaticBody3D.new()
	b.name = "Fence"
	var t := []
	var white := Color(0.95, 0.94, 0.9)
	for x in [-1.0, 1.0]:
		Kit.box(t, Vector3(x, 0.5, 0), Vector3(0.1, 1.0, 0.1), white)
	for y in [0.3, 0.7]:
		Kit.box(t, Vector3(0, y, -0.04), Vector3(2.0, 0.08, 0.04), white)
	for i in 8:
		var x := -0.875 + i * 0.25
		Kit.box(t, Vector3(x, 0.42, 0.0), Vector3(0.08, 0.84, 0.03), white)
		Kit.box(t, Vector3(x, 0.86, 0.0), Vector3(0.05, 0.05, 0.03), white, Basis(Vector3.BACK, PI / 4))
	vmesh(b, t)
	col_box(b, Vector3(2.0, 1.0, 0.12), Vector3(0, 0.5, 0))
	save_scene(b, P + "fence.tscn")


func bollard() -> void:
	var b := StaticBody3D.new()
	b.name = "Bollard"
	cyl(b, 0.14, 0.16, 0.55, 8, Vector3(0, 0.275, 0), M.metal_dark, true, "Post")
	cyl(b, 0.22, 0.22, 0.08, 8, Vector3(0, 0.55, 0), M.metal_dark, false, "Cap")
	save_scene(b, P + "bollard.tscn")


func crate() -> void:
	var b := StaticBody3D.new()
	b.name = "Crate"
	var t := []
	var light := Color(0.8, 0.62, 0.42)
	var dark := Color(0.6, 0.44, 0.28)
	Kit.box(t, Vector3(0, 0.45, 0), Vector3(0.88, 0.88, 0.88), light)
	for y in [0.06, 0.84]:
		Kit.box(t, Vector3(0, y, 0), Vector3(0.92, 0.12, 0.92), dark)
	for x in [-0.42, 0.42]:
		for z in [-0.42, 0.42]:
			Kit.box(t, Vector3(x, 0.45, z), Vector3(0.1, 0.9, 0.1), dark)
	vmesh(b, t)
	col_box(b, Vector3(0.92, 0.9, 0.92), Vector3(0, 0.45, 0))
	save_scene(b, P + "crate.tscn")


func barrel() -> void:
	var b := StaticBody3D.new()
	b.name = "Barrel"
	cyl(b, 0.3, 0.3, 0.9, 10, Vector3(0, 0.45, 0), M.fabric_teal, true, "Body")
	for y in [0.15, 0.75]:
		cyl(b, 0.31, 0.31, 0.06, 10, Vector3(0, y, 0), M.metal_dark, false, "Ring")
	save_scene(b, P + "barrel.tscn")


func planter() -> void:
	var b := StaticBody3D.new()
	b.name = "PlanterPalm"
	box(b, Vector3(1.3, 0.55, 1.3), Vector3(0, 0.275, 0), M.plaster_white, true, Vector3.ZERO, "Planter")
	box(b, Vector3(1.1, 0.05, 1.1), Vector3(0, 0.55, 0), M.wood_dark, false, Vector3.ZERO, "Soil")
	place(b, P + "palm_tree_c.tscn", Vector3(0, 0.5, 0), 0.0, 0.7, "Palm")
	save_scene(b, P + "planter_palm.tscn")


## Desk + sign of a business you can buy. Built inline (not a prop scene)
## because each one has its own title and BusinessDesk settings.
func business_desk(parent: Node, id: String, title_text: String, pos: Vector3, rot_y: float) -> void:
	var b: StaticBody3D = add(parent, StaticBody3D.new(), "Desk_" + id)
	b.position = pos
	b.rotation.y = rot_y
	box(b, Vector3(1.0, 1.05, 0.55), Vector3(0, 0.525, 0), M.wood_dark, true, Vector3.ZERO, "Desk")
	box(b, Vector3(1.1, 0.06, 0.65), Vector3(0, 1.08, 0), M.gold, false, Vector3.ZERO, "Top")
	box(b, Vector3(0.6, 0.04, 0.4), Vector3(0.1, 1.12, 0), M.fabric_white, false, Vector3(0, 0.2, 0), "Papers")
	for x in [-0.45, 0.45]:
		cyl(b, 0.04, 0.04, 1.4, 6, Vector3(x, 1.75, -0.2), M.metal_dark, false, "Pole")
	box(b, Vector3(1.6, 0.75, 0.06), Vector3(0, 2.6, -0.2), M.plaster_teal, false, Vector3.ZERO, "Board")
	box(b, Vector3(1.66, 0.04, 0.08), Vector3(0, 2.99, -0.2), M.gold, false, Vector3.ZERO, "BoardTrim")
	SignFit.fit(label(b, title_text, Vector3(0, 2.76, -0.16), 30, Color(1, 0.97, 0.9), true, Vector3.ZERO, "Title"), 1.45, 0.3)
	box(b, Vector3(1.4, 0.015, 0.01), Vector3(0, 2.58, -0.165), M.gold, false, Vector3.ZERO, "Divider")
	SignFit.fit(label(b, "TE KOOP", Vector3(0, 2.41, -0.16), 22, Color(1, 0.85, 0.35), true, Vector3.ZERO, "Status"), 1.45, 0.24)
	interactable(b, DeskI, {"business_id": id})


func sign_prop() -> void:
	var b := StaticBody3D.new()
	b.name = "Sign"
	b.set_script(SignScript)
	for x in [-0.95, 0.95]:
		cyl(b, 0.06, 0.06, 2.4, 6, Vector3(x, 1.2, 0), M.wood_dark, false, "Post")
	box(b, Vector3(2.3, 1.0, 0.1), Vector3(0, 1.8, 0), M.wood_light, false, Vector3.ZERO, "Board")
	SignFit.fit(label(b, "SIGN", Vector3(0, 1.8, 0.06), 40, Color(0.2, 0.12, 0.08), false), 2.1, 0.85)
	col_box(b, Vector3(2.3, 2.4, 0.15), Vector3(0, 1.2, 0))
	save_scene(b, P + "sign.tscn")


func boat(name: String, length: float, width: float, height: float, hull_col: Color, stripe: Color, cabin: bool) -> void:
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	var visual: Node3D = add(b, Node3D.new(), "Visual")
	visual.set_script(Bob)
	var t := []
	Kit.hull(t, length, width, height, hull_col, stripe, Color(0.72, 0.55, 0.36))
	var hull_node := vmesh(visual, t, false, "Hull")
	hull_node.position.y = -height * 0.45
	var deck := height * 0.55
	if cabin:
		box(visual, Vector3(2.0, 1.7, 2.4), Vector3(0, deck + 0.85, 1.2), M.plaster_white, false, Vector3.ZERO, "Cabin")
		box(visual, Vector3(2.3, 0.12, 2.8), Vector3(0, deck + 1.76, 1.2), M.plaster_teal, false, Vector3.ZERO, "CabinRoof")
		box(visual, Vector3(1.7, 0.6, 0.05), Vector3(0, deck + 1.2, -0.01), M.window_glass, false, Vector3.ZERO, "CabinWindow")
		cyl(visual, 0.05, 0.06, 4.0, 6, Vector3(0, deck + 2.5, -1.5), M.wood_dark, false, "Mast")
		box(visual, Vector3(2.0, 0.06, 0.06), Vector3(0, deck + 3.6, -1.5), M.wood_dark, false, Vector3.ZERO, "Spar")
		label(visual, "LA SUERTE", Vector3(0, deck - 0.25, length * 0.5 + 0.02), 40, Color(0.97, 0.95, 0.9))
	else:
		box(visual, Vector3(0.35, 0.6, 0.35), Vector3(0, deck + 0.15, length * 0.5 + 0.1), M.metal_dark, false, Vector3.ZERO, "Motor")
		for z in [-0.6, 0.6]:
			box(visual, Vector3(width * 0.85, 0.06, 0.3), Vector3(0, deck + 0.05, z), M.wood_light, false, Vector3.ZERO, "Seat")
	col_box(b, Vector3(width, height + 0.6, length), Vector3(0, deck * 0.5, 0))
	save_scene(b, P + name + ".tscn")


func container(name: String, col: Color) -> void:
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	var t := []
	Kit.box(t, Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.44), col)
	var rib := col.darkened(0.15)
	for i in 19:
		var x := -2.7 + i * 0.3
		for z in [-1.24, 1.24]:
			Kit.box(t, Vector3(x, 1.3, z), Vector3(0.1, 2.4, 0.06), rib)
	for x in [-3.0, 3.0]:
		Kit.box(t, Vector3(x, 1.3, 0), Vector3(0.08, 2.6, 2.44), col.darkened(0.3))
	vmesh(b, t)
	col_box(b, Vector3(6.0, 2.6, 2.5), Vector3(0, 1.3, 0))
	save_scene(b, P + name + ".tscn")


func hydrant() -> void:
	var b := StaticBody3D.new()
	b.name = "Hydrant"
	cyl(b, 0.13, 0.15, 0.6, 8, Vector3(0, 0.3, 0), M.fabric_red, true, "Body")
	sph(b, 0.14, Vector3(0, 0.62, 0), M.fabric_red, "Cap")
	cyl(b, 0.05, 0.05, 0.4, 6, Vector3(0, 0.4, 0), M.gold, false, "Nozzles", Vector3(0, 0, PI / 2))
	save_scene(b, P + "hydrant.tscn")


func bus_stop() -> void:
	var b := StaticBody3D.new()
	b.name = "BusStop"
	for x in [-1.45, 1.45]:
		box(b, Vector3(0.08, 2.4, 0.08), Vector3(x, 1.2, -0.55), M.metal_dark, true, Vector3.ZERO, "Post")
	box(b, Vector3(3.2, 0.1, 1.5), Vector3(0, 2.45, -0.1), M.plaster_teal, false, Vector3(0.05, 0, 0), "Roof")
	box(b, Vector3(2.9, 1.8, 0.05), Vector3(0, 1.3, -0.6), M.glass, true, Vector3.ZERO, "BackPanel")
	box(b, Vector3(2.2, 0.06, 0.4), Vector3(0, 0.46, -0.35), M.wood_light, false, Vector3.ZERO, "Seat")
	box(b, Vector3(0.9, 0.5, 0.06), Vector3(1.0, 2.0, -0.56), M.fabric_yellow, false, Vector3.ZERO, "Timetable")
	label(b, "PARADA\nel bus komt nooit", Vector3(1.0, 2.0, -0.52), 14, Color(0.1, 0.1, 0.1))
	save_scene(b, P + "bus_stop.tscn")


func surfboard() -> void:
	var b := StaticBody3D.new()
	b.name = "Surfboard"
	var t := []
	Kit.box(t, Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.07), Color(0.98, 0.92, 0.7))
	Kit.box(t, Vector3(0, 1.0, 0), Vector3(0.12, 2.01, 0.075), Color(0.9, 0.3, 0.3))
	Kit.box(t, Vector3(0, 2.0, 0), Vector3(0.36, 0.12, 0.07), Color(0.98, 0.92, 0.7))
	vmesh(b, t)
	col_box(b, Vector3(0.5, 2.0, 0.1), Vector3(0, 1.0, 0))
	save_scene(b, P + "surfboard.tscn")


## Half-disc / half-ring slab curving towards +X from the flat edge at x = cx.
func d_slab(t: Array, cx: float, r0: float, r1: float, y0: float, y1: float, col: Color, segs := 18) -> void:
	for i in segs:
		var a0 := -PI / 2 + PI * i / segs
		var a1 := -PI / 2 + PI * (i + 1) / segs
		var o0 := Vector3(cx + cos(a0) * r1, 0, sin(a0) * r1)
		var o1 := Vector3(cx + cos(a1) * r1, 0, sin(a1) * r1)
		var n0 := Vector3(cx + cos(a0) * r0, 0, sin(a0) * r0)
		var n1 := Vector3(cx + cos(a1) * r0, 0, sin(a1) * r0)
		var up := Vector3(0, y1, 0)
		var dn := Vector3(0, y0, 0)
		Kit.quad(t, n0 + up, n1 + up, o1 + up, o0 + up, col, Vector3.UP)
		Kit.quad(t, n0 + dn, n1 + dn, o1 + dn, o0 + dn, col.darkened(0.3), Vector3.DOWN)
		var mid := (a0 + a1) / 2
		Kit.quad(t, o0 + dn, o1 + dn, o1 + up, o0 + up, col.darkened(0.08), Vector3(cos(mid), 0, sin(mid)))
		if r0 > 0.0:
			Kit.quad(t, n0 + dn, n1 + dn, n1 + up, n0 + up, col.darkened(0.15), -Vector3(cos(mid), 0, sin(mid)))
	for z in [-1.0, 1.0]:  # flat ends
		Kit.quad(t, Vector3(cx, y0, z * r0), Vector3(cx, y0, z * r1), Vector3(cx, y1, z * r1), Vector3(cx, y1, z * r0), col.darkened(0.12), Vector3.LEFT)


func flat_label(parent: Node, text: String, pos: Vector3, size: int, col: Color, yaw: float, px := 0.001) -> Label3D:
	var l := label(parent, text, pos, size, col)
	l.pixel_size = px
	l.outline_size = 0
	l.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2)
	return l


func table_light(b: Node, pos: Vector3, energy := 2.2) -> void:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation.x = -PI / 2
	l.light_color = Color(1, 0.9, 0.72)
	l.light_energy = energy
	l.spot_range = 4.0
	l.spot_angle = 48.0
	l.spot_attenuation = 0.6
	add(b, l, "TableLight")


## Blackjack: D-shaped table, dealer behind the flat edge (-Z), three boxes on
## the curve (+Z). Table, cards, chips and the game are built by BlackjackSeat.
func casino_table(file := "casino_table", game_name := "Blackjack (terras)",
		flavour := "Binnen is het vol, dus de croupier deelt buiten.") -> void:
	var b := StaticBody3D.new()
	b.name = file.to_pascal_case()
	table_light(b, Vector3(0, 2.9, -0.1), 1.6)
	var pts := PackedVector3Array()
	for i in 15:
		var a := -PI / 2 + PI * i / 14
		for y in [0.0, 0.97]:
			pts.append(Vector3(sin(a) * 1.27, y, -0.48 + cos(a) * 1.27))
	for x in [-1.27, 1.27]:
		for y in [0.0, 0.97]:
			pts.append(Vector3(x, y, -0.62))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	collider(b, shape, Vector3.ZERO)
	var g := Node3D.new()
	g.set_script(load("res://systems/casino/world/blackjack_seat.gd"))
	add(b, g, "Game")
	interactable(b, CasinoI, {"game_id": "blackjack", "game_name": game_name, "flavour_text": flavour})
	save_scene(b, P + file + ".tscn")


## Roulette: long table, wheel on the left (-X), betting layout on the right,
## croupier behind (-Z). Table, wheel, ball and layout are built by RouletteSeat.
func roulette_table() -> void:
	var b := StaticBody3D.new()
	b.name = "RouletteTable"
	table_light(b, Vector3(-0.9, 2.9, 0), 1.6)
	table_light(b, Vector3(0.4, 2.9, -0.1), 1.3)
	col_box(b, Vector3(3.0, 0.96, 1.5), Vector3(0, 0.48, 0))
	var g := Node3D.new()
	g.set_script(load("res://systems/casino/world/roulette_seat.gd"))
	add(b, g, "Game")
	interactable(b, CasinoI, {"game_id": "roulette", "game_name": "Roulette", "flavour_text": "Faites vos jeux."})
	save_scene(b, P + "roulette_table.tscn")


## Slot machine: collision + the game. The cabinet, reels, lever and lights
## are built by SlotSeat from its machine_theme (one scene per theme).
func slot_machine(file := "slot_machine", theme := "pobre", title := "Pobre Diablo", flavour := "Hij accepteert alleen munten uit 1987.") -> void:
	var b := StaticBody3D.new()
	b.name = file.to_pascal_case()
	col_box(b, Vector3(0.74, 2.2, 0.64), Vector3(0, 1.1, 0))
	var g := Node3D.new()
	g.set_script(load("res://systems/casino/world/slot_seat.gd"))
	g.set("machine_theme", theme)
	add(b, g, "Game")
	interactable(b, CasinoI, {"game_id": "slots", "game_name": "Gokkast '%s'" % title, "flavour_text": flavour})
	save_scene(b, P + file + ".tscn")


func party_button() -> void:
	var b := StaticBody3D.new()
	b.name = "PartyButton"
	cyl(b, 0.25, 0.3, 1.0, 8, Vector3(0, 0.5, 0), M.plaster_white, true, "Pedestal")
	cyl(b, 0.18, 0.2, 0.08, 8, Vector3(0, 1.04, 0), M.metal_dark, false, "Ring")
	sph(b, 0.15, Vector3(0, 1.08, 0), M.fabric_red, "Button", Vector3(1, 0.6, 1))
	label(b, "NIET DRUKKEN", Vector3(0, 0.75, 0.31), 16, Color(0.8, 0.1, 0.1))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 3.0, 0)
	light.light_color = Color(1, 0.2, 0.8)
	light.light_energy = 4.0
	light.omni_range = 9.0
	light.visible = false
	add(b, light, "PartyLight")
	var it := interactable(b, SwitchI, {"on_prompt": "Op de knop drukken", "off_prompt": "Nog een keer drukken",
		"on_message": "Er gebeurt iets roze. Je voelt je schuldig.", "off_message": "Het feest is voorbij."})
	it.set("target", light)
	save_scene(b, P + "party_button.tscn")


func pickup(name: String, id: String) -> void:
	var b := Area3D.new()
	b.name = name.to_pascal_case()
	match id:
		"coconut":
			sph(b, 0.15, Vector3(0, 0.14, 0), M.wood, "Coconut", Vector3(1, 0.9, 1), 7, 4)
		"wallet":
			box(b, Vector3(0.2, 0.04, 0.12), Vector3(0, 0.02, 0), M.wood_dark, false, Vector3.ZERO, "Wallet")
		"empty_bottle":
			cyl(b, 0.04, 0.045, 0.22, 6, Vector3(0, 0.11, 0), M.palm_leaf, false, "Bottle")
			cyl(b, 0.015, 0.03, 0.08, 6, Vector3(0, 0.26, 0), M.palm_leaf, false, "Neck")
	var s := SphereShape3D.new()
	s.radius = 0.3
	collider(b, s, Vector3(0, 0.15, 0))
	interactable(b, PickupI, {"item": load("res://data/items/%s.tres" % id)})
	save_scene(b, P + name + ".tscn")


## Buildings of Palm Bay. Lower-town houses face the curving coast road, the
## Barrio Alto houses face the Calle Alta: their yaw follows the street.
func place_buildings(root: Node) -> void:
	var bld: Node3D = add(root, Node3D.new(), "Buildings")
	place(bld, B + "casino.tscn", Vector3(0, 0, -21), 0, 1, "Casino")
	place(bld, B + "shop.tscn", Vector3(-27, 0, -12.5), 0, 1, "Shop")
	place(bld, B + "apartment.tscn", Vector3(25, 0, -14), 0, 1, "Apartment")
	place(bld, B + "weapon_shop.tscn", Vector3(-26, 0, -22.5), PI / 2)
	place(bld, B + "harbor_shed.tscn", Vector3(55.5, 0, -14), 0)
	place(bld, B + "house_lilac.tscn", Vector3(-44, 0, -25.5), PI / 2)
	place(bld, B + "tiki_bar.tscn", Vector3(-44, beach_y(18.5), 18.5), 0)
	for h in [["house_blue", -47.5], ["house_coral", 45.0]]:  # 1.8 m front yard
		var x: float = h[1]
		var yaw := road_yaw(x)
		var front := road_at(x, -ROAD_HW - WALK - 1.8)
		var n := place(bld, B + h[0] + ".tscn", front - Basis(Vector3.UP, yaw) * Vector3(0, 0, 3.5), yaw)
		_houses.append(n)
	for h in [["house_yellow", -30.0], ["house_mint", -8.0], ["house_teal", 12.0]]:
		var x: float = h[1]
		var yaw := poly_yaw(_alta, x)
		var edge := Vector3(x, HA, poly_z(_alta, x) - ALTA_HW - ALTA_WALK - 1.2)
		var n := place(bld, B + h[0] + ".tscn", edge - Basis(Vector3.UP, yaw) * Vector3(0, 0, 3.5), yaw)
		_houses.append(n)


var _houses: Array[Node3D] = []


## Garden paths from the doors to the sidewalk, picket fences and greenery.
func yards_and_greenery(root: Node) -> void:
	var g: StaticBody3D = add(root, StaticBody3D.new(), "Yards")
	var props: Node3D = add(root, Node3D.new(), "Greenery")
	for h in _houses:
		var up := h.position.y > 1.0
		var path := []
		var door := h.transform * Vector3(-1.76, 0, 3.5)
		var out := h.transform.basis * Vector3(0, 0, 1)
		Kit.box(path, door + out * 0.85 + Vector3(0, 0.035, 0), Vector3(1.3, 0.07, 1.8), Color.WHITE, h.transform.basis)
		mesh(g, Kit.build(path, M.paving), Vector3.ZERO, Vector3.ZERO, "Path")
		if up:  # Barrio Alto: low hedge and a flower box per house
			var hedge := []
			rng.seed = int(h.position.x * 10)
			for lx in [-3.8, -3.1, -0.4, 0.4, 1.2, 2.0, 2.8, 3.6]:
				Kit.blob(hedge, h.transform * Vector3(lx, 0.35, 4.3), 0.45, Vector3(1.2, 0.8, 0.8), 0.2, Color(0.1, 0.34, 0.12), Color(0.16, 0.45, 0.16), rng, 6, 3)
			vmesh(g, hedge, false, "Hedge")
		else:
			for lx in [-5.0, -3.0, 3.0, 5.0]:
				var f := place(props, P + "fence.tscn", h.transform * Vector3(lx, 0, 4.5), h.rotation.y)
				f.position.y = 0.0
	# paths of the shop, apartment block and weapon shop
	for p in [[Vector3(-29.8, 0.035, -8.3), Vector3(3, 0.07, 1.0)], [Vector3(25, 0.035, -8.2), Vector3(2.5, 0.07, 1.8)]]:
		box(g, p[1], p[0], M.paving, false, Vector3.ZERO, "Path")
	rng.seed = 77
	var palms := ["palm_tree_a.tscn", "palm_tree_b.tscn", "palm_tree_c.tscn"]
	# lower town: front yards, corners, behind the shops
	for p in [Vector2(-36.5, -11.0), Vector2(17.8, -10.0), Vector2(-53, -19), Vector2(52.5, -4.6),
			Vector2(-40.5, -16.5), Vector2(-58, -24), Vector2(-61, -18), Vector2(13.2, -24.0)]:
		put(props, palms[rng.randi() % 3], p.x, p.y, rng.randf() * TAU, 1.0, "", 0.0)
	for p in [Vector2(-38.6, -10.4), Vector2(18.4, -9.4), Vector2(13.0, -16), Vector2(-49.5, -21.5), Vector2(-57.5, -15.5),
			Vector2(40.0, -14.0), Vector2(-33, -19.6)]:
		put(props, "bush_flowers.tscn" if rng.randf() > 0.5 else "bush.tscn", p.x, p.y, rng.randf() * TAU, 1.0, "", 0.0)
	for p in [Vector2(-34.5, -16.0), Vector2(-57.0, -18.0), Vector2(44.0, -26.0), Vector2(-52.0, -28.5)]:
		put(props, "flame_tree.tscn", p.x, p.y, rng.randf() * TAU, rng.randf_range(0.9, 1.15), "", 0.0)
	# Barrio Alto: between and behind the houses, the little park by the water tower
	for p in [Vector2(-19.5, -46), Vector2(1.8, -46.5), Vector2(-42.0, -45.0), Vector2(21.0, -43.5), Vector2(33.0, -42.5)]:
		put(props, "flame_tree.tscn", p.x, p.y, rng.randf() * TAU, rng.randf_range(0.95, 1.2), "", 0.0)
	for p in [Vector2(-48, -42), Vector2(-37.5, -49), Vector2(-23, -50.5), Vector2(-14.5, -49.5), Vector2(6, -51), Vector2(19.5, -51),
			Vector2(32, -49), Vector2(40, -45), Vector2(46, -40), Vector2(52, -44), Vector2(-62, -42), Vector2(-64, -33)]:
		put(props, palms[rng.randi() % 3], p.x, p.y, rng.randf() * TAU, rng.randf_range(0.9, 1.25), "", 0.0)
	for p in [Vector2(-45, -41.5), Vector2(-22.5, -42.5), Vector2(-15.5, -42.5), Vector2(2.5, -43.0), Vector2(38.5, -41.0),
			Vector2(44, -36), Vector2(50, -38), Vector2(-60.5, -40.5), Vector2(25, -50), Vector2(-30, -51)]:
		put(props, "bush_flowers.tscn" if rng.randf() > 0.4 else "bush.tscn", p.x, p.y, rng.randf() * TAU, rng.randf_range(0.9, 1.4), "", 0.0)
	for b in [[Vector2(23.5, -42.6), 0.0], [Vector2(31, -42.6), 0.0]]:  # park benches
		put(props, "bench.tscn", b[0].x, b[0].y, b[1], 1.0, "", 0.05)


func car(name: String, col: Color, kind := "car") -> void:
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	var t := []
	var pickup := kind == "pickup"
	var L := 4.7 if pickup else 3.9
	var dark := Color(0.04, 0.04, 0.05)
	var glass := Color(0.05, 0.09, 0.13)
	var trim := Color(0.16, 0.16, 0.17)
	var lift := 0.1 if pickup else 0.0
	Kit.bevel_box(t, Vector3(0, 0.62 + lift, 0), Vector3(1.74, 0.56, L), 0.1, col)  # body
	Kit.box(t, Vector3(0, 0.36 + lift, 0), Vector3(1.66, 0.16, L - 0.6), dark)  # underbody
	for s in [-1.0, 1.0]:
		Kit.bevel_box(t, Vector3(0, 0.42 + lift, s * (L / 2 + 0.02)), Vector3(1.78, 0.2, 0.16), 0.05, trim)  # bumpers
		Kit.box(t, Vector3(s * 0.875, 0.66 + lift, 0.0), Vector3(0.02, 0.05, L - 1.0), trim)  # rub strip
	for x in [-0.6, 0.6]:
		Kit.box(t, Vector3(x, 0.74 + lift, L / 2 + 0.005), Vector3(0.32, 0.13, 0.02), Color(1.0, 0.95, 0.7))
		Kit.box(t, Vector3(x, 0.76 + lift, -L / 2 - 0.005), Vector3(0.3, 0.12, 0.02), Color(0.7, 0.03, 0.03))
	Kit.box(t, Vector3(0, 0.62 + lift, L / 2 + 0.005), Vector3(0.62, 0.14, 0.02), dark)  # grille
	Kit.box(t, Vector3(0, 0.45 + lift, L / 2 + 0.11), Vector3(0.42, 0.11, 0.02), Color(0.9, 0.9, 0.85))  # plate
	# cabin: glass trapezoid with a painted roof and pillars
	var c0 := 0.0 if pickup else -1.05
	var c1 := 1.25 if pickup else 0.95
	var y0 := 0.9 + lift
	var y1 := 1.42 + lift
	var r0 := c0 + (0.08 if pickup else 0.3)
	var r1 := c1 - 0.5
	var A := Vector3(-0.82, y0, c0)
	var Bv := Vector3(0.82, y0, c0)
	var C := Vector3(0.82, y0, c1)
	var D := Vector3(-0.82, y0, c1)
	var E := Vector3(-0.72, y1, r0)
	var F := Vector3(0.72, y1, r0)
	var G := Vector3(0.72, y1, r1)
	var H := Vector3(-0.72, y1, r1)
	Kit.quad(t, D, C, G, H, glass, Vector3(0, 0.6, 1))
	Kit.quad(t, A, Bv, F, E, glass, Vector3(0, 0.5, -1))
	Kit.quad(t, A, D, H, E, glass, Vector3.LEFT)
	Kit.quad(t, Bv, C, G, F, glass, Vector3.RIGHT)
	Kit.bevel_box(t, Vector3(0, y1 + 0.03, (r0 + r1) / 2), Vector3(1.46, 0.07, r1 - r0 + 0.04), 0.02, col)
	for s in [-1.0, 1.0]:  # A, B and C pillars
		for pr in [[Vector3(s * 0.82, y0, c1), Vector3(s * 0.72, y1, r1)], [Vector3(s * 0.82, y0, c0), Vector3(s * 0.72, y1, r0)],
				[Vector3(s * 0.8, y0, (c0 + c1) / 2), Vector3(s * 0.72, y1, (r0 + r1) / 2)]]:
			var a: Vector3 = pr[0]
			var e: Vector3 = pr[1]
			var dir := (e - a).normalized()
			var axis := Vector3.UP.cross(dir)
			Kit.box(t, (a + e) / 2 + Vector3(s * 0.012, 0, 0), Vector3(0.05, a.distance_to(e) + 0.03, 0.09), col, Basis(axis.normalized(), Vector3.UP.angle_to(dir)))
		Kit.box(t, Vector3(s * 0.93, y0 + 0.08, c1 - 0.15), Vector3(0.12, 0.09, 0.14), col)  # mirror
	if pickup:  # load bed with side walls and a tailgate
		Kit.box(t, Vector3(0, y0 + 0.02, (-L / 2 + c0) / 2), Vector3(1.6, 0.04, L / 2 + c0 - 0.1), trim)
		for s in [-1.0, 1.0]:
			Kit.box(t, Vector3(s * 0.83, y0 + 0.17, (-L / 2 + c0) / 2), Vector3(0.08, 0.34, c0 + L / 2), col)
		Kit.box(t, Vector3(0, y0 + 0.17, -L / 2 + 0.04), Vector3(1.74, 0.34, 0.08), col)
		Kit.box(t, Vector3(0, y0 + 0.2, c0 + 0.02), Vector3(1.6, 0.4, 0.05), trim)
	if kind == "taxi":
		Kit.bevel_box(t, Vector3(0, y1 + 0.14, (r0 + r1) / 2), Vector3(0.5, 0.16, 0.24), 0.03, Color(0.95, 0.95, 0.9))
		for s in [-1.0, 1.0]:
			Kit.box(t, Vector3(s * 0.877, 0.62, 0.0), Vector3(0.01, 0.14, 2.6), Color(0.05, 0.05, 0.05))  # checker band
	vmesh(b, t, false, "Body")
	if kind == "taxi":
		for s in [-1.0, 1.0]:
			label(b, "TAXI", Vector3(0, y1 + 0.14, (r0 + r1) / 2 + s * 0.125), 22, Color(0.1, 0.1, 0.1), false, Vector3(0, 0 if s > 0 else PI, 0), "Sign")
	for sx in [-0.8, 0.8]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx, 0.34, sz * (L / 2 - 0.78))
			mesh(b, cmesh(0.34, 0.34, 0.24, 12, M.black), p, Vector3(0, 0, PI / 2), "Wheel")
			mesh(b, cmesh(0.19, 0.19, 0.25, 8, M.blade), p, Vector3(0, 0, PI / 2), "Hub")
	col_box(b, Vector3(1.8, 1.35 + lift, L + 0.1), Vector3(0, 0.75, 0))
	save_scene(b, P + name + ".tscn")


## Flamboyant: the flame tree with its wide red umbrella crown.
func flame_tree() -> void:
	rng.seed = 4242
	var b := StaticBody3D.new()
	b.name = "FlameTree"
	var t := []
	var bark := Color(0.24, 0.16, 0.1)
	Kit.box(t, Vector3(0, 1.0, 0), Vector3(0.34, 2.0, 0.34), bark)
	Kit.box(t, Vector3(0, 0.08, 0), Vector3(0.6, 0.16, 0.6), bark.darkened(0.2))
	var tips := []
	for i in 5:
		var a := TAU * i / 5 + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a) * 0.85, 1.0, sin(a) * 0.85).normalized()
		var from := Vector3(0, 1.8, 0)
		var len := rng.randf_range(1.4, 1.9)
		var axis := Vector3.UP.cross(dir)
		Kit.box(t, from + dir * len / 2, Vector3(0.16, len, 0.16), bark, Basis(axis.normalized(), Vector3.UP.angle_to(dir)))
		tips.append(from + dir * len)
	var red := Color(0.7, 0.05, 0.02)
	var orange := Color(0.85, 0.22, 0.03)
	var leaf := Color(0.1, 0.32, 0.08)
	for p in tips:
		Kit.blob(t, p + Vector3(0, 0.25, 0), rng.randf_range(1.0, 1.25), Vector3(1.35, 0.5, 1.35), 0.22, red, orange, rng, 8, 4)
		Kit.blob(t, p + Vector3(0, -0.05, 0), 0.9, Vector3(1.3, 0.35, 1.3), 0.2, leaf, leaf.lightened(0.1), rng, 7, 3)
	Kit.blob(t, Vector3(0, 3.35, 0), 1.4, Vector3(1.3, 0.55, 1.3), 0.2, orange, red, rng, 8, 4)
	vmesh(b, t, false, "Tree")
	col_cyl(b, 0.25, 2.0, Vector3(0, 1.0, 0))
	save_scene(b, P + "flame_tree.tscn")


func dumpster() -> void:
	var b := StaticBody3D.new()
	b.name = "Dumpster"
	var t := []
	var g := Color(0.05, 0.22, 0.12)
	Kit.bevel_box(t, Vector3(0, 0.66, 0), Vector3(1.9, 1.0, 1.1), 0.05, g)
	Kit.box(t, Vector3(0, 1.17, 0), Vector3(1.98, 0.06, 1.18), g.darkened(0.3))
	Kit.box(t, Vector3(0, 1.24, -0.04), Vector3(1.92, 0.05, 1.1), Color(0.06, 0.06, 0.07), Basis(Vector3.RIGHT, -0.1))
	for sx in [-0.8, 0.8]:
		for sz in [-0.4, 0.4]:
			Kit.box(t, Vector3(sx, 0.08, sz), Vector3(0.1, 0.16, 0.16), Color(0.05, 0.05, 0.05))
	Kit.box(t, Vector3(0, 0.75, 0.56), Vector3(1.2, 0.3, 0.01), Color(0.85, 0.85, 0.8))
	vmesh(b, t, false, "Body")
	label(b, "NO TIRAR\nCOCODRILOS", Vector3(0, 0.75, 0.57), 18, Color(0.1, 0.1, 0.1), false, Vector3.ZERO, "Note")
	col_box(b, Vector3(1.95, 1.25, 1.15), Vector3(0, 0.63, 0))
	save_scene(b, P + "dumpster.tscn")


## Lifeguard tower on stilts (red and white, with a flag).
func lifeguard_tower() -> void:
	var b := StaticBody3D.new()
	b.name = "LifeguardTower"
	var t := []
	var white := Color(0.92, 0.92, 0.88)
	var red := Color(0.75, 0.06, 0.05)
	for sx in [-0.9, 0.9]:
		for sz in [-0.9, 0.9]:
			Kit.box(t, Vector3(sx, 1.0, sz), Vector3(0.14, 2.2, 0.14), white)
			col_box(b, Vector3(0.16, 2.2, 0.16), Vector3(sx, 1.0, sz))
	Kit.box(t, Vector3(0, 2.1, 0), Vector3(2.4, 0.12, 2.4), white)
	Kit.box(t, Vector3(0, 2.65, -0.85), Vector3(1.9, 1.0, 0.08), red)
	for sx in [-0.95, 0.95]:
		Kit.box(t, Vector3(sx, 2.65, -0.3), Vector3(0.08, 1.0, 1.2), red)
		Kit.box(t, Vector3(sx, 3.15, 0.55), Vector3(0.08, 0.08, 0.9), white)
	Kit.box(t, Vector3(0, 2.55, 0.9), Vector3(1.9, 0.08, 0.08), white)  # front rail
	Kit.box(t, Vector3(0, 3.42, -0.1), Vector3(2.4, 0.1, 2.0), white, Basis(Vector3.RIGHT, -0.12))  # roof
	for i in 7:  # ladder
		Kit.box(t, Vector3(0, 0.25 + i * 0.28, 1.45 - i * 0.07), Vector3(0.6, 0.05, 0.1), white)
	for sx in [-0.32, 0.32]:
		Kit.box(t, Vector3(sx, 1.05, 1.25), Vector3(0.06, 2.3, 0.06), white, Basis(Vector3.RIGHT, 0.24))
	Kit.box(t, Vector3(1.05, 3.9, 0.9), Vector3(0.04, 1.6, 0.04), white)
	Kit.box(t, Vector3(1.32, 4.45, 0.9), Vector3(0.5, 0.32, 0.01), red)
	Kit.box(t, Vector3(1.32, 4.45, 0.9), Vector3(0.5, 0.1, 0.012), Color(0.95, 0.8, 0.1))
	vmesh(b, t, true, "Tower")
	col_box(b, Vector3(2.4, 0.15, 2.4), Vector3(0, 2.1, 0))
	save_scene(b, P + "lifeguard_tower.tscn")


func make_npc() -> void:
	var b := CharacterBody3D.new()
	b.name = "Npc"
	b.set_script(NpcScript)
	b.collision_mask = 1  # walks through doors (layer 2); see door()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.9
	collider(b, shape, Vector3(0, 0.95, 0))
	add(b, Node3D.new(), "Body")  # parts are built per NPC at runtime (npcs/npc_model.gd)
	var agent := NavigationAgent3D.new()
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.8
	agent.radius = 0.35
	agent.height = 1.8
	agent.avoidance_enabled = false  # cheap: no RVO; NPCs may brush past each other
	add(b, agent, "NavigationAgent3D")
	add(b, TalkI.new(), "Talk")
	save_scene(b, "res://npcs/npc.tscn")


# ---------------------------------------------------------------- buildings

func make_buildings() -> void:
	house("house_blue", M.plaster_blue, M.fabric_white, M.plaster_teal, "Er is niemand thuis.", "hip")
	house("house_yellow", M.plaster_yellow, M.plaster_teal, M.wood_dark, "Je hoort binnen een papegaai 'WEG!' roepen.", "flat")
	house("house_mint", M.plaster_mint, M.fabric_white, M.plaster_coral, "Op slot. Er hangt een briefje: 'Ben vissen'.", "gable")
	house("house_coral", M.plaster_coral, M.fabric_white, M.plaster_teal, "Op slot.", "hip")
	house("house_teal", M.plaster_teal, M.fabric_white, M.plaster_yellow, "Je klopt. Binnen zet iemand de tv harder.", "flat")
	house("house_lilac", M.plaster_lilac, M.plaster_white, M.plaster_teal, "Er staat 'NIET AANBELLEN, SIESTA' op de deur.", "gable")
	apartment()
	shop()
	casino()
	harbor_shed()
	tiki_bar()
	weapon_shop()


func house(name: String, wall: Material, shutter: Material, door_m: Material, msg: String, style := "gable") -> void:
	var W := 8.0
	var H := 4.4
	var D := 7.0
	var b := StaticBody3D.new()
	b.name = name.to_pascal_case()
	rng.seed = name.hash()
	box(b, Vector3(W, H, D), Vector3(0, H / 2, 0), wall, true, Vector3.ZERO, "Walls")
	box(b, Vector3(W + 0.12, 0.5, D + 0.12), Vector3(0, 0.25, 0), M.concrete, false, Vector3.ZERO, "Plinth")
	var wall_c := (wall as StandardMaterial3D).albedo_color.srgb_to_linear()
	var white := Color(0.96, 0.94, 0.89).srgb_to_linear()
	var t := []
	for sx in [-1.0, 1.0]:  # corner pilasters
		for sz in [-1.0, 1.0]:
			Kit.box(t, Vector3(sx * (W / 2 - 0.14), H / 2 + 0.25, sz * (D / 2 + 0.03)), Vector3(0.34, H - 0.5, 0.06), white)
			Kit.box(t, Vector3(sx * (W / 2 + 0.03), H / 2 + 0.25, sz * (D / 2 - 0.14)), Vector3(0.06, H - 0.5, 0.34), white)
	if style == "flat":
		flat_roof(b, t, W, H, D, wall_c, white, name)
	else:
		box(b, Vector3(W + 0.3, 0.22, D + 0.3), Vector3(0, H, 0), M.plaster_white, false, Vector3.ZERO, "Cornice")
		var r := []
		pitched_roof(r, W, H, D, style, wall_c, white)
		mesh(b, Kit.build(r, M.vertex_matte), Vector3.ZERO, Vector3.ZERO, "Roof")
	door(b, Vector3(-W * 0.22, 0, D / 2), 1.1, 2.3, door_m, true, msg)
	window(b, Vector3(W * 0.22, 2.0, D / 2), Vector3.BACK, 1.3, 1.4, shutter)
	for s in [-1.0, 1.0]:
		for z in [-1.5, 1.5]:
			window(b, Vector3(s * W / 2, 2.0, z), Vector3(s, 0, 0), 1.0, 1.3, shutter)
	for x in [-2.0, 2.0]:
		window(b, Vector3(x, 2.0, -D / 2), Vector3.FORWARD, 1.0, 1.3, shutter)
	# porch: tiled canopy on two posts, a step and a lamp by the door
	var px := -W * 0.22
	var tile := Color(0.78, 0.36, 0.22).srgb_to_linear()
	Kit.box(t, Vector3(px, 2.82, D / 2 + 0.62), Vector3(2.2, 0.08, 1.4), tile, Basis(Vector3.RIGHT, 0.18))
	Kit.box(t, Vector3(px, 2.7, D / 2 + 1.28), Vector3(2.2, 0.16, 0.06), white)
	for i in 6:
		Kit.box(t, Vector3(px, 2.95 - i * 0.045, D / 2 + 0.12 + i * 0.22), Vector3(2.22, 0.025, 0.05), tile.darkened(0.25), Basis(Vector3.RIGHT, 0.18))
	for sx in [-1.0, 1.0]:
		Kit.box(t, Vector3(px + sx * 1.0, 1.35, D / 2 + 1.22), Vector3(0.12, 2.7, 0.12), white)
	Kit.box(t, Vector3(px, 0.07, D / 2 + 0.55), Vector3(1.7, 0.14, 1.1), Color(0.55, 0.55, 0.53).srgb_to_linear())
	Kit.box(t, Vector3(px + 0.85, 2.0, D / 2 + 0.08), Vector3(0.16, 0.22, 0.16), Color(0.12, 0.13, 0.14))
	Kit.box(t, Vector3(px + 0.85, 2.0, D / 2 + 0.17), Vector3(0.1, 0.14, 0.02), Color(1.0, 0.85, 0.5))
	# house number
	var plate := label(b, str(3 + absi(name.hash()) % 40), Vector3(px - 0.85, 2.05, D / 2 + 0.04), 36, Color(0.1, 0.2, 0.5), false, Vector3.ZERO, "Number")
	plate.outline_size = 0
	Kit.box(t, Vector3(px - 0.85, 2.05, D / 2 + 0.02), Vector3(0.34, 0.24, 0.02), white)
	# side details: downpipe and an air conditioner
	Kit.box(t, Vector3(W / 2 - 0.12, H / 2, D / 2 + 0.07), Vector3(0.09, H, 0.09), Color(0.45, 0.45, 0.44).srgb_to_linear())
	var ac := Vector3(W / 2 + 0.3, 3.0, -0.2) if style != "flat" else Vector3(-W / 2 - 0.3, 3.0, 0.2)
	var acs := 1.0 if style != "flat" else -1.0
	Kit.box(t, ac, Vector3(0.55, 0.5, 0.85), Color(0.88, 0.88, 0.85).srgb_to_linear())
	Kit.box(t, ac + Vector3(acs * 0.28, 0, 0), Vector3(0.02, 0.36, 0.6), Color(0.3, 0.3, 0.3).srgb_to_linear())
	for sz in [-0.3, 0.3]:
		Kit.box(t, ac + Vector3(-acs * 0.18, -0.3, sz), Vector3(0.05, 0.12, 0.05), Color(0.3, 0.3, 0.3).srgb_to_linear())
	box(b, Vector3(1.4, 0.3, 0.3), Vector3(W * 0.22, 1.15, D / 2 + 0.2), M.wood_dark, false, Vector3.ZERO, "FlowerBox")
	for i in 6:
		Kit.blob(t, Vector3(W * 0.22 - 0.55 + i * 0.22, 1.36, D / 2 + 0.2), 0.12, Vector3.ONE, 0.2, Color(0.25, 0.55, 0.22), Color(1, 0.45, 0.6) if i % 2 else Color(1, 0.85, 0.3), rng, 5, 3)
	vmesh(b, t, false, "Details")
	save_scene(b, B + name + ".tscn")


## Tiled hip or gable roof with fascia, ridge cap and a chimney (vertex colours).
func pitched_roof(t: Array, W: float, H: float, D: float, style: String, wall_c: Color, white: Color) -> void:
	var tile := Color(0.78, 0.36, 0.22).srgb_to_linear()
	var row := Color(0.6, 0.24, 0.13).srgb_to_linear()
	var o := 0.5
	var xh := W / 2 + o
	var zh := D / 2 + o
	var ye := H + 0.12
	var rise := 2.6
	var yt := ye + rise
	var rh := xh - zh if style == "hip" else xh
	var slopes := []  # [eave a, eave b, ridge b, ridge a, outward hint]
	for sz in [-1.0, 1.0]:
		slopes.append([Vector3(-xh, ye, sz * zh), Vector3(xh, ye, sz * zh), Vector3(rh, yt, 0), Vector3(-rh, yt, 0), Vector3(0, 1, sz)])
	if style == "hip":
		for sx in [-1.0, 1.0]:
			slopes.append([Vector3(sx * xh, ye, -zh), Vector3(sx * xh, ye, zh), Vector3(sx * rh, yt, 0), Vector3(sx * rh, yt, 0), Vector3(sx, 1, 0)])
	else:
		for sx in [-1.0, 1.0]:  # gable ends in the wall colour, with a small vent
			Kit.tri(t, Vector3(sx * W / 2, H + 0.1, -D / 2), Vector3(sx * W / 2, H + 0.1, D / 2), Vector3(sx * W / 2, H + 0.1 + rise * (D / 2) / zh, 0), wall_c, Vector3(sx, 0, 0))
			Kit.box(t, Vector3(sx * (W / 2 + 0.02), H + 0.75, 0), Vector3(0.04, 0.35, 0.5), white)
			for k in 3:
				Kit.box(t, Vector3(sx * (W / 2 + 0.05), H + 0.65 + k * 0.1, 0), Vector3(0.03, 0.03, 0.42), Color(0.25, 0.25, 0.25))
	for sl in slopes:
		var ea: Vector3 = sl[0]
		var eb: Vector3 = sl[1]
		var rb: Vector3 = sl[2]
		var ra: Vector3 = sl[3]
		var out: Vector3 = sl[4]
		Kit.quad(t, ea, eb, rb, ra, tile, out)
		Kit.quad(t, ea + Vector3(0, -0.12, 0), eb + Vector3(0, -0.12, 0), rb + Vector3(0, -0.12, 0), ra + Vector3(0, -0.12, 0), tile.darkened(0.4), -out)
		var n := ((eb - ea).cross(ra - ea)).normalized()
		if n.dot(out) < 0:
			n = -n
		for k in range(1, 6):  # tile courses
			var f := k / 6.0
			var a := ea.lerp(ra, f) + n * 0.02
			var c := eb.lerp(rb, f) + n * 0.02
			var a2 := ea.lerp(ra, f + 0.03) + n * 0.02
			var c2 := eb.lerp(rb, f + 0.03) + n * 0.02
			Kit.quad(t, a, c, c2, a2, row, out)
		Kit.box(t, (ea + eb) / 2 + Vector3(0, -0.04, 0), Vector3(absf(eb.x - ea.x) + 0.04, 0.1, absf(eb.z - ea.z) + 0.04) + Vector3(0.05, 0, 0.05), row)  # tile edge
	Kit.box(t, Vector3(0, yt + 0.04, 0), Vector3(rh * 2 + 0.2, 0.14, 0.24), row)  # ridge cap
	var cx := W * 0.25 * (1.0 if rng.randf() < 0.5 else -1.0)
	var cz := -1.0
	var cy := ye + rise * (1.0 - absf(cz) / zh)
	Kit.box(t, Vector3(cx, cy + 0.2, cz), Vector3(0.55, 1.4, 0.55), wall_c)
	Kit.box(t, Vector3(cx, cy + 0.95, cz), Vector3(0.7, 0.12, 0.7), white)
	Kit.box(t, Vector3(cx, cy + 1.07, cz), Vector3(0.3, 0.14, 0.3), Color(0.15, 0.15, 0.15))


## Flat roof with parapet, coping and a roof terrace (pergola) or water tank.
func flat_roof(b: Node, t: Array, W: float, H: float, D: float, wall_c: Color, white: Color, name: String) -> void:
	var top := H + 0.7
	for e in [[Vector3(W + 0.1, 0.8, 0.2), Vector3(0, H + 0.3, D / 2 - 0.05)], [Vector3(W + 0.1, 0.8, 0.2), Vector3(0, H + 0.3, -D / 2 + 0.05)],
			[Vector3(0.2, 0.8, D), Vector3(W / 2 - 0.05, H + 0.3, 0)], [Vector3(0.2, 0.8, D), Vector3(-W / 2 + 0.05, H + 0.3, 0)]]:
		Kit.box(t, e[1], e[0], wall_c)
		Kit.box(t, e[1] + Vector3(0, 0.45, 0), e[0] + Vector3(0.12, -0.7, 0.12), white)
	for k in 3:  # stepped decoration on the front parapet
		Kit.box(t, Vector3(0, top + 0.12 + k * 0.12, D / 2 - 0.05), Vector3(2.4 - k * 0.7, 0.12, 0.26), white)
	Kit.box(t, Vector3(0, H + 0.02, 0), Vector3(W - 0.2, 0.04, D - 0.2), Color(0.55, 0.52, 0.48).srgb_to_linear())
	Kit.box(t, Vector3(0, H - 0.4, D / 2 + 0.06), Vector3(W + 0.1, 0.12, 0.12), white)  # string course
	var wood := Color(0.42, 0.27, 0.15).srgb_to_linear()
	if "yellow" in name:  # pergola over a roof terrace
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				Kit.box(t, Vector3(sx * 2.6, H + 1.25, sz * 1.7 + 0.3), Vector3(0.14, 2.5, 0.14), wood)
		for sz in [-1.0, 1.0]:
			Kit.box(t, Vector3(0, H + 2.5, sz * 1.7 + 0.3), Vector3(5.6, 0.14, 0.14), wood)
		for i in 9:
			Kit.box(t, Vector3(-2.6 + i * 0.65, H + 2.6, 0.3), Vector3(0.08, 0.1, 4.0), wood)
		for i in 7:  # vine over the slats
			Kit.blob(t, Vector3(rng.randf_range(-2.6, 2.6), H + 2.7, rng.randf_range(-1.2, 1.8)), rng.randf_range(0.25, 0.4), Vector3(1.4, 0.45, 1.0), 0.2, Color(0.2, 0.42, 0.16), Color(0.85, 0.25, 0.55), rng, 6, 3)
		Kit.box(t, Vector3(0.6, H + 0.4, 0.3), Vector3(1.0, 0.06, 0.7), white)
		Kit.box(t, Vector3(0.6, H + 0.2, 0.3), Vector3(0.1, 0.4, 0.1), white)
		for sx in [-1.0, 1.0]:
			Kit.box(t, Vector3(0.6 + sx * 0.8, H + 0.22, 0.3), Vector3(0.45, 0.06, 0.45), Color(0.15, 0.45, 0.6))
	else:  # water tank on legs and a satellite dish
		cyl(b, 0.65, 0.65, 1.2, 10, Vector3(-2.2, H + 1.45, -1.4), M.fabric_white, false, "WaterTank")
		for sx in [-1.0, 1.0]:
			Kit.box(t, Vector3(-2.2 + sx * 0.45, H + 0.42, -1.4), Vector3(0.08, 0.85, 1.0), Color(0.3, 0.3, 0.3))
		Kit.cone(t, Vector3(2.4, H + 1.1, 1.2), Vector3(2.2, H + 1.0, 1.35), 0.45, 8, white, white)
		Kit.box(t, Vector3(2.35, H + 0.5, 1.25), Vector3(0.06, 0.9, 0.06), Color(0.3, 0.3, 0.3))


func apartment() -> void:
	var W := 12.0
	var D := 10.0
	var fh := 3.2
	var H := fh * 3
	var b := StaticBody3D.new()
	b.name = "Apartment"
	box(b, Vector3(W, H, D), Vector3(0, H / 2, 0), M.plaster_yellow, true, Vector3.ZERO, "Walls")
	box(b, Vector3(W + 0.1, 0.6, D + 0.1), Vector3(0, 0.3, 0), M.plaster_coral, false, Vector3.ZERO, "Base")
	for f in [1, 2]:
		box(b, Vector3(W + 0.15, 0.2, D + 0.15), Vector3(0, f * fh, 0), M.plaster_white, false, Vector3.ZERO, "FloorBand")
	for e in [[Vector3(W, 0.6, 0.3), Vector3(0, H + 0.3, D / 2 - 0.15)], [Vector3(W, 0.6, 0.3), Vector3(0, H + 0.3, -D / 2 + 0.15)],
			[Vector3(0.3, 0.6, D), Vector3(W / 2 - 0.15, H + 0.3, 0)], [Vector3(0.3, 0.6, D), Vector3(-W / 2 + 0.15, H + 0.3, 0)]]:
		box(b, e[0], e[1], M.plaster_white, false, Vector3.ZERO, "Parapet")
	box(b, Vector3(1.2, 0.8, 0.8), Vector3(-3, H + 0.4, -2), M.concrete, false, Vector3.ZERO, "AcUnit")
	box(b, Vector3(1.2, 0.8, 0.8), Vector3(-1.4, H + 0.4, -2), M.concrete, false, Vector3.ZERO, "AcUnit")
	cyl(b, 0.7, 0.7, 1.4, 10, Vector3(3.5, H + 0.7, -1.5), M.fabric_white, false, "WaterTank")
	cyl(b, 0.03, 0.03, 3.0, 4, Vector3(4.5, H + 1.5, 2.5), M.metal_dark, false, "Antenna")
	# ground floor
	door(b, Vector3(0, 0, D / 2), 1.6, 2.5, M.glass, true, "Je sleutel ligt... ergens. Niet hier.")
	box(b, Vector3(3.4, 0.2, 1.8), Vector3(0, 3.0, D / 2 + 0.9), M.plaster_white, false, Vector3.ZERO, "Canopy")
	for x in [-1.5, 1.5]:
		cyl(b, 0.08, 0.08, 2.9, 6, Vector3(x, 1.45, D / 2 + 1.65), M.metal_dark, true, "CanopyPost")
	label(b, "BAHÍA APARTMENTS", Vector3(0, 3.55, D / 2 + 0.01), 44, Color(0.15, 0.3, 0.35))
	for x in [-4.4, -2.6, 2.6, 4.4]:
		window(b, Vector3(x, 1.7, D / 2), Vector3.BACK, 1.1, 1.4, null)
	# upper floors with balconies
	var rails := []
	var white := Color(0.96, 0.95, 0.92)
	var towel_cols := [Color(0.9, 0.3, 0.35), Color(0.2, 0.6, 0.85), Color(1, 0.8, 0.3), Color(0.4, 0.8, 0.5)]
	for f in [1, 2]:
		var y: float = f * fh
		for x in [-3.0, 3.0]:
			box(b, Vector3(2.8, 0.15, 1.2), Vector3(x, y + 0.08, D / 2 + 0.6), M.plaster_white, false, Vector3.ZERO, "Balcony")
			box(b, Vector3(1.8, 2.2, 0.1), Vector3(x, y + 1.25, D / 2 + 0.02), M.window_glass, false, Vector3.ZERO, "BalconyDoor")
			Kit.box(rails, Vector3(x, y + 1.05, D / 2 + 1.17), Vector3(2.8, 0.06, 0.06), white)
			for i in 12:
				Kit.box(rails, Vector3(x - 1.35 + i * 0.245, y + 0.6, D / 2 + 1.17), Vector3(0.04, 0.9, 0.04), white)
			for s in [-1.0, 1.0]:
				Kit.box(rails, Vector3(x + s * 1.38, y + 1.05, D / 2 + 0.6), Vector3(0.06, 0.06, 1.2), white)
			Kit.box(rails, Vector3(x + 0.6, y + 0.8, D / 2 + 1.2), Vector3(0.6, 0.5, 0.03), towel_cols[(f * 2 + int(x > 0)) % 4])
			cyl(b, 0.2, 0.15, 0.35, 8, Vector3(x - 1.0, y + 0.33, D / 2 + 0.9), M.roof_terracotta, false, "Pot")
		for x in [-5.3, 0.0, 5.3]:
			window(b, Vector3(x, y + 1.6, D / 2), Vector3.BACK, 0.9 if x != 0.0 else 1.1, 1.3, null)
		for s in [-1.0, 1.0]:
			for z in [-2.5, 2.5]:
				window(b, Vector3(s * W / 2, y + 1.6, z), Vector3(s, 0, 0), 1.1, 1.3, null)
	vmesh(b, rails, false, "Railings")
	save_scene(b, B + "apartment.tscn")


func shop() -> void:
	var W := 10.0
	var H := 4.6
	var D := 8.0
	var b := StaticBody3D.new()
	b.name = "Shop"
	box(b, Vector3(W, H, D), Vector3(0, H / 2, 0), M.plaster_white, true, Vector3.ZERO, "Walls")
	box(b, Vector3(W + 0.06, 0.8, D + 0.06), Vector3(0, 0.4, 0), M.plaster_teal, false, Vector3.ZERO, "BaseStripe")
	for e in [[Vector3(W + 0.2, 0.5, 0.3), Vector3(0, H + 0.25, D / 2 - 0.05)], [Vector3(W + 0.2, 0.5, 0.3), Vector3(0, H + 0.25, -D / 2 + 0.05)]]:
		box(b, e[0], e[1], M.plaster_teal, false, Vector3.ZERO, "Parapet")
	box(b, Vector3(5.4, 2.5, 0.1), Vector3(1.6, 1.85, D / 2 + 0.02), M.plaster_teal, false, Vector3.ZERO, "DisplayFrame")
	box(b, Vector3(5.0, 2.2, 0.12), Vector3(1.6, 1.85, D / 2 + 0.04), M.window_glass, false, Vector3.ZERO, "DisplayWindow")
	label(b, "ABIERTO 25/8", Vector3(1.6, 2.6, D / 2 + 0.11), 28, Color(1, 0.85, 0.2), true)
	label(b, "Ofertas: plátanos, protector solar,\nbilletes de lotería falsos", Vector3(1.6, 1.4, D / 2 + 0.11), 16, Color(1, 1, 1))
	door(b, Vector3(-3.0, 0, D / 2), 1.2, 2.4, M.glass, false)
	var t := []
	var stripes := 12
	var aw := Basis(Vector3.RIGHT, 0.35)
	for i in stripes:
		var x := -W / 2 + (i + 0.5) * W / stripes
		var col := Color(0.88, 0.2, 0.22) if i % 2 == 0 else Color(0.97, 0.96, 0.92)
		Kit.box(t, Vector3(x, 3.25, D / 2 + 0.75), Vector3(W / stripes, 0.05, 1.6), col, aw)
		Kit.box(t, Vector3(x, 2.88, D / 2 + 1.52), Vector3(W / stripes, 0.25, 0.03), col)
	vmesh(b, t, false, "Awning")
	box(b, Vector3(7.5, 1.0, 0.15), Vector3(0, 4.0, D / 2 + 0.1), M.plaster_teal, false, Vector3.ZERO, "SignBoard")
	SignFit.fit(label(b, "SUPERMERCADO EL PRIMO", Vector3(0, 4.0, D / 2 + 0.19), 52, Color(1, 0.97, 0.9)), 7.0, 0.8)
	for s in [-1.0, 1.0]:
		window(b, Vector3(s * W / 2, 2.0, 0), Vector3(s, 0, 0), 1.2, 1.2, null)
	# fruit stand outside: this is where you "open" the shop
	var stand := StaticBody3D.new()
	add(b, stand, "FruitStand")
	stand.position = Vector3(1.6, 0, D / 2 + 1.0)
	box(stand, Vector3(3.0, 0.8, 0.8), Vector3(0, 0.4, 0), M.wood_light, true, Vector3.ZERO, "Table")
	rng.seed = 5
	var fruit := []
	var fruit_cols := [Color(1, 0.85, 0.2), Color(1, 0.55, 0.1), Color(0.9, 0.2, 0.2), Color(0.5, 0.8, 0.25)]
	for i in 4:
		Kit.box(fruit, Vector3(-1.1 + i * 0.73, 0.88, 0), Vector3(0.62, 0.16, 0.6), Color(0.6, 0.44, 0.28))
		for j in 7:
			Kit.blob(fruit, Vector3(-1.1 + i * 0.73 + rng.randf_range(-0.2, 0.2), 1.0, rng.randf_range(-0.2, 0.2)), 0.08, Vector3.ONE, 0.15, fruit_cols[i], fruit_cols[i].darkened(0.15), rng, 5, 3)
	vmesh(stand, fruit, false, "Fruit")
	interactable(stand, ShopI, {"shop": load("res://data/shops/general_store.tres")})
	save_scene(b, B + "shop.tscn")


func die(b: Node, pos: Vector3, size: float, rot_y: float) -> void:
	var t := []
	var basis := Basis(Vector3.UP, rot_y)
	var h := size / 2
	Kit.box(t, pos, Vector3.ONE * size, Color(0.97, 0.96, 0.94), basis)
	var pip := Color(0.08, 0.08, 0.1)
	var ps := size * 0.16
	Kit.box(t, pos + basis * Vector3(0, h, 0), Vector3(ps, 0.04, ps), pip, basis)  # top: 1
	for o in [Vector3(-1, 1, 0), Vector3(1, -1, 0)]:  # front: 2
		Kit.box(t, pos + basis * Vector3(o.x * size * 0.25, o.y * size * 0.25, h), Vector3(ps, ps, 0.04), pip, basis)
	for o in [-1.0, 0.0, 1.0]:  # right: 3
		Kit.box(t, pos + basis * Vector3(h, o * size * 0.25, -o * size * 0.25), Vector3(0.04, ps, ps), pip, basis)
	vmesh(b, t, false, "Die")


func casino() -> void:
	var W := 24.0
	var H := 9.0
	var D := 16.0
	var front := D / 2
	var tower_front := front + 2.0
	var b := StaticBody3D.new()
	b.name = "Casino"
	var T := 0.4  # wall thickness
	var gap := 1.8  # half width of the entrance passage
	var gh := 3.4  # passage height
	box(b, Vector3(W, H, T), Vector3(0, H / 2, -front + T / 2), M.plaster_pink, true, Vector3.ZERO, "BackWall")
	for sx in [-1.0, 1.0]:
		box(b, Vector3(T, H, D), Vector3(sx * (W / 2 - T / 2), H / 2, 0), M.plaster_pink, true, Vector3.ZERO, "SideWall")
		var seg := W / 2 - gap
		box(b, Vector3(seg, H, T), Vector3(sx * (gap + seg / 2), H / 2, front - T / 2), M.plaster_pink, true, Vector3.ZERO, "FrontWall")
	box(b, Vector3(2 * gap, H - gh, T), Vector3(0, gh + (H - gh) / 2, front - T / 2), M.plaster_pink, true, Vector3.ZERO, "FrontLintel")
	box(b, Vector3(W, T, D), Vector3(0, H - T / 2, 0), M.plaster_pink, true, Vector3.ZERO, "Roof")
	casino_interior(b, W, H, D, T)
	# trims are rings around the outside, so the hall stays hollow
	for t in [[0.05, 0.7, 0.35, M.plaster_teal, "Base"], [0.1, 0.35, 6.0, M.plaster_white, "Band"], [0.25, 0.5, H, M.plaster_white, "Cornice"]]:
		var o: float = t[0]
		var th: float = o + 0.5
		for sz in [-1.0, 1.0]:
			box(b, Vector3(W + 2 * o, t[1], th), Vector3(0, t[2], sz * (D / 2 + o - th / 2)), t[3], false, Vector3.ZERO, t[4])
		for sx in [-1.0, 1.0]:
			box(b, Vector3(th, t[1], D + 2 * o), Vector3(sx * (W / 2 + o - th / 2), t[2], 0), t[3], false, Vector3.ZERO, t[4])
	box(b, Vector3(W + 0.5, 0.25, D + 0.5), Vector3(0, H + 0.125, 0), M.plaster_white, false, Vector3.ZERO, "RoofCap")
	box(b, Vector3(W, 0.12, 0.12), Vector3(0, H - 0.4, front + 0.27), M.neon_pink, false, Vector3.ZERO, "NeonStrip")
	box(b, Vector3(W, 0.1, 0.1), Vector3(0, 6.3, front + 0.17), M.neon_teal, false, Vector3.ZERO, "NeonStrip")
	# entrance tower
	for sx in [-1.0, 1.0]:
		box(b, Vector3(4 - gap, 15, 4.0), Vector3(sx * (gap + (4 - gap) / 2), 7.5, front), M.plaster_teal, true, Vector3.ZERO, "Tower")
	box(b, Vector3(2 * gap, 15 - gh, 4.0), Vector3(0, gh + (15 - gh) / 2, front), M.plaster_teal, true, Vector3.ZERO, "TowerTop")
	box(b, Vector3(2 * gap, 0.1, 4.0), Vector3(0, 0.05, front), M.carpet, true, Vector3.ZERO, "PassageFloor")
	box(b, Vector3(2 * gap, 0.05, 4.0), Vector3(0, gh - 0.02, front), M.ceiling_dark, false, Vector3.ZERO, "PassageCeiling")
	for sx in [-1.0, 1.0]:
		box(b, Vector3(0.05, gh, 4.0), Vector3(sx * (gap - 0.03), gh / 2, front), M.casino_wall, false, Vector3.ZERO, "PassageWall")
		box(b, Vector3(0.06, 0.08, 4.0), Vector3(sx * (gap - 0.06), gh - 0.3, front), M.neon_pink, false, Vector3.ZERO, "PassageNeon")
	for x in [-3.7, 3.7]:
		box(b, Vector3(0.6, 14, 0.4), Vector3(x, 7.5, tower_front + 0.1), M.plaster_white, false, Vector3.ZERO, "Fin")
		box(b, Vector3(0.1, 13, 0.1), Vector3(x, 7.8, tower_front + 0.35), M.neon_pink, false, Vector3.ZERO, "FinNeon")
	box(b, Vector3(6.4, 1.2, 3.4), Vector3(0, 15.6, front), M.plaster_white, false, Vector3.ZERO, "Step")
	box(b, Vector3(4.4, 1.0, 2.6), Vector3(0, 16.7, front), M.plaster_teal, false, Vector3.ZERO, "Step")
	cyl(b, 0.1, 0.25, 2.5, 6, Vector3(0, 18.4, front), M.gold, false, "Spire")
	sph(b, 0.3, Vector3(0, 19.8, front), M.neon_pink, "SpireBall")
	SignFit.fit(label(b, "LUCKY\nFLAMINGO", Vector3(0, 11.8, tower_front + 0.05), 150, Color(3.0, 0.7, 1.6), true), 6.6, 4.5)
	SignFit.fit(label(b, "CASINO", Vector3(0, 8.2, tower_front + 0.05), 110, Color(3.0, 2.4, 0.6), true), 5.4, 1.4)
	# marquee canopy
	var cz := tower_front + 2.0
	box(b, Vector3(11, 0.6, 4.0), Vector3(0, 4.6, cz), M.plaster_white, false, Vector3.ZERO, "Canopy")
	box(b, Vector3(11.1, 0.15, 4.1), Vector3(0, 4.95, cz), M.gold, false, Vector3.ZERO, "CanopyTrim")
	var bulbs := []
	for i in 19:
		Kit.box(bulbs, Vector3(-5.4 + i * 0.6, 4.25, cz + 2.02), Vector3(0.12, 0.12, 0.12), Color.WHITE)
	for s in [-1.0, 1.0]:
		for i in 6:
			Kit.box(bulbs, Vector3(s * 5.52, 4.25, cz - 1.5 + i * 0.6), Vector3(0.12, 0.12, 0.12), Color.WHITE)
	mesh(b, Kit.build(bulbs, M.marquee), Vector3.ZERO, Vector3.ZERO, "MarqueeBulbs")
	for x in [-5.0, 5.0]:
		cyl(b, 0.25, 0.25, 4.3, 10, Vector3(x, 2.15, cz + 1.6), M.plaster_white, true, "Column")
		cyl(b, 0.35, 0.35, 0.2, 10, Vector3(x, 4.2, cz + 1.6), M.gold, false, "ColumnCap")
	box(b, Vector3(2 * gap + 0.3, 0.2, 0.12), Vector3(0, gh + 0.05, tower_front + 0.02), M.gold, false, Vector3.ZERO, "DoorFrame")
	door(b, Vector3(-0.9, 0, tower_front), 1.8, 3.2, M.gold, false, "", false, true)
	door(b, Vector3(0.9, 0, tower_front), 1.8, 3.2, M.gold, false, "", true, true)
	for side in [-1.0, 1.0]:
		for x in [6.5, 9.5]:
			window(b, Vector3(side * x, 3.2, front), Vector3.BACK, 1.4, 3.0, null)
			window(b, Vector3(side * x, 7.5, front), Vector3.BACK, 1.4, 1.2, null)
		for z in [-4.0, 0.0, 4.0]:
			window(b, Vector3(side * W / 2, 3.2, z), Vector3(side, 0, 0), 1.4, 3.0, null)
	die(b, Vector3(-7.5, H + 1.45, -1.0), 2.4, 0.5)
	die(b, Vector3(7.0, H + 1.45, 1.5), 2.4, -0.35)
	for x in [-3.5, 3.5]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, 3.6, cz + 1.0)
		l.light_color = Color(1, 0.45, 0.75)
		l.light_energy = 2.0
		l.omni_range = 9.0
		l.visible = false
		add(b, l, "NeonLight")
		l.add_to_group("night_lights", true)
	save_scene(b, B + "casino.tscn")


## Casino hall: x -11.6..11.6, z -7.6..7.6 (local), entrance at z +7.6 through the tower.
func casino_interior(b: Node, W: float, H: float, D: float, T: float) -> void:
	var iw := W - 2 * T
	var id := D - 2 * T
	box(b, Vector3(iw, 0.1, id), Vector3(0, 0.05, 0), M.carpet, true, Vector3.ZERO, "Floor")
	box(b, Vector3(iw, 0.05, id), Vector3(0, H - T - 0.03, 0), M.ceiling_dark, false, Vector3.ZERO, "Ceiling")
	# inner wall cladding with gold rail and neon
	for p in [[Vector3(iw, H - T, 0.05), Vector3(0, (H - T) / 2, -id / 2 + 0.03), Vector3.ZERO],
			[Vector3(0.05, H - T, id), Vector3(-iw / 2 + 0.03, (H - T) / 2, 0), Vector3.ZERO],
			[Vector3(0.05, H - T, id), Vector3(iw / 2 - 0.03, (H - T) / 2, 0), Vector3.ZERO]]:
		box(b, p[0], p[1], M.casino_wall, false, Vector3.ZERO, "Cladding")
	for sx in [-1.0, 1.0]:
		var seg := iw / 2 - 1.8
		box(b, Vector3(seg, H - T, 0.05), Vector3(sx * (1.8 + seg / 2), (H - T) / 2, id / 2 - 0.03), M.casino_wall, false, Vector3.ZERO, "Cladding")
	box(b, Vector3(iw - 0.1, 0.1, 0.08), Vector3(0, 1.0, -id / 2 + 0.08), M.gold, false, Vector3.ZERO, "Rail")
	box(b, Vector3(iw - 0.1, 0.08, 0.08), Vector3(0, 6.2, -id / 2 + 0.08), M.neon_pink, false, Vector3.ZERO, "Neon")
	for sx in [-1.0, 1.0]:
		box(b, Vector3(0.08, 0.1, id - 0.1), Vector3(sx * (iw / 2 - 0.08), 1.0, 0), M.gold, false, Vector3.ZERO, "Rail")
		box(b, Vector3(0.08, 0.08, id - 0.1), Vector3(sx * (iw / 2 - 0.08), 6.2, 0), M.neon_teal, false, Vector3.ZERO, "Neon")
	label(b, "LUCKY FLAMINGO", Vector3(0, 4.6, -id / 2 + 0.1), 120, Color(3.0, 0.7, 1.6), true)
	label(b, "~ el casino más honesto de San Cordoba ~", Vector3(0, 3.7, -id / 2 + 0.1), 40, Color(2.5, 2.0, 0.6), true)
	# chandeliers + lights (always on, no shadows for performance)
	for p in [Vector3(-6, 0, 0), Vector3(6, 0, 0), Vector3(0, 0, -3.5), Vector3(0, 0, 4.0)]:
		var y := H - T - 1.6
		cyl(b, 0.02, 0.02, 1.4, 4, Vector3(p.x, y + 0.9, p.z), M.gold, false, "Chain")
		cyl(b, 0.9, 0.6, 0.18, 12, Vector3(p.x, y, p.z), M.gold, false, "Chandelier")
		for k in 8:
			var a := k * TAU / 8
			sph(b, 0.11, Vector3(p.x + cos(a) * 0.75, y - 0.12, p.z + sin(a) * 0.75), M.marquee, "Bulb")
		var l := OmniLight3D.new()
		l.position = Vector3(p.x, y - 0.6, p.z)
		l.light_color = Color(1, 0.82, 0.6)
		l.light_energy = 1.6
		l.omni_range = 11.0
		add(b, l, "ChandelierLight")
	for p in [[Vector3(-9, 2.5, -6), Color(1, 0.3, 0.7)], [Vector3(9, 2.5, 5), Color(0.3, 1, 0.9)]]:
		var l := OmniLight3D.new()
		l.position = p[0]
		l.light_color = p[1]
		l.light_energy = 1.2
		l.omni_range = 8.0
		add(b, l, "NeonFill")
	casino_decor(b, iw, id, H - T)
	# games
	var fy := 0.1
	place(b, P + "blackjack_table.tscn", Vector3(-6.5, fy, 2.6), 0, 1.0, "BlackjackTable1")
	place(b, P + "blackjack_table.tscn", Vector3(-6.5, fy, -2.4), 0, 1.0, "BlackjackTable2")
	place(b, P + "roulette_table.tscn", Vector3(6.0, fy, 1.2), 0, 1.0, "RouletteTable")
	var slot_files := ["slot_machine", "slot_flamingo", "slot_tiki", "slot_flamingo", "slot_machine"]
	for i in 5:
		place(b, P + slot_files[i] + ".tscn", Vector3(-3.2 + i * 1.6, fy, -id / 2 + 0.6), 0, 1.0, "Slot%d" % (i + 1))
	for p in [Vector3(-10.6, fy, -6.6), Vector3(-10.6, fy, 6.6), Vector3(10.6, fy, 6.6)]:
		place(b, P + "planter_palm.tscn", p, 0, 1.0, "Planter")
	# bar (sells drinks via the Tiki Loco assortment)
	var bar := StaticBody3D.new()
	add(b, bar, "Bar")
	bar.position = Vector3(8.6, fy, -5.2)
	box(bar, Vector3(4.6, 1.1, 0.8), Vector3(0, 0.55, 0), M.wood_dark, true, Vector3.ZERO, "Counter")
	box(bar, Vector3(4.8, 0.08, 1.0), Vector3(0, 1.14, 0), M.gold, false, Vector3.ZERO, "CounterTop")
	box(bar, Vector3(4.6, 0.06, 0.06), Vector3(0, 0.15, 0.42), M.neon_pink, false, Vector3.ZERO, "Neon")
	box(bar, Vector3(4.6, 1.6, 0.4), Vector3(0, 1.9, -2.0), M.wood_dark, false, Vector3.ZERO, "Shelf")
	var bottle_cols := [M.neon_teal, M.fabric_red, M.neon_yellow, M.glass]
	for i in 14:
		cyl(bar, 0.06, 0.06, 0.3, 6, Vector3(-2.0 + i * 0.3, 2.85, -1.95), bottle_cols[i % 4], false, "Bottle")
	label(bar, "FLAMINGO BAR", Vector3(0, 3.3, -1.78), 64, Color(3.0, 0.7, 1.6), true)
	var counter: Node = interactable(bar, ShopI, {"shop": load("res://data/shops/tiki_loco.tres")})
	counter.set("prompt", "Drankje bestellen")
	for i in 4:
		var stool := Vector3(7.0 + i * 1.1, fy, -4.3)
		cyl(b, 0.22, 0.22, 0.08, 10, stool + Vector3(0, 0.75, 0), M.fabric_red, false, "Stool")
		cyl(b, 0.04, 0.12, 0.75, 6, stool + Vector3(0, 0.375, 0), M.metal_dark, false, "StoolLeg")
	# staff
	for n in [["Dealer Rosa", Vector3(-6.5, fy, 1.62), 0.0, Color(0.1, 0.1, 0.12), ["Plaats je inzet, schat.", "Blackjack betaalt 3 op 2. Mijn salaris betaalt 1 op 0.", "Nee, je mag de kaarten niet ruiken."]],
			["Dealer Hugo", Vector3(-6.5, fy, -3.38), 0.0, Color(0.1, 0.1, 0.12), ["Ik tel geen kaarten. Ik tel de minuten tot mijn pauze.", "Hit of stand. Er is geen 'misschien'."]],
			["Croupier Esteban", Vector3(5.6, fy, 0.15), 0.0, Color(0.55, 0.1, 0.15), ["Rien ne va plus! Dat is Frans voor 'te laat'.", "Rood komt altijd. Behalve als zwart komt."]],
			["Barman Paco", Vector3(8.6, fy, -6.4), 0.0, Color(0.95, 0.95, 0.9), ["Wat mag het zijn?", "Het huis wint altijd. Ook de bar."]]]:
		var npc := place(b, "res://npcs/npc.tscn", n[1], n[2], 1.0, (n[0] as String).replace(" ", ""))
		npc.set("npc_name", (n[0] as String).get_slice(" ", 1))
		npc.set("profile", load("res://data/npcs/%s.tres" % ("casino_corrupt" if "Esteban" in n[0] else "casino_staff")))
		npc.set("shirt_color", n[3])
		if not "Paco" in n[0]:
			npc.set("outfit", "dealer")
		if not "Esteban" in n[0]:
			npc.set("lines", PackedStringArray(n[4]))


## Casino atmosphere: patterned carpet, pilasters with sconces, coffered
## ceiling, card-suit neon on the side walls and velvet ropes at the entrance.
func casino_decor(b: Node, iw: float, id: float, ih: float) -> void:
	var t := []
	var deep := Color(0.42, 0.06, 0.14)
	var dark := Color(0.3, 0.04, 0.1)
	var gold := Color(0.85, 0.65, 0.25)
	for ix in int(iw / 1.2):
		for iz in int(id / 1.2):
			var c := Vector3(-iw / 2 + 0.6 + ix * 1.2, 0.101, -id / 2 + 0.6 + iz * 1.2)
			Kit.quad(t, c + Vector3(-0.6, 0, -0.6), c + Vector3(0.6, 0, -0.6), c + Vector3(0.6, 0, 0.6), c + Vector3(-0.6, 0, 0.6), deep if (ix + iz) % 2 == 0 else dark, Vector3.UP)
			var d := 0.16
			Kit.quad(t, c + Vector3(0, 0.001, -d), c + Vector3(d, 0.001, 0), c + Vector3(0, 0.001, d), c + Vector3(-d, 0.001, 0), gold.darkened(0.35), Vector3.UP)
	vmesh(b, t, false, "CarpetPattern")
	# pilasters with sconces along the back and side walls
	var p := []
	var sconces := []
	for i in 7:
		var x := -iw / 2 + 1.7 + i * (iw - 3.4) / 6.0
		if absf(x) < 3.5:
			continue  # keep the LUCKY FLAMINGO wall sign free
		p.append([Vector3(x, ih / 2, -id / 2 + 0.12), Vector3(0.45, ih, 0.2), Vector3(0, 0, 1)])
	for sx in [-1.0, 1.0]:
		for i in 4:
			var z := -id / 2 + 2.0 + i * (id - 4.0) / 3.0
			p.append([Vector3(sx * (iw / 2 - 0.12), ih / 2, z), Vector3(0.2, ih, 0.45), Vector3(-sx, 0, 0)])
	var t2 := []
	for q in p:
		Kit.box(t2, q[0], q[1], Color(0.24, 0.17, 0.36))
		Kit.box(t2, Vector3(q[0].x, 0.35, q[0].z) + q[2] * 0.03, Vector3(q[1].x + 0.06, 0.5, q[1].z + 0.06), gold.darkened(0.2))  # base
		Kit.box(t2, Vector3(q[0].x, ih - 0.3, q[0].z) + q[2] * 0.03, Vector3(q[1].x + 0.08, 0.3, q[1].z + 0.08), gold)  # capital
		sconces.append(Vector3(q[0].x, 3.1, q[0].z) + q[2] * 0.2)
	vmesh(b, t2, false, "Pilasters")
	for sp in sconces:
		sph(b, 0.12, sp, M.marquee, "Sconce")
		cyl(b, 0.05, 0.1, 0.18, 6, sp - Vector3(0, 0.15, 0), M.gold, false, "SconceCup")
	# coffered ceiling: gold grid beams
	var t3 := []
	for i in 7:
		var x := -iw / 2 + i * iw / 6.0
		Kit.box(t3, Vector3(x, ih - 0.12, 0), Vector3(0.18, 0.2, id), gold.darkened(0.15))
	for i in 5:
		var z := -id / 2 + i * id / 4.0
		Kit.box(t3, Vector3(0, ih - 0.12, z), Vector3(iw, 0.2, 0.18), gold.darkened(0.15))
	vmesh(b, t3, false, "Coffers")
	# card-suit neon signs on the side walls
	var suits := [["♠", Color(0.5, 1.6, 3.0)], ["♥", Color(3.0, 0.5, 1.2)], ["♦", Color(3.0, 0.5, 1.2)], ["♣", Color(0.5, 1.6, 3.0)]]
	for sx in [-1.0, 1.0]:
		for i in 2:
			var su: Array = suits[i + (0 if sx < 0 else 2)]
			var z := -id / 2 + 4.0 + i * 7.0
			var l := label(b, su[0], Vector3(sx * (iw / 2 - 0.25), 5.0, z), 140, su[1], true, Vector3(0, -sx * PI / 2, 0), "SuitNeon")
			l.outline_size = 0
	# velvet ropes guiding you in from the entrance
	for sx in [-1.0, 1.0]:
		for i in 3:
			var pos := Vector3(sx * 2.0, 0.1, id / 2 - 0.8 - i * 1.6)
			cyl(b, 0.03, 0.03, 0.9, 6, pos + Vector3(0, 0.45, 0), M.gold, false, "RopePost")
			cyl(b, 0.12, 0.15, 0.05, 8, pos + Vector3(0, 0.025, 0), M.gold, false, "RopeFoot")
			sph(b, 0.05, pos + Vector3(0, 0.92, 0), M.gold, "RopeKnob")
			if i < 2:
				box(b, Vector3(0.05, 0.05, 1.6), pos + Vector3(0, 0.78, -0.8), M.fabric_red, false, Vector3.ZERO, "Rope")


func harbor_shed() -> void:
	var W := 12.0
	var H := 5.5
	var D := 10.0
	var b := StaticBody3D.new()
	b.name = "HarborShed"
	var t := []
	var col := Color(0.32, 0.55, 0.72)
	Kit.box(t, Vector3(0, H / 2, 0), Vector3(W, H, D), col)
	for i in 40:
		var x := -W / 2 + 0.15 + i * 0.3
		Kit.box(t, Vector3(x, H / 2, D / 2), Vector3(0.1, H, 0.06), col.darkened(0.12))
		Kit.box(t, Vector3(x, H / 2, -D / 2), Vector3(0.1, H, 0.06), col.darkened(0.12))
	vmesh(b, t, false, "Walls")
	col_box(b, Vector3(W, H, D), Vector3(0, H / 2, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(D + 0.8, 1.8, W + 0.8)
	roof.material = M.roof_metal
	mesh(b, roof, Vector3(0, H + 0.9, 0), Vector3(0, PI / 2, 0), "Roof")
	box(b, Vector3(5.0, 4.0, 0.12), Vector3(-2.0, 2.0, D / 2 + 0.06), M.concrete, false, Vector3.ZERO, "RollerDoor")
	for i in 12:
		box(b, Vector3(5.0, 0.04, 0.04), Vector3(-2.0, 0.3 + i * 0.32, D / 2 + 0.13), M.metal_dark, false, Vector3.ZERO, "DoorLine")
	door(b, Vector3(3.5, 0, D / 2), 1.1, 2.2, M.plaster_white, true, "Privé. Echt waar. Er staat 'PRIVÉ' op.")
	box(b, Vector3(6.0, 0.9, 0.12), Vector3(1.0, 4.7, D / 2 + 0.1), M.plaster_white, false, Vector3.ZERO, "SignBoard")
	label(b, "PUERTO SAN CÓRDOBA", Vector3(1.0, 4.7, D / 2 + 0.17), 46, Color(0.15, 0.3, 0.45))
	save_scene(b, B + "harbor_shed.tscn")


func tiki_bar() -> void:
	var b := StaticBody3D.new()
	b.name = "TikiBar"
	for x in [-2.0, 2.0]:
		for z in [-1.6, 1.6]:
			cyl(b, 0.12, 0.14, 3.4, 6, Vector3(x, 1.4, z), M.wood_dark, true, "Post")
	var t := []
	Kit.cone(t, Vector3(0, 4.4, 0), Vector3(0, 2.9, 0), 3.6, 8, Color(0.86, 0.7, 0.4), Color(0.78, 0.6, 0.32), PI / 8)
	Kit.cone(t, Vector3(0, 3.1, 0), Vector3(0, 2.6, 0), 3.65, 16, Color(0.8, 0.64, 0.34), Color(0.7, 0.55, 0.3))
	vmesh(b, t, true, "Thatch")
	var counter := StaticBody3D.new()
	add(b, counter, "Counter")
	box(counter, Vector3(3.6, 1.1, 0.6), Vector3(0, 0.75, 1.2), M.straw, true, Vector3.ZERO, "Front")
	box(counter, Vector3(3.8, 0.08, 0.8), Vector3(0, 1.33, 1.2), M.wood_dark, false, Vector3.ZERO, "Top")
	interactable(counter, ShopI, {"shop": load("res://data/shops/tiki_loco.tres")})
	box(b, Vector3(3.0, 0.08, 0.4), Vector3(0, 1.7, -1.3), M.wood_dark, false, Vector3.ZERO, "Shelf")
	var bottle_mats := [M.palm_leaf, M.accent_yellow, M.fabric_red, M.neon_teal]
	for i in 8:
		cyl(b, 0.05, 0.05, 0.3, 6, Vector3(-1.3 + i * 0.37, 1.9, -1.3), bottle_mats[i % 4], false, "Bottle")
	for x in [-1.2, 0.0, 1.2]:
		cyl(b, 0.2, 0.2, 0.08, 8, Vector3(x, 0.8, 2.0), M.wood_dark, false, "StoolSeat")
		cyl(b, 0.04, 0.04, 0.8, 4, Vector3(x, 0.4, 2.0), M.metal_dark, false, "StoolLeg")
	box(b, Vector3(2.2, 0.6, 0.1), Vector3(0, 2.4, 1.75), M.wood_light, false, Vector3.ZERO, "SignBoard")
	SignFit.fit(label(b, "TIKI LOCO", Vector3(0, 2.4, 1.81), 48, Color(0.6, 0.15, 0.1)), 2.0, 0.5)
	save_scene(b, B + "tiki_bar.tscn")


func weapon_shop() -> void:
	var W := 8.0
	var H := 4.2
	var D := 7.0
	var b := StaticBody3D.new()
	b.name = "WeaponShop"
	box(b, Vector3(W, H, D), Vector3(0, H / 2, 0), M.concrete, true, Vector3.ZERO, "Walls")
	box(b, Vector3(W + 0.1, 1.0, D + 0.1), Vector3(0, 0.5, 0), M.wood_dark, false, Vector3.ZERO, "Base")
	box(b, Vector3(W + 0.3, 0.4, D + 0.3), Vector3(0, H + 0.2, 0), M.fabric_red, false, Vector3.ZERO, "Roofline")
	box(b, Vector3(6.6, 1.0, 0.15), Vector3(0, 3.5, D / 2 + 0.1), M.black, false, Vector3.ZERO, "SignBoard")
	SignFit.fit(label(b, "ARMERÍA BANG BANG", Vector3(0, 3.5, D / 2 + 0.19), 54, Color(1, 0.8, 0.25)), 6.2, 0.85)
	door(b, Vector3(-2.4, 0, D / 2), 1.1, 2.3, M.metal_dark, true, "Alleen via het loket. Veiligheid voor alles.")
	# service window with bars: this is where you shop
	var hatch := StaticBody3D.new()
	add(b, hatch, "ServiceWindow")
	hatch.position = Vector3(1.4, 0, D / 2)
	box(hatch, Vector3(2.4, 1.4, 0.1), Vector3(0, 1.75, 0.03), M.window_glass, false, Vector3.ZERO, "Glass")
	for i in 6:
		box(hatch, Vector3(0.05, 1.4, 0.05), Vector3(-1.0 + i * 0.4, 1.75, 0.12), M.metal_dark, false, Vector3.ZERO, "Bar")
	box(hatch, Vector3(2.8, 0.1, 0.5), Vector3(0, 1.0, 0.25), M.wood_light, true, Vector3.ZERO, "Ledge")
	col_box(hatch, Vector3(2.4, 1.4, 0.2), Vector3(0, 1.75, 0.1))
	box(hatch, Vector3(2.6, 0.5, 0.06), Vector3(0, 2.75, 0.04), M.fabric_yellow, false, Vector3.ZERO, "HatchSign")
	SignFit.fit(label(hatch, "LOKET\nGeen vergunning? Geen probleem!", Vector3(0, 2.75, 0.08), 18, Color(0.12, 0.1, 0.1)), 2.4, 0.44)
	interactable(hatch, ShopI, {"shop": load("res://data/shops/weapon_shop.tres")})
	for x in [-3.6, 3.6]:  # giant bullets
		cyl(b, 0.35, 0.35, 1.6, 10, Vector3(x, 0.8, D / 2 + 0.6), M.gold, true, "Bullet")
		cyl(b, 0.0, 0.35, 0.7, 10, Vector3(x, 1.95, D / 2 + 0.6), M.roof_terracotta, false, "BulletTip")
	window(b, Vector3(-W / 2, 2.0, 0), Vector3.LEFT, 1.0, 1.0, null)
	window(b, Vector3(W / 2, 2.0, 0), Vector3.RIGHT, 1.0, 1.0, null)
	save_scene(b, B + "weapon_shop.tscn")


# ---------------------------------------------------------------- Palm Bay

func beach_y(z: float) -> float:
	return -(z - 14.0) * 0.06  # sand slopes from 0 (z=14) to -1.2 (z=34)


func make_palm_bay() -> void:
	rng.seed = 2026
	var root := Node3D.new()
	root.name = "PalmBay"
	environment(root)
	ground(root)
	place_buildings(root)
	street(root)
	yards_and_greenery(root)
	promenade_and_beach(root)
	harbor(root)
	scenery(root)
	interactions(root)
	bounds(root)
	var spawn: Marker3D = add(root, Marker3D.new(), "PlayerSpawn")
	spawn.position = Vector3(0, 0.1, 10)
	await bake_navigation(root)
	save_scene(root, "res://world/palm_bay/palm_bay.tscn")


func environment(root: Node) -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 25.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	we.environment = env
	add(root, we, "WorldEnvironment")
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_angular_distance = 1.0  # soft shadow edges
	sun.directional_shadow_max_distance = 90.0
	add(root, sun, "Sun")
	var cycle := Node.new()
	cycle.set_script(DayNight)
	add(root, cycle, "DayNightCycle")
	cycle.set("sun", sun)
	cycle.set("world_environment", we)
	var glow_mats: Array[BaseMaterial3D] = [M.lamp_glow, M.window_glass]
	cycle.set("night_glow_materials", glow_mats)


# ---------------------------------------------------------------- town plan
## Palm Bay has two levels: the lower town along the coast road and the Barrio
## Alto terrace (HA higher) behind a retaining wall at z = EDGE_Z. Two ramp
## streets and a stair alley connect them. The coast road curves along the bay
## and is cut in the middle by the car-free Plaza del Flamenco (casino, fountain,
## promenade and the Calle del Dinero all meet there).
const HA := 1.8
const EDGE_Z := -31.0
const ROAD_HW := 4.0  ## coast road half width
const WALK := 2.4  ## sidewalk width
const PLAZA_X := 14.0  ## plaza spans x -14..14
const PLAZA_Z := Vector2(-13.0, 7.0)
const FOUNTAIN := Vector3(0, 0, -1.5)
const RAMP_W := Vector2(-20.0, -14.0)  ## Calle del Dinero (west ramp street), x range
const RAMP_E := Vector2(33.0, 39.0)  ## Calle del Puerto (east ramp street)
const RAMP_FOOT := -23.0
const STAIRS := Vector2(14.5, 17.5)  ## Escalera de los Gatos, x range
const STAIR_FOOT := -27.6
const ROAD_PTS := [Vector2(-78, -12.0), Vector2(-64, -8.9), Vector2(-50, -5.3), Vector2(-36, -2.4), Vector2(-24, -1.4),
	Vector2(-14, -1.5), Vector2(0, -1.5), Vector2(14, -1.5), Vector2(24, -1.0), Vector2(33, 0.3), Vector2(42, 1.9),
	Vector2(52, 2.7), Vector2(66, 2.9)]
const ALTA_PTS := [Vector2(-52, -36.0), Vector2(-40, -36.4), Vector2(-28, -37.0), Vector2(-17, -37.5), Vector2(-4, -37.3),
	Vector2(8, -38.0), Vector2(20, -38.4), Vector2(29.5, -37.4), Vector2(35.2, -34.6), Vector2(36, -31.0)]
const ALTA_HW := 2.5
const ALTA_WALK := 1.6

var _road := PackedVector2Array()
var _alta := PackedVector2Array()


func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Catmull-Rom curve through pts (x/z), about one sample per `step` metres.
func spline(pts: Array, step := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(1, ceili(p1.distance_to(p2) / step))
		for k in n:
			var t := float(k) / n
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[-1])
	return out


## z of a polyline that runs west to east, at x.
func poly_z(poly: PackedVector2Array, x: float) -> float:
	for i in poly.size() - 1:
		if x <= poly[i + 1].x and poly[i + 1].x > poly[i].x:
			return lerpf(poly[i].y, poly[i + 1].y, clampf((x - poly[i].x) / (poly[i + 1].x - poly[i].x), 0.0, 1.0))
	return poly[-1].y


func road_z(x: float) -> float:
	return poly_z(_road, x)


## Point `off` metres beside the coast road at x (+ = seaward).
func road_at(x: float, off := 0.0) -> Vector3:
	var d := Vector2(1.0, road_z(x + 0.5) - road_z(x - 0.5)).normalized()
	return Vector3(x - d.y * off, 0.0, road_z(x) + d.x * off)


## Yaw that turns a front (+z) on the north side of a west-east polyline towards it.
func poly_yaw(poly: PackedVector2Array, x: float) -> float:
	return -atan2(poly_z(poly, x + 0.5) - poly_z(poly, x - 0.5), 1.0)


func road_yaw(x: float) -> float:
	return poly_yaw(_road, x)


## The coast road's polyline between x0 and x1.
func road_span(x0: float, x1: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(x0, road_z(x0))])
	for p in _road:
		if p.x > x0 + 0.05 and p.x < x1 - 0.05:
			out.append(p)
	out.append(Vector2(x1, road_z(x1)))
	return out


## Splits a polyline into the runs of points for which keep(point) is true.
func runs(pts: PackedVector2Array, keep: Callable) -> Array:
	var out := []
	var cur := PackedVector2Array()
	for p in pts:
		if keep.call(p):
			cur.append(p)
		else:
			if cur.size() > 1:
				out.append(cur)
			cur = PackedVector2Array()
	if cur.size() > 1:
		out.append(cur)
	return out


## Band between side offsets a..b (+ = right of travel) along a polyline, top at
## y. With wall_to >= 0 it gets edge faces down to that height (curbs, slabs).
func ribbon(t: Array, pts: PackedVector2Array, a: float, b: float, y: float, col := Color.WHITE, wall_to := -1.0) -> void:
	var la: Array[Vector3] = []
	var lb: Array[Vector3] = []
	var ns: Array[Vector3] = []
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := Vector2(-d.y, d.x)
		la.append(_v3(pts[i] + n * a, y))
		lb.append(_v3(pts[i] + n * b, y))
		ns.append(Vector3(n.x, 0, n.y) * signf(b - a))
	var dn := Vector3.DOWN * (y - wall_to)
	for i in pts.size() - 1:
		Kit.quad(t, la[i], la[i + 1], lb[i + 1], lb[i], col, Vector3.UP)
		if wall_to >= 0.0:
			Kit.quad(t, la[i], la[i + 1], la[i + 1] + dn, la[i] + dn, col, -ns[i])
			Kit.quad(t, lb[i], lb[i + 1], lb[i + 1] + dn, lb[i] + dn, col, ns[i])
	if wall_to >= 0.0:
		var k := pts.size() - 1
		Kit.quad(t, la[0], lb[0], lb[0] + dn, la[0] + dn, col, _v3(pts[0] - pts[1], 0))
		Kit.quad(t, la[k], lb[k], lb[k] + dn, la[k] + dn, col, _v3(pts[k] - pts[k - 1], 0))


## Walkable slab (sidewalk, path) along pts: mesh plus a trimesh collider.
func walkway(body: StaticBody3D, pts: PackedVector2Array, a: float, b: float, y0: float, h: float, m: Material, name := "Walk") -> void:
	var t := []
	ribbon(t, pts, a, b, y0 + h, Color.WHITE, y0)
	var mi := mesh(body, Kit.build(t, m), Vector3.ZERO, Vector3.ZERO, name)
	collider(body, mi.mesh.create_trimesh_shape(), Vector3.ZERO)


## Flat ring (or arc) in the XZ plane at height y.
func ring(t: Array, c: Vector3, r0: float, r1: float, y: float, seg: int, col: Color, a0 := 0.0, a1 := TAU) -> void:
	for i in seg:
		var u0 := lerpf(a0, a1, float(i) / seg)
		var u1 := lerpf(a0, a1, float(i + 1) / seg)
		var d0 := Vector3(cos(u0), 0, sin(u0))
		var d1 := Vector3(cos(u1), 0, sin(u1))
		var o := Vector3(c.x, y, c.z)
		Kit.quad(t, o + d0 * r0, o + d1 * r0, o + d1 * r1, o + d0 * r1, col, Vector3.UP)


## Wall whose top follows a slope from (z0, h0) to (z1, h1), `extra` above it.
## Mesh tris go into t; the collider into body.
func slope_wall(body: Node, t: Array, x0: float, x1: float, z0: float, z1: float, h0: float, h1: float, extra: float, col := Color.WHITE) -> void:
	var p := PackedVector3Array()
	for x in [x0, x1]:
		p.append_array([Vector3(x, -0.1, z0), Vector3(x, -0.1, z1), Vector3(x, h1 + extra, z1), Vector3(x, h0 + extra, z0)])
	Kit.quad(t, p[0], p[1], p[2], p[3], col, Vector3.LEFT)
	Kit.quad(t, p[4], p[5], p[6], p[7], col, Vector3.RIGHT)
	Kit.quad(t, p[3], p[2], p[6], p[7], col, Vector3.UP)
	Kit.quad(t, p[0], p[4], p[7], p[3], col, Vector3(0, 0, signf(z0 - z1)))
	var s := ConvexPolygonShape3D.new()
	s.points = p
	collider(body, s, Vector3.ZERO)


## Solid wedge rising from y 0 at z0 to y h at z1 over x0..x1 (ramp, stair core).
func wedge_shape(body: Node, x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	var s := ConvexPolygonShape3D.new()
	s.points = PackedVector3Array([Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x0, h, z1), Vector3(x1, h, z1),
		Vector3(x0, -0.3, z0), Vector3(x1, -0.3, z0), Vector3(x0, -0.3, z1), Vector3(x1, -0.3, z1)])
	collider(body, s, Vector3.ZERO)


## Ground height at a spot (terrace or lower town; ramps not included).
func gy(x: float, z: float) -> float:
	return HA if z < EDGE_Z - 0.01 and absf(x) < 80.0 else 0.0


## Puts a scene on the ground (terrace aware).
func put(parent: Node, file: String, x: float, z: float, rot := 0.0, s := 1.0, name := "", lift := 0.05) -> Node3D:
	return place(parent, P + file, Vector3(x, gy(x, z) + lift, z), rot, s, name)


func ground(root: Node) -> void:
	_road = spline(ROAD_PTS)
	_alta = spline(ALTA_PTS)
	var g: StaticBody3D = add(root, StaticBody3D.new(), "Ground")
	box(g, Vector3(160, 1, 38), Vector3(0, -0.5, -12), M.grass, true, Vector3.ZERO, "Land")
	box(g, Vector3(160, HA + 1, 25), Vector3(0, HA / 2 - 0.5, EDGE_Z - 12.5), M.grass, true, Vector3.ZERO, "Terrace")
	for x in [-72.0, 72.0]:
		box(g, Vector3(16, 1, 33), Vector3(x, -0.5, 23.5), M.grass, true, Vector3.ZERO, "Headland")
	box(g, Vector3(92, 1, 7), Vector3(-18, -0.45, 10.5), M.paving, true, Vector3.ZERO, "Promenade")
	box(g, Vector3(36, 4.05, 7), Vector3(46, -1.975, 10.5), M.concrete, true, Vector3.ZERO, "Quay")
	var slope := atan(1.2 / 20.0)
	box(g, Vector3(92, 0.6, 20.04), Vector3(-18, -0.9, 24), M.sand, true, Vector3(slope, 0, 0), "Beach")
	var deep := atan(7.8 / 116.0)
	box(g, Vector3(250, 1, 116.3), Vector3(-97, -5.6, 92), M.seabed, false, Vector3(deep, 0, 0), "Seabed")
	box(g, Vector3(160, 1, 200), Vector3(108, -4.5, 114), M.seabed, false, Vector3.ZERO, "HarborFloor")
	var pm := PlaneMesh.new()
	pm.size = Vector2(800, 800)
	pm.subdivide_width = 160
	pm.subdivide_depth = 160
	pm.material = M.water
	mesh(root, pm, Vector3(0, -0.6, 0), Vector3.ZERO, "Water")


## Roads, sidewalks, plaza, terrace wall, ramps, stairs and the street furniture.
func street(root: Node) -> void:
	var s: StaticBody3D = add(root, StaticBody3D.new(), "Streets")
	var asphalt := []
	var paint := []
	var white := Color.WHITE
	# coast road: west and east of the plaza
	for span in [road_span(-66, -PLAZA_X), road_span(PLAZA_X, 66)]:
		ribbon(asphalt, span, -ROAD_HW, ROAD_HW, 0.03)
	# side streets on the lower level, up to the ramp foot
	for xr in [RAMP_W, RAMP_E]:
		var cx: float = (xr.x + xr.y) / 2
		ribbon(asphalt, PackedVector2Array([Vector2(cx, road_z(cx) - 2.0), Vector2(cx, RAMP_FOOT)]), -3, 3, 0.03)
	# car parks: behind the apartment block, and by the beach on the west side
	ribbon(asphalt, PackedVector2Array([Vector2(19.5, -25.6), Vector2(RAMP_E.x, -25.6)]), -5.0, 5.0, 0.035)
	ribbon(asphalt, road_span(-62, -46), ROAD_HW - 0.2, ROAD_HW + 5.4, 0.032)
	# Barrio Alto: Calle Alta and the top of the Calle del Dinero
	ribbon(asphalt, _alta, -ALTA_HW, ALTA_HW, HA + 0.03)
	ribbon(asphalt, PackedVector2Array([Vector2(-17, EDGE_Z), Vector2(-17, poly_z(_alta, -17))]), -3, 3, HA + 0.03)
	mesh(root, Kit.build(asphalt, M.asphalt), Vector3.ZERO, Vector3.ZERO, "Asphalt")

	# sidewalks (slabs with curbs and colliders)
	var w: StaticBody3D = add(root, StaticBody3D.new(), "Sidewalks")
	var north_gaps := [RAMP_W, RAMP_E]
	for span in [road_span(-66, -PLAZA_X), road_span(PLAZA_X, 66)]:
		for part in runs(span, func(p: Vector2) -> bool:
				for gx: Vector2 in north_gaps:
					if p.x > gx.x - 0.6 and p.x < gx.y + 0.6:
						return false
				return true):
			walkway(w, part, -ROAD_HW - WALK, -ROAD_HW, 0.0, 0.07, M.sidewalk, "North")
		for part in runs(span, func(p: Vector2) -> bool: return p.x < -63.0 or p.x > -46.6):  # beach car park
			walkway(w, part, ROAD_HW, ROAD_HW + WALK, 0.0, 0.07, M.sidewalk, "South")
	for side in [[RAMP_W.x - 2.0, RAMP_W.x, road_z(RAMP_W.x) - ROAD_HW - WALK + 0.3, RAMP_FOOT],  # along the weapon shop
			[RAMP_W.y, RAMP_W.y + 1.8, PLAZA_Z.x, RAMP_FOOT],  # along the casino
			[RAMP_E.x - 1.8, RAMP_E.x, road_z(RAMP_E.x) - ROAD_HW - WALK + 0.3, -20.6],
			[RAMP_E.y, RAMP_E.y + 1.8, road_z(RAMP_E.y) - ROAD_HW - WALK + 0.3, RAMP_FOOT]]:
		var cx: float = (side[0] + side[1]) / 2
		var hw: float = (side[1] - side[0]) / 2
		walkway(w, PackedVector2Array([Vector2(cx, side[2]), Vector2(cx, side[3])]), -hw, hw, 0.0, 0.07, M.sidewalk, "SideWalk")
	# stair alley path between the casino and the apartment block
	var sx := (STAIRS.x + STAIRS.y) / 2
	walkway(w, PackedVector2Array([Vector2(sx, road_z(sx) - ROAD_HW - WALK + 0.3), Vector2(sx, STAIR_FOOT)]), -1.5, 1.5, 0.0, 0.07, M.paving, "Callejon")
	# Calle Alta sidewalks
	var alta_ok := func(p: Vector2) -> bool: return p.y < -33.4
	for part in runs(_alta, alta_ok):
		walkway(w, part, -ALTA_HW - ALTA_WALK, -ALTA_HW, HA, 0.07, M.sidewalk, "AltaNorth")
	for part in runs(_alta, func(p: Vector2) -> bool: return p.y < -33.4 and (p.x < RAMP_W.x - 0.6 or p.x > RAMP_W.y + 0.6)):
		walkway(w, part, ALTA_HW, ALTA_HW + ALTA_WALK, HA, 0.07, M.sidewalk, "AltaSouth")

	plaza(root, s)
	terrace_edge(root)
	ramp(root, RAMP_W, "RampDinero")
	ramp(root, RAMP_E, "RampPuerto")
	stairs(root)
	mirador(root)

	# --- markings
	for span in [[-62.0, -PLAZA_X - 1.0], [PLAZA_X + 1.0, 62.0]]:
		var x: float = span[0]
		while x + 2.0 < span[1]:
			var c := road_at(x + 1.0)
			Kit.box(paint, Vector3(c.x, 0.04, c.z), Vector3(2.0, 0.01, 0.14), white, Basis(Vector3.UP, road_yaw(x + 1.0)))
			x += 4.5
	for span in [road_span(-62, -PLAZA_X - 0.5), road_span(PLAZA_X + 0.5, 62)]:
		ribbon(paint, span, ROAD_HW - 0.45, ROAD_HW - 0.35, 0.04)
		for part in runs(span, func(p: Vector2) -> bool: return not (p.x > RAMP_W.x - 0.5 and p.x < RAMP_W.y + 0.5) and not (p.x > RAMP_E.x - 0.5 and p.x < RAMP_E.y + 0.5)):
			ribbon(paint, part, -ROAD_HW + 0.35, -ROAD_HW + 0.45, 0.04)
	for x in [-26.0, -44.0, 22.0, 45.0]:  # zebra crossings over the coast road
		var yaw := road_yaw(x)
		for k in 8:
			var c := road_at(x, -3.5 + k * 1.0)
			Kit.box(paint, Vector3(c.x, 0.04, c.z), Vector3(3.0, 0.01, 0.5), white, Basis(Vector3.UP, yaw))
	for xr in [RAMP_W, RAMP_E]:  # zebras + stop lines at the side street mouths
		var cx: float = (xr.x + xr.y) / 2
		var mz := road_z(cx) - ROAD_HW - 1.9
		for k in 6:
			Kit.box(paint, Vector3(xr.x + 0.5 + k * 1.0, 0.04, mz), Vector3(0.5, 0.01, 2.6), white)
		Kit.box(paint, Vector3(cx - 1.5, 0.04, mz - 1.8), Vector3(3.0, 0.01, 0.3), white)
	for i in 5:  # parking bays
		Kit.box(paint, Vector3(20.0 + i * 2.8, 0.045, -28.2), Vector3(0.1, 0.01, 4.6), white)
	for i in 6:
		var c := road_at(-61.0 + i * 2.6, ROAD_HW + 2.8)
		Kit.box(paint, Vector3(c.x, 0.045, c.z), Vector3(0.1, 0.01, 4.4), white, Basis(Vector3.UP, road_yaw(c.x)))
	mesh(root, Kit.build(paint, M.road_paint), Vector3.ZERO, Vector3.ZERO, "RoadMarkings")

	street_props(root)


## Plaza del Flamenco: paved square with a fountain, between casino and sea.
func plaza(root: Node, s: StaticBody3D) -> void:
	var depth := PLAZA_Z.y - PLAZA_Z.x
	box(s, Vector3(PLAZA_X * 2, 0.08, depth), Vector3(0, 0.04, (PLAZA_Z.x + PLAZA_Z.y) / 2), M.paving, true, Vector3.ZERO, "PlazaFloor")
	box(s, Vector3(2.2, 0.01, 6.2), Vector3(0, 0.085, -10.0), M.fabric_red, false, Vector3.ZERO, "RedCarpet")
	var t := []
	var terra := Color(0.45, 0.14, 0.07)
	var cream := Color(0.86, 0.78, 0.62)
	var y := 0.084
	ring(t, FOUNTAIN, 3.45, 4.2, y, 40, cream)
	ring(t, FOUNTAIN, 4.2, 4.5, y, 40, terra)
	ring(t, FOUNTAIN, 7.4, 7.7, y, 56, terra)
	for k in 8:  # compass rose rays
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var o := Vector3(FOUNTAIN.x, y, FOUNTAIN.z)
		Kit.tri(t, o + d * 4.5 + side * 0.9, o + d * 4.5 - side * 0.9, o + d * 7.4, cream if k % 2 == 0 else terra, Vector3.UP)
	for z in [PLAZA_Z.x + 0.5, PLAZA_Z.y - 0.5]:  # border bands
		Kit.box(t, Vector3(0, y - 0.004, z), Vector3(PLAZA_X * 2 - 1.0, 0.01, 0.35), terra)
	for x in [-PLAZA_X + 0.5, PLAZA_X - 0.5]:
		Kit.box(t, Vector3(x, y - 0.004, (PLAZA_Z.x + PLAZA_Z.y) / 2), Vector3(0.35, 0.01, depth - 1.0), terra)
	vmesh(s, t, false, "Inlay")
	fountain(root)
	var props: Node3D = add(root, Node3D.new(), "PlazaProps")
	for b in [[Vector3(-6.4, 0.08, FOUNTAIN.z - 1.0), PI / 2], [Vector3(6.4, 0.08, FOUNTAIN.z - 1.0), -PI / 2],
			[Vector3(-9.8, 0.08, 1.0), PI / 2], [Vector3(9.8, 0.08, 1.0), -PI / 2]]:
		place(props, P + "bench.tscn", b[0], b[1])
	for p in [Vector3(-11.5, 0.08, -4.5), Vector3(11.5, 0.08, -4.5), Vector3(-11.5, 0.08, 4.8), Vector3(11.5, 0.08, 4.8)]:
		place(props, P + "street_lamp.tscn", p, PI / 2 if p.x < 0 else -PI / 2)
	for x in [-6.5, 6.5]:
		place(props, P + "planter_palm.tscn", Vector3(x, 0.08, -10.5), 0)
	for p in [Vector3(-9.0, 0.08, -12.2), Vector3(9.0, 0.08, -12.2), Vector3(-12.6, 0.08, 1.0), Vector3(12.6, 0.08, 1.0)]:
		place(props, P + "bush_flowers.tscn", p, p.x)
	for x in [-PLAZA_X - 0.3, PLAZA_X + 0.3]:  # bollards close the road to cars
		for k in 5:
			var c := road_at(x, -3.2 + k * 1.6)
			place(props, P + "bollard.tscn", Vector3(c.x, 0.03, c.z), 0)
	place(props, P + "trash_bin.tscn", Vector3(-8.4, 0.08, 5.6), 0)
	place(props, P + "trash_bin.tscn", Vector3(8.4, 0.08, 5.6), 0)


## The Lucky Flamingo fountain: stone basin, two bowls and a flamingo on top.
func fountain(root: Node) -> void:
	var f: StaticBody3D = add(root, StaticBody3D.new(), "Fountain")
	f.position = FOUNTAIN + Vector3(0, 0.08, 0)
	var stone := [Color(0.82, 0.74, 0.6), Color(0.9, 0.84, 0.72), Color(0.82, 0.74, 0.6), Color(0.9, 0.84, 0.72), Color(0.9, 0.84, 0.72)]
	mesh(f, Kit.lathe(PackedVector2Array([Vector2(3.45, 0.0), Vector2(3.45, 0.14), Vector2(3.25, 0.14), Vector2(3.25, 0.58), Vector2(2.85, 0.62)]),
		stone, 28, M.vertex_color), Vector3.ZERO, Vector3.ZERO, "Basin")
	mesh(f, Kit.lathe(PackedVector2Array([Vector2(2.85, 0.25), Vector2(2.85, 0.62)]), [Color(0.62, 0.56, 0.46)], 28, M.vertex_color, 0.0, TAU, false),
		Vector3.ZERO, Vector3.ZERO, "BasinInside")
	cyl(f, 2.86, 2.86, 0.04, 28, Vector3(0, 0.26, 0), M.plaster_teal, false, "BasinFloor")
	cyl(f, 2.86, 2.86, 0.02, 28, Vector3(0, 0.46, 0), M.fountain_water, false, "Water")
	mesh(f, Kit.lathe(PackedVector2Array([Vector2(0.55, 0.3), Vector2(0.45, 0.7), Vector2(0.28, 0.85), Vector2(0.24, 1.5),
		Vector2(0.3, 1.55), Vector2(1.15, 1.78), Vector2(1.15, 1.86), Vector2(0.2, 1.86), Vector2(0.16, 2.5), Vector2(0.55, 2.66),
		Vector2(0.55, 2.72), Vector2(0.1, 2.72)]), stone, 20, M.vertex_color), Vector3.ZERO, Vector3.ZERO, "Column")
	cyl(f, 1.08, 1.08, 0.02, 20, Vector3(0, 1.83, 0), M.fountain_water, false, "BowlWater")
	cyl(f, 1.12, 1.26, 1.3, 20, Vector3(0, 1.17, 0), M.fountain_sheet, false, "Sheet")
	cyl(f, 0.53, 0.62, 0.8, 14, Vector3(0, 2.3, 0), M.fountain_sheet, false, "SheetTop")
	# flamingo
	var t := []
	var pink := Color(0.95, 0.25, 0.45)
	var pink2 := Color(1.0, 0.45, 0.6)
	var top := Vector3(0, 2.72, 0)
	for sx in [-0.08, 0.08]:
		Kit.box(t, top + Vector3(sx, 0.32, 0), Vector3(0.03, 0.64, 0.03), Color(0.85, 0.3, 0.4))
	rng.seed = 909
	Kit.blob(t, top + Vector3(0, 0.82, -0.05), 0.3, Vector3(0.8, 0.7, 1.25), 0.08, pink, pink2, rng, 8, 5)
	Kit.box(t, top + Vector3(0, 0.82, -0.38), Vector3(0.12, 0.14, 0.3), pink.darkened(0.2), Basis(Vector3.RIGHT, -0.5))  # tail
	var neck := [top + Vector3(0, 0.95, 0.22), top + Vector3(0, 1.25, 0.3), top + Vector3(0, 1.5, 0.18), top + Vector3(0, 1.62, 0.26)]
	for i in neck.size() - 1:
		var a: Vector3 = neck[i]
		var b: Vector3 = neck[i + 1]
		var dir := (b - a).normalized()
		var axis := Vector3.UP.cross(dir)
		var bas := Basis(axis.normalized(), Vector3.UP.angle_to(dir)) if axis.length() > 0.001 else Basis.IDENTITY
		Kit.box(t, (a + b) / 2, Vector3(0.08, a.distance_to(b) + 0.04, 0.08), pink, bas)
	Kit.blob(t, top + Vector3(0, 1.64, 0.3), 0.09, Vector3(1, 0.9, 1.3), 0.03, pink2, pink, rng, 6, 4)
	Kit.box(t, top + Vector3(0, 1.6, 0.44), Vector3(0.05, 0.06, 0.14), Color(0.05, 0.05, 0.05), Basis(Vector3.RIGHT, 0.6))
	for sx in [-1.0, 1.0]:  # wings
		Kit.box(t, top + Vector3(sx * 0.22, 0.86, -0.08), Vector3(0.05, 0.22, 0.5), pink.darkened(0.12), Basis(Vector3.FORWARD, sx * 0.3))
	vmesh(f, t, false, "Flamingo")
	col_cyl(f, 3.45, 0.62, Vector3(0, 0.31, 0))
	var jet := CPUParticles3D.new()  # water arcs from the top bowl
	jet.position = Vector3(0, 2.7, 0)
	jet.amount = 70
	jet.lifetime = 0.9
	jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	jet.emission_ring_axis = Vector3.UP
	jet.emission_ring_radius = 0.5
	jet.emission_ring_inner_radius = 0.45
	jet.emission_ring_height = 0.0
	jet.direction = Vector3(0, 1, 0)
	jet.spread = 25.0
	jet.initial_velocity_min = 1.0
	jet.initial_velocity_max = 1.6
	jet.particle_flag_align_y = true
	jet.scale_amount_min = 0.6
	jet.scale_amount_max = 1.0
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.12
	drop.radial_segments = 4
	drop.rings = 2
	drop.material = M.fountain_drop
	jet.mesh = drop
	add(f, jet, "Spray")
	var plaque := flat_label(f, "PLAZA DEL FLAMENCO\n1962", Vector3(0, 0.36, 3.26), 60, Color(0.25, 0.18, 0.1), 0.0, 0.0035)
	plaque.rotation = Vector3.ZERO


## Retaining wall of the Barrio Alto with a parapet, pilasters and bougainvillea.
func terrace_edge(root: Node) -> void:
	var w: StaticBody3D = add(root, StaticBody3D.new(), "TerraceWall")
	var x := -80.0
	var flowers := []
	rng.seed = 314
	for o in [Vector2(RAMP_W.x - 0.35, RAMP_W.y + 0.35), Vector2(STAIRS.x - 0.3, STAIRS.y + 0.3), Vector2(RAMP_E.x - 0.35, RAMP_E.y + 0.35), Vector2(80, 80)]:
		var len: float = o.x - x
		if len > 0.1:
			var mid := x + len / 2
			box(w, Vector3(len, HA + 0.8, 0.35), Vector3(mid, (HA + 0.8) / 2 - 0.15, EDGE_Z + 0.175), M.stone_wall, true, Vector3.ZERO, "Wall")
			box(w, Vector3(len, 0.1, 0.5), Vector3(mid, HA + 0.7, EDGE_Z + 0.175), M.plaster_white, false, Vector3.ZERO, "Cap")
			var px := x + 3.0
			while px < o.x - 1.0:
				box(w, Vector3(0.55, HA + 0.95, 0.5), Vector3(px, (HA + 0.95) / 2 - 0.15, EDGE_Z + 0.25), M.stone_wall, false, Vector3.ZERO, "Pilaster")
				if rng.randf() < 0.35 and absf(px) < 62.0:  # bougainvillea spilling over the wall
					for k in 7:
						var c := Vector3(px + 1.5 + rng.randf_range(-1.2, 1.2), HA + 0.6 - k * 0.22 + rng.randf_range(-0.1, 0.1), EDGE_Z + 0.42)
						var hot := Color(0.75, 0.04, 0.4) if rng.randf() < 0.7 else Color(0.12, 0.38, 0.12)
						Kit.blob(flowers, c, 0.32 - k * 0.025, Vector3(1.3, 0.8, 0.6), 0.25, hot, hot.lightened(0.15), rng, 6, 3)
				px += 6.0
		x = o.y
	vmesh(w, flowers, false, "Bougainvillea")


## Street ramp from the lower town (foot) up to the terrace edge.
func ramp(root: Node, xr: Vector2, name: String) -> void:
	var r: StaticBody3D = add(root, StaticBody3D.new(), name)
	wedge_shape(r, xr.x, xr.y, RAMP_FOOT, EDGE_Z, HA)
	var top := []
	Kit.quad(top, Vector3(xr.x, 0.03, RAMP_FOOT), Vector3(xr.y, 0.03, RAMP_FOOT), Vector3(xr.y, HA + 0.03, EDGE_Z), Vector3(xr.x, HA + 0.03, EDGE_Z), Color.WHITE, Vector3.UP)
	mesh(r, Kit.build(top, M.asphalt), Vector3.ZERO, Vector3.ZERO, "Road")
	var t := []
	slope_wall(r, t, xr.x - 0.35, xr.x, RAMP_FOOT, EDGE_Z, 0.0, HA, 0.7)
	slope_wall(r, t, xr.y, xr.y + 0.35, RAMP_FOOT, EDGE_Z, 0.0, HA, 0.7)
	mesh(r, Kit.build(t, M.stone_wall), Vector3.ZERO, Vector3.ZERO, "Walls")


## Escalera de los Gatos: tiled stairs between the casino and the apartment block.
func stairs(root: Node) -> void:
	var s: StaticBody3D = add(root, StaticBody3D.new(), "Stairs")
	var n := 10
	var run := (STAIR_FOOT - EDGE_Z) / n
	var rise := HA / n
	var steps := []
	var tiles := []
	var blue := Color(0.04, 0.14, 0.5)
	var bone := Color(0.85, 0.85, 0.82)
	var ochre := Color(0.85, 0.55, 0.08)
	var w := STAIRS.y - STAIRS.x
	for k in range(1, n + 1):
		var front := STAIR_FOOT - (k - 1) * run
		Kit.box(steps, Vector3((STAIRS.x + STAIRS.y) / 2, k * rise / 2, front - run / 2), Vector3(w, k * rise, run), Color.WHITE)
		for i in 8:  # azulejo risers
			var x0 := STAIRS.x + i * w / 8
			var col := blue if (i + k) % 2 == 0 else bone
			if i == 3 or i == 4:
				col = ochre if k % 2 else blue
			Kit.quad(tiles, Vector3(x0 + 0.02, (k - 1) * rise + 0.02, front + 0.004), Vector3(x0 + w / 8 - 0.02, (k - 1) * rise + 0.02, front + 0.004),
				Vector3(x0 + w / 8 - 0.02, k * rise - 0.02, front + 0.004), Vector3(x0 + 0.02, k * rise - 0.02, front + 0.004), col, Vector3.BACK)
	mesh(s, Kit.build(steps, M.sidewalk), Vector3.ZERO, Vector3.ZERO, "Steps")
	vmesh(s, tiles, false, "Azulejos")
	wedge_shape(s, STAIRS.x, STAIRS.y, STAIR_FOOT, EDGE_Z, HA)
	var t := []
	slope_wall(s, t, STAIRS.x - 0.3, STAIRS.x, STAIR_FOOT, EDGE_Z, 0.0, HA, 0.55)
	slope_wall(s, t, STAIRS.y, STAIRS.y + 0.3, STAIR_FOOT, EDGE_Z, 0.0, HA, 0.55)
	mesh(s, Kit.build(t, M.stone_wall), Vector3.ZERO, Vector3.ZERO, "Walls")
	var rails := []
	var ang := atan2(HA, STAIR_FOOT - EDGE_Z)
	var steel := Color(0.12, 0.13, 0.14)
	for x in [STAIRS.x - 0.15, STAIRS.y + 0.15]:
		var mid := Vector3(x, HA / 2 + 0.55 + 0.45, (STAIR_FOOT + EDGE_Z) / 2)
		Kit.box(rails, mid, Vector3(0.05, 0.05, Vector2(STAIR_FOOT - EDGE_Z, HA).length() + 0.2), steel, Basis(Vector3.RIGHT, ang))
		for k in 4:
			var z := lerpf(STAIR_FOOT - 0.2, EDGE_Z + 0.2, k / 3.0)
			var h := HA * (STAIR_FOOT - z) / (STAIR_FOOT - EDGE_Z) + 0.55
			Kit.box(rails, Vector3(x, h + 0.22, z), Vector3(0.04, 0.45, 0.04), steel)
	vmesh(s, rails, false, "Handrails")


## Lookout at the west end of the Calle Alta.
func mirador(root: Node) -> void:
	var m: StaticBody3D = add(root, StaticBody3D.new(), "Mirador")
	var c := Vector3(-57, HA, -35.5)
	var t := []
	ring(t, c, 0.0, 4.6, HA + 0.05, 24, Color.WHITE)
	mesh(m, Kit.build(t, M.paving), Vector3.ZERO, Vector3.ZERO, "Floor")
	var d := []
	ring(d, c, 1.2, 1.5, HA + 0.055, 24, Color(0.45, 0.14, 0.07))
	vmesh(m, d, false, "Inlay")
	place(m, P + "bench.tscn", c + Vector3(-2.2, 0.05, 1.6), 0.25)
	place(m, P + "bench.tscn", c + Vector3(2.2, 0.05, 1.6), -0.25)
	place(m, P + "street_lamp.tscn", c + Vector3(-3.8, 0.05, -1.8), 1.2)
	place(m, P + "palm_tree_b.tscn", c + Vector3(3.5, 0.0, -2.5), 0.7)
	# coin telescope looking out over the bay
	var tel := []
	var green := Color(0.06, 0.2, 0.16)
	Kit.box(tel, Vector3(0, 0.55, 0), Vector3(0.12, 1.1, 0.12), green)
	Kit.box(tel, Vector3(0, 1.15, 0), Vector3(0.22, 0.2, 0.22), green)
	Kit.bevel_box(tel, Vector3(0, 1.32, 0.05), Vector3(0.18, 0.18, 0.7), 0.04, Color(0.7, 0.55, 0.15), Basis(Vector3.RIGHT, -0.18))
	Kit.box(tel, Vector3(0, 1.38, 0.43), Vector3(0.2, 0.2, 0.06), Color(0.05, 0.05, 0.06), Basis(Vector3.RIGHT, -0.18))
	var tm := vmesh(m, tel, false, "Telescope")
	tm.position = c + Vector3(0, 0.05, 3.2)
	col_box(m, Vector3(0.3, 1.4, 0.3), c + Vector3(0, 0.75, 3.2))


func street_props(root: Node) -> void:
	var props: Node3D = add(root, Node3D.new(), "StreetProps")
	for x in [-58.0, -46.0, -34.0, 21.0, 29.5, 44.0, 56.0]:  # lamps, north side
		var c := road_at(x, -ROAD_HW - 1.9)
		place(props, P + "street_lamp.tscn", c + Vector3(0, 0.07, 0), road_yaw(x))
	for x in [-52.0, -38.0, -22.0, 18.0, 30.0, 42.0, 54.0]:  # south side (behind the beach car park out west)
		var c := road_at(x, ROAD_HW + (5.9 if x < -46.0 else 1.9))
		place(props, P + "street_lamp.tscn", c + Vector3(0, 0.07, 0), road_yaw(x) + PI)
	for x in [-36.5, 27.0]:
		var c := road_at(x, -ROAD_HW - 2.0)
		place(props, P + "trash_bin.tscn", c + Vector3(0, 0.07, 0), 0)
	for x in [-32.5, 24.5]:
		var c := road_at(x, ROAD_HW + 1.0)
		place(props, P + "trash_bin.tscn", c + Vector3(0, 0.07, 0), 0)
	var stop := road_at(-40.5, -ROAD_HW - 1.6)
	place(props, P + "bus_stop.tscn", stop + Vector3(0, 0.07, 0), road_yaw(-40.5))
	place(props, P + "hydrant.tscn", road_at(-33.0, -ROAD_HW - 2.2) + Vector3(0, 0.07, 0), 0)
	place(props, P + "hydrant.tscn", road_at(31.0, ROAD_HW + 0.5) + Vector3(0, 0.07, 0), 0)
	street_plate(props, Vector3(RAMP_W.y + 0.8, 0.07, road_z(RAMP_W.y) - ROAD_HW - WALK + 0.6), PI / 2, "CALLE DEL DINERO")
	street_plate(props, Vector3(RAMP_E.x - 0.8, 0.07, road_z(RAMP_E.x) - ROAD_HW - WALK + 0.6), -PI / 2, "CALLE DEL PUERTO")
	street_plate(props, Vector3(RAMP_W.y + 0.5, HA, -34.0), PI / 2, "CALLE ALTA")
	street_plate(props, Vector3(STAIRS.y + 0.9, 0.07, STAIR_FOOT + 1.5), -PI / 2, "ESCALERA DE\nLOS GATOS")
	street_plate(props, Vector3(-PLAZA_X - 0.8, 0.07, -5.7), PI / 2, "PLAZA DEL\nFLAMENCO")
	# road closed at the west end
	var yaw := road_yaw(-61.5)
	for k in 4:
		var c := road_at(-61.5, -3.0 + k * 2.0)
		box(props, Vector3(0.3, 1.0, 1.6), c + Vector3(0, 0.5, 0), M.fabric_red if k % 2 == 0 else M.fabric_white, true, Vector3(0, yaw, 0), "Barrier")
	var sign2 := place(props, P + "sign.tscn", road_at(-60.2, -1.5), PI / 2 + yaw, 1.0, "RoadClosedSign")
	sign2.set("text", "CARRETERA CERRADA\n(siesta)")
	var sign3 := place(props, P + "sign.tscn", Vector3(-56, 0.05, 9), 0.3, 1.2, "WelcomeSign")
	sign3.set("text", "BIENVENIDOS A PALM BAY\nInwoners: ja")
	# parked cars
	for c in [["car_teal.tscn", 21.4, -28.0, PI], ["taxi.tscn", 24.2, -28.0, PI + 0.04], ["pickup_blue.tscn", 29.8, -27.6, PI - 0.03]]:
		place(props, P + c[0], Vector3(c[1], 0.035, c[2]), c[3])
	for c in [["car_red.tscn", -59.7], ["car_cream.tscn", -54.5], ["car_teal.tscn", -49.3]]:
		var p := road_at(c[1], ROAD_HW + 2.9)
		place(props, P + c[0], p + Vector3(0, 0.035, 0), road_yaw(c[1]) + randf_range(-0.04, 0.04))
	for c in [["car_cream.tscn", -34.0], ["car_red.tscn", 4.5]]:  # parallel parked in the Calle Alta
		var p := Vector2(c[1], poly_z(_alta, c[1]) - ALTA_HW + 1.1)
		place(props, P + c[0], Vector3(p.x, HA + 0.03, p.y), PI / 2 + poly_yaw(_alta, c[1]))
	place(props, P + "street_lamp.tscn", Vector3(31.8, 0.035, -22.2), PI)
	# Calle Alta furniture
	for x in [-46.0, -34.0, -20.0, -8.0, 4.0, 16.0, 26.0]:
		var p := Vector2(x, poly_z(_alta, x) - ALTA_HW - 0.8)
		place(props, P + "street_lamp.tscn", Vector3(p.x, HA + 0.07, p.y), poly_yaw(_alta, x))
	var hedge := []
	rng.seed = 2718
	for seg in [[-50.0, -21.5], [-12.0, 13.5], [18.5, 31.0]]:  # hedges along the parapet
		var hx: float = seg[0]
		while hx < seg[1]:
			Kit.blob(hedge, Vector3(hx, HA + 0.45, EDGE_Z - 1.0), 0.65, Vector3(1.2, 0.8, 0.8), 0.2, Color(0.08, 0.32, 0.1), Color(0.14, 0.42, 0.14), rng, 6, 4)
			hx += 1.1
	var hb: StaticBody3D = add(props, StaticBody3D.new(), "Hedges")
	vmesh(hb, hedge, false, "Hedge")
	for seg in [[-50.0, -21.5], [-12.0, 13.5], [18.5, 31.0]]:
		col_box(hb, Vector3(seg[1] - seg[0] + 0.6, 1.0, 1.0), Vector3((seg[0] + seg[1]) / 2, HA + 0.5, EDGE_Z - 1.0))
	water_tower(props, Vector3(27, HA, -46))
	alley(props)


## Enamel street name plate on a post (blue border, Spanish style), readable both ways.
func street_plate(parent: Node, pos: Vector3, yaw: float, text: String) -> void:
	var n: StaticBody3D = add(parent, StaticBody3D.new(), "Plate")
	n.position = pos
	n.rotation.y = yaw
	cyl(n, 0.045, 0.05, 2.7, 6, Vector3(0, 1.35, 0), M.lamp_green, false, "Post")
	box(n, Vector3(1.3, 0.42 if "\n" in text else 0.3, 0.04), Vector3(0, 2.45, 0), M.plaster_white, false, Vector3.ZERO, "Plate")
	box(n, Vector3(1.36, 0.48 if "\n" in text else 0.36, 0.03), Vector3(0, 2.45, 0), M.street_blue, false, Vector3.ZERO, "Border")
	for side in [1.0, -1.0]:
		var l := label(n, text, Vector3(0, 2.45, 0.025 * side), 32, Color(0.05, 0.12, 0.45), false, Vector3(0, 0 if side > 0 else PI, 0), "Name")
		l.outline_size = 0
		l.pixel_size = 0.005
		l.font_size = 30 if "\n" in text else 36
	col_cyl(n, 0.06, 2.7, Vector3(0, 1.35, 0))


## Water tower in the little park at the east end of the Barrio Alto (landmark).
func water_tower(parent: Node, pos: Vector3) -> void:
	var w: StaticBody3D = add(parent, StaticBody3D.new(), "WaterTower")
	w.position = pos
	var t := []
	var wood := Color(0.36, 0.24, 0.14)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Kit.box(t, Vector3(sx * 1.45, 3.5, sz * 1.45), Vector3(0.24, 7.0, 0.24), wood, Basis(Vector3(sz, 0, -sx).normalized(), 0.04))
			col_box(w, Vector3(0.3, 7.0, 0.3), Vector3(sx * 1.45, 3.5, sz * 1.45))
	for y in [2.2, 5.0]:  # cross braces
		for side in 4:
			var a := Basis(Vector3.UP, side * PI / 2)
			Kit.box(t, a * Vector3(0, y, 1.45), Vector3(2.9, 0.12, 0.1), wood, a * Basis(Vector3.BACK, 0.75))
			Kit.box(t, a * Vector3(0, y, 1.45), Vector3(2.9, 0.12, 0.1), wood, a * Basis(Vector3.BACK, -0.75))
	Kit.box(t, Vector3(0, 7.05, 0), Vector3(3.4, 0.2, 3.4), wood)
	vmesh(w, t, false, "Frame")
	cyl(w, 1.9, 1.9, 2.8, 16, Vector3(0, 8.55, 0), M.plaster_teal, false, "Tank")
	for y in [7.6, 9.5]:
		cyl(w, 1.95, 1.95, 0.1, 16, Vector3(0, y, 0), M.metal_dark, false, "Hoop")
	var roof := []
	Kit.cone(roof, Vector3(0, 11.0, 0), Vector3(0, 9.95, 0), 2.15, 16, Color(0.45, 0.14, 0.07), Color(0.55, 0.2, 0.1))
	vmesh(w, roof, false, "Roof")
	label(w, "PALM BAY", Vector3(0, 8.6, 1.92), 64, Color(0.98, 0.95, 0.85), false, Vector3.ZERO, "Name")
	label(w, "PALM BAY", Vector3(0, 8.6, -1.92), 64, Color(0.98, 0.95, 0.85), false, Vector3(0, PI, 0), "NameBack")


## The back alley behind the weapon shop (Machete Manny's turf).
func alley(parent: Node) -> void:
	var a: Node3D = add(parent, Node3D.new(), "Alley")
	var floor := []
	ribbon(floor, PackedVector2Array([Vector2(-40.5, -28.75), Vector2(RAMP_W.x - 0.35, -28.75)]), -2.2, 2.25, 0.025)
	ribbon(floor, PackedVector2Array([Vector2(-12.0, -30.0), Vector2(STAIRS.x - 0.3, -30.0)]), -0.95, 0.95, 0.025)
	mesh(a, Kit.build(floor, M.concrete), Vector3.ZERO, Vector3.ZERO, "AlleyFloor")
	put(a, "dumpster.tscn", -24.0, -29.7, 0.0)
	put(a, "dumpster.tscn", -33.5, -29.8, 0.05)
	put(a, "dumpster.tscn", -6.0, -30.2, 0.0)  # behind the casino
	put(a, "crate.tscn", -26.5, -29.9, 0.3)
	put(a, "crate.tscn", -26.2, -29.8, 1.0, 1.0, "", 0.95)
	put(a, "barrel.tscn", -31.2, -30.2)
	put(a, "barrel.tscn", -21.0, -27.5)
	put(a, "crate.tscn", 8.0, -30.2, 0.2)
	var graffiti := label(a, "EL TOPO\nVE TODO", Vector3(-26.0, 1.2, EDGE_Z + 0.37), 90, Color(0.95, 0.3, 0.75), false, Vector3(0, 0, 0.05), "Graffiti")
	graffiti.outline_modulate = Color(0.1, 0.05, 0.2)
	var tag := label(a, "MANNY\n★", Vector3(-32.0, 1.0, EDGE_Z + 0.37), 70, Color(0.3, 0.95, 0.5), false, Vector3(0, 0, -0.08), "Tag")
	tag.outline_modulate = Color(0.05, 0.1, 0.05)
	# washing line from the weapon shop roof to the parapet
	var line := []
	var p0 := Vector3(-28.0, 3.7, -26.6)
	var p1 := Vector3(-28.0, HA + 0.75, EDGE_Z)
	var cols := [Color(0.85, 0.1, 0.1), Color(0.9, 0.9, 0.85), Color(0.1, 0.35, 0.7), Color(0.95, 0.75, 0.1), Color(0.2, 0.6, 0.3)]
	for i in 12:
		var k0 := i / 12.0
		var k1 := (i + 1) / 12.0
		var a0 := p0.lerp(p1, k0) + Vector3.DOWN * sin(k0 * PI) * 0.35
		var a1 := p0.lerp(p1, k1) + Vector3.DOWN * sin(k1 * PI) * 0.35
		Kit.box(line, (a0 + a1) / 2, Vector3(0.015, 0.015, a0.distance_to(a1)), Color(0.9, 0.9, 0.9), Basis(Vector3.RIGHT, atan2(a1.y - a0.y, a0.z - a1.z)))
		if i % 2 == 1 and i < 11:
			var h := 0.45 + 0.2 * (i % 3)
			Kit.box(line, a1 + Vector3(0, -h / 2 - 0.02, 0), Vector3(0.55, h, 0.02), cols[i % cols.size()], Basis(Vector3.UP, PI / 2))
	vmesh(a, line, true, "WashingLine")
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(-27.0, 3.2, -27.2)
	bulb.light_color = Color(1.0, 0.7, 0.4)
	bulb.light_energy = 1.4
	bulb.omni_range = 7.0
	bulb.visible = false
	add(a, bulb, "AlleyLight")
	bulb.add_to_group("night_lights", true)
	sph(a, 0.09, bulb.position + Vector3(0, 0.2, 0), M.lamp_glow, "Bulb")


func promenade_and_beach(root: Node) -> void:
	var walls: StaticBody3D = add(root, StaticBody3D.new(), "SeaWall")
	var gaps := [[-31.5, -28.5], [-1.5, 1.5], [16.5, 19.5], [-46.5, -41.5]]
	gaps.sort_custom(func(a, b): return a[0] < b[0])
	var start := -64.0
	for g in gaps + [[28.0, 28.0]]:
		var len: float = g[0] - start
		if len > 0.1:
			box(walls, Vector3(len, 0.5, 0.35), Vector3(start + len / 2, 0.3, 14.2), M.plaster_white, true, Vector3.ZERO, "Wall")
			box(walls, Vector3(len, 0.08, 0.45), Vector3(start + len / 2, 0.58, 14.2), M.sidewalk, false, Vector3.ZERO, "WallCap")
		start = g[1]
	var props: Node3D = add(root, Node3D.new(), "PromenadeProps")
	var palms := ["palm_tree_a.tscn", "palm_tree_b.tscn", "palm_tree_c.tscn"]
	var i := 0
	for x in range(-58, 27, 8):
		place(props, P + palms[i % 3], Vector3(x + 6, 0.05, 8.6), rng.randf() * TAU)
		i += 1
	for x in [-50.0, -34.0, -18.0, -10.0, 6.0, 22.0]:
		place(props, P + "bench.tscn", Vector3(x, 0.05, 12.6), 0)
		place(props, P + "trash_bin.tscn", Vector3(x + 1.6, 0.05, 12.8), 0)
	for x in range(-52, 25, 16):
		place(props, P + "street_lamp.tscn", Vector3(x, 0.05, 13.4), PI)
	for x in [-26.0, 12.0]:
		place(props, P + "bush_flowers.tscn", Vector3(x, 0.05, 12.8), rng.randf() * TAU)
	# beach
	var beach: Node3D = add(root, Node3D.new(), "BeachProps")
	var parasols := [[-52.0, 18.0], [-36.0, 20.0], [-22.0, 18.5], [-12.0, 20.5], [6.0, 19.0], [14.0, 21.0]]
	var towel_cols := [M.fabric_red, M.fabric_teal, M.fabric_yellow, M.accent_pink]
	var towels: StaticBody3D = add(beach, StaticBody3D.new(), "Towels")
	for j in parasols.size():
		var px: float = parasols[j][0]
		var pz: float = parasols[j][1]
		place(beach, P + ("parasol_red.tscn" if j % 2 == 0 else "parasol_teal.tscn"), Vector3(px, beach_y(pz) - 0.1, pz), rng.randf() * TAU)
		place(beach, P + "lounger.tscn", Vector3(px - 1.0, beach_y(pz) - 0.05, pz + 0.3), rng.randf_range(-0.2, 0.2))
		place(beach, P + "lounger.tscn", Vector3(px + 1.0, beach_y(pz) - 0.05, pz + 0.3), rng.randf_range(-0.2, 0.2))
		var tz := pz + 2.5
		box(towels, Vector3(0.9, 0.02, 1.8), Vector3(px + 2.8, beach_y(tz) + 0.01, tz), towel_cols[j % 4], false, Vector3(atan(0.06), rng.randf_range(-0.5, 0.5), 0), "Towel")
	for p in [Vector3(-45, 0, 16.0), Vector3(-43.6, 0, 16.2), Vector3(-42.4, 0, 16.1)]:
		var sb := place(beach, P + "surfboard.tscn", Vector3(p.x, beach_y(p.z) - 0.2, p.z), rng.randf_range(-0.3, 0.3))
		sb.rotation.x = -0.25
	for p in [Vector3(-60, 0, 20), Vector3(-58, 0, 23), Vector3(25, 0, 17), Vector3(26, 0, 22), Vector3(-8, 0, 24.5)]:
		place(beach, P + ("rock_b.tscn" if rng.randf() > 0.5 else "rock_a.tscn"), Vector3(p.x, beach_y(p.z) - 0.4, p.z), rng.randf() * TAU)
	place(beach, P + "palm_tree_b.tscn", Vector3(-54, beach_y(16), 16), 0.4)
	place(beach, P + "palm_tree_a.tscn", Vector3(22, beach_y(16.5), 16.5), 2.0)
	# volleyball net
	for z in [15.5, 22.5]:
		cyl(towels, 0.05, 0.05, 2.6, 6, Vector3(-28, beach_y(z) + 1.2, z), M.fabric_white, false, "NetPost")
	box(towels, Vector3(0.02, 0.8, 7.0), Vector3(-28, beach_y(19) + 2.0, 19), M.black, false, Vector3(atan(0.06), 0, 0), "Net")
	# sandcastle + ball
	var castle := []
	var sand_col := Color(0.93, 0.8, 0.55)
	Kit.box(castle, Vector3(0, 0.2, 0), Vector3(0.8, 0.4, 0.8), sand_col)
	for o in [Vector3(-0.4, 0, -0.4), Vector3(0.4, 0, -0.4), Vector3(-0.4, 0, 0.4), Vector3(0.4, 0, 0.4)]:
		Kit.box(castle, o + Vector3(0, 0.3, 0), Vector3(0.25, 0.6, 0.25), sand_col.darkened(0.05))
	Kit.cone(castle, Vector3(0, 0.75, 0), Vector3(0, 0.4, 0), 0.25, 6, sand_col, sand_col.darkened(0.08))
	mesh(beach, Kit.build(castle, M.vertex_color), Vector3(-6, beach_y(22) - 0.05, 22), Vector3(0, 0.5, 0), "Sandcastle")
	var ball := []
	Kit.cone(ball, Vector3(0, 0.25, 0), Vector3(0, 0, 0), 0.25, 6, Color(0.9, 0.2, 0.2), Color(1, 1, 1))
	Kit.cone(ball, Vector3(0, -0.25, 0), Vector3(0, 0, 0), 0.25, 6, Color(1, 1, 1), Color(0.2, 0.5, 0.9))
	mesh(beach, Kit.build(ball, M.vertex_color), Vector3(-24, beach_y(20) + 0.2, 20), Vector3.ZERO, "BeachBall")
	place(beach, P + "lifeguard_tower.tscn", Vector3(-15.5, beach_y(18.0) - 0.15, 18.0), PI + 0.15)
	var sign := place(beach, P + "sign.tscn", Vector3(-3.5, beach_y(15.5), 15.5), 0.2, 1.0, "BeachSign")
	sign.set("text", "PLAYA DORADA\nNiet de krabben voeren.\nZe onthouden gezichten.")


func harbor(root: Node) -> void:
	var h: Node3D = add(root, Node3D.new(), "Harbor")
	var pier: StaticBody3D = add(h, StaticBody3D.new(), "Pier")
	var planks := []
	for i in 65:
		var c := Color(0.62, 0.45, 0.3) if i % 2 == 0 else Color(0.56, 0.4, 0.26)
		Kit.box(planks, Vector3(42, -0.025, 14.2 + i * 0.4), Vector3(4.0, 0.15, 0.38), c.lerp(Color(0.7, 0.55, 0.38), rng.randf() * 0.3))
	for z in range(16, 41, 4):
		for x in [40.1, 43.9]:
			Kit.box(planks, Vector3(x, -1.8, z), Vector3(0.3, 4.4, 0.3), Color(0.4, 0.28, 0.18))
	vmesh(pier, planks, false, "Deck")
	col_box(pier, Vector3(4, 0.15, 26), Vector3(42, -0.025, 27))
	for z in [22.0, 34.0]:
		place(h, P + "street_lamp.tscn", Vector3(40.4, 0.05, z), PI / 2)
	for x in [30.0, 35.0, 48.0, 53.0, 58.0]:
		place(h, P + "bollard.tscn", Vector3(x, 0.05, 13.5), 0)
	for z in [20.0, 28.0, 36.0]:
		place(h, P + "bollard.tscn", Vector3(43.6, 0.05, z), 0)
	place(h, P + "fishing_boat.tscn", Vector3(35.5, -0.6, 26), 0.05)
	place(h, P + "boat_small.tscn", Vector3(46.5, -0.6, 24), PI + 0.1)
	place(h, P + "boat_small.tscn", Vector3(47.5, -0.6, 33), PI - 0.15)
	place(h, P + "container_red.tscn", Vector3(57, 0.05, 10.2), 0)
	place(h, P + "container_blue.tscn", Vector3(57, 2.65, 10.2), 0.04)
	place(h, P + "container_yellow.tscn", Vector3(50.5, 0.05, 10.2), 0)
	for p in [Vector3(31, 0.05, 9), Vector3(32, 0.05, 9.2), Vector3(31.5, 0.95, 9.1), Vector3(46.5, 0.05, 9.0)]:
		place(h, P + "crate.tscn", p, rng.randf_range(-0.4, 0.4))
	for p in [Vector3(33.5, 0.05, 9.4), Vector3(34.2, 0.05, 9.0), Vector3(45.5, 0.05, 11.0)]:
		place(h, P + "barrel.tscn", p, 0)
	for x in [62.6]:
		for z in range(-40, 14, 2):
			place(h, P + "fence.tscn", Vector3(x, gy(x, z + 1) + (0.05 if z > -8 else 0.0), z + 1), PI / 2)
	var sign := place(h, P + "sign.tscn", Vector3(60.5, 0.05, 6.5), -0.6, 1.0, "HarborSign")
	sign.set("text", "PUERTO\nAlleen personeel\n(en meeuwen)")
	for z in range(15, 34, 3):
		place(h, P + "rock_b.tscn", Vector3(28.5 + rng.randf_range(-0.6, 0.6), -1.2, z), rng.randf() * TAU)


func scenery(root: Node) -> void:
	var s: Node3D = add(root, Node3D.new(), "Scenery")
	var t := []
	var g1 := Color(0.22, 0.5, 0.24)
	var g2 := Color(0.35, 0.62, 0.28)
	for x in range(-80, 81, 20):
		Kit.blob(t, Vector3(x + rng.randf_range(-4, 4), -2, -69 + rng.randf_range(-3, 3)), 14, Vector3(1.4, 0.7, 1.0), 0.3, g1, g2, rng, 8, 5)
	for z in range(-50, 45, 14):
		Kit.blob(t, Vector3(-70, -1, z), 8, Vector3(1.0, 0.9, 1.0), 0.35, Color(0.36, 0.34, 0.32), Color(0.47, 0.44, 0.41), rng, 7, 4)
		Kit.blob(t, Vector3(72, -2, z), 10, Vector3(1.0, 0.7, 1.0), 0.3, g1, g2, rng, 7, 4)
	Kit.blob(t, Vector3(10, -10, -190), 70, Vector3(1.6, 0.85, 1.0), 0.22, Color(0.2, 0.45, 0.25), Color(0.3, 0.55, 0.3), rng, 10, 6)
	Kit.blob(t, Vector3(-150, -6, 230), 30, Vector3(1.5, 0.45, 1.0), 0.25, g1, g2, rng, 8, 5)
	Kit.blob(t, Vector3(160, -6, 260), 22, Vector3(1.6, 0.5, 1.0), 0.25, g1, g2, rng, 8, 5)
	mesh(s, Kit.build(t, M.vertex_color), Vector3.ZERO, Vector3.ZERO, "Hills")
	for i in 24:  # backdrop behind the Barrio Alto (beyond the north bound)
		var p := Vector3(-58 + i * 5.0 + rng.randf_range(-1.5, 1.5), HA, rng.randf_range(-55, -51.5))
		place(s, P + ["palm_tree_a.tscn", "palm_tree_b.tscn", "palm_tree_c.tscn", "flame_tree.tscn"][i % 4], p, rng.randf() * TAU, rng.randf_range(0.9, 1.25))
	for i in 20:
		var p := Vector3(rng.randf_range(-60, 60), HA, rng.randf_range(-55.5, -50.5))
		place(s, P + ("bush.tscn" if i % 3 else "bush_flowers.tscn"), p, rng.randf() * TAU, rng.randf_range(1.0, 1.8))


func interactions(root: Node) -> void:
	var it: Node3D = add(root, Node3D.new(), "Interactables")
	place(it, P + "casino_table.tscn", Vector3(5.5, 0.06, -9.8), 0)
	var marco := place(it, "res://npcs/npc.tscn", Vector3(5.5, 0.06, -10.75), 0.0, 1.0, "DealerMarco")
	marco.set("npc_name", "Marco")
	marco.set("profile", load("res://data/npcs/casino_staff.tres"))
	marco.set("shirt_color", Color(0.1, 0.1, 0.12))
	marco.set("outfit", "dealer")
	marco.set("lines", PackedStringArray(["Buiten spelen is beter: hier ziet de baas je niet.", "Hit of stand, amigo. De zon wacht niet."]))
	place(it, P + "slot_machine.tscn", Vector3(-5.0, 0.06, -12.2), 0)
	place(it, P + "party_button.tscn", Vector3(10, 0.05, 11.5), 0)
	place(it, P + "pickup_coconut.tscn", Vector3(-53.2, beach_y(16.6) - 0.05, 16.6), 0)
	place(it, P + "pickup_wallet.tscn", Vector3(-18.3, 0.51, 12.55), 0.3)
	place(it, P + "pickup_bottle.tscn", Vector3(7.2, 0.05, 12.9), 0)
	# business desks: [business id, sign title, position, rotation]
	for d in [["fruit_stand", "LA BANANA LOCA", Vector3(-22.0, 0.06, -7.6), 0.0],
			["tiki_bar", "TIKI LOCO - SOCIO", Vector3(-40.2, beach_y(19.5), 19.5), PI],
			["souvenir_shop", "RECUERDOS AUTÉNTICOS", Vector3(20.0, 0.05, -8.2), 0.0],
			["smuggling", "IMPORT / EXPORT (VRAAG NIETS)", Vector3(53.0, 0.05, -7.6), 0.0],
			["casino_share", "LUCKY FLAMINGO - INVERSIONES", Vector3(-8.0, 0.06, -10.0), 0.0]]:
		business_desk(it, d[0], d[1], d[2], d[3])
	var nr: Node3D = add(root, Node3D.new(), "Npcs")
	# [scene name, profile, position, rotation, name override, own lines, shop]
	var people := [
		["Tito", "merchant_friendly", Vector3(-44, beach_y(17.6), 17.6), 0.0, "Tito",
			["Bienvenido bij Tiki Loco!", "Cocktails zijn gratis. De parapluutjes kosten 40 pesos.", "Ik werk hier al 20 jaar. Ik heb nooit gesolliciteerd."], null],
		["SenoraLupe", "resident", Vector3(-17.0, 0.05, 11.6), PI, "Señora Lupe",
			["Jongeman, het casino eet zielen. En mijn pensioen.", "Ik win elke dinsdag. Vandaag is het dinsdag. Volgens mij.", "Heb jij mijn portemonnee gezien?"], null],
		["Gerrit", "tourist", Vector3(3.2, 0.06, -8.6), PI * 0.85, "Gerrit uit Zwolle",
			["Goedemiddag! Gerrit, uit Zwolle. Hier op vakantie.", "Ik heb 300 euro verloren. Daarna 300 euro gewonnen. Daarna 900 verloren.", "Weet jij waar je hier hagelslag kunt kopen?"], null],
		["ElTopo", "merchant_shady", Vector3(55.5, 0.05, 12.4), -PI / 2, "El Topo", [], "black_market"],
		["DonRamon", "merchant_grumpy", Vector3(-27.0, 0.06, -9.6), 0.0, "", [], "general_store"],
		["Tourist1", "tourist", Vector3(-10, 0.05, 11), 0.0, "", [], null],
		["Tourist2", "tourist", Vector3(12, beach_y(20), 20), 0.0, "", [], null],
		["Tourist3", "tourist", Vector3(-25, beach_y(21), 21), 0.0, "", [], null],
		["Resident1", "resident", Vector3(-30, 0.05, -6), 0.0, "", [], null],
		["Resident2", "resident", Vector3(20, 0.05, 9), 0.0, "", [], null],
		["Resident3", "resident", Vector3(-8, 0.05, -5.5), 0.0, "", [], null],
		["Pepe", "islander_strange", Vector3(-5, beach_y(22), 22), 0.0, "", [], null],
		["Manny", "criminal", Vector3(-28, 0.05, -28.8), PI / 2, "Machete Manny", [], null],
		["Chucho", "criminal", Vector3(50, 0.05, 9), 0.0, "Chucho", [], null],
		["Guard1", "guard", Vector3(-3, 0.06, -9.5), 0.0, "Bewaker Tank", [], null],
		["Guard2", "guard", Vector3(3, 0.06, -9.5), 0.0, "Bewaker Kleintje", [], null],
		["Police1", "police", Vector3(-35, 0.05, -5.5), 0.0, "Agente Ruiz", [], null],
		["Police2", "police", Vector3(30, 0.05, -5.5), 0.0, "Agente Bombón", [], null],
	]
	for n in people:
		var npc := place(nr, "res://npcs/npc.tscn", n[2], n[3], 1.0, n[0])
		npc.set("profile", load("res://data/npcs/%s.tres" % n[1]))
		if n[4] != "":
			npc.set("npc_name", n[4])
		if not (n[5] as Array).is_empty():
			npc.set("lines", PackedStringArray(n[5]))
		if n[6]:
			npc.set("shop", load("res://data/shops/%s.tres" % n[6]))
		if n[4] in ["Señora Lupe", "Gerrit uit Zwolle"]:
			npc.set("stay_home", true)
	var topo_sign := place(it, P + "sign.tscn", Vector3(54.0, 0.05, 13.4), -PI / 2 + 0.3, 0.6, "TopoSign")
	topo_sign.set("text", "HIER WORDT\nNIETS VERKOCHT")
	npc_places(root)


## Places that NPC routines refer to by tag.
func npc_places(root: Node) -> void:
	var pr: Node3D = add(root, Node3D.new(), "NpcPlaces")
	var spots := {
		"beach": [Vector3(-20, 0, 20), Vector3(-5, 0, 21), Vector3(10, 0, 20), Vector3(-35, 0, 21), Vector3(22, 0, 19)],
		"promenade": [Vector3(-20, 0.05, 10), Vector3(0, 0.05, 11), Vector3(20, 0.05, 10), Vector3(-40, 0.05, 10)],
		"plaza": [Vector3(0, 0.1, -8.5), Vector3(-5, 0.1, -9), Vector3(5, 0.1, -9), Vector3(-7, 0.1, 3), Vector3(7, 0.1, 3)],
		"street": [road_at(-45, -5.2), road_at(-30, -5.2), road_at(20, -5.2), road_at(46, -5.2), road_at(18, 5.2), road_at(-24, 5.2)],
		"market": [Vector3(-27, 0.06, -7.5), Vector3(-24, 0.06, -6.5)],
		"tiki_bar": [Vector3(-42, 0, 16.2), Vector3(-46, 0, 16.2)],
		"casino_floor": [Vector3(0, 0.1, -19), Vector3(-3, 0.1, -24), Vector3(3, 0.1, -16), Vector3(-1, 0.1, -26)],
		"casino_entrance": [Vector3(-3, 0.1, -9.2), Vector3(3, 0.1, -9.2), Vector3(0, 0.1, -15)],
		"harbor": [Vector3(50, 0.05, 10), Vector3(36, 0.05, 11), Vector3(46, 0.05, 6)],
		"alley": [Vector3(-28, 0.05, -28.8), Vector3(-35, 0.05, -28.6), Vector3(-23.8, 0.05, -17.5)],
		"pier": [Vector3(42, 0.5, 30), Vector3(42, 0.5, 22)],
		"hotel": [Vector3(25, 0.05, -7.6)],
		"mirador": [Vector3(-57, HA + 0.05, -34.2), Vector3(-55, HA + 0.05, -36.5), Vector3(-59, HA + 0.05, -36.0)],
		"barrio_alto": [Vector3(-20, HA + 0.05, -39), Vector3(4, HA + 0.05, -40), Vector3(26, HA + 0.05, -44)],
	}
	for k in ["street"]:
		for i in spots[k].size():
			var v: Vector3 = spots[k][i]
			spots[k][i] = Vector3(v.x, 0.08, v.z)
	for tag in spots:
		var i := 0
		for p in spots[tag]:
			if p.y == 0.0 and p.z > 14.0:
				p.y = beach_y(p.z)
			var m := NpcPlaceScript.new() as Marker3D
			m.position = p
			m.set("tag", tag)
			add(pr, m, "%s_%d" % [tag, i])
			i += 1


## Bakes walkable areas from all static colliders (layer 1) of Palm Bay.
func bake_navigation(root: Node3D) -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav.geometry_source_group_name = &"nav_source"
	nav.cell_size = 0.25
	nav.cell_height = 0.1
	nav.agent_radius = 0.4
	nav.agent_height = 1.8
	nav.agent_max_climb = 0.3
	nav.agent_max_slope = 35.0
	nav.region_min_size = 4.0
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav
	root.add_to_group("nav_source", true)
	get_root().set_meta("building", true)  # NPC scripts stay inert while in the tree
	get_root().add_child(root)
	add(root, region, "Navigation")
	await process_frame  # in _initialize the tree is not live yet
	region.bake_navigation_mesh(false)
	get_root().remove_child(root)
	root.remove_from_group("nav_source")
	print("navmesh polygons: ", nav.get_polygon_count())
	ResourceSaver.save(nav, "res://world/palm_bay/palm_bay_navmesh.res")
	nav.take_over_path("res://world/palm_bay/palm_bay_navmesh.res")


func bounds(root: Node) -> void:
	var b: StaticBody3D = add(root, StaticBody3D.new(), "Bounds")
	for w in [
		[Vector3(92, 8, 0.5), Vector3(-18, 2, 30.0)],  # wading limit at the beach
		[Vector3(0.5, 8, 16.5), Vector3(28.0, 2, 22.0)],  # beach / harbour
		[Vector3(12, 8, 0.5), Vector3(34, 2, 14.25)],  # quay edge
		[Vector3(20, 8, 0.5), Vector3(54, 2, 14.25)],
		[Vector3(0.5, 8, 26), Vector3(39.75, 2, 27)],  # pier sides + end
		[Vector3(0.5, 8, 26), Vector3(44.25, 2, 27)],
		[Vector3(4.5, 8, 0.5), Vector3(42, 2, 40.25)],
		[Vector3(0.5, 12, 130), Vector3(-63, 4, -20)],  # west
		[Vector3(0.5, 12, 70), Vector3(63, 4, -21)],  # east
		[Vector3(130, 12, 0.5), Vector3(0, 4, -50)],  # north
	]:
		col_box(b, w[0], w[1])
