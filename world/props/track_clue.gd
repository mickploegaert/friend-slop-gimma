class_name TrackClue
extends Area3D
## A tracking clue out in the Territory (GDD §4: "track via tracks, campfires,
## witnesses"): a cold campfire where the target slept, or a line of boot and
## hoof prints. E examines it: the hunter learns which way the target went and
## gets a lead on the compass (Bounties.set_lead). An Area3D, so you can walk
## right over it; the interaction ray still finds it.

const DIRT := Color(0.33, 0.24, 0.16)
const ASH := Color(0.2, 0.19, 0.18)

@export_enum("campfire", "tracks") var kind := "campfire"
var points_to := Vector3.ZERO  ## where the trail leads (the hideout)
var examined := false


func _ready() -> void:
	add_to_group("bounty_clues")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 0.7, 1.8) if kind == "campfire" else Vector3(1.4, 0.5, 9.0)
	shape.shape = box
	shape.position = Vector3(0, 0.35, 0) if kind == "campfire" else Vector3(0, 0.25, 4.0)
	add_child(shape)
	if kind == "campfire":
		_build_fire()
	else:
		_build_prints()
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Examine the campfire") if kind == "campfire" else tr("Read the tracks")
	it.action = func(_i: Interactor) -> void: examine()
	add_child(it)
	_snap_to_ground.call_deferred()


## Reads the clue: a notification with the direction, and a lead on the compass.
func examine() -> String:
	var b: BountyData = Bounties.active
	if b == null or Bounties.status != "hunting":
		return ""
	var dir := RedCreekTown.compass(points_to - global_position)
	var text := ""
	if kind == "campfire":
		text = tr("Cold ashes, a bedroll, an empty can of beans. %s camped here last night. Tracks lead %s.") % [b.target_name, dir]
		Bounties.set_lead(points_to, 22.0)
	else:
		text = tr("Boot prints and a shod horse heading %s. Not a day old.") % dir
		Bounties.set_lead(points_to, 12.0)
	examined = true
	Notify.push(tr("Tracks") if kind == "tracks" else tr("Campfire"), text, Notify.GOLD)
	return text


func _build_fire() -> void:
	for a in 7:  # a ring of stones, logs burned to black stubs, a scatter of ash
		var stone := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.2
		sm.material = NpcModel.mat(Color(0.45, 0.42, 0.4))
		stone.mesh = sm
		stone.position = Vector3(cos(a * TAU / 7) * 0.5, 0.05, sin(a * TAU / 7) * 0.5)
		add_child(stone)
	var ash := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.45
	cyl.height = 0.03
	cyl.material = NpcModel.mat(ASH)
	ash.mesh = cyl
	ash.position.y = 0.015
	add_child(ash)
	var logs := NpcModel.Parts.new()
	logs.box(NpcModel.mat(Color(0.08, 0.07, 0.06)), Vector3(0, 0.06, 0), Vector3(0.55, 0.08, 0.08), Basis(Vector3.UP, 0.6))
	logs.box(NpcModel.mat(Color(0.1, 0.08, 0.06)), Vector3(0, 0.08, 0), Vector3(0.5, 0.08, 0.08), Basis(Vector3.UP, -0.7))
	logs.box(NpcModel.mat(Color(0.42, 0.3, 0.2)), Vector3(1.1, 0.06, 0.3), Vector3(0.55, 0.1, 1.5), Basis(Vector3.UP, 0.3))  # bedroll
	logs.box(NpcModel.mat(Color(0.6, 0.6, 0.62)), Vector3(-0.8, 0.05, 0.5), Vector3(0.08, 0.1, 0.08))  # the empty can
	var mi := MeshInstance3D.new()
	mi.mesh = logs.commit()
	add_child(mi)


func _build_prints() -> void:
	var parts := NpcModel.Parts.new()
	var dark := NpcModel.mat(DIRT)
	for i in 7:  # boot prints, left-right, and hoof prints beside them
		var z := 0.6 + i * 1.2
		parts.box(dark, Vector3(-0.15 if i % 2 == 0 else 0.15, 0.012, z), Vector3(0.11, 0.012, 0.27))
		parts.box(dark, Vector3(0.65, 0.012, z + 0.3), Vector3(0.14, 0.012, 0.14))
		parts.box(dark, Vector3(0.45, 0.012, z - 0.2), Vector3(0.14, 0.012, 0.14))
	var mi := MeshInstance3D.new()
	mi.mesh = parts.commit()
	add_child(mi)
	look_at_flat.call_deferred()


## The prints run along +z from here: turn them towards the hideout.
func look_at_flat() -> void:
	var to := points_to - global_position
	to.y = 0.0
	if to.length() > 0.1:
		rotation.y = atan2(to.x, to.z)


func _snap_to_ground() -> void:
	if not is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 25, 0), global_position + Vector3(0, -25, 0))
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		global_position.y = (hit.position as Vector3).y
