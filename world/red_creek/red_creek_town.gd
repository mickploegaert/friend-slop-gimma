class_name RedCreekTown
extends Node3D
## Red Creek, the frontier town at the heart of the Territory (GDD: hub town
## with saloon, sheriff's office, bank, general store, gunsmith, hotel, doctor
## and stables). Built at load time from the Low Poly Wild West modular kit
## (assets/models/wild_west, 3 m wall modules, 2.2 m storeys), so the layout
## lives in readable data below instead of thousands of scene lines.
##
## Main street runs along X at z = 0. Buildings on the north side face +z, on
## the south side -z. Every building gets a porch with a roof, a false front
## with its trade sign, an open doorway and trimesh collision.
## NPC routines keep working: NpcPlaces reuse the old tags (casino_floor = the
## saloon floor, market = general store, harbor = stables, beach = creek...).

const KIT := "res://assets/models/wild_west/"
const MODULE := 3.0
const STOREY := 2.2
const STREET_HALF := 8.0  ## building fronts stand this far from the street centre

## name, x centre, side (-1 north / +1 south), width & depth in modules, storeys, sign, door wall
const BUILDINGS := [
	["Sheriff", -27.0, -1, 3, 3, 1, "signs/sheriff_sign_b", "walls/wall_door_a"],
	["Bank", -16.5, -1, 2, 3, 1, "signs/bank_sign_b", "walls/wall_door_b"],
	["Saloon", 0.0, -1, 5, 4, 2, "signs/saloon_sign_b", "walls/saloon_door_a"],
	["Hotel", 16.5, -1, 3, 3, 2, "signs/hotel_sign_b", "walls/wall_door_c"],
	["Doctor", 28.5, -1, 2, 2, 1, "signs/doctor_sign_b", "walls/wall_door_a"],
	["GeneralStore", -21.0, 1, 3, 3, 1, "signs/general_sign_a", "walls/wall_door_d"],
	["Gunsmith", -7.5, 1, 2, 3, 1, "signs/gun_sign_b", "walls/wall_door_b"],
	["Bounty", 4.5, 1, 2, 2, 1, "signs/sign_b", "walls/wall_door_e"],
	["House", 15.0, 1, 2, 2, 1, "", "walls/small_door_a"],
	["Stables", 27.0, 1, 3, 3, 1, "signs/sign_c", "walls/wall_door_a"],
]

const region_id := "red_creek"  ## Missions only offers red_creek missions here

var _scenes := {}
var _rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	NpcModel.western = true  # townsfolk dress for the frontier
	add_to_group("world_region")


func _exit_tree() -> void:
	NpcModel.western = false


func _ready() -> void:
	_rng.seed = 1873
	_rock_rng.seed = 1887  # (its own sequence: the rocks don't shift anything else about)
	_build_ground()
	for b in BUILDINGS:
		_building(b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7])
	_street_props()
	_saloon_interior()
	_dressing()
	_hotel_upstairs()
	_desert()
	_dustfall()
	_outlaw_camp()
	_silver_mine()
	_ranch()
	_terrain()
	_trails()
	_boards()
	_places()
	_townsfolk()
	_horses()
	_bar_and_duels()
	_station()
	_high_noon()
	_shooting_range()
	_camp()
	_wildlife()
	_backyards()
	_batch_scenery()
	_navigation()


# ------------------------------------------------------------------ helpers
## GPU instancing for the scenery (docs/LAUNCH_PLAN.md §2): every kit piece,
## pine and cactus that appears a few times is drawn with one MultiMesh per
## piece, instead of a draw call each (and again per shadow cascade).
func _batch_scenery() -> void:
	SceneryInstancer.instance_all(self)


func kit(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(KIT + path + ".fbx")
	return _scenes[path]


## Places a kit piece with collision. `rot` is the yaw in radians.
func place(path: String, parent: Node3D, pos: Vector3, rot := 0.0, scale := Vector3.ONE, collide := true) -> Node3D:
	var n := kit(path).instantiate() as Node3D
	n.position = pos
	n.rotation.y = rot
	n.scale = scale
	parent.add_child(n)
	if collide:
		for m in n.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).create_trimesh_collision()
	return n


## A wall piece in a 3 m module slot. The kit's "small_" pieces are 1.5 m wide:
## those get a half-width plank wall either side, so there's no gap to see
## (or walk) through.
func wall(path: String, parent: Node3D, pos: Vector3, rot := 0.0) -> Node3D:
	var n := place(path, parent, pos, rot)
	if path.begins_with("walls/small_"):
		var along := Vector3.BACK.rotated(Vector3.UP, rot)
		for s in [-1.0, 1.0]:
			place("walls/small_wall_a", parent, pos + along * s * 1.125, rot, Vector3(1, 1, 0.5))
	return n


func group(node_name: String, parent: Node3D = self, pos := Vector3.ZERO, rot := 0.0) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	g.position = pos
	g.rotation.y = rot
	parent.add_child(g)
	return g


static func ground_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


func _slab(node_name: String, size: Vector3, pos: Vector3, color: Color, parent: Node3D = self) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	parent.add_child(body)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = ground_material(color)
	mi.mesh = bm
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	return body


# ------------------------------------------------------------------ ground
func _build_ground() -> void:
	_slab("Desert", Vector3(600, 1, 600), Vector3(0, -0.5, 0), Color(0.78, 0.6, 0.4))
	var street := _slab("MainStreet", Vector3(110, 0.04, 2 * STREET_HALF - 2.0), Vector3(0, 0.0, 0), Color(0.62, 0.46, 0.3))
	street.set_meta("surface", "sand")
	# the creek that gives the town its name, south-east of town
	var creek := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 160)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.32, 0.45, 0.5, 0.85)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.1
	plane.material = water
	creek.mesh = plane
	creek.name = "Creek"
	creek.position = Vector3(62, 0.03, 30)
	creek.rotation.y = 0.35
	add_child(creek)


# ------------------------------------------------------------------ buildings
## A frontier building: floor, walls, storeys, roof, false front with sign and a porch.
func _building(node_name: String, x: float, side: int, w: int, d: int, storeys: int, sign_path: String, door_path: String) -> Node3D:
	var depth := d * MODULE
	var z := side * (STREET_HALF + 3.0 + depth / 2.0)
	var root := group(node_name, self, Vector3(x, 0, z), 0.0 if side < 0 else PI)
	root.add_to_group("buildings")
	var hw := w * MODULE / 2.0
	var hd := depth / 2.0
	var door_i := w / 2
	for f in storeys:
		var y := f * STOREY
		for i in w:
			var cx := -hw + MODULE * (i + 0.5)
			var front := door_path if f == 0 and i == door_i else ("walls/window_a" if f == 0 else "walls/window_c")
			var piece := wall(front, root, Vector3(cx, y, hd), PI / 2)
			if front == door_path:
				_open_doorway(piece)
			wall("walls/small_window_a" if f > 0 and i % 2 == 0 else "walls/wall_a", root, Vector3(cx, y, -hd), PI / 2)
		for j in d:
			var cz := -hd + MODULE * (j + 0.5)
			for s in [-1.0, 1.0]:
				place("walls/window_a" if j == d / 2 and f == 0 else "walls/wall_a", root, Vector3(s * hw, y, cz))
		for i in w:  # floor tiles (ground floor) / ceilings
			for j in d:
				var p := Vector3(-hw + MODULE * (i + 0.5), y, -hd + MODULE * (j + 0.5))
				place("floor_roof/floor_a", root, p, 0.0, Vector3(0.98, 1, 0.98), f == 0)
		for cx in [-hw, hw]:
			for cz in [-hd, hd]:
				place("walls/corner_post_b", root, Vector3(cx, y, cz), 0.0, Vector3.ONE, false)
	var top := storeys * STOREY
	for i in w:
		for j in d:
			place("floor_roof/roof_a", root, Vector3(-hw + MODULE * (i + 0.5), top - 0.08, -hd + MODULE * (j + 0.5)), 0.0, Vector3(0.92, 1, 0.92))
	# False front: one more row of wall above the roofline, the trade sign on it.
	for i in w:
		place("walls/wall_a", root, Vector3(-hw + MODULE * (i + 0.5), top, hd), PI / 2, Vector3(1, 0.7, 1), false)
	if sign_path != "":
		place(sign_path, root, Vector3(0, top + 0.05, hd + 0.12), PI / 2, Vector3.ONE * minf(1.0, w * 0.45), false)
	# Porch with posts and a shade roof, raised boardwalk in front.
	var porch_z := hd + 1.6
	for i in w:
		place("floor_roof/floor_b", root, Vector3(-hw + MODULE * (i + 0.5), 0.0, porch_z), 0.0, Vector3(1, 1, 1.05))
		place("floor_roof/roof_a", root, Vector3(-hw + MODULE * (i + 0.5), STOREY + 0.05, porch_z), 0.0, Vector3(1, 1, 1.05), false)
	for px in range(w + 1):
		place("balconies/post", root, Vector3(-hw + MODULE * px, 0.72 * 2.25, porch_z + 1.45), 0.0, Vector3(1, 2.25, 1))
	if storeys > 1:
		for i in w:  # upper balcony railing over the porch roof
			place("balconies/railing", root, Vector3(-hw + MODULE * (i + 0.5), STOREY + 0.55, porch_z + 1.4), PI / 2, Vector3(1, 1, 3.0), false)
	# A sound zone per interior: wooden floor steps.
	var zone := AudioZone.new()
	zone.name = "Zone"
	zone.footstep = "wood"
	zone.size = Vector3(w * MODULE, STOREY * storeys, depth + 3.4)
	zone.position = Vector3(0, STOREY * storeys / 2.0, 1.6)
	zone.priority = 1
	if node_name == "Saloon":
		zone.kind = "casino"  # saloon music
	root.add_child(zone)
	return root


## The kit's door frames are ~1.87 m high (the player stands 1.97 m on the floor) with
## a sill, so their trimesh shuts every doorway. Swap it for two wall boxes either side
## of the frame ("Brown 3", the frame's material), leaving the doorway open.
func _open_doorway(piece: Node3D) -> void:
	var mi := piece.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	for body in mi.find_children("*", "StaticBody3D", false, false):
		body.free()
	var wall_box := mi.transform * mi.get_aabb()
	var frame := AABB()
	for s in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(s)
		if mat == null or mat.resource_name != "Brown 3":
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var local := AABB(v[0], Vector3.ZERO)
		for p in v:
			local = local.expand(p)
		frame = mi.transform * local
	assert(frame.size.z > 0.5, "door frame not found in " + piece.name)
	var body := StaticBody3D.new()
	piece.add_child(body)
	for span: Vector2 in [Vector2(wall_box.position.z, frame.position.z), Vector2(frame.end.z, wall_box.end.z)]:
		if span.y - span.x < 0.01:
			continue
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(wall_box.size.x, wall_box.size.y, span.y - span.x)
		cs.shape = shape
		cs.position = Vector3(wall_box.get_center().x, wall_box.get_center().y, (span.x + span.y) / 2.0)
		body.add_child(cs)


## Local→world for a point inside a building (front = local +z).
func in_building(node_name: String, local: Vector3) -> Vector3:
	return (get_node(node_name) as Node3D).to_global(local)


# ------------------------------------------------------------------ props
func _street_props() -> void:
	var props := group("StreetProps")
	for x in [-33.0, -10.5, 10.5, 33.0]:
		place("clutter/hitching_post", props, Vector3(x, 0.55, -5.6), PI / 2)
		place("clutter/trough_a", props, Vector3(x, 0.26, -4.6), PI / 2)
	for x in [-14.0, 0.0, 21.0]:
		place("clutter/hitching_post", props, Vector3(x, 0.55, 5.6), PI / 2)
	for p in [Vector3(-12.6, 0.51, -9.6), Vector3(-12.0, 0.51, -10.4), Vector3(9.4, 0.51, -9.8), Vector3(-12.4, 0.51, 9.6), Vector3(31.6, 0.5, 10.0)]:
		place("clutter/barrel_a" if int(p.x) % 2 == 0 else "clutter/barrel_b", props, p, _rng.randf() * TAU)
	for p in [Vector3(-3.2, 0.0, 9.6), Vector3(-2.4, 0.38, 9.7), Vector3(24.5, 0.0, 9.4)]:
		place("clutter/crate", props, p, _rng.randf() * TAU)
	place("miscellaneous/water_tank", props, Vector3(38, 0, -14))
	place("miscellaneous/windmill", props, Vector3(42, 0, 16), 0.6)
	place("miscellaneous/gallows", props, Vector3(-36, 0, -16), PI / 2)
	place("signs/welcome_sign", props, Vector3(-48, 0, 0), 0.0)
	place("transportation/stagecoach", props, Vector3(30, 0.0, 4.0), PI / 2 + 0.1)
	var stage := Passage.new()  # GDD §4: the stage line out to the trail ends
	stage.name = "StageLine"
	stage.line_name = "Stage line"
	stage.vehicle = "stage"
	stage.stops = [["Dry Gulch ranch", short_of(TRAIL_ENDS[1]), 4], ["Blackstone Canyon", short_of(TRAIL_ENDS[4]), 5],
		["the old silver mine", short_of(TRAIL_ENDS[0]), 5], ["Pine Ridge", short_of(TRAIL_ENDS[5]), 5]]
	add_child(stage)
	stage.position = Vector3(35.0, 0.0, 3.4)
	stage.rotation.y = -PI / 2  # the board faces the street
	place("transportation/cart_a", props, Vector3(-30, 0.53, 4.5), 1.2)
	place("clutter/wheel_b", props, Vector3(-26.5, 0.0, 9.6), 0.3)
	for z in [-40.0, -37.0, -34.0, 34.0, 37.0]:
		place("clutter/fence_a", props, Vector3(32.0, 0.0, z * 0.3 + (12.0 if z > 0 else -12.0)), 0.0)
	var lit := PorchLanterns.new()  # lit after dark
	lit.name = "PorchLanterns"
	add_child(lit)
	for i in 14:  # lanterns along the porches
		var x := -30.0 + i * 4.6
		var z := -9.5 if i % 2 == 0 else 9.5
		var at := Vector3(x, 0.175 if _on_porch(x, -1 if z < 0.0 else 1) else 0.0, z)  # on the boards, not in them
		place("clutter/lantern", props, at, 0.0, Vector3.ONE, false)
		lit.light(at)


