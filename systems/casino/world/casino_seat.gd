class_name CasinoSeat
extends Node3D
## Base for casino games that are played on the table itself. Sitting down
## glides the camera to `view_*` (table-local), hides the HUD and shows the small
## CasinoOverlay bar (bet, balance, actions). Nothing leaves the 3D world.
## Subclasses: build their visuals in _setup(), list actions in _actions() and
## handle them in _do(); keys and overlay buttons both end up in _do().

const Result := preload("res://systems/economy/economy.gd").Result
const WIN := Color(0.45, 1, 0.55)
const LOSE := Color(1, 0.45, 0.4)
const GOLD := Color(1, 0.82, 0.3)

@export var game_name := ""
@export var view_position := Vector3(0, 1.6, 1.2)
@export var view_target := Vector3(0, 0.9, 0)
@export var view_fov := 55.0
## The dealer/croupier NPC. Empty = the nearest casino staff NPC behind the table.
@export var staff: NodePath

var active := false
var busy := false  ## an animation is running: input locked, balance not yet updated
var speed := 1.0  ## animation speed (tests raise it)
var camera: Camera3D
var overlay: Node
var _player: Node3D
var _player_cam: Camera3D
var _gen := 0  ## bumps when leaving, so running animations stop updating the UI


func _ready() -> void:
	_setup()


func sit() -> bool:
	overlay = get_tree().get_first_node_in_group("casino_overlay")
	_player_cam = get_viewport().get_camera_3d()
	if active or overlay == null or _player_cam == null or not overlay.attach(self):
		return false
	active = true
	_player = Players.local()
	if _player:
		_player.visible = false  # its body/gun would float in front of the table camera
	camera = Camera3D.new()
	camera.fov = _player_cam.fov
	add_child(camera)
	camera.global_transform = _player_cam.global_transform
	camera.current = true
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(camera, "global_transform", view_transform(), 0.7 / speed)
	t.parallel().tween_property(camera, "fov", fitted_fov(), 0.7 / speed)
	Sfx.play("open")
	_on_sit()
	refresh_ui()
	return true


## Called by the overlay (Esc / "Stand up").
func stand_up() -> bool:
	if not active:
		return true
	if busy:
		message(tr("Hold on, the game is still running."), LOSE)
		return false
	_on_leave()
	active = false
	_gen += 1
	overlay.detach(self)
	var cam := camera
	camera = null
	var back := _player_cam.global_transform if is_instance_valid(_player_cam) else cam.global_transform
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "global_transform", back, 0.45 / speed)
	t.tween_callback(func() -> void:
		if is_instance_valid(_player_cam):
			_player_cam.current = true
		if is_instance_valid(_player):
			_player.visible = true
		cam.queue_free())
	Sfx.play("close")
	return true


## view_fov is tuned for 16:9; narrower screens (4:3, 16:10) keep the same
## horizontal view so the whole table stays in frame.
func fitted_fov() -> float:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	if aspect >= 16.0 / 9.0:
		return view_fov
	var half_h := atan(tan(deg_to_rad(view_fov) / 2.0) * 16.0 / 9.0)
	return rad_to_deg(2.0 * atan(tan(half_h) / aspect))


func view_transform() -> Transform3D:
	var from := to_global(view_position)
	return Transform3D(Basis.looking_at(to_global(view_target) - from), from)


## Glide the camera to another table-local view (e.g. the roulette wheel during a spin).
func look(pos: Vector3, target: Vector3, seconds := 0.6) -> void:
	if camera == null:
		return
	var from := to_global(pos)
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(camera, "global_transform", Transform3D(Basis.looking_at(to_global(target) - from), from), seconds / speed)


func wait(seconds: float) -> void:
	await create_tween().tween_interval(seconds / speed).finished


func message(text: String, color := Color.WHITE) -> void:
	if active and overlay:
		overlay.message(text, color)


func refresh_ui() -> void:
	if active and overlay:
		overlay.show_seat(self)


func _unhandled_input(event: InputEvent) -> void:
	if not active or busy:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		for a: Dictionary in _actions():
			if a.key == key.physical_keycode and a.get("enabled", true):
				do_action(a.id)
				get_viewport().set_input_as_handled()
				return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_wheel(1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouse:
		_mouse(event)


func do_action(id: String) -> void:
	if busy or not active:
		return
	_do(id)
	refresh_ui()


## Mouse ray in table-local space: returns the point where it hits the plane y = height.
func mouse_on_plane(screen_pos: Vector2, height: float) -> Variant:
	if camera == null:
		return null
	var o := to_local(camera.project_ray_origin(screen_pos))
	var d := to_local(camera.global_position + camera.project_ray_normal(screen_pos)) - to_local(camera.global_position)
	if absf(d.y) < 0.0001:
		return null
	var k := (height - o.y) / d.y
	return o + d * k if k > 0.0 else null


# ---------------------------------------------------------------- for subclasses

func _setup() -> void:
	pass


func _on_sit() -> void:
	pass


func _on_leave() -> void:
	pass


## [{id, key (physical keycode), label (key name), text, enabled}]
func _actions() -> Array:
	return []


func _do(_id: String) -> void:
	pass


func _wheel(_dir: int) -> void:
	pass


func _mouse(_event: InputEventMouse) -> void:
	pass


## Lines for the overlay: [title, info line, bet text].
func status() -> Array:
	return [game_name, "", ""]


static func action(id: String, key: Key, label: String, text: String, enabled := true) -> Dictionary:
	return {"id": id, "key": key, "label": label, "text": text, "enabled": enabled}


# ---------------------------------------------------------------- small mesh helpers

static func mat(color: Color, rough := 0.6, metal := 0.0, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func mesh_node(parent: Node, m: Mesh, material: Material, pos := Vector3.ZERO, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi


static func cylinder(top: float, bottom: float, height: float, sides := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


static func flat_text(parent: Node, text: String, pos: Vector3, size: int, color: Color, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0008
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2)
	l.double_sided = false
	parent.add_child(l)
	return l


## A stack of casino chips worth `amount` (see CasinoProps).
static func chip_stack(parent: Node, amount: int, pos: Vector3) -> Node3D:
	return CasinoProps.chip_stack(parent, amount, pos)


## The staff NPC of this table: `staff` if set, otherwise the nearest casino
## staff member within 2.8 m. (`_word` is unused; kept so existing calls work.)
func _find_staff(_word := "") -> Node:
	if not staff.is_empty():
		return get_node_or_null(staff)
	var best: Node = null
	var best_d := 2.8
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.profile == null or n.profile.role != NpcProfile.Role.CASINO_STAFF:
			continue
		var d := (n as Node3D).global_position.distance_to(global_position)
		if d < best_d:
			best = n
			best_d = d
	return best
