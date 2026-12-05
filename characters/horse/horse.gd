class_name Horse
extends CharacterBody3D
## A rideable horse (GDD: horses to cross the territory). E mounts, E again
## dismounts. While ridden it steers towards where the camera looks: W walks,
## Shift gallops, S reins in, Space jumps. Its owner can whistle (H) and it
## trots over. Built from low-poly parts at runtime like the NPCs, so coats vary.
## The rider keeps mouse look and can shoot from the saddle.

signal mounted(rider: Node3D)
signal dismounted(rider: Node3D)

const COATS := [Color(0.42, 0.26, 0.15), Color(0.2, 0.13, 0.09), Color(0.62, 0.45, 0.28), Color(0.85, 0.82, 0.76), Color(0.1, 0.09, 0.09)]

@export var horse_name := "Horse"
@export var coat := -1  ## index into COATS, -1 = random
@export var walk_speed := 3.5
@export var trot_speed := 7.5
@export var gallop_speed := 13.0
@export var turn_speed := 2.6  ## radians per second at full lock
@export var jump_velocity := 6.0
## Whose horse this is (a townsperson's name). Riding it off without paying is
## horse theft: anyone who sees it shouts, the law comes after you, and your
## honour and standing with the law drop. "" = nobody's (or already yours).
@export var owned_by := ""
@export var hire_price := 0  ## > 0: the stables hire it out for this much
@export var min_fame := 0  ## the stables only hire this one to someone this famous
@export var wind := 1.0  ## stamina: how much longer than usual it can gallop

var rider: Node3D
var owner_player: Node3D:  ## who it comes to when whistled for (and who may ride it freely)
	set(v):
		owner_player = v
		_update_prompt()
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _gait := 0.0
var _phase := 0.0
var _called_to: Variant = null
var _legs: Array[Node3D] = []
var _body: Node3D
var _head: Node3D
var _stuck := 0.0
var _detour := 0.0  ## seconds left turning away from an obstacle (when called)
var _called_time := 0.0
var _path: PackedVector3Array = []
var _repath := 0.0
var puppet := false  ## co-op: someone on another machine rides this horse; Coop moves it
## Stamina (GDD: speed, stamina, control): a gallop drains it in about 12 s;
## a blown horse won't gallop again until it has its breath back (35%).
const GALLOP_SECONDS := 12.0
const BREATH_BACK := 0.35
var stamina := 1.0
var blown := false
var _rear := 0.0  ## seconds left rearing (spooked under a rider)
var _shy := 0.0  ## seconds left shying away (spooked, riderless)
var _bolting := false  ## the shy is a flat-out gallop (its rider was thrown or shot off)
var _clop := 0.0  ## hoofbeat timing (sin of the leg phase)
var _snort := randf_range(6.0, 16.0)
const HEAR := 30.0  ## hoofbeats and snorts only play this close to the camera
var _shy_dir := Vector3.ZERO
var puppet_speed := 0.0


func _ready() -> void:
	add_to_group("horses")
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.1, 2.1)
	shape.shape = box
	shape.position = Vector3(0, 0.75, 0)  # hooves on the ground, body clears small kerbs
	add_child(shape)
	_build_model()
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.action = func(i: Interactor) -> void: take(i.get_player())
	add_child(it)
	_update_prompt()


## True if `player` riding off on this horse would be stealing it.
func would_steal(player: Node3D) -> bool:
	return owned_by != "" and owner_player != player


## E on the horse: ride your own, hire a stable horse, or steal someone's.
func take(player: Node3D) -> bool:
	if player == null or rider:
		return false
	if would_steal(player) and hire_price > 0:
		if Progression.reputation < min_fame:
			Notify.push(horse_name, tr("Eli: \"Thunder's not for greenhorns. Come back when folks call you a %s.\"") % Fame.title(min_fame), Notify.BAD)
			return false
		if not Economy.can_afford(hire_price):
			Notify.push(tr("Not enough money"), tr("%s hires out for $%d.") % [horse_name, hire_price], Notify.BAD)
			return false
		Economy.spend(hire_price, "Hired %s" % horse_name, "horse")
		owner_player = player
		Notify.push(tr("Hired %s") % horse_name, tr("Yours for the day. H whistles for her."), Notify.GOOD)
	elif would_steal(player):
		_stolen_by(player)
	return mount(player)


