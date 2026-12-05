class_name Barricade
extends StaticBody3D
## Planks nailed across a way in (GDD §9: dynamite opens barricades). Bullets
## and fists don't move it; a stick of dynamite that goes off close enough
## blows it apart and the way is open. Blown stays blown (a Progression stat,
## so it survives a save), and in co-op every machine blows its own copy
## (Dynamite → Coop.share_blast → blast_all).

signal blown

@export var id := ""  ## save key: Progression stat "blown_<id>"
@export var size := Vector3(3.4, 3.2, 0.3)  ## width, height, depth of the opening it covers

var is_blown := false
var _look: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	add_to_group("barricades")
	_build()
	if id != "" and Progression.stat("blown_" + id) > 0:
		_open()  # blown in an earlier session
	Progression.changed.connect(func() -> void:
		if not is_blown and id != "" and Progression.stat("blown_" + id) > 0:
			_open())


## Blows every barricade a blast at `center` reaches. Returns how many went.
static func blast_all(tree: SceneTree, center: Vector3, radius: float) -> int:
	var n := 0
	for b in tree.get_nodes_in_group("barricades"):
		var bar := b as Barricade
		if bar and not bar.is_blown and bar.reach(center) <= radius:
			bar.blow(center)
			n += 1
	return n


## Distance from `p` to the nearest point of the planks.
func reach(p: Vector3) -> float:
	var local := to_local(p)
	var half := size / 2.0
	var nearest := Vector3(clampf(local.x, -half.x, half.x), clampf(local.y, 0.0, size.y), clampf(local.z, -half.z, half.z))
	return (local - nearest).length()


func blow(center: Vector3) -> void:
	if is_blown:
		return
	_open()
	if id != "":
		Progression.add_stat("blown_" + id, 1)
	_debris(center)
	Notify.push(tr("The way is open"), tr("Splinters everywhere. Whatever they nailed shut is yours now."), Notify.GOLD)
	blown.emit()


func _open() -> void:
	is_blown = true
	_look.visible = false
	_shape.set_deferred("disabled", true)
	var talk := get_node_or_null("Interactable") as Interactable
	if talk:
		talk.enabled = false


func _build() -> void:
	_look = Node3D.new()
	_look.name = "Planks"
	add_child(_look)
	var parts := NpcModel.Parts.new()
	var wood := NpcModel.mat(Color(0.42, 0.28, 0.16), 0.9)
	var dark := NpcModel.mat(Color(0.27, 0.17, 0.1), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) if id != "" else 7
	for x in [-size.x / 2.0 + 0.08, size.x / 2.0 - 0.08]:  # the posts either side
		parts.box(dark, Vector3(x, size.y / 2.0, 0), Vector3(0.16, size.y, 0.18))
	var rows := maxi(3, int(size.y / 0.55))
	for i in rows:  # planks across, each a little crooked
		var y := 0.35 + i * (size.y - 0.6) / float(rows - 1)
		parts.box(wood, Vector3(rng.randf_range(-0.1, 0.1), y, size.z / 2.0 - 0.04),
			Vector3(size.x + rng.randf_range(0.0, 0.25), 0.24, 0.05), Basis(Vector3.BACK, rng.randf_range(-0.07, 0.07)))
	var diag := atan2(size.y - 0.5, size.x)
	for s in [-1.0, 1.0]:  # and an X nailed over them
		parts.box(dark, Vector3(0, size.y / 2.0, size.z / 2.0 + 0.02), Vector3(Vector2(size.x, size.y - 0.5).length(), 0.2, 0.05),
			Basis(Vector3.BACK, s * diag))
	var mi := MeshInstance3D.new()
	mi.mesh = parts.commit()
	_look.add_child(mi)
	var sign := Label3D.new()  # painted on a board, so nobody mistakes it for a door
	sign.text = tr("KEEP OUT")
	sign.font_size = 72
	sign.pixel_size = 0.004
	sign.modulate = Color(0.75, 0.12, 0.08)
	sign.outline_size = 0
	sign.position = Vector3(0, size.y * 0.62, size.z / 2.0 + 0.06)
	_look.add_child(sign)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position = Vector3(0, size.y / 2.0, 0)
	add_child(_shape)
	var talk := CallbackInteractable.new()
	talk.name = "Interactable"
	talk.prompt = tr("Boarded up (dynamite)")
	talk.action = func(i: Interactor) -> void:
		i.notify(tr("Nailed shut, and properly. A stick of dynamite would open it; the gunsmith sells them."))
	add_child(talk)


## Planks flying away from the blast, gone after a few seconds.
func _debris(center: Vector3) -> void:
	var world := get_parent()
	var wood := NpcModel.mat(Color(0.42, 0.28, 0.16), 0.9)
	for i in 10:
		var piece := RigidBody3D.new()
		piece.collision_layer = 0
		piece.collision_mask = 1
		piece.mass = 2.0
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.6, 1.5), 0.2, 0.05)
		bm.material = wood
		mesh.mesh = bm
		piece.add_child(mesh)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = bm.size
		cs.shape = shape
		piece.add_child(cs)
		world.add_child(piece)
		piece.global_transform = global_transform * Transform3D(Basis(Vector3.BACK, randf_range(-0.6, 0.6)),
			Vector3(randf_range(-size.x, size.x) * 0.4, randf_range(0.4, size.y - 0.3), 0))
		var away := (piece.global_position - center)
		away.y = maxf(away.y, 0.5)
		piece.linear_velocity = away.normalized() * randf_range(5.0, 10.0) + Vector3(0, 3.0, 0)
		piece.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var fade := piece.create_tween()
		fade.tween_interval(5.0)
		fade.tween_property(mesh, "scale", Vector3.ONE * 0.01, 0.6)  # the mesh, not the body: physics won't scale
		fade.tween_callback(piece.queue_free)