## Whether Main Street's porch runs past x on that side of the street.
func _on_porch(x: float, side: int) -> bool:
	for b in BUILDINGS:
		if int(b[2]) == side and absf(x - float(b[1])) < b[3] * MODULE / 2.0:
			return true
	return false


func _saloon_interior() -> void:
	var saloon := get_node("Saloon") as Node3D
	var inside := group("Interior", saloon)
	place("miscellaneous/bar", inside, Vector3(-5.0, 0.17, -3.6), PI / 2)
	for p in [Vector3(4.6, 0.43, 3.0), Vector3(4.6, 0.43, -2.4)]:
		place("clutter/table_a", inside, p)
		for a in 4:
			place("clutter/chair", inside, p + Vector3(cos(a * PI / 2) * 1.0, 0.18, sin(a * PI / 2) * 1.0), -a * PI / 2 + PI / 2)
	for b in [Vector3(-5.5, 1.28, -4.0), Vector3(-4.8, 1.28, -4.0), Vector3(-3.9, 1.28, -3.9)]:  # stood on the bar top (1.11)
		place("clutter/bottle_a", inside, b, 0.0, Vector3.ONE, false)
	place("clutter/carpet", inside, Vector3(0, 0.18, 0), 0.0, Vector3(4, 1, 3), false)
	var tables := group("Tables", inside)
	_table(tables, "res://world/props/blackjack_table.tscn", Vector3(-2.2, 0.17, 1.6), "Clint")
	_table(tables, "res://world/props/roulette_table.tscn", Vector3(1.8, 0.17, -1.8), "Dolores")
	var dice := DiceTable.new()
	dice.name = "LiarsDiceTable"
	tables.add_child(dice)
	dice.position = Vector3(4.6, 0.17, 3.0)
	var poker := PokerTable.new()
	poker.name = "PokerTable"
	tables.add_child(poker)
	poker.position = Vector3(-4.5, 0.17, 3.5)
	var wrestle := ArmWrestle.new()  # the free table by the window: Big Earl's
	wrestle.name = "ArmWrestle"
	tables.add_child(wrestle)
	wrestle.position = Vector3(4.6, 0.17, -2.4)
	wrestle.opponent = _host_npc(tables, "Big Earl", "big_earl", wrestle.position + Vector3(0, 0, -0.95),
		["Arms like hams, they say. They ain't wrong.", "Ten dollars says you can't put me down."])
	for i in 3:  # oil lamps over the blackjack, roulette and dice tables: shoot one and see
		var lamp := SaloonLamp.new()
		lamp.name = "Lamp%d" % i
		lamp.position = [Vector3(-2.2, STOREY, 1.6), Vector3(1.8, STOREY, -1.8), Vector3(4.6, STOREY, 3.0)][i]
		inside.add_child(lamp)
		lamp.shattered.connect(_lamp_shot.bind(lamp))


## Somebody shot one of the saloon's lamps: every partner's lamp comes down,
## and if it was a rider's bullet the room turns on them (a saloon brawl).
func _lamp_shot(by: Node, lamp: SaloonLamp) -> void:
	Coop.share_lamp(lamp)
	if Coop.is_client() or not Players.is_player(by):
		return
	WorldEvents.set_meta("brawl_cause", by)
	WorldEvents.start("brawl")
	if WorldEvents.has_meta("brawl_cause"):
		WorldEvents.remove_meta("brawl_cause")


## Kit pieces that tell you where you are: the sheriff's cell and desk, glasses
## and bottles along the bar, hats for sale at Abe's, horseshoes at the stables.
## Interior floors are at y 0.17; the bar top is at 1.11.
func _dressing() -> void:
	var jail := group("Jail", get_node("Sheriff"))  # a cell in the back corner, a desk by the far wall
	place("walls/cell_wall", jail, Vector3(1.5, 0.17, -3.5))
	place("doors/cell_door", jail, Vector3(1.5, 0.17, -2.0))
	place("walls/cell_wall", jail, Vector3(2.5, 0.17, -1.5), PI / 2)
	place("walls/cell_wall", jail, Vector3(4.0, 0.17, -1.5), PI / 2, Vector3(1, 1, 0.5))
	place("clutter/bucket", jail, Vector3(3.9, 0.17, -3.9), 0.4, Vector3.ONE, false)
	place("clutter/table_a", jail, Vector3(-2.8, 0.43, -2.6))
	place("clutter/chair", jail, Vector3(-2.8, 0.61, -1.6), PI)
	place("clutter/lantern", jail, Vector3(-3.0, 1.1, -2.8), 0.0, Vector3.ONE * 0.8, false)
	Bounties.claimed.connect(func(b: BountyData, alive: bool, _paid: int) -> void:
		if alive:
			jail_prisoner(b.target_name))
	Bounties.changed.connect(_jail_from_record)  # a loaded game
	_jail_from_record()
	var bar := get_node("Saloon/Interior") as Node3D
	for g in [Vector3(-5.8, 1.15, -3.3), Vector3(-4.6, 1.15, -3.25), Vector3(-3.6, 1.15, -3.3), Vector3(-3.0, 1.15, -3.35)]:
		place("clutter/glass", bar, g, 0.0, Vector3.ONE, false)
	place("clutter/bottle_b", bar, Vector3(-3.2, 1.2, -4.1), 0.0, Vector3.ONE, false)
	place("clutter/bottle_c", bar, Vector3(-6.0, 1.2, -4.2), 0.0, Vector3.ONE, false)
	place("clutter/bottle_d", bar, Vector3(-4.3, 1.2, -4.3), 0.6, Vector3.ONE, false)
	var store := group("HatDisplay", get_node("GeneralStore"))  # Abe sells the Black Stetson
	place("clutter/table_b", store, Vector3(2.6, 0.27, -2.6))
	for h in [["clutter/hat_a", Vector3(2.35, 1.07, -2.85), 0.5], ["clutter/hat_b", Vector3(2.95, 1.07, -2.45), -0.3], ["clutter/hat_c", Vector3(2.5, 1.07, -2.2), 0.0]]:
		place(h[0], store, h[1], h[2], Vector3.ONE, false)
	var stables := group("Tack", get_node("Stables"))
	for x in [-0.45, 0.0, 0.45]:  # over the door, points up so the luck doesn't run out
		place("clutter/horseshoe", stables, Vector3(x, 2.05, 4.62), PI / 2, Vector3.ONE * 1.4, false).rotation.x = PI
	place("clutter/ladder", stables, Vector3(-4.38, 1.32, -2.0), 0.0, Vector3.ONE, false)  # up to the hayloft
	for p in [Vector3(3.6, 0.17, -3.6), Vector3(3.0, 0.17, -3.9)]:
		place("clutter/bucket", stables, p, _rng.randf() * TAU, Vector3.ONE, false)
	place("clutter/trough_b", stables, Vector3(0.0, 0.43, -3.6), 0.0)


## The hotel's upper floor (GDD: a town you can sleep in): a staircase up the
## back-left wall, a floor you can walk on, and a room with a bed. Two bits
## ($2, Wilma's price) buys a night: sleep till morning, full health, saved.
## Hotel-local: x -4.5..4.5, z -4.5 (back)..4.5 (street); upstairs floor top 2.37.
const ROOM_PRICE := 2
const UP := STOREY + 0.17
const RUN := 3.0  ## the hotel stairs' length: z -0.4 down to the landing at -3.4


func _hotel_upstairs() -> void:
	var hotel := get_node("Hotel") as Node3D
	for n in hotel.get_children():  # the two ceiling tiles over the stairwell go
		var n3 := n as Node3D
		if n3 and n3.scene_file_path.ends_with("floor_roof/floor_a.fbx") and absf(n3.position.y - STOREY) < 0.01 				and absf(n3.position.x + 3.0) < 0.1 and n3.position.z < 1.0:
			hotel.remove_child(n3)
			n3.queue_free()
	var up := group("Upstairs", hotel)
	var boards := NpcModel.mat(Color(0.5, 0.33, 0.2), 0.9)
	# floor: [x0, x1, z0, z1, visible] (the rest of the tiles are already drawn)
	for f in [[-1.5, 4.5, -4.5, 4.5], [-4.5, -1.5, 1.5, 4.5], [-3.5, -1.5, -4.5, 1.5], [-4.5, -3.5, -0.4, 1.5], [-4.5, -3.5, -4.5, -3.4]]:
		var size := Vector3(f[1] - f[0], 0.17, f[3] - f[2])
		var body := _slab("Floor", size, Vector3((f[0] + f[1]) / 2.0, UP - 0.085, (f[2] + f[3]) / 2.0), Color(0.5, 0.33, 0.2), up)
		(body.get_child(0) as MeshInstance3D).visible = false  # the kit's tiles are the look
	for t in [[Vector3(-2.5, STOREY, -3.0), Vector3(0.65, 1, 0.98)], [Vector3(-2.5, STOREY, 0.0), Vector3(0.65, 1, 0.98)],
			[Vector3(-4.0, STOREY, 0.55), Vector3(0.325, 1, 0.617)], [Vector3(-4.0, STOREY, -3.95), Vector3(0.325, 1, 0.357)]]:  # round the stairwell
		place("floor_roof/floor_a", up, t[0], 0.0, t[1], false)
	# the stairs: 12 steps against the left wall, rising toward the back to a
	# landing level with the floor (step off it to the right, into the room)
	var stairs := group("Stairs", up, Vector3(-4.0, 0.17, -0.4))
	wood_stairs(stairs, RUN, UP - 0.17, 1.0, [1.0])
	var dark := NpcModel.mat(Color(0.3, 0.19, 0.11), 0.9)
	# a rail round the stairwell (the top metre left open: step off to the right)
	var rail := NpcModel.Parts.new()
	for r in [[Vector3(-3.5, UP, -1.9), Vector3(0.06, 0.06, 3.0)], [Vector3(-4.0, UP, -0.4), Vector3(1.0, 0.06, 0.06)]]:
		rail.box(dark, r[0] + Vector3(0, 0.9, 0), r[1])
		rail.box(dark, r[0] + Vector3(0, 0.45, 0), r[1])
	for pz in [-0.4, -1.9, -3.4]:
		rail.box(dark, Vector3(-3.5, UP + 0.45, pz), Vector3(0.08, 0.9, 0.08))
	var rail_mesh := MeshInstance3D.new()
	rail_mesh.mesh = rail.commit()
	up.add_child(rail_mesh)
	for r in [[Vector3(-3.5, UP + 0.5, -1.9), Vector3(0.1, 1.0, 3.0)], [Vector3(-4.0, UP + 0.5, -0.4), Vector3(1.0, 1.0, 0.1)]]:
		var guard := StaticBody3D.new()
		var gs := CollisionShape3D.new()
		var gb := BoxShape3D.new()
		gb.size = r[1]
		gs.shape = gb
		guard.add_child(gs)
		up.add_child(guard)
		guard.position = r[0]
	# the room: bed in the back-right corner, washstand, table and a lamp
	var bed := NpcModel.Parts.new()
	var linen := NpcModel.mat(Color(0.88, 0.85, 0.78), 0.95)
	var quilt := NpcModel.mat(Color(0.55, 0.16, 0.14), 0.95)
	bed.box(dark, Vector3(0, 0.22, 0), Vector3(1.1, 0.12, 2.1))  # frame
	for c in [Vector3(-0.5, 0.25, -1.0), Vector3(0.5, 0.25, -1.0), Vector3(-0.5, 0.2, 1.0), Vector3(0.5, 0.2, 1.0)]:
		bed.box(dark, c, Vector3(0.08, 0.5 if c.z < 0 else 0.4, 0.08))
	bed.box(dark, Vector3(0, 0.62, -1.02), Vector3(1.1, 0.5, 0.06))  # headboard
	bed.box(linen, Vector3(0, 0.36, 0), Vector3(1.0, 0.16, 2.0))  # mattress
	bed.box(linen, Vector3(0, 0.49, -0.78), Vector3(0.7, 0.12, 0.34))  # pillow
	bed.box(quilt, Vector3(0, 0.45, 0.3), Vector3(1.04, 0.05, 1.4))
	var bed_body := StaticBody3D.new()
	bed_body.name = "Bed"
	var bm := MeshInstance3D.new()
	bm.mesh = bed.commit()
	bed_body.add_child(bm)
	var bcs := CollisionShape3D.new()
	var bbox := BoxShape3D.new()
	bbox.size = Vector3(1.1, 0.55, 2.1)
	bcs.shape = bbox
	bcs.position.y = 0.275
	bed_body.add_child(bcs)
	var sleep := CallbackInteractable.new()
	sleep.name = "Interactable"
	sleep.prompt = tr("Rent the room for $%d: sleep till morning") % ROOM_PRICE
	sleep.action = func(_i: Interactor) -> void: rent_room()
	bed_body.add_child(sleep)
	up.add_child(bed_body)
	bed_body.position = Vector3(3.6, UP, -3.1)
	place("clutter/table_b", up, Vector3(1.2, UP + 0.1, -3.9))
	place("clutter/bucket", up, Vector3(1.2, UP + 0.86, -3.9), 0.0, Vector3.ONE * 0.6, false)  # the washbasin
	place("clutter/table_a", up, Vector3(3.3, UP + 0.26, 2.2))
	place("clutter/chair", up, Vector3(3.3, UP + 0.44, 3.2), PI)
	place("clutter/lantern", up, Vector3(3.1, UP + 0.93, 2.0), 0.0, Vector3.ONE * 0.8, false)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 7.5
	lamp.position = Vector3(3.1, UP + 1.3, 2.0)
	up.add_child(lamp)


