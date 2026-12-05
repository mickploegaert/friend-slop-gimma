extends Node
## Pings (GDD §11: "no voice chat dependency", needs a ping/marker system).
## Z marks the spot you're looking at (or click the map): a beacon in the
## world, a marker on the compass and the map, seen by the whole posse.
## One ping per player; it fades after LIFETIME seconds.

signal changed

const LIFETIME := 30.0
const RANGE := 400.0
const COLORS := [Color(0.35, 0.75, 1.0), Color(0.45, 1.0, 0.5), Color(1.0, 0.5, 0.85), Color(1.0, 0.65, 0.3)]

var pings := {}  ## owner id -> {position, label, color, until, beacon}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ping") and GameManager.current_menu == null and not GameManager.is_paused:
		var at := aim_point()
		if at != Vector3.INF:
			ping(at)
			get_viewport().set_input_as_handled()


## Where the camera is looking: the first thing a ray hits (or the ground far off).
func aim_point() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.INF
	var from := cam.global_position
	var to := from - cam.global_basis.z * RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var me := Players.local()
	if me is CollisionObject3D:
		q.exclude = [(me as CollisionObject3D).get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF


## Places your ping and tells the posse.
func ping(at: Vector3) -> void:
	var id := _my_id()
	_place(id, at, _my_name())
	Sfx.play("click")
	if Coop.is_online():
		_remote_ping.rpc(at, _my_name())


@rpc("any_peer", "call_remote", "reliable")
func _remote_ping(at: Vector3, who: String) -> void:
	_place(multiplayer.get_remote_sender_id(), at, who)
	Sfx.play("click")


func _place(id: int, at: Vector3, who: String) -> void:
	clear(id)
	var color: Color = COLORS[absi(id) % COLORS.size()]
	var beacon := _beacon(color, who)
	var world: Node = get_tree().get_first_node_in_group("world_region")
	if world == null:
		world = Players.local().get_parent() if Players.local() else get_tree().current_scene
	if world:
		world.add_child(beacon)
		beacon.global_position = at
	pings[id] = {"position": at, "label": who, "color": color, "until": _now() + LIFETIME, "beacon": beacon}
	changed.emit()


func clear(id: int) -> void:
	if pings.has(id):
		var b: Node = pings[id].beacon
		if is_instance_valid(b):
			b.queue_free()
		pings.erase(id)
		changed.emit()


func _process(_dt: float) -> void:
	for id in pings.keys():
		var p: Dictionary = pings[id]
		if _now() > p.until:
			clear(id)
		elif is_instance_valid(p.beacon):
			var me := Players.local()
			var label := p.beacon.get_node("Label") as Label3D
			if me and label:
				label.text = "%s\n%d m" % [p.label, roundi(me.global_position.distance_to(p.position))]


## A tall, glowing pillar of light with a name and distance over it.
func _beacon(color: Color, who: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Ping"
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.25
	cyl.height = 30.0
	mesh.mesh = cyl
	mesh.position.y = 15.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, 0.45)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	var label := Label3D.new()
	label.name = "Label"
	label.text = who
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0012
	label.font_size = 28
	label.outline_size = 8
	label.modulate = color
	label.position.y = 3.0
	root.add_child(label)
	return root


func _my_id() -> int:
	return multiplayer.get_unique_id() if Coop.is_online() else 1


func _my_name() -> String:
	if Coop.is_online():
		return tr("Player %d") % (Players.all().find(Players.local()) + 1)
	return tr("Marked")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