func _update_prompt() -> void:
	var it := get_node_or_null("Interactable") as CallbackInteractable
	if it == null:
		return
	var me := Players.local()
	if owned_by != "" and owner_player != me and me != null:
		it.prompt = tr("Hire %s ($%d)") % [horse_name, hire_price] if hire_price > 0 else tr("Steal %s (%s's horse)") % [horse_name, owned_by]
		if hire_price > 0 and min_fame > Progression.reputation:
			it.prompt = tr("%s - Eli only hires him to a %s") % [horse_name, Fame.title(min_fame)]
	else:
		it.prompt = tr("Ride %s") % horse_name


## Horse theft: a hanging offence out here. Whoever sees it raises the alarm;
## the law draws on you. Your honour drops whether anyone saw or not.
func _stolen_by(player: Node3D) -> void:
	owner_player = player
	Bounties.honor -= 1
	var seen_by: Array = []
	for n in get_tree().get_nodes_in_group("npcs"):
		if not n.is_dead() and n.global_position.distance_to(global_position) < 25.0 and n.can_see(player) and not n.has_meta("bounty"):
			seen_by.append(n)
	if seen_by.is_empty():
		Notify.push(tr("You took %s") % horse_name, tr("Nobody saw. %s won't be pleased come morning.") % owned_by, Notify.INFO)
		return
	Factions.change(Factions.LAW, -2)
	seen_by[0].say(tr("Horse thief! Somebody stop him!"), Color(1, 0.45, 0.35), true)
	Notify.push(tr("Horse thief!"), tr("You were seen taking %s's horse. The law will want a word.") % owned_by, Notify.BAD)
	if not Coop.is_client():
		NpcDirector.report("theft", global_position, player, 25.0)


func mount(player: Node3D) -> bool:
	if rider or player == null or not "mount" in player:
		return false
	rider = player
	owner_player = player
	_update_prompt()
	_called_to = null
	player.mount = self
	player.velocity = Vector3.ZERO
	add_collision_exception_with(player)
	player.add_collision_exception_with(self)
	(get_node("Interactable") as Interactable).enabled = false
	Sfx.play("land", 0.1)
	mounted.emit(player)
	return true


func dismount() -> void:
	if rider == null:
		return
	var r := rider
	rider = null
	r.mount = null
	remove_collision_exception_with(r)
	r.remove_collision_exception_with(self)
	r.global_position = global_position + global_basis.x * -1.1 + Vector3(0, 0.1, 0)
	r.reset_physics_interpolation()
	(get_node("Interactable") as Interactable).enabled = true
	_update_prompt()
	dismounted.emit(r)


## Where the rider sits.
func saddle_position() -> Vector3:
	return global_position + global_basis.y * 0.8