## Wooden stairs in `parent`'s space, from its origin (the foot of the flight,
## the middle of the bottom step) up `rise` over `run` toward local -z. The
## steps are looks: a character body walks an invisible ramp under them.
## `stringers`: which sides (-1 left, 1 right) get a beam along the flight.
func wood_stairs(parent: Node3D, run: float, rise: float, width := 1.0, stringers := [-1.0, 1.0], steps := 12) -> void:
	var boards := NpcModel.mat(Color(0.5, 0.33, 0.2), 0.9)
	var dark := NpcModel.mat(Color(0.3, 0.19, 0.11), 0.9)
	var parts := NpcModel.Parts.new()
	var tread := run / steps
	var lift := rise / steps
	for i in steps:
		var z := -tread * (i + 0.5)
		var top := lift * (i + 1)
		parts.box(boards, Vector3(0, top - 0.04, z), Vector3(width - 0.04, 0.08, tread + 0.02))
		parts.box(dark, Vector3(0, (top - lift) / 2.0 - 0.04, z + tread / 2.0 - 0.02), Vector3(width - 0.06, maxf(top, 0.05), 0.04))
	var slope := atan2(rise, run)
	var flight := Vector2(run, rise).length()
	for side in stringers:
		parts.box(dark, Vector3(side * width / 2.0, rise / 2.0, -run / 2.0), Vector3(0.06, 0.25, flight + 0.2), Basis(Vector3.RIGHT, slope))
	var mesh := MeshInstance3D.new()
	mesh.name = "Steps"
	mesh.mesh = parts.commit()
	parent.add_child(mesh)
	var ramp := StaticBody3D.new()
	ramp.name = "StairRamp"
	var rs := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(width, 0.1, flight + 0.2)
	rs.shape = rb
	ramp.add_child(rs)
	parent.add_child(ramp)
	ramp.position = Vector3(0, rise / 2.0 - 0.05, -run / 2.0)
	ramp.rotation.x = slope


## A night upstairs at the hotel: morning, mended, sober and saved.
func rent_room() -> bool:
	if Economy.spend(ROOM_PRICE, tr("A night at the hotel"), "hotel") != Economy.Result.OK:
		Notify.push(tr("Hotel"), tr("Two bits a night, and you haven't got them."), Notify.BAD)
		return false
	var cycle := get_tree().get_first_node_in_group("day_night")
	if cycle:
		cycle.hour = 7.0
	var p := Players.local()
	if p:
		p.health.revive()
		p.drunk = 0.0
	Notify.push(tr("A night at the hotel"), tr("A real bed. Morning comes too soon, but you feel like a new man."), Notify.INFO)
	SaveGame.autosave_now(true)
	return true


const PRISONER_LINES := ["You got lucky, hunter. Next time I see you, I won't be behind bars.",
	"The judge'll let me go. Judges always do.", "Bring me some water, will ya? Hollis forgets.",
	"Ask the Broker who paid for my horse. Go on, ask him."]


## Whoever the record says came in alive last (a loaded game); nobody if none did.
func _jail_from_record() -> void:
	var who := ""
	for id in Bounties.completed:
		if Bounties.completed[id] == "alive" and Bounties.find(id):
			who = Bounties.find(id).target_name
	var cell := get_node_or_null("Sheriff/Jail/Prisoner")
	if who == "" and cell:
		cell.get_parent().remove_child(cell)
		cell.queue_free()
	elif who != "" and (cell == null or cell.get_meta("who") != who):
		jail_prisoner(who)


## The last outlaw you brought in alive sits in the sheriff's cell until the
## next one replaces them. Just a figure (no AI, nothing for co-op to sync);
## you can talk to them through the bars.
func jail_prisoner(who: String) -> Node3D:
	var jail := get_node_or_null("Sheriff/Jail") as Node3D
	if jail == null:
		return null
	var old := jail.get_node_or_null("Prisoner")
	if old:
		jail.remove_child(old)
		old.queue_free()
	var fig := Node3D.new()
	fig.name = "Prisoner"
	fig.set_meta("who", who)
	fig.set_meta("dynamic", true)  # replaced by the next capture: never instanced
	var body := Node3D.new()
	body.name = "Body"
	fig.add_child(body)
	NpcModel.build(body, NpcModel.make_look(WesternBarks.profile("criminal"), hash(who)), StandardMaterial3D.new())
	body.position = Vector3(3.2, 0.17 - 0.78, -4.05)  # sat on the floor against the back wall, legs out
	body.rotation.x = -0.12
	for leg in ["LegL", "LegR"]:
		(body.get_node(leg) as Node3D).rotation.x = -1.5
	for arm in ["ArmL", "ArmR"]:
		(body.get_node(arm) as Node3D).rotation.x = -0.55
	# the bars on the two open sides take the "talk" ray (it would slip between them)
	var bars := StaticBody3D.new()
	bars.name = "Bars"
	for side in [[Vector3(3.0, 1.2, -1.45), Vector3(3.0, 2.0, 0.06)], [Vector3(1.45, 1.2, -3.0), Vector3(0.06, 2.0, 3.0)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = side[1]
		cs.shape = box
		cs.position = side[0]
		bars.add_child(cs)
	var talk := CallbackInteractable.new()
	talk.name = "Interactable"
	talk.prompt = tr("Talk to %s (jailed)") % who
	talk.action = func(i: Interactor) -> void:
		i.message.emit("%s: \"%s\"" % [who, tr(PRISONER_LINES[randi() % PRISONER_LINES.size()])])
	bars.add_child(talk)
	fig.add_child(bars)
	jail.add_child(fig)
	return fig


## A casino table from Palm Bay, dressed for the saloon, with its dealer behind it.
func _table(parent: Node3D, scene: String, pos: Vector3, dealer: String) -> void:
	var t := (load(scene) as PackedScene).instantiate() as Node3D
	t.position = pos
	parent.add_child(t)
	var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	npc.profile = WesternBarks.profile("casino_staff")
	npc.npc_name = dealer
	npc.npc_id = dealer
	npc.outfit = "dealer"
	npc.stay_home = true
	npc.lines = PackedStringArray([tr("Place your bets, stranger."), tr("House rules: no guns on the felt.")])
	npc.position = pos + Vector3(0, 0, -0.95)
	parent.add_child(npc)


func _desert() -> void:
	var nature := group("Desert")
	for i in 140:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(55.0, 240.0)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var kind: String = ["nature/cactus_a", "nature/cactus_b", "nature/cactus_c", "nature/cactus_d", "nature/tumbleweed"][_rng.randi() % 5]
		place(kind, nature, p, _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.9, 1.7), kind != "nature/tumbleweed")
	for i in 24:  # rock outcrops (low-poly boxes) on the horizon
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(120.0, 260.0)
		var size := Vector3(_rng.randf_range(10, 26), _rng.randf_range(5, 16), _rng.randf_range(10, 26))
		if not _clear_of_places(Vector3(cos(a) * r, 0, sin(a) * r), maxf(size.x, size.z) * 0.85):
			continue  # would land on a hideout, the camp, a hill or the canyon
		# banded sandstone (Rock): a flat-topped mesa, or a taller, narrower butte
		var mesa := Rock.build("butte" if size.y > 11.0 else "mesa", size, _rock_rng, Color(0.68, 0.38, 0.23).lerp(Color(0.8, 0.52, 0.34), _rock_rng.randf()))
		mesa.name = "Mesa%d" % i
		nature.add_child(mesa)
		mesa.position = Vector3(cos(a) * r, -0.4, sin(a) * r)
		mesa.rotation.y = _rock_rng.randf() * TAU
		for k in 3:  # scree: boulders tumbled off the sides
			var off := Vector2(size.x * 0.55, 0).rotated(_rock_rng.randf() * TAU)
			var stone := Rock.build("boulder", Vector3.ONE * _rock_rng.randf_range(1.5, 3.2), _rock_rng)
			nature.add_child(stone)
			stone.position = mesa.position + Vector3(off.x, 0, off.y)
	# The rail line north of town (Phase 9 runs the train on it).
	var rail := group("Railway")
	for i in 70:
		place("miscellaneous/rail", rail, Vector3(-120.0 + i * 3.45, 0.08, -48.0), PI / 2, Vector3.ONE, false)


## Dustfall Desert (GDD §6 "open area: ambushes, caravans, hideouts"; §14 "a
## dusty desert with stylized rock formations"): the open country south-east of
## town gets hoodoo clusters, a sandstone arch, boulders, dead trees and
## bleached bones. All of it off the trails, the hideouts and the creek.
const DUSTFALL := Vector3(70, 0, 95)
var _rock_rng := RandomNumberGenerator.new()


func _dustfall() -> void:
	var land := group("Dustfall")
	var rng := _rock_rng
	var spot := func(centre: Vector3, spread: float, room: float) -> Vector3:
		for attempt in 12:
			var p: Vector3 = centre + Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
			if _clear_of_places(p, room) and _off_creek(p, room + 5.0) and p.length() > 70.0:
				return p
		return Vector3.INF
	var arch_at: Vector3 = spot.call(DUSTFALL + Vector3(-14, 0, 6), 8.0, 9.0)
	if arch_at != Vector3.INF:
		var arch := Rock.arch(rng.randf_range(11.0, 14.0), rng.randf_range(9.0, 11.0), rng)
		land.add_child(arch)
		arch.position = arch_at
		arch.rotation.y = rng.randf() * PI
	for c in 7:  # hoodoo clusters: stone chimneys with caps, and a needle or two
		var centre: Vector3 = spot.call(DUSTFALL, 60.0, 8.0)
		if centre == Vector3.INF:
			continue
		for k in rng.randi_range(3, 5):
			var p := centre + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
			if not _clear_of_places(p, 2.5) or not _off_creek(p, 6.0):
				continue
			var tall := rng.randf_range(4.0, 11.0)
			var kind := "spire" if rng.randf() < 0.3 else "hoodoo"
			var h := Rock.build(kind, Vector3(tall * 0.42, tall, tall * 0.42), rng, Color(0.74, 0.44, 0.27).lerp(Color(0.86, 0.62, 0.42), rng.randf() * 0.6))
			land.add_child(h)
			h.position = p - Vector3(0, 0.2, 0)
			h.rotation.y = rng.randf() * TAU
	for i in 22:  # boulders
		var p: Vector3 = spot.call(DUSTFALL, 75.0, 3.0)
		if p == Vector3.INF:
			continue
		var b := Rock.build("boulder", Vector3(rng.randf_range(1.6, 4.5), rng.randf_range(1.0, 3.0), rng.randf_range(1.6, 4.5)), rng)
		land.add_child(b)
		b.position = p - Vector3(0, 0.3, 0)
		b.rotation.y = rng.randf() * TAU
	for i in 3:  # big buttes at the far edge, on the skyline
		var a := rng.randf_range(0.1, 1.2)
		var p := DUSTFALL + Vector3(cos(a), 0, sin(a)) * rng.randf_range(95.0, 120.0)
		if not _clear_of_places(p, 14.0) or not _off_creek(p, 20.0):
			continue
		var butte := Rock.build("butte", Vector3(rng.randf_range(18, 28), rng.randf_range(14, 22), rng.randf_range(16, 24)), rng)
		land.add_child(butte)
		butte.position = p - Vector3(0, 0.5, 0)
		butte.rotation.y = rng.randf() * TAU
	for i in 12:  # dead trees, bleached grey
		var p: Vector3 = spot.call(DUSTFALL, 70.0, 1.5)
		if p == Vector3.INF:
			continue
		var tree := Rock.dead_tree(rng.randf_range(3.0, 5.5), rng)
		land.add_child(tree)
		tree.position = p
		tree.rotation.y = rng.randf() * TAU
	for i in 7:  # cattle skulls and scattered bones
		var p: Vector3 = spot.call(DUSTFALL, 65.0, 1.0)
		if p == Vector3.INF:
			continue
		var bones := _bones(rng)
		land.add_child(bones)
		bones.position = p
		bones.rotation.y = rng.randf() * TAU
	for i in 16:  # more tumbleweed and cactus out here
		var p: Vector3 = spot.call(DUSTFALL, 75.0, 1.0)
		if p == Vector3.INF:
			continue
		var kind: String = ["nature/tumbleweed", "nature/cactus_a", "nature/cactus_c", "nature/tumbleweed"][i % 4]
		place(kind, land, p, rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.6), kind != "nature/tumbleweed")


## True if `p` is at least `room` from the creek's centre line.
func _off_creek(p: Vector3, room: float) -> bool:
	var dir := Vector3(sin(0.35), 0, cos(0.35))  # the creek: 160 m long through (62, 30), turned 0.35
	var rel := p - Vector3(62, 0, 30)
	var t := clampf(rel.dot(dir), -80.0, 80.0)
	return Vector2(rel.x - dir.x * t, rel.z - dir.z * t).length() > room


## A bleached cattle skull with a few bones about it (one mesh, no collider).
func _bones(rng: RandomNumberGenerator) -> MeshInstance3D:
	var bone := NpcModel.mat(Color(0.93, 0.9, 0.82), 0.9)
	var p := NpcModel.Parts.new()
	p.box(bone, Vector3(0, 0.13, 0), Vector3(0.32, 0.24, 0.4))  # the skull
	p.box(bone, Vector3(0, 0.08, 0.32), Vector3(0.2, 0.14, 0.3))  # the long snout
	for s in [-1.0, 1.0]:  # horns, out and up
		p.box(bone, Vector3(s * 0.3, 0.22, -0.08), Vector3(0.32, 0.07, 0.07))
		p.box(bone, Vector3(s * 0.47, 0.32, -0.08), Vector3(0.07, 0.2, 0.07), Basis(Vector3.FORWARD, -s * 0.3))
	for i in rng.randi_range(3, 6):  # ribs and a leg bone lying about
		var at := Vector3(rng.randf_range(-0.9, 0.9), 0.04, rng.randf_range(-1.4, -0.4))
		p.box(bone, at, Vector3(0.06, 0.06, rng.randf_range(0.35, 0.7)), Basis(Vector3.UP, rng.randf() * TAU))
	var mi := MeshInstance3D.new()
	mi.name = "Bones"
	mi.mesh = p.commit()
	return mi


## GDD §6 "Pine Ridge: forest / hunting": three herds of mule deer on the
## ridge (Deer: they graze, watch you and bolt; shoot one and skin it for Abe),
## and buzzards wheeling over the open country.
const HERDS := [[Vector3(16, 0, -32), 3], [Vector3(-14, 0, 22), 4], [Vector3(20, 0, 42), 3]]  ## ridge-local spot, how many


func _wildlife() -> void:
	var wild := group("Wildlife")
	var n := 0
	for h in HERDS:
		for k in int(h[1]):
			var deer := Deer.new()
			deer.name = "Deer%02d" % n  # same path on every co-op machine
			deer.buck = k == 0
			var at: Vector3 = h[0] + Vector3(_rock_rng.randf_range(-5, 5), 0, _rock_rng.randf_range(-5, 5))
			var ground := mound_height(at.x / 34.0, at.z / 60.0, 14.0)  # (the ridge: 34 x 60 m, 14 high; see _pine_ridge)
			deer.home = PINE_RIDGE + Vector3(at.x, ground, at.z)
			wild.add_child(deer)
			deer.global_position = deer.home + Vector3(0, 0.6, 0)
			deer.rotation.y = _rock_rng.randf() * TAU
			n += 1
	for spot in [["VulturesDustfall", DUSTFALL + Vector3(10, 0, 10)], ["VulturesCanyon", CANYON]]:
		var birds := Vultures.new()
		birds.name = spot[0]
		wild.add_child(birds)
		birds.position = spot[1]


## Behind Main Street: the kit only dresses the fronts, and the town is ridden
## round as much as through. Every lot gets its privy and most a cord of
## firewood; the rest fits the trade: washing behind the hotel, the doctor's
## and the saloon, the saloon's empties, the store's and the gunsmith's crates,
## hay behind the stables, a vegetable patch behind the house.
## [piece, x, metres behind the back wall, turn, (y)] in the building's frame
## (+z toward the street); "kit:" pieces are from the Wild West kit. Kept clear
## of the NPC spots (behind the store, beside the house and the stables) and of
## the fences already back there (the doctor's, the stables').
const YARDS := {
	"Sheriff": [["outhouse", 3.3, 4.6, 0.0], ["woodpile", -2.0, 0.45, 0.0], ["chopping_block", -2.3, 1.7, 0.4], ["pump", 0.6, 3.0, 0.0]],
	"Bank": [["outhouse", -1.9, 4.6, 0.0], ["woodpile", 1.3, 0.45, 0.0], ["chopping_block", 0.8, 1.7, 1.1]],
	"Saloon": [["outhouse", 6.3, 4.8, 0.0], ["outhouse", 4.7, 4.8, 0.0], ["woodpile", -5.6, 0.45, 0.0], ["chopping_block", -5.0, 1.8, 2.0],
		["washline_b", -2.0, 4.2, 0.0], ["kit:clutter/crate", 1.0, 0.9, 0.3], ["kit:clutter/crate", 1.9, 0.9, -0.2],
		["kit:clutter/crate", 1.4, 0.9, 0.1, 0.38], ["kit:clutter/barrel_a", 2.9, 0.8, 0.0, 0.51], ["kit:clutter/barrel_b", 3.5, 1.6, 1.0, 0.51],
		["kit:clutter/bottle_a", 0.3, 1.6, 0.0], ["kit:clutter/bottle_c", 0.55, 1.85, 0.0], ["kit:clutter/bottle_b", 0.1, 1.95, 0.0]],
	"Hotel": [["outhouse", -3.3, 4.6, 0.0], ["woodpile", 2.0, 0.45, 0.0], ["chopping_block", 2.6, 1.7, -0.6], ["washline", 0.3, 3.2, 0.0]],
	"Doctor": [["outhouse", -1.9, 4.0, 0.0], ["washline_b", 0.4, 2.2, 0.0], ["kit:clutter/bucket", 2.2, 0.6, 0.0]],
	"GeneralStore": [["outhouse", -3.3, 4.6, 0.0], ["woodpile", -0.6, 0.45, 0.0], ["chopping_block", 0.3, 1.6, 0.9],
		["kit:clutter/crate", 1.6, 1.0, 0.2], ["kit:clutter/crate", 1.6, 1.0, -0.3, 0.38], ["kit:clutter/crate", 2.3, 0.9, 0.5],
		["kit:clutter/barrel_a", -2.6, 1.0, 0.0, 0.51]],
	"Gunsmith": [["outhouse", 2.0, 4.6, 0.0], ["woodpile", -1.2, 0.45, 0.0], ["kit:clutter/crate", 1.6, 0.9, 0.0],
		["kit:clutter/barrel_b", 2.3, 1.6, 0.0, 0.51]],
	"Bounty": [["outhouse", -1.9, 4.0, 0.0], ["kit:clutter/barrel_a", 1.8, 0.8, 0.0, 0.51], ["kit:clutter/bucket", 1.2, 0.6, 0.0]],
	"House": [["garden", -0.4, 3.4, 0.0], ["outhouse", 2.1, 5.6, 0.0], ["woodpile", 1.3, 0.45, 0.0], ["chopping_block", 2.4, 1.5, 0.3],
		["coop", -2.5, 7.2, 0.5]],
	"Stables": [["haystack", 0.0, 0.9, 0.0], ["haystack", 2.0, 3.2, 0.3], ["outhouse", -2.5, 4.6, 0.0], ["kit:clutter/wheel_b", 3.6, 0.4, 0.2]],
}

var _yard_rng := RandomNumberGenerator.new()


func _backyards() -> void:
	_yard_rng.seed = 1881  # (its own sequence, like the rocks: nothing else in town shifts)
	var yards := group("Backyards")
	for b in BUILDINGS:
		var who: String = b[0]
		if not YARDS.has(who):
			continue
		var building := get_node(who) as Node3D
		var hd: float = b[4] * MODULE / 2.0
		var yard := group(who + "Yard", yards, building.position, building.rotation.y)
		for e: Array in YARDS[who]:
			var kind: String = e[0]
			var at := Vector3(e[1], e[4] if e.size() > 4 else 0.0, -hd - float(e[2]))
			var turn: float = float(e[3]) + _yard_rng.randf_range(-0.05, 0.05)
			if kind.begins_with("kit:"):
				var path := kind.trim_prefix("kit:")
				place(path, yard, at, turn, Vector3.ONE, not path.contains("bottle"))
			else:
				Backyard.piece(kind, yard, at, turn)
	var hens := Chickens.new()  # the house keeps hens
	hens.name = "Hens"
	get_node("Backyards/HouseYard").add_child(hens)
	hens.position = Vector3(-0.4, 0, -MODULE - 6.8)  # (the house is 2 modules deep: its back wall is at -3)


## Where bounty targets hole up (Bounties spawns them at the Camp markers).
func _outlaw_camp() -> void:
	var camp := group("OutlawCamp", self, Vector3(95, 0, -85))
	camp.add_to_group("bounty_camps")
	place("transportation/cart_c", camp, Vector3(-4, 0.91, 0), 0.4)
	place("transportation/cart_b", camp, Vector3(5, 0.91, -3), -0.7)
	for p in [Vector3(1, 0, 4), Vector3(1.7, 0.38, 4.1), Vector3(-2, 0, -5)]:
		place("clutter/crate", camp, p, _rng.randf() * TAU)
	for p in [Vector3(3, 0.5, 3), Vector3(-5, 0.5, 4)]:
		place("clutter/barrel_a", camp, p)
	place("clutter/dynamite_b", camp, Vector3(1.6, 0.4, 4.0), 0.0, Vector3.ONE, false)
	_camp_dressing(camp)
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.55, 0.2)
	fire.light_energy = 2.5
	fire.omni_range = 9.0
	fire.position = Vector3(0, 0.6, 0)
	camp.add_child(fire)
	for i in 4:
		var m := Marker3D.new()
		m.name = "Spawn%d" % i
		m.position = Vector3(cos(i * 1.6) * 3.5, 0.1, sin(i * 1.6) * 3.5)
		camp.add_child(m)


## GDD §6 "Outlaw Camp: high-risk area": tents round a ring of stones, a
## lookout tower, a fence with a gap toward the trail, a table where they
## play cards, a hitching rail and trough, and rock behind it all.
func _camp_dressing(camp: Node3D) -> void:
	var rng := _rock_rng
	var canvas := [Color(0.78, 0.72, 0.58), Color(0.66, 0.6, 0.48), Color(0.58, 0.5, 0.4)]
	for i in 3:  # tents, out beyond where the gang stands (3.5 m)
		var a := 2.2 + i * 1.05
		_tent(camp, Vector3(cos(a), 0, sin(a)) * 9.5, a + PI / 2, canvas[i])
	# the fire: a ring of stones and crossed logs
	var wood := NpcModel.mat(Color(0.32, 0.2, 0.12), 0.95)
	var ash := NpcModel.mat(Color(0.12, 0.1, 0.09), 1.0)
	var parts := NpcModel.Parts.new()
	parts.box(ash, Vector3(0, 0.02, 0), Vector3(1.4, 0.04, 1.4))
	for k in 3:
		parts.box(wood, Vector3(0, 0.12, 0), Vector3(0.16, 0.16, 1.2), Basis(Vector3.UP, k * PI / 3) * Basis(Vector3.RIGHT, 0.25))
	var logs := MeshInstance3D.new()
	logs.name = "Campfire"
	logs.mesh = parts.commit()
	camp.add_child(logs)
	for k in 9:
		var ring := Vector3(cos(k * TAU / 9), 0, sin(k * TAU / 9)) * 1.1
		var stone := MeshInstance3D.new()  # (no collider: nobody trips on the fire)
		stone.mesh = Rock.mesh("boulder", Vector3.ONE * rng.randf_range(0.35, 0.5), rng)
		stone.material_override = Rock.material(Color(0.5, 0.46, 0.42))
		camp.add_child(stone)
		stone.position = ring
	_lookout(camp, Vector3(-11, 0, -7))
	# a fence round the back half, the front open toward the trail into town (a
	# bolting outlaw has somewhere to run)
	var gap := atan2(0.0 - camp.position.z, 50.0 - camp.position.x)  # toward where the trail leaves town
	for k in 18:
		var a := gap + PI * 0.45 + k * (PI * 1.1) / 17.0
		var at := Vector3(cos(a), 0, sin(a)) * 17.0
		place("clutter/fence_a", camp, at, -a, Vector3.ONE * 1.1)  # (the kit fence runs along its z: along the ring)
	# cards and whiskey on a table, chairs round it
	place("clutter/table_a", camp, Vector3(7, 0, 6), 0.3)
	for c in [Vector3(7, 0, 7.2), Vector3(5.9, 0, 5.6), Vector3(8.1, 0, 5.4)]:
		place("clutter/chair", camp, c, rng.randf() * TAU)
	place("clutter/bottle_b", camp, Vector3(7.1, 0.82, 6), 0.0, Vector3.ONE, false)
	place("clutter/hitching_post", camp, Vector3(-11.5, 0, 3.5), 1.4)
	place("clutter/trough_a", camp, Vector3(-12.6, 0, 5.6), 1.4)
	place("clutter/pickaxe", camp, Vector3(4.2, 0.1, -6.8), 1.2, Vector3.ONE, false)
	for k in 2:  # rock at their backs
		var a := gap + PI + (k - 0.5) * 0.9
		var butte := Rock.build("butte" if k == 0 else "mesa", Vector3(rng.randf_range(14, 20), rng.randf_range(9, 14), rng.randf_range(12, 18)), rng)
		camp.add_child(butte)
		butte.position = Vector3(cos(a), 0, sin(a)) * 27.0 - Vector3(0, 0.4, 0)
		butte.rotation.y = rng.randf() * TAU


## An A-frame canvas tent: two slanted panels over a ridge pole.
func _tent(parent: Node3D, pos: Vector3, rot: float, color: Color) -> StaticBody3D:
	var tent := StaticBody3D.new()
	tent.name = "Tent"
	parent.add_child(tent)
	tent.position = pos
	tent.rotation.y = rot
	var cloth := NpcModel.mat(color, 0.95)
	var pole := NpcModel.mat(Color(0.35, 0.24, 0.15), 0.9)
	var p := NpcModel.Parts.new()
	var w := 1.25  # half the width at the ground
	var h := 1.9
	var slope := atan2(h, w)
	var panel := sqrt(w * w + h * h)
	for s in [-1.0, 1.0]:
		p.box(cloth, Vector3(s * w * 0.5, h * 0.5, 0), Vector3(0.05, panel, 3.0), Basis(Vector3.BACK, s * (PI / 2 - slope)))  # leaning in to the ridge
	p.box(pole, Vector3(0, h + 0.02, 0), Vector3(0.08, 0.08, 3.3))
	for z in [-1.55, 1.55]:
		p.box(pole, Vector3(0, h * 0.5, z), Vector3(0.07, h + 0.1, 0.07))
	p.box(NpcModel.mat(color.darkened(0.25), 0.95), Vector3(0, 0.6, -1.48), Vector3(1.3, 1.2, 0.04))  # the back flap, shut
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	tent.add_child(mi)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.4, 3.0)
	cs.shape = box
	cs.position.y = 0.7
	tent.add_child(cs)
	return tent