## GDD §15 "horse sounds": a clop for every footfall (with the legs' swing),
## a snort now and then standing about. Only near the camera.
func _sounds(delta: float, sp: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > HEAR:
		return
	var swing := sin(_phase * 2.0)
	if sp > 0.6 and _clop < 0.0 and swing >= 0.0:  # a stride lands
		var loud := linear_to_db(clampf(sp / gallop_speed, 0.3, 1.0)) - 4.0
		if rider and rider == Players.local():  # under you: no need to spend a positional voice
			Sfx.play("hoof", 0.08, loud - 3.0)
		else:
			Sfx.play_at("hoof", global_position, randf_range(0.9, 1.1), loud)
	_clop = swing
	_snort -= delta
	if _snort <= 0.0:
		_snort = randf_range(9.0, 22.0)
		if sp < 0.5:
			Sfx.play_at("horse_snort", global_position + Vector3(0, 1.4, 0), randf_range(0.85, 1.1), -6.0)


func whinny() -> void:
	Sfx.play_at("horse_whinny", global_position + Vector3(0, 1.6, 0), randf_range(0.9, 1.08), -2.0)


## The owner whistled: walk over (unless ridden).
func call_to(player: Node3D) -> void:
	if rider == null:
		whinny()
		owner_player = player
		_called_to = player
		_called_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if rider and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		dismount()


## Stands still now (an NPC rider got off, or it's been led home).
func halt() -> void:
	_gait = 0.0
	_shy = 0.0
	_bolting = false
	_called_to = null
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if puppet:
		_gait = puppet_speed
		_animate(delta)
		return
	if not is_on_floor():
		velocity.y -= _gravity * 1.6 * delta
	var target_speed := 0.0
	var steer := 0.0
	if rider:
		var input: PlayerInput = rider.input
		var move: Vector2 = rider.get_move_input()
		if move.y < -0.1:
			target_speed = gallop_speed if input.held("sprint") and not blown else trot_speed
		elif move.y > 0.1:
			target_speed = -walk_speed * 0.6
		if absf(move.x) > 0.1 and move.y >= -0.1 and move.y <= 0.1:
			target_speed = walk_speed  # turning on the spot walks
		# Steer towards the camera's heading (plus the strafe keys).
		var want: float = rider.rotation.y - move.x * 0.9
		steer = clampf(wrapf(want + PI - rotation.y, -PI, PI), -1.0, 1.0) if target_speed > 0.0 else -move.x
		if input.pressed("jump") and is_on_floor():
			velocity.y = jump_velocity
	elif _shy > 0.0:  # spooked: trot off away from the bang (gallop, if it lost its rider)
		_shy -= delta
		target_speed = gallop_speed if _bolting else trot_speed
		if _shy <= 0.0:
			_bolting = false
		steer = clampf(wrapf(atan2(_shy_dir.x, _shy_dir.z) - rotation.y, -PI, PI), -1.0, 1.0)
	elif _called_to is Node3D and is_instance_valid(_called_to):
		var goal: Vector3 = (_called_to as Node3D).global_position
		_repath -= delta
		if _repath <= 0.0:  # follow the town navmesh round porches and posts
			_repath = 1.0
			_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, goal, true)
		while _path.size() > 1 and Vector2(_path[0].x - global_position.x, _path[0].z - global_position.z).length() < 1.5:
			_path.remove_at(0)
		var to: Vector3 = goal - global_position
		to.y = 0.0
		var steer_to := to
		if _path.size() > 1:
			steer_to = _path[0] - global_position
			steer_to.y = 0.0
		_called_time += delta
		if _called_time > 5.0 and to.length() > 12.0:
			# Hemmed in somewhere: come trotting in from just behind the player instead.
			var p := (_called_to as Node3D)
			global_position = p.global_position + p.global_basis.z * 10.0 + Vector3(0, 0.3, 0)
			rotation.y = p.rotation.y + PI
			reset_physics_interpolation()
			_called_time = 0.0
		elif to.length() > 3.0:
			target_speed = trot_speed if to.length() > 12.0 else walk_speed
			var want_yaw := atan2(steer_to.x, steer_to.z)  # the horse's nose points +z
			steer = clampf(wrapf(want_yaw - rotation.y, -PI, PI), -1.0, 1.0)
			if _detour > 0.0:  # walked into a post or a wall: back off and go round
				_detour -= delta
				target_speed = -walk_speed
				steer = 1.0
		else:
			_called_to = null
	if _rear > 0.0:  # up on its hind legs: nobody's going anywhere
		_rear -= delta
		target_speed = 0.0
		steer = 0.0
	_breathe(delta)
	rotation.y += steer * turn_speed * delta * clampf(0.4 + absf(_gait) / trot_speed, 0.4, 1.2)
	_gait = move_toward(_gait, target_speed, (9.0 if target_speed != 0.0 else 12.0) * delta)
	var fwd := global_basis.z * _gait
	velocity.x = fwd.x
	velocity.z = fwd.z
	move_and_slide()
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	_stuck = _stuck + delta if absf(_gait) > 2.0 and real < absf(_gait) * 0.3 else 0.0
	if _stuck > 0.4 and rider == null:
		_detour = 1.0
		_stuck = 0.0
	_animate(delta)