## A lookout tower: four posts, a platform with a rail, a ladder up the side.
func _lookout(parent: Node3D, pos: Vector3) -> void:
	var tower := StaticBody3D.new()
	tower.name = "Lookout"
	parent.add_child(tower)
	tower.position = pos
	var timber := NpcModel.mat(Color(0.42, 0.29, 0.18), 0.9)
	var p := NpcModel.Parts.new()
	var deck := 4.2
	for x in [-1.2, 1.2]:
		for z in [-1.2, 1.2]:
			p.box(timber, Vector3(x, (deck + 1.1) / 2.0, z), Vector3(0.22, deck + 1.1, 0.22))
			var cs := CollisionShape3D.new()
			var post := BoxShape3D.new()
			post.size = Vector3(0.22, deck + 1.1, 0.22)
			cs.shape = post
			cs.position = Vector3(x, (deck + 1.1) / 2.0, z)
			tower.add_child(cs)
	p.box(timber, Vector3(0, deck, 0), Vector3(2.8, 0.18, 2.8))  # the deck
	for side in 4:  # the rail round it
		var b := Basis(Vector3.UP, side * PI / 2)
		p.box(timber, b * Vector3(0, deck + 0.9, 1.3), Vector3(2.6, 0.1, 0.1), b)
	for k in 2:  # cross-bracing
		p.box(timber, Vector3(0, deck * 0.45, -1.2 + k * 2.4), Vector3(0.12, 3.6, 0.12), Basis(Vector3.FORWARD, 0.65))
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	tower.add_child(mi)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(2.8, 0.18, 2.8)
	floor_shape.shape = floor_box
	floor_shape.position.y = deck
	tower.add_child(floor_shape)
	place("clutter/ladder", tower, Vector3(0, 0, 1.45), 0.0, Vector3(1, deck / 3.0, 1), false)


## A bounty hideout: camp node in group bounty_camps, a fire, Spawn0-3 markers.
## Someone who runs a game (Big Earl, Sharp-Eye Sally): stays put at `pos`.
func _host_npc(parent: Node3D, display: String, id: String, pos: Vector3, said: Array) -> Node3D:
	var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	npc.profile = WesternBarks.profile("resident")
	npc.npc_name = display
	npc.npc_id = id
	npc.name = id
	npc.stay_home = true
	npc.lines = PackedStringArray(said.map(func(l: String) -> String: return tr(l)))
	parent.add_child(npc)
	npc.position = pos
	return npc


## The shooting contest at the east end of town: Sharp-Eye Sally's bottles.
var contest: ShootingContest


func _shooting_range() -> void:
	contest = ShootingContest.new()
	contest.name = "ShootingContest"
	add_child(contest)
	contest.position = Vector3(40.0, 0.0, 12.0)  # bottles 10 m south, out over the desert
	contest.host = _host_npc(self, "Sharp-Eye Sally", "sharp_eye_sally", Vector3(41.5, 0.1, 12.5),
		["Six bottles, twelve seconds. Ten dollars says you can't beat me.", "I shot a coin out of the air once. Twice, if you're paying."])


## High Noon's spot: the middle of Main Street (a bounty "camp" outside the
## hideout list, so no other poster or a slipping target ends up there).
func _high_noon() -> void:
	var spot := group("HighNoon", self, Vector3(22.0, 0.0, 0.0))
	spot.add_to_group("street_camps")
	var m := Marker3D.new()
	m.name = "Spawn0"
	m.position = Vector3(0, 0.1, 0)
	spot.add_child(m)


func _hideout(node_name: String, pos: Vector3, rot := 0.0) -> Node3D:
	var camp := group(node_name, self, pos, rot)
	camp.add_to_group("bounty_camps")
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.55, 0.2)
	fire.light_energy = 2.5
	fire.omni_range = 9.0
	fire.position = Vector3(0, 0.6, 0)
	camp.add_child(fire)
	for i in 4:
		var m := Marker3D.new()
		m.name = "Spawn%d" % i
		m.position = Vector3(cos(i * 1.6) * 3.5, 0.1, sin(i * 1.6) * 3.5)
		camp.add_child(m)
	return camp


## Abandoned silver mine north-west of town: a rock hill with a shaft, rails
## running out of it, ore carts and the foreman's shack. Bank robbers hide here.
## The shaft is boarded up; dynamite opens it, and somebody's strongbox waits
## at the end of the tunnel.
func _silver_mine() -> void:
	var mine := _hideout("SilverMine", Vector3(-135, 0, -105), 0.4)
	var rock := Color(0.58, 0.4, 0.3)
	# the hill, with a tunnel 3.2 m wide, 3.4 m high and 9 m deep cut into it
	_slab("HillWest", Vector3(11.4, 12, 16), Vector3(-7.3, 5.5, -14), rock, mine)
	_slab("HillEast", Vector3(11.4, 12, 16), Vector3(7.3, 5.5, -14), rock, mine)
	_slab("HillTop", Vector3(3.2, 8.1, 16), Vector3(0, 7.45, -14), rock.darkened(0.05), mine)
	_slab("HillBack", Vector3(3.2, 3.9, 7), Vector3(0, 1.45, -18.5), rock.darkened(0.12), mine)
	var timber := Color(0.35, 0.22, 0.12)
	for z in [-8.5, -12.0]:  # pit props
		for x in [-1.45, 1.45]:
			place("balconies/post", mine, Vector3(x, 0.72 * 2.3, z), 0.0, Vector3(1.0, 2.3, 1.0))
		_slab("Prop", Vector3(3.2, 0.28, 0.32), Vector3(0, 3.26, z), timber, mine)
	for z in [-7.95, -11.4]:
		place("miscellaneous/rail", mine, Vector3(0, 0.08, z), 0.0, Vector3.ONE, false)
	place("clutter/lantern", mine, Vector3(1.15, 0.0, -13.6), 0.3, Vector3.ONE, false)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.35)
	glow.light_energy = 1.6
	glow.omni_range = 7.0
	glow.position = Vector3(1.15, 0.6, -13.6)
	mine.add_child(glow)
	var box := Strongbox.new()
	box.name = "Strongbox"
	box.id = "silver_mine"
	box.cash = 150
	box.items = {"res://data/items/dynamite.tres": 2, "res://data/items/rifle_cartridges.tres": 1, "res://data/items/bandage.tres": 1}
	box.note = "A torn page: \"Silver's played out. Moved the rest to the canyon. Tell Crow. - R.\""
	mine.add_child(box)
	box.position = Vector3(-0.4, 0.0, -13.9)
	var boards := Barricade.new()
	boards.name = "Barricade"
	boards.id = "silver_mine"
	boards.size = Vector3(3.3, 3.4, 0.3)
	mine.add_child(boards)
	boards.position = Vector3(0, 0, -6.2)
	for side in [["HillLeft", Vector3(-15, -0.4, -10), Vector3(13, 9, 12)], ["HillRight", Vector3(15, -0.4, -11), Vector3(15, 10, 13)]]:
		var flank := Rock.build("butte", side[2], _rock_rng, rock.lightened(0.04))
		flank.name = side[0]
		mine.add_child(flank)
		flank.position = side[1]
		flank.rotation.y = _rock_rng.randf() * TAU
	var ridge := Rock.build("mesa", Vector3(34, 14, 14), _rock_rng, rock.darkened(0.04))  # the hill's bulk, behind the tunnel
	ridge.name = "Ridge"
	mine.add_child(ridge)
	ridge.position = Vector3(0, -0.4, -27)
	for body in mine.get_children():  # the tunnel's cut faces: the same banded rock
		if body is StaticBody3D and String(body.name).begins_with("Hill"):
			var mi := body.get_child(0) as MeshInstance3D
			if mi and mi.mesh is BoxMesh:
				mi.material_override = Rock.material(rock)
	var shaft := MeshInstance3D.new()  # the dark mouth of the mine
	var sm := BoxMesh.new()
	sm.size = Vector3(3.2, 3.4, 0.2)
	sm.material = ground_material(Color(0.05, 0.04, 0.04))
	shaft.mesh = sm
	shaft.position = Vector3(0, 1.7, -14.85)  # the tunnel's dark far end
	mine.add_child(shaft)
	for x in [-1.8, 1.8]:  # timber frame
		place("balconies/post", mine, Vector3(x, 0.72 * 2.5, -5.7), 0.0, Vector3(1.3, 2.5, 1.3))
	_slab("Lintel", Vector3(4.2, 0.35, 0.4), Vector3(0, 3.6, -5.7), Color(0.35, 0.22, 0.12), mine)
	for i in 6:
		place("miscellaneous/rail", mine, Vector3(0, 0.08, -4.5 + i * 3.45), 0.0, Vector3.ONE, false)
	place("transportation/cart_a", mine, Vector3(0.0, 0.53, 0.5), 0.0)
	place("transportation/cart_b", mine, Vector3(6, 0.91, 4), 1.1)
	for p in [Vector3(4, 0, -3), Vector3(4.6, 0, -2), Vector3(-5, 0, 6)]:
		place("clutter/crate", mine, p, _rng.randf() * TAU)
	place("clutter/pickaxe", mine, Vector3(-2.5, 0.05, -4.2), 0.7, Vector3.ONE, false)
	place("clutter/ladder", mine, Vector3(-9, 0, -4.2), 0.0, Vector3.ONE, false)
	place("clutter/gold_bar", mine, Vector3(4.3, 0.55, -2.6), 0.3, Vector3.ONE, false)
	place("miscellaneous/water_tank", mine, Vector3(-10, 0, 3))
	var shack := _building("MineShack", 0.0, 1, 2, 2, 1, "", "walls/small_door_a")
	shack.reparent(mine, false)
	shack.position = Vector3(11, 0, 6)
	shack.rotation.y = -PI / 2


## Dry Gulch ranch south of the creek: burned-out house, corral fences, a
## windmill and a barn. Horse thieves keep their stolen stock here.
func _ranch() -> void:
	var ranch := _hideout("DryGulchRanch", Vector3(-30, 0, 135), PI)
	var house := _building("RanchHouse", 0.0, 1, 3, 2, 1, "", "walls/wall_door_a")
	house.reparent(ranch, false)
	house.position = Vector3(-12, 0, -4)
	house.rotation.y = PI / 2
	var barn := _building("Barn", 0.0, 1, 3, 3, 2, "signs/sign_c", "walls/wall_door_d")
	barn.reparent(ranch, false)
	barn.position = Vector3(12, 0, -10)
	barn.rotation.y = 0.0
	# the corral off to the side, its gate toward the yard: clear of the trail in
	# (local +z) and of where the gang stands (Spawn0-3), so nobody's penned in
	const CORRAL := Vector3(15, 0, 8)
	for i in 14:
		if i == 8:  # (the gate)
			continue
		var a := i * TAU / 14.0
		place("clutter/fence_a", ranch, CORRAL + Vector3(cos(a), 0, sin(a)) * 6.0, -a, Vector3.ONE * 1.1)  # (along the ring)
	place("miscellaneous/windmill", ranch, Vector3(8, 0, 17), 1.2)
	# "The Dry Gulch fire wasn't lightning": what's left of the bunkhouse
	_burned_shell(ranch, Vector3(-14, 0, 10), 0.3)
	var rng := _rock_rng
	for p in [Vector3(-20, 0, -12), Vector3(18, 0, -21), Vector3(-22, 0, 3), Vector3(21, 0, 4), Vector3(4, 0, -22)]:
		if rng.randf() < 0.5:
			var tree := Rock.dead_tree(rng.randf_range(3.5, 5.0), rng)
			ranch.add_child(tree)
			tree.position = p
		else:
			var stone := Rock.build("boulder", Vector3(rng.randf_range(1.5, 3.0), rng.randf_range(1.0, 2.0), rng.randf_range(1.5, 3.0)), rng)
			ranch.add_child(stone)
			stone.position = p - Vector3(0, 0.3, 0)
		ranch.get_child(ranch.get_child_count() - 1).rotation.y = rng.randf() * TAU
	place("clutter/trough_b", ranch, CORRAL + Vector3(1, 0.26, 1), 0.3)
	place("clutter/hitching_post", ranch, Vector3(-4, 0.55, 2), 0.0)
	place("transportation/cart_a", ranch, Vector3(5, 0.53, 1), -0.6)
	place("clutter/wheel_a", ranch, Vector3(-7, 0.0, 3), 0.5)
	for p in [Vector3(2, 0.5, -2), Vector3(-1, 0.5, -3)]:
		place("clutter/barrel_a", ranch, p)


## A burned-out frame house: a sooty floor, charred posts at odd heights,
## fallen beams, a scrap of wall and the stone chimney still standing.
func _burned_shell(parent: Node3D, pos: Vector3, rot: float) -> void:
	var shell := StaticBody3D.new()
	shell.name = "BurnedBunkhouse"
	parent.add_child(shell)
	shell.position = pos
	shell.rotation.y = rot
	var char_wood := NpcModel.mat(Color(0.13, 0.1, 0.09), 1.0)
	var soot := NpcModel.mat(Color(0.2, 0.18, 0.17), 1.0)
	var stone := Rock.material(Color(0.4, 0.37, 0.34))  # fieldstone, blackened
	var p := NpcModel.Parts.new()
	p.box(soot, Vector3(0, 0.04, 0), Vector3(6.2, 0.08, 5.2))
	var posts := [[Vector3(-3, 0, -2.5), 2.4], [Vector3(3, 0, -2.5), 1.1], [Vector3(-3, 0, 2.5), 1.6], [Vector3(3, 0, 2.5), 0.7], [Vector3(0, 0, -2.5), 1.9]]
	for post in posts:
		p.box(char_wood, post[0] + Vector3(0, post[1] / 2.0, 0), Vector3(0.24, post[1], 0.24))
	for k in 4:  # what's left of the back wall: a few planks, burned off ragged
		p.box(char_wood, Vector3(-2.4 + k * 0.5, 0.5 + (k % 2) * 0.25, -2.5), Vector3(0.45, 1.0 + (k % 2) * 0.5, 0.06))
	p.box(char_wood, Vector3(0.6, 0.35, 0.4), Vector3(0.2, 0.2, 4.8), Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.12))  # fallen beams
	p.box(char_wood, Vector3(-1.0, 0.2, 1.2), Vector3(3.6, 0.18, 0.18), Basis(Vector3.UP, -0.3))
	p.box(char_wood, Vector3(1.8, 0.6, -1.6), Vector3(0.18, 0.18, 2.6), Basis(Vector3.RIGHT, 0.5))
	p.box(stone, Vector3(3.2, 2.1, 0.6), Vector3(1.0, 4.2, 1.0))  # the chimney
	p.box(stone, Vector3(3.2, 0.5, 0.6), Vector3(1.4, 1.0, 1.6))
	p.box(stone, Vector3(3.2, 4.3, 0.6), Vector3(0.8, 0.3, 0.8))
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	shell.add_child(mi)
	for c in [[Vector3(3.2, 2.1, 0.6), Vector3(1.4, 4.2, 1.6)], [Vector3(-3, 1.2, -2.5), Vector3(0.24, 2.4, 0.24)], [Vector3(0, 0.95, -2.5), Vector3(0.24, 1.9, 0.24)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = c[1]
		cs.shape = box
		cs.position = c[0]
		shell.add_child(cs)


## Wagon trails from town out to each place, so you can find your way.
func _trails() -> void:
	var trail_color := Color(0.68, 0.5, 0.33)
	for target in TRAIL_ENDS:
		var from := trail_from(target)
		var d: Vector3 = target - from
		var t := MeshInstance3D.new()  # painted on the ground: no collision, nothing to trip on
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.0, d.length())
		pm.material = ground_material(trail_color)
		t.mesh = pm
		t.name = "Trail"
		add_child(t)
		t.position = from + d / 2.0 + Vector3(0, 0.012, 0)
		t.rotation.y = atan2(d.x, d.z)
	place("signs/small_sign", self, Vector3(-52, 0, 3), PI / 2)

## Where the trails out of town end: silver mine, Dry Gulch ranch, outlaw camp,
## your camp, Blackstone Canyon's mouth.
const TRAIL_ENDS := [Vector3(-135, 0, -105), Vector3(-30, 0, 135), Vector3(95, 0, -85), Vector3(-62, 0, 20), Vector3(135, 0, 40), Vector3(-163, 0, 26)]


## The trail towards a place near `p`: [where it leaves town, where it ends].
## A stop `metres` short of a trail end, toward town: the stage doesn't drive
## into anybody's hideout.
static func short_of(end: Vector3, metres := 30.0) -> Vector3:
	var back := Vector3(-end.x, 0, -end.z)
	return end + back.normalized() * metres


static func trail_to(p: Vector3) -> Array:
	var best: Vector3 = TRAIL_ENDS[0]
	for e: Vector3 in TRAIL_ENDS:
		if Vector2(e.x - p.x, e.z - p.z).length() < Vector2(best.x - p.x, best.z - p.z).length():
			best = e
	return [trail_from(best), best]


## Where the trail to `target` leaves town (the west or east end of Main Street).
static func trail_from(target: Vector3) -> Vector3:
	return Vector3(-50.0 if target.x < 0 else 50.0, 0, 0)


## Places the random desert (mesas) must keep away from: centre, radius.
const KEEP_CLEAR := [
	[Vector3(95, 0, -85), 14.0],  # outlaw camp
	[Vector3(-135, 0, -105), 30.0],  # silver mine (hill behind it)
	[Vector3(-30, 0, 135), 28.0],  # Dry Gulch ranch
	[Vector3(-62, 0, 20), 12.0],  # your camp
	[Vector3(175, 0, 40), 50.0],  # Blackstone Canyon
	[Vector3(-215, 0, 10), 66.0],  # Pine Ridge
]


## True if something `radius` big at `p` overlaps no place, hill or trail end.
func _clear_of_places(p: Vector3, radius: float) -> bool:
	for c in KEEP_CLEAR:
		if p.distance_to(c[0]) < radius + float(c[1]):
			return false
	for h in HILLS:
		if p.distance_to(h[0]) < radius + maxf(h[1], h[2]):
			return false
	if absf(p.z + 48.0) < radius + 5.0 and absf(p.x) < 125.0 + radius:  # the rail line, where the train runs
		return false
	for e: Vector3 in TRAIL_ENDS:  # and off the trails, so riders (and travelling outlaws) get through
		var a := trail_from(e)
		var t := clampf((p - a).dot(e - a) / (e - a).length_squared(), 0.0, 1.0)
		if p.distance_to(a + (e - a) * t) < radius + 4.0:
			return false
	return true


# ------------------------------------------------------------------ terrain
const CANYON := Vector3(175, 0, 40)  ## middle of Blackstone Canyon (runs west-east)
const CANYON_MOUTH := Vector3(135, 0, 40)  ## its west end, where the trail from town arrives
const PINE_RIDGE := Vector3(-215, 0, 10)
const PINE_CABIN := Vector3(-170, 0, 26)  ## the trapper's cabin, east foot of the ridge
## Rolling hills: centre, radius x, radius z, height. Kept clear of town, the
## rail line (z -48), the creek, the trails and the hideouts.
const HILLS := [
	[Vector3(115, 0, -15), 22.0, 16.0, 5.0],
	[Vector3(-110, 0, 55), 26.0, 20.0, 7.0],
	[Vector3(30, 0, -100), 20.0, 14.0, 4.5],
	[Vector3(75, 0, 150), 30.0, 22.0, 9.0],
	[Vector3(-150, 0, -40), 18.0, 24.0, 6.0],
]


## Hills, Blackstone Canyon and Pine Ridge: the land between the places.
func _terrain() -> void:
	var land := group("Terrain")
	var grass := Color(0.74, 0.58, 0.38)
	for h in HILLS:
		_mound("Hill", land, h[0], h[1], h[2], h[3], grass)
	_canyon()
	_pine_ridge()


## A smooth low-poly hill: a grid of flat-shaded triangles whose height falls
## off with a cosine from the middle; the rim sinks just under the desert floor.
## Collision is a concave shape that collides from both sides, so the triangle
## winding can't let anyone fall through.
func _mound(node_name: String, parent: Node3D, center: Vector3, rx: float, rz: float, height: float, color: Color) -> StaticBody3D:
	const N := 10
	var heights: Array[PackedFloat32Array] = []
	for i in N + 1:
		var row := PackedFloat32Array()
		for j in N + 1:
			var x: float = (float(i) / N * 2.0 - 1.0)
			var z: float = (float(j) / N * 2.0 - 1.0)
			var y: float = mound_height(x, z, height)
			if y > 0.5:
				y += _rng.randf_range(-0.15, 0.15) * height / 6.0  # a little roughness
			row.append(y)
		heights.append(row)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in N:
		for j in N:
			var p00 := Vector3((float(i) / N * 2.0 - 1.0) * rx, heights[i][j], (float(j) / N * 2.0 - 1.0) * rz)
			var p10 := Vector3((float(i + 1) / N * 2.0 - 1.0) * rx, heights[i + 1][j], (float(j) / N * 2.0 - 1.0) * rz)
			var p01 := Vector3((float(i) / N * 2.0 - 1.0) * rx, heights[i][j + 1], (float(j + 1) / N * 2.0 - 1.0) * rz)
			var p11 := Vector3((float(i + 1) / N * 2.0 - 1.0) * rx, heights[i + 1][j + 1], (float(j + 1) / N * 2.0 - 1.0) * rz)
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c: Vector3 = tri[2]
				var n := (b - a).cross(c - a).normalized()
				if n.y < 0.0:
					n = -n
				verts.append_array(PackedVector3Array([a, b, c]))
				normals.append_array(PackedVector3Array([n, n, n]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ground_material(color)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	body.set_meta("surface", "sand")
	parent.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	return body


## Height of a mound at (x, z) in -1..1 units of its radii (rim at distance 1).
static func mound_height(x: float, z: float, height: float) -> float:
	var d: float = minf(sqrt(x * x + z * z), 1.0)
	return height * (0.5 + 0.5 * cos(PI * d)) - 0.3


## Blackstone Canyon: a narrow pass between two walls of dark, banded rock,
## east of the creek. The train robbers hole up inside (a bounty hideout).
func _canyon() -> void:
	var canyon := _hideout("BlackstoneCanyon", CANYON, PI / 2)  # local z runs west-east
	var ledge := {}  ## [side, chunk] -> height of the first ledge (the top of band 0)
	for side in [-1.0, 1.0]:
		for i in 8:
			var z: float = -38.0 + i * 10.8
			var wall := group("Wall", canyon, Vector3(side * (4.6 + 5.0), 0, z), _rng.randf_range(-0.08, 0.08))
			var tall: float = _rng.randf_range(11.0, 17.0)
			var y := -0.5
			for k in 3:
				var h: float = tall / 3.0
				var inset: float = k * 1.1  # each band steps back from the canyon floor
				var band := Color(0.3, 0.22, 0.2).lerp(Color(0.5, 0.33, 0.25), float(k) / 3.0 + _rng.randf() * 0.15)
				var slab := _slab("Band%d" % k, Vector3(10.0 - inset, h, 11.6), Vector3(side * inset / 2.0, y + h / 2.0, 0), band, wall)
				(slab.get_child(0) as MeshInstance3D).material_override = Rock.material(band)  # the same strata as the desert rock
				y += h
				if k == 0:
					ledge[[side, i]] = y
	# GDD §6, vertical combat: two of the gang stand on the first ledge either side
	# of the camp with rifles, looking down-canyon at the way in (Bounties: "perch").
	for perch in [[-1.0, 5, "Spawn2"], [1.0, 3, "Spawn3"]]:  # (Spawn2 a chunk up from the cache outcrop, so its roof is not in his way)
		var m := canyon.get_node(perch[2]) as Marker3D
		m.position = Vector3(perch[0] * 5.15, ledge[[perch[0], perch[1]]] + 0.15, -38.0 + perch[1] * 10.8)
		m.rotation.y = PI  # facing the mouth (local -z)
		m.set_meta("perch", true)
	_canyon_lookout(canyon)
	for p in [Vector3(-2.5, 0.0, -14.0), Vector3(2.8, 0.0, 9.0), Vector3(-2.0, 0.0, 22.0)]:  # fallen boulders
		var rock := Rock.build("boulder", Vector3(1.9, 1.5, 2.1), _rock_rng, Color(0.36, 0.27, 0.23))
		canyon.add_child(rock)
		rock.position = p - Vector3(0, 0.2, 0)
		rock.rotation.y = _rock_rng.randf() * TAU
	for side in [-1.0, 1.0]:  # the rim: broken rock above and behind the walls, so the skyline isn't a ruler
		for i in 5:
			var z: float = -34.0 + i * 17.0 + _rock_rng.randf_range(-3, 3)
			var size := Vector3(_rock_rng.randf_range(9, 13), _rock_rng.randf_range(10, 17), _rock_rng.randf_range(9, 13))  # (at most ~8 m from the centre: stays behind the ledges)
			var crag := Rock.build("mesa" if i % 2 else "butte", size, _rock_rng, Color(0.38, 0.27, 0.22).lerp(Color(0.5, 0.34, 0.26), _rock_rng.randf()))
			canyon.add_child(crag)
			crag.position = Vector3(side * _rock_rng.randf_range(17.0, 20.0), -0.5, z)
			crag.rotation.y = _rock_rng.randf() * TAU
	place("transportation/cart_c", canyon, Vector3(-1.5, 0.91, -11.0), 0.2)
	place("clutter/crate", canyon, Vector3(2.4, 0.0, -4.0), 0.6)
	place("clutter/barrel_a", canyon, Vector3(2.6, 0.5, -2.6))
	place("clutter/dynamite_a", canyon, Vector3(2.4, 0.62, -4.0), 0.0, Vector3.ONE, false)
	place("clutter/gold_bar", canyon, Vector3(-1.2, 0.95, -11.2), 0.4, Vector3.ONE, false)
	_canyon_cache(canyon)


## An old prospectors' lookout just inside the canyon mouth: stairs up the north
## wall to a plank deck 4 m up, with a rail and a couple of crates to shoot
## over. From up there a rifle covers the canyon floor as far as the camp
## (GDD §11: one rider tracks, another watches from up high).
const LOOKOUT_H := 4.0


func _canyon_lookout(canyon: Node3D) -> void:
	var look := group("Lookout", canyon)
	var flight := group("Stairs", look, Vector3(-3.9, 0.0, -37.0), PI)  # rises toward the camp (+z)
	wood_stairs(flight, 7.0, LOOKOUT_H, 1.2, [-1.0, 1.0], 14)
	var wood := Color(0.45, 0.3, 0.18)
	var deck := _slab("Deck", Vector3(2.2, 0.2, 4.4), Vector3(-3.5, LOOKOUT_H - 0.1, -27.8), wood, look)
	deck.add_to_group("lookouts")
	var dark := NpcModel.mat(Color(0.3, 0.19, 0.11), 0.9)
	var frame := NpcModel.Parts.new()
	for c in [Vector3(-2.5, 0, -29.9), Vector3(-2.5, 0, -25.7), Vector3(-4.5, 0, -25.7)]:  # posts down to the floor
		frame.box(dark, c + Vector3(0, LOOKOUT_H / 2.0, 0), Vector3(0.16, LOOKOUT_H, 0.16))
	frame.box(dark, Vector3(-3.5, LOOKOUT_H / 2.0, -25.7), Vector3(2.0, 0.12, 0.1), Basis(Vector3.BACK, atan2(LOOKOUT_H - 0.4, 2.0)))  # a brace
	for r in [[Vector3(-2.45, 0, -27.8), Vector3(0.08, 0.08, 4.4)], [Vector3(-3.5, 0, -25.65), Vector3(2.2, 0.08, 0.08)]]:  # rails
		for h in [0.5, 1.0]:
			frame.box(dark, r[0] + Vector3(0, LOOKOUT_H + h, 0), r[1])
	for c in [Vector3(-2.45, 0, -29.9), Vector3(-2.45, 0, -27.8), Vector3(-2.45, 0, -25.65), Vector3(-4.5, 0, -25.65)]:
		frame.box(dark, c + Vector3(0, LOOKOUT_H + 0.5, 0), Vector3(0.1, 1.0, 0.1))
	var fm := MeshInstance3D.new()
	fm.name = "Frame"
	fm.mesh = frame.commit()
	look.add_child(fm)
	for g in [[Vector3(-2.45, LOOKOUT_H + 0.5, -27.8), Vector3(0.1, 1.0, 4.4)], [Vector3(-3.5, LOOKOUT_H + 0.5, -25.65), Vector3(2.2, 1.0, 0.1)]]:
		var guard := _slab("Rail", g[1], g[0], wood, look)
		(guard.get_child(0) as MeshInstance3D).visible = false  # the rails are drawn above; this keeps you on the deck
	place("clutter/crate", look, Vector3(-2.9, LOOKOUT_H, -26.4), 0.3)  # something to shoot over
	place("clutter/crate", look, Vector3(-2.95, LOOKOUT_H, -28.6), -0.2)
	place("clutter/barrel_a", look, Vector3(-4.1, LOOKOUT_H + 0.5, -26.2))


## Where the silver mine's note points: a rock outcrop on the canyon's west
## wall with a boarded mouth, and Crow's share of the silver behind it.
func _canyon_cache(canyon: Node3D) -> void:
	var cave := group("Cache", canyon, Vector3(-4.6, 0, 3.0))  # x runs out of the wall into the canyon
	var rock := Color(0.36, 0.26, 0.22)
	var faces: Array[StaticBody3D] = []
	for z in [-1.6, 1.6]:
		faces.append(_slab("Side", Vector3(3.0, 3.6, 0.8), Vector3(1.5, 1.3, z), rock.lightened(_rng.randf() * 0.1), cave))
	faces.append(_slab("Roof", Vector3(3.4, 1.2, 4.0), Vector3(1.6, 3.6, 0), rock.darkened(0.05), cave))
	for f in faces:
		(f.get_child(0) as MeshInstance3D).material_override = Rock.material(rock)
	place("clutter/lantern", cave, Vector3(0.5, 0.0, 0.85), 0.0, Vector3.ONE, false)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.35)
	glow.light_energy = 1.2
	glow.omni_range = 4.5
	glow.position = Vector3(0.6, 0.6, 0.8)
	cave.add_child(glow)
	var box := Strongbox.new()
	box.name = "Strongbox"
	box.id = "canyon_cache"
	box.cash = 250
	box.items = {"res://data/items/dynamite.tres": 1, "res://data/items/whiskey.tres": 1}
	box.note = "Scratched into the lid: \"For S.C. The canyon keeps its mouth shut.\""
	cave.add_child(box)
	box.position = Vector3(0.8, 0.0, -0.2)
	box.rotation.y = PI / 2  # the lock faces the way in
	var boards := Barricade.new()
	boards.name = "Barricade"
	boards.id = "canyon_cache"
	boards.size = Vector3(2.6, 2.7, 0.3)
	cave.add_child(boards)
	boards.position = Vector3(2.85, 0, 0)
	boards.rotation.y = PI / 2  # planks face the canyon floor


## Pine Ridge, west of town: a long wooded hill. The kit has no trees, so the
## pines are cones on a trunk (one shared mesh each), with a trunk collider.
func _pine_ridge() -> void:
	var ridge := group("PineRidge", self, PINE_RIDGE)
	var rx := 34.0  # slopes stay under ~35 degrees, so you can walk and ride up
	var rz := 60.0
	var top := 14.0
	_mound("Ridge", ridge, Vector3.ZERO, rx, rz, top, Color(0.52, 0.5, 0.34))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.26
	trunk_mesh.height = 2.0
	trunk_mesh.radial_segments = 6
	trunk_mesh.material = ground_material(Color(0.33, 0.22, 0.14))
	var cones: Array[CylinderMesh] = []
	for k in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.6 - k * 0.4
		cone.height = 2.2 - k * 0.3
		cone.radial_segments = 7
		cone.material = ground_material(Color(0.16, 0.32, 0.2).lerp(Color(0.24, 0.42, 0.26), k / 3.0))
		cones.append(cone)
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.3
	trunk_shape.height = 2.0
	var placed := 0
	var tries := 0
	while placed < 55 and tries < 400:
		tries += 1
		var x: float = _rng.randf_range(-0.85, 0.85)
		var z: float = _rng.randf_range(-0.85, 0.85)
		if x * x + z * z > 0.72:
			continue
		var size_k: float = _rng.randf_range(0.8, 1.6)
		var pine := StaticBody3D.new()
		pine.name = "Pine"
		pine.position = Vector3(x * rx, mound_height(x, z, top) - 1.0, z * rz)  # sunk in: the slope is faceted
		pine.rotation.y = _rng.randf() * TAU
		pine.scale = Vector3.ONE * size_k
		ridge.add_child(pine)
		var t := MeshInstance3D.new()
		t.mesh = trunk_mesh
		t.position.y = 1.0
		pine.add_child(t)
		for k in 3:
			var c := MeshInstance3D.new()
			c.mesh = cones[k]
			c.position.y = 2.0 + k * 1.0
			pine.add_child(c)
		var cs := CollisionShape3D.new()
		cs.shape = trunk_shape
		cs.position.y = 1.0
		pine.add_child(cs)
		placed += 1
	place("clutter/fence_b", ridge, Vector3(rx + 3.0, 0.0, -6.0), PI / 2)
	place("signs/small_sign", ridge, Vector3(rx + 4.0, 0.0, 0.0), PI / 2)
	# The trapper's cabin at the foot of the ridge: runaways and men who want
	# to stay forgotten hole up here.
	var cabin := _hideout("PineRidgeCabin", PINE_CABIN, -PI / 2)
	var hut := _building("TrapperCabin", 0.0, 1, 2, 2, 1, "", "walls/wall_door_a")
	hut.reparent(cabin, false)
	hut.position = Vector3(0, 0, -9)
	hut.rotation.y = 0.0
	place("clutter/hitching_post", cabin, Vector3(-5, 0.55, 2), 0.0)
	for p in [Vector3(4, 0.5, -3), Vector3(5, 0.5, -2), Vector3(4.5, 1.3, -2.5)]:  # the woodpile
		place("clutter/barrel_a", cabin, p)
	place("transportation/cart_a", cabin, Vector3(-6, 0.53, -4), 0.8)


# ------------------------------------------------------------------ people
func _boards() -> void:
	var board := BountyBoard.new()
	board.name = "BountyBoard"
	get_node("Bounty").add_child(board)
	board.position = Vector3(0, 0.17, 1.2)  # inside the bounty office, facing the door
	var porch := BountyBoard.new()
	porch.name = "SheriffBoard"
	get_node("Sheriff").add_child(porch)
	porch.position = Vector3(-3.0, 0.17, 6.2)  # on the sheriff's porch, by the street


## Old routine tags mapped onto Red Creek, so every profile's day still works.
const PLACES := {
	"casino_floor": [["Saloon", Vector3(-3, 0.2, 0)], ["Saloon", Vector3(2, 0.2, 2)], ["Saloon", Vector3(-1, 0.2, -2)]],
	"casino_entrance": [["Saloon", Vector3(-4, 0.2, 7.5)], ["Saloon", Vector3(4, 0.2, 7.5)]],
	"market": [["GeneralStore", Vector3(-2, 0.2, 6.5)], ["GeneralStore", Vector3(2, 0.2, 6.5)]],
	"harbor": [["Stables", Vector3(-3, 0.2, 8.5)], ["Stables", Vector3(2, 0.2, 9)]],
	"beach": [["", Vector3(55, 0.1, 22)], ["", Vector3(58, 0.1, 30)], ["", Vector3(52, 0.1, 15)]],
	"pier": [["", Vector3(48, 0.1, 10)]],
	"alley": [["", Vector3(-10, 0.1, -20)], ["", Vector3(10, 0.1, -19)]],
	"barrio_alto": [["", Vector3(-25, 0.1, 22)], ["", Vector3(20, 0.1, 21)]],
	"mirador": [["", Vector3(-46, 0.1, 3)], ["", Vector3(40, 0.1, -10)]],
	"hotel": [["Hotel", Vector3(0, 0.2, 7.5)]],
}


func _places() -> void:
	var root := group("NpcPlaces")
	var i := 0
	for tag in PLACES:
		for entry in PLACES[tag]:
			var m := NpcPlace.new()
			m.name = "%s_%d" % [tag, i]
			m.tag = tag
			root.add_child(m)
			m.global_position = in_building(entry[0], entry[1]) if entry[0] != "" else entry[1]
			i += 1


## name, profile, building ("" = street), local position, lines, shop
const TOWNSFOLK := [
	["Sheriff Hollis", "police", "Sheriff", Vector3(1.5, 0.2, 2.0), ["Bring 'em in breathing and the county pays full.", "Posters are on the board outside. Pick one."], ""],
	["Deputy Ruth", "police", "", Vector3(-24, 0.1, 3), ["Keep your iron holstered on Main Street.", "Sheriff's been short of hands since the train job."], ""],
	["Miss Kitty", "casino_staff", "Saloon", Vector3(-5.0, 0.2, -2.4), ["Whiskey's a dollar, trouble's extra.", "Hank cheats at dice. Everybody knows. Nobody can prove it."], ""],
	["Abe the Storekeep", "merchant_friendly", "GeneralStore", Vector3(0, 0.2, -2), ["Deer hides off Pine Ridge? I'll buy every one you bring. Venison too.", "Bandages, beans and bullets. What else does a body need?"], "frontier_store"],
	["Gus the Gunsmith", "merchant_grumpy", "Gunsmith", Vector3(0, 0.2, -2.5), [], "frontier_gunsmith"],
	["Doc Whitlow", "resident", "Doctor", Vector3(0, 0.2, 0), ["Hold still. This'll only hurt a lot.", "Bring me a live one some day - the dead ones don't pay."], ""],
	["Old Pete", "resident", "", Vector3(6, 0.1, -6.5), ["Seen a man ride out east last night. Fast. Real fast.", "Red Creek used to be quiet. Then they laid the rails.", "Three dollars buys you a seat to the end of the line. Ticket window's on the platform."], ""],
	["Mabel", "tourist", "", Vector3(-8, 0.1, 5.5), [], ""],
	["Cyrus", "tourist", "", Vector3(14, 0.1, -5.5), [], ""],
	["Stable boy Eli", "resident", "Stables", Vector3(0, 0.2, 7), ["Horses ain't for sale till the new stock comes in.", "Dutch Malloy took six of ours. Six!", "Stage leaves from out front, whenever you've got the fare. Ask at the post."], ""],
	["Wilma", "resident", "Hotel", Vector3(-2, 0.2, 7.2), ["Rooms are two bits a night. Bedbugs are free.", "Room's up the stairs at the back. Leave the money on the pillow."], ""],
	["Drifter", "criminal", "", Vector3(36, 0.1, -6), [], ""],
]


func _townsfolk() -> void:
	var root := group("Townsfolk")
	for t in TOWNSFOLK:
		var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
		npc.profile = WesternBarks.profile(t[1])
		npc.npc_name = t[0]
		npc.npc_id = String(t[0]).to_snake_case().replace(" ", "_")
		npc.name = npc.npc_id  # same path on every co-op machine
		npc.lines = PackedStringArray(t[4].map(func(l: String) -> String: return tr(l)))
		npc.stay_home = t[2] != "" or t[1] == "police"
		if t[5] != "":
			npc.shop = load("res://data/shops/%s.tres" % t[5])
		root.add_child(npc)
		npc.global_position = in_building(t[2], t[3]) if t[2] != "" else t[3]
		if t[2] != "":
			npc.global_rotation.y = (get_node(t[2]) as Node3D).global_rotation.y + PI  # face the door
	for id in Story.CAST:  # the story's named people (GDD §3.2): they keep to their spot
		var c: Array = Story.CAST[id]
		var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
		npc.profile = WesternBarks.profile(c[1])
		npc.npc_name = c[0]
		npc.npc_id = id
		npc.name = id
		npc.lines = PackedStringArray(c[4].map(func(l: String) -> String: return tr(l)))
		npc.stay_home = true
		npc.add_to_group("story_cast")
		root.add_child(npc)
		npc.global_position = in_building(c[2], c[3]) if c[2] != "" else c[3]
		if c[2] != "":
			npc.global_rotation.y = (get_node(c[2]) as Node3D).global_rotation.y + PI


func _navigation() -> void:
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = &"red_creek_nav"
	nm.agent_radius = 0.5  # whole cells: 2 × 0.25
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.3  # whole cells: 3 × 0.1
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.filter_baking_aabb = AABB(Vector3(-70, -2, -60), Vector3(140, 10, 120))
	region.navigation_mesh = nm
	add_child(region)
	add_to_group("red_creek_nav")
	region.bake_navigation_mesh(true)


## Horses at the stables (for hire) and the saloon's hitching post (Clint's).
func _horses() -> void:
	var root := group("Horses")
	# the stables hire theirs out ($5); Ghost at the saloon is Clint's, and only a thief rides off on her
	for h in [["Biscuit", 0, Vector3(25.5, 0.05, 5.0), PI / 2, "Eli", 5], ["Dusty", 2, Vector3(28.5, 0.05, 5.2), PI / 2, "Eli", 5],
			["Ghost", 3, Vector3(-10.5, 0.05, -3.6), -PI / 2, "Clint", 0], ["Thunder", 4, Vector3(31.5, 0.05, 5.4), PI / 2, "Eli", 25]]:
		var horse := Horse.new()
		horse.name = h[0]
		horse.horse_name = h[0]
		horse.coat = h[1]
		horse.owned_by = h[4]
		horse.hire_price = h[5]
		if h[0] == "Thunder":  # fame perk (Gunslinger): the best horse in the stables
			horse.min_fame = Fame.TIERS[Fame.GUNSLINGER]
			horse.gallop_speed = 15.5
			horse.wind = 1.6
		root.add_child(horse)
		horse.global_position = h[2]
		horse.rotation.y = h[3]


## The saloon bar sells whiskey; Slim Calloway waits on Main Street for anyone
## fool enough to draw against him.
const WHISKEY_PRICE := 2
const DUEL_WAGER := 50

var duel: Duel


func _bar_and_duels() -> void:
	var counter := StaticBody3D.new()
	counter.name = "BarCounter"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 1.1, 0.5)
	cs.shape = box
	cs.position.y = 0.55
	counter.add_child(cs)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Whiskey ($%d)") % WHISKEY_PRICE
	it.action = func(i: Interactor) -> void: buy_whiskey(i)
	counter.add_child(it)
	get_node("Saloon/Interior").add_child(counter)
	counter.position = Vector3(-5.0, 0.17, -2.6)
	counter.rotation.y = PI / 2
	_tip_jar()
	duel = Duel.new()
	duel.name = "Duel"
	add_child(duel)
	duel.finished.connect(_duel_over)
	var slim := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	slim.profile = WesternBarks.profile("criminal")
	slim.npc_name = "Slim Calloway"
	slim.npc_id = "slim_calloway"
	slim.stay_home = true
	slim.lines = PackedStringArray([tr("Fastest hand in the Territory. Care to find out?")])
	get_node("Townsfolk").add_child(slim)
	slim.global_position = Vector3(-4.0, 0.1, 4.5)
	for c in slim.get_children():  # his only interaction is the challenge
		if c is Interactable:
			slim.remove_child(c)
			c.queue_free()
	var challenge := CallbackInteractable.new()
	challenge.name = "Challenge"
	challenge.prompt = tr("Challenge Slim Calloway to a duel ($%d)") % DUEL_WAGER
	challenge.action = func(i: Interactor) -> void: start_duel(i.get_player(), slim)
	slim.add_child(challenge)


func buy_whiskey(interactor: Interactor = null) -> bool:
	var player := Players.local()
	if Economy.spend(WHISKEY_PRICE, "Whiskey", "saloon") != Economy.Result.OK:
		if interactor:
			interactor.notify(tr("Kitty: 'Money first, cowboy.'"))
		return false
	player.drink()
	Sfx.play("coin", 0.1)
	if interactor:
		interactor.notify(tr("The whiskey burns all the way down.") if player.drunk < 0.6 else tr("The floor is moving. Probably fine."))
	return true


# ------------------------------------------------------------------ rumours
const TIP_PRICE := 5
## What Kitty knows when nobody's hunting (town lore, the factions, the story).
const GOSSIP := [
	"The railroad's buying every claim along the creek. Folks who won't sell have accidents.",
	"Hank cheats at dice. Watch his left hand.",
	"Somebody's been digging at the old silver mine again. At night.",
	"Sheriff Hollis rode with Dutch Malloy once, before the badge. Don't ask him about it.",
	"They say there's gold hidden in Blackstone Canyon. Nobody who went looking came back rich.",
	"Old trappers buried their money on Pine Ridge. Or their partners.",
	"The Dry Gulch fire wasn't lightning. Ask who bought the land after.",
	"Slim Calloway has never lost a duel. Never fought one sober, either.",
	"Doc Whitlow pays extra for a live outlaw. Says he's studying them.",
	"Every third train brings trouble. Count 'em.",
]


## The tip jar on the bar: Kitty, the saloon's informant (GDD co-op role).
func _tip_jar() -> void:
	var jar := StaticBody3D.new()
	jar.name = "TipJar"
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.08
	cyl.height = 0.22
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.85, 0.8, 0.45)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = glass
	mi.mesh = cyl
	jar.add_child(mi)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 0.3, 0.3)
	cs.shape = box
	jar.add_child(cs)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Buy a rumour from Kitty ($%d)") % TIP_PRICE
	it.action = func(i: Interactor) -> void: buy_rumour(i)
	Progression.reputation_changed.connect(func(_r: int, _d: int) -> void:
		if is_instance_valid(it):
			it.prompt = tr("Buy a rumour from Kitty ($%d)") % tip_price())
	jar.add_child(it)
	get_node("Saloon/Interior").add_child(jar)
	jar.position = Vector3(-4.9, 1.42, -1.25)