func _process(_delta: float) -> void:
	if rider and not puppet:  # keep the rider in the saddle every rendered frame
		rider.global_position = get_global_transform_interpolated().origin + Vector3(0, 0.8, 0)


func speed() -> float:
	return absf(_gait)


func _breathe(delta: float) -> void:
	if _gait > trot_speed + 0.5:
		stamina = maxf(0.0, stamina - delta / (GALLOP_SECONDS * wind))
		if stamina <= 0.0 and not blown:
			blown = true
			if rider and rider.has_method("notify"):
				rider.notify(tr("%s is blown. Ease off a moment.") % horse_name)
			elif rider:
				Notify.push(horse_name, tr("%s is blown. Ease off a moment.") % horse_name, Notify.INFO)
	else:
		stamina = minf(1.0, stamina + delta / (6.0 if _gait < walk_speed + 0.5 else 10.0))
		if blown and stamina >= BREATH_BACK:
			blown = false


## A gunshot or a blast nearby (NpcDirector.report). Riderless: shies away for
## a couple of seconds. Ridden: a close explosion makes it rear.
const THROW_RANGE := 5.0  ## a blast this close throws the rider
const THROWN_HURT := 12


## GDD §23: "one of you falls off and his horse runs off". The rider comes off
## (a blast: hurt a little) and the horse bolts flat out away from `from` for a
## few seconds. Whistle it back afterwards.
func throw_rider(from: Vector3, hurt := true) -> void:
	var r := rider
	if r == null:
		return
	_rear = 0.9
	whinny()
	dismount()
	if hurt and r.get("health") and not r.get("dead"):
		Combat.hit(r, THROWN_HURT, {"source": self})
	if r.has_method("shake"):
		r.shake(0.5)
	if Players.is_player(r) and r == Players.local():
		Notify.push(tr("Thrown!"), tr("%s threw you and bolted. Whistle (%s) once it's calmed down.") % [horse_name, PauseMenu.key_name("whistle", true)], Notify.BAD)
	bolt(from)


## Gallops off away from `from` for a few seconds, riderless.
func bolt(from: Vector3) -> void:
	if rider or puppet:
		return
	var away := global_position - from
	away.y = 0.0
	_called_to = null
	_shy = randf_range(3.5, 5.0)
	_shy_dir = away.normalized() if away.length() > 0.1 else global_basis.z
	_bolting = true


func spook(from: Vector3, explosion: bool) -> void:
	if puppet:
		return
	var away := global_position - from
	away.y = 0.0
	if rider:
		if explosion and away.length() < THROW_RANGE:  # right under its nose: up it goes and you come off
			throw_rider(from)
		elif explosion and away.length() < 12.0 and _rear <= 0.0:
			_rear = 0.9
			whinny()
			if rider.has_method("shake"):
				rider.shake(0.3)
		return
	_shy = randf_range(1.5, 2.5)
	_shy_dir = away.normalized() if away.length() > 0.1 else -global_basis.z