## Pays Kitty and hears what she knows. With a bounty out, that's where the
## target is; in co-op the whole posse hears it. Returns the rumour ("" = no money).
## Fame: once you're a Bounty Hunter, Kitty gives you a friend's rate.
static func tip_price() -> int:
	return TIP_PRICE - 2 if Fame.tier() >= Fame.BOUNTY_HUNTER else TIP_PRICE


func buy_rumour(interactor: Interactor = null) -> String:
	if Economy.spend(tip_price(), "Rumour", "saloon") != Economy.Result.OK:
		if interactor:
			interactor.notify(tr("Kitty: 'Rumours cost money, sugar.'"))
		return ""
	Sfx.play("coin", 0.1)
	var text := rumour_text()
	Notify.push(tr("Kitty leans in"), text, Notify.GOLD)
	Coop.share_tip(text)
	return text


func rumour_text() -> String:
	var b: BountyData = Bounties.active
	if b and Bounties.status == "hunting":
		var t: Node3D = Bounties.target
		if t == null or not is_instance_valid(t):  # a co-op partner sees the host's outlaw
			t = NpcDirector.find_npc("bounty_%s_0" % b.id)
		var me := Players.local()
		if t and me:
			var to := t.global_position - me.global_position
			Bounties.set_lead(t.global_position, 30.0)
			if Bounties.on_the_move():
				return tr("Word is %s rode out for %s - about %d m %s of here, still on the trail.") % [b.target_name, Bounties.destination(), roundi(Vector2(to.x, to.z).length()), compass(to)]
			return tr("Word is %s is %s - about %d m %s of here.") % [b.target_name, tr(b.hint), roundi(Vector2(to.x, to.z).length()), compass(to)]
		return tr("Word is %s is %s.") % [b.target_name, tr(b.hint)]
	return tr(String(GOSSIP[_rng.randi() % GOSSIP.size()]))


## "north-east" etc. North is -z (the station side of town), east is +x.
static func compass(v: Vector3) -> String:
	var names: PackedStringArray = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var a: float = atan2(v.x, -v.z)  # 0 = north, PI / 2 = east
	var i: int = posmod(roundi(a / (PI / 4.0)), 8)
	return TranslationServer.translate(names[i])


## Walks both to their marks 12 m apart in the street and starts the count.
func start_duel(player: Node3D, opponent: Node3D) -> bool:
	if player == null or duel.phase in [Duel.Phase.STEADY, Duel.Phase.DRAW]:
		return false
	if not Economy.can_afford(DUEL_WAGER):
		Notify.push(tr("Not enough money"), tr("The wager is $%d.") % DUEL_WAGER, Notify.BAD)
		return false
	opponent.set_behavior("scripted")
	opponent.global_position = Vector3(6.0, 0.1, 0.0)
	opponent.rotation.y = -PI / 2  # NPCs face +z; turn to face west
	player.global_position = Vector3(-6.0, 0.1, 0.0)
	player.rotation.y = -PI / 2  # look east at him
	player.pitch = 0.0
	player.reset_physics_interpolation()
	return duel.start(opponent, DUEL_WAGER)


## GDD §11 "a duel turns into a full saloon brawl": draw before the call in
## front of the saloon and the whole place empties into the street after you.
func _duel_over(_won: bool, _reason: String) -> void:
	var p := Players.local()
	if not duel.fouled or p == null or Coop.is_client():
		return
	var saloon := get_node_or_null("Saloon") as Node3D
	if saloon == null or p.global_position.distance_to(saloon.global_position) > 30.0:
		return
	WorldEvents.set_meta("brawl_cause", p)
	WorldEvents.set_meta("brawl_spill", true)
	WorldEvents.start("brawl")
	if WorldEvents.has_meta("brawl_cause"):
		WorldEvents.remove_meta("brawl_cause")
	if WorldEvents.has_meta("brawl_spill"):
		WorldEvents.remove_meta("brawl_spill")


## Red Creek station: a boardwalk platform by the rail line and the train.
var train: Train


func _station() -> void:
	var st := group("Station", self, Vector3(0, 0, -44.5))
	for i in 6:
		place("floor_roof/floor_b", st, Vector3(-7.5 + i * 3.0, 0.0, 0.0))
	for i in 3:
		place("floor_roof/roof_a", st, Vector3(-3.0 + i * 3.0, STOREY + 0.1, 0.0), 0.0, Vector3.ONE, false)
	for px in [-4.5, 4.5]:
		for pz in [-1.3, 1.3]:
			place("balconies/post", st, Vector3(px, 0.72 * 2.25, pz), 0.0, Vector3(1, 2.25, 1))
	place("signs/sign_a", st, Vector3(0, STOREY + 0.2, 1.4), PI / 2, Vector3.ONE * 0.6, false)
	place("clutter/crate", st, Vector3(6.0, 0.17, 0.3), 0.4)
	place("clutter/barrel_b", st, Vector3(-6.5, 0.67, 0.4))
	var bench := place("clutter/chair", st, Vector3(-2.0, 0.78, 0.8), PI)
	bench.scale = Vector3(2.4, 1, 1)
	# the depot (ticket office and freight room) behind the platform, its door to the track
	var depot := _building("Depot", 0.0, 1, 2, 2, 1, "signs/sign_d", "walls/wall_door_b")
	depot.reparent(st, false)
	depot.position = Vector3(13.5, 0, 6.5)
	place("miscellaneous/water_tank", st, Vector3(-13.0, 0, 2.5))  # for the engine
	for c in [[Vector3(7.6, 0.17, -0.7), 0.1], [Vector3(8.5, 0.17, -0.5), -0.2], [Vector3(8.0, 0.77, -0.6), 0.5]]:  # freight waiting
		place("clutter/crate", st, c[0], c[1])
	place("clutter/barrel_a", st, Vector3(-11.0, 0.5, 4.2))
	place("clutter/barrel_b", st, Vector3(-10.2, 0.67, 4.8))
	for lx in [-4.5, 4.5]:  # lamps under the roof
		place("clutter/lantern", st, Vector3(lx, STOREY - 0.45, 1.3), 0.0, Vector3.ONE, false)
	var tickets := Passage.new()  # GDD §4: the train to the halts at either end of the line
	tickets.name = "Tickets"
	tickets.line_name = "Red Creek railroad"
	tickets.vehicle = "train"
	tickets.stops = [["the west halt (for the old silver mine)", Vector3(-104, 0, -41), 3], ["the east halt (for the outlaw camp)", Vector3(104, 0, -41), 3]]
	st.add_child(tickets)
	tickets.position = Vector3(3.2, 0.17, 1.0)  # on the town side of the platform, board toward town (+z)
	train = Train.new()
	train.name = "Train"
	add_child(train)
	train.arrived.connect(func(_station: String) -> void:
		_arrivals += 1
		if _arrivals % 3 == 0:  # every third train draws robbers
			start_robbery())


var camp: HunterCamp


## The hunter's camp on the creek west of town.
func _camp() -> void:
	camp = HunterCamp.new()
	camp.name = "Camp"
	add_child(camp)
	camp.position = Vector3(-62, 0, 20)


## Train robbery (GDD Rail Line): outlaws jump the train at the station.
## Stop them all (dead or tied up) and the railroad pays a reward.
const ROBBERY_REWARD := 120
var robbers: Array[Node3D] = []
var _arrivals := 0
var _robberies := 0


func start_robbery(count := 3) -> int:
	if robbers.any(func(r: Node3D) -> bool: return is_instance_valid(r) and not r.is_dead()):
		return 0
	robbers.clear()
	_robberies += 1
	var player := Players.local()
	for i in count:
		var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
		npc.profile = WesternBarks.profile("criminal")
		npc.npc_name = tr("Train robber")
		npc.npc_id = "train_robber_%d_%d" % [_robberies, i]  # last time's bodies may still lie there
		npc.stay_home = true
		npc.respawn_time = 1.0e9
		npc.lines = PackedStringArray([tr("Nobody move! This is a robbery!")])
		get_node("Station").add_child(npc)
		npc.global_position = Vector3(-6.0 + i * 6.0, 0.2, -43.0)
		npc.combat_override = NpcProfile.Combat.RANGED
		npc.add_to_group("outlaws")
		npc.health.died.connect(_on_robber_down)
		if player:
			npc.threat = player
			npc.set_behavior("attack")
		robbers.append(npc)
	Notify.push(tr("Train robbery!"), tr("Outlaws are hitting the train at the station. The railroad pays $%d to stop them.") % ROBBERY_REWARD, Notify.EVENT)
	return count


func _on_robber_down(_info: Dictionary) -> void:
	if robbers.is_empty():
		return
	for r in robbers:
		if is_instance_valid(r) and not r.is_dead():
			return
	robbers.clear()
	Factions.on_robbery_stopped()
	Economy.earn(ROBBERY_REWARD, tr("Railroad reward"), "bounty")
	Progression.add_reputation(8, tr("Stopped a train robbery"))
	Notify.push(tr("Robbery stopped"), tr("The railroad pays $%d.") % ROBBERY_REWARD, Notify.GOLD)