# ------------------------------------------------------------------ model
func _build_model() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(horse_name)
	var c: Color = COATS[coat if coat >= 0 else rng.randi() % COATS.size()]
	var coat_m := NpcModel.mat(c, 0.8)
	var dark := NpcModel.mat(c.darkened(0.45), 0.9)
	var leather := NpcModel.mat(Color(0.3, 0.17, 0.09), 0.6)
	var p := NpcModel.Parts.new()
	# barrel of the body along z (nose +z)
	p.loft(coat_m, [[-0.75, 0.2, 0.22], [-0.55, 0.28, 0.3], [0.0, 0.3, 0.32], [0.5, 0.28, 0.3], [0.75, 0.2, 0.22]], 8, true, true)
	var torso := MeshInstance3D.new()
	torso.mesh = p.commit()
	torso.rotation.x = PI / 2  # loft runs along y; lay it along z
	torso.position = Vector3(0, 1.28, 0)
	_body.add_child(torso)
	var s := NpcModel.Parts.new()  # saddle and blanket
	s.box(NpcModel.mat(Color(0.55, 0.15, 0.12), 0.9), Vector3(0, 1.6, 0.0), Vector3(0.66, 0.04, 0.7))
	s.box(leather, Vector3(0, 1.66, 0.0), Vector3(0.42, 0.1, 0.5))
	s.box(leather, Vector3(0, 1.75, 0.22), Vector3(0.12, 0.14, 0.08))
	var saddle := MeshInstance3D.new()
	saddle.mesh = s.commit()
	_body.add_child(saddle)
	# neck + head on a pivot so it bobs
	_head = Node3D.new()
	_head.position = Vector3(0, 1.45, 0.65)
	_body.add_child(_head)
	var h := NpcModel.Parts.new()
	h.box(coat_m, Vector3(0, 0.3, 0.18), Vector3(0.24, 0.62, 0.3), Basis(Vector3.RIGHT, 0.55))
	h.box(coat_m, Vector3(0, 0.58, 0.48), Vector3(0.22, 0.24, 0.55), Basis(Vector3.RIGHT, 0.25))
	h.box(dark, Vector3(0, 0.5, 0.74), Vector3(0.18, 0.16, 0.12))
	h.box(dark, Vector3(0, 0.5, 0.02), Vector3(0.06, 0.62, 0.32), Basis(Vector3.RIGHT, 0.55))  # mane
	for side in [-1.0, 1.0]:
		h.box(coat_m, Vector3(side * 0.07, 0.76, 0.33), Vector3(0.05, 0.13, 0.05))  # ears
		h.box(NpcModel.mat(Color(0.05, 0.04, 0.04)), Vector3(side * 0.115, 0.64, 0.52), Vector3(0.02, 0.04, 0.04))  # eyes
	var head_mesh := MeshInstance3D.new()
	head_mesh.mesh = h.commit()
	_head.add_child(head_mesh)
	var t := NpcModel.Parts.new()  # tail
	t.box(dark, Vector3(0, -0.3, -0.08), Vector3(0.1, 0.7, 0.12), Basis(Vector3.RIGHT, -0.35))
	var tail := MeshInstance3D.new()
	tail.mesh = t.commit()
	tail.position = Vector3(0, 1.4, -0.78)
	_body.add_child(tail)
	for corner in [Vector3(-0.17, 1.12, 0.52), Vector3(0.17, 1.12, 0.52), Vector3(-0.17, 1.12, -0.55), Vector3(0.17, 1.12, -0.55)]:
		var leg := Node3D.new()
		leg.position = corner
		_body.add_child(leg)
		var l := NpcModel.Parts.new()
		l.loft(coat_m, [[0.0, 0.08, 0.1], [-0.5, 0.055, 0.06], [-0.95, 0.045, 0.05]], 6, true, false)
		l.box(dark, Vector3(0, -1.06, 0.01), Vector3(0.11, 0.1, 0.13))  # hoof
		var lm := MeshInstance3D.new()
		lm.mesh = l.commit()
		leg.add_child(lm)
		_legs.append(leg)


func _animate(delta: float) -> void:
	var sp := absf(_gait)
	_phase += delta * (2.0 + sp * 0.9)
	_sounds(delta, sp)
	var amp := clampf(sp / trot_speed, 0.0, 1.3) * 0.55
	for i in _legs.size():
		var offset: float = [0.0, PI, PI * 0.5, PI * 1.5][i] if sp < trot_speed + 1.0 else [0.0, 0.3, PI, PI + 0.3][i]  # trot vs gallop
		_legs[i].rotation.x = sin(_phase * 2.0 + offset) * amp
	_body.position.y = absf(sin(_phase * 2.0)) * 0.06 * clampf(sp / trot_speed, 0.0, 1.5)
	_head.rotation.x = sin(_phase * 2.0) * 0.08 * clampf(sp / walk_speed, 0.0, 1.0) + (0.25 if sp < 0.2 else 0.0)
	var pitch := -0.55 if _rear > 0.0 else (-0.25 if not is_on_floor() else 0.0)
	_body.rotation.x = lerpf(_body.rotation.x, pitch, 1.0 - exp(-8.0 * delta))
