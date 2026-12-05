extends CharacterBody3D
## Third-person (BOUNTY) controller with an optional first-person view (V).
## The camera sits behind the shoulder; RMB aims (closer camera, narrower FOV).
## Movement is camera-relative: the body's yaw is the view yaw, the visible
## Avatar (built with NpcModel) turns towards where you walk, or forward while aiming.
## Weapons and the Interactor still trace along the camera's view line, but
## start at the head plane (see aim_origin) so cover behind you never counts.
## Extend via `camera` and `controls_enabled` (false in menus, on a horse...).

@export_group("Movement")
@export var walk_speed := 5.0
@export var sprint_speed := 8.0
@export var ground_acceleration := 50.0  ## m/s², reaching walk speed in ~0.1 s
@export var ground_deceleration := 40.0
@export var air_acceleration := 15.0
@export var jump_velocity := 6.8  ## with gravity_scale 1.8 ≈ 1.3 m jump height
@export var gravity_scale := 1.8  ## snappier than real-world gravity, less floaty
@export var jump_cut := 0.5  ## upward speed kept when jump is released early
@export var coyote_time := 0.12  ## jump still allowed just after leaving a ledge
@export var jump_buffer_time := 0.12  ## jump pressed just before landing still counts

@export_group("Camera")
@export_range(0.01, 1.0) var mouse_sensitivity := 0.12  ## degrees per pixel
@export_range(50.0, 120.0) var fov := 80.0
@export var sprint_fov_boost := 6.0
@export var strafe_tilt_degrees := 1.2
@export var head_bob_enabled := true
@export var head_bob_amount := 0.035
@export var head_bob_steps_per_meter := 0.38
@export var landing_dip_amount := 0.012  ## metres of dip per m/s of impact speed

## False in menus etc. A dead player never has controls, whatever menus set.
var controls_enabled := true:
	get:
		return _controls_wanted and not dead
	set(value):
		_controls_wanted = value
var dead := false
var pitch := 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote := 0.0
var _jump_buffer := 0.0
var _bob_phase := 0.0
var _step_side := 1.0  ## sign of the last bob half-cycle (one footstep per half-cycle)
var trauma := 0.0  ## camera shake 0..1, decays; see shake()
@export var camera_shake_scale := 1.0  ## 0 = no camera shake (comfort)
var _bob_offset := Vector3.ZERO
var _land_offset := 0.0
var _tilt := 0.0
var _controls_wanted := true
var _recoil := Vector2.ZERO  # aim kick still to recover (pitch, yaw) in radians
var _death_roll := 0.0
var _spawn: Transform3D

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var health: Health = $Health
@onready var weapons: WeaponHolder = $Head/Camera3D/WeaponHolder
@onready var input: PlayerInput = $PlayerInput

signal respawned(fee: int)

@export_group("Third person")
@export var third_person := true
@export var camera_distance := 3.2
@export var aim_camera_distance := 1.6
@export var shoulder_offset := Vector2(0.55, 0.3)  ## right / up from the eyes
@export_range(30.0, 90.0) var aim_fov := 58.0
@export var avatar_turn_speed := 12.0

## True while RMB is held in third person: the avatar faces the crosshair.
var aiming := false
## True while B is held: a narrow zoom, and an outlaw in view gets spotted.
var binoculars := false
var _spotted: Node3D
## 0 sober .. 1 blind drunk: the view sways and aim spreads (saloon whiskey). Wears off.
var drunk := 0.0
## The Horse being ridden (it moves us; see Horse), or null on foot.
var mount: Node3D = null
## Distance along the view line from the camera to the head plane (0 in first person).
var aim_offset := 0.0
var avatar: Node3D
var _avatar_gun: Node3D
var _avatar_yaw := 0.0
var _walk_phase := 0.0
var _hic := 4.0  ## seconds to the next hiccup (drunk)
var stagger := 0.0  ## the body's sideways lean right now (drunk; GDD §7 "hilarious animations")
var _boom := 0.0

@export_group("Combat")
@export var recoil_recovery := 7.0  ## how fast the aim drifts back after a shot
@export var safe_fall_speed := 11.0  ## m/s; harder landings hurt
@export var fall_damage_per_speed := 8.0
@export var respawn_delay := 4.0
@export var hospital_fee_percent := 10  ## of your cash, max hospital_fee_max
@export var hospital_fee_max := 500


func _ready() -> void:
	# The camera is driven every rendered frame (see _process) so mouse look has
	# no physics-tick lag; only its position follows the interpolated body.
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if input.is_local:  # the pause menu's settings
		mouse_sensitivity = Settings.mouse_sensitivity
		fov = Settings.fov
	camera.fov = fov
	_spawn = global_transform
	_build_avatar()
	weapons.weapon_changed.connect(_on_weapon_changed)
	health.died.connect(_on_died)
	health.damaged.connect(func(a: int, _i: Dictionary) -> void:
		Sfx.play("hurt", 0.1)
		shake(clampf(a / 40.0, 0.15, 0.6)))
	if input.is_local:  # gear in the saddlebags counts (Gear): armour, hat, room
		PlayerInventory.changed.connect(_apply_gear)
		_apply_gear.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not input.is_local:  # a co-op partner's body: their mouse, not ours
		return
	if controls_enabled and input.is_local and event.is_action_pressed("whistle"):
		whistle()
		return
	if controls_enabled and input.is_local and event.is_action_pressed("toggle_view"):
		third_person = not third_person
		return
	if not controls_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		rotation.y -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - deg_to_rad(motion.relative.y * mouse_sensitivity), deg_to_rad(-89), deg_to_rad(89))


func _physics_process(delta: float) -> void:
	if mount:  # the horse carries us
		velocity = mount.velocity
		return
	var fall_speed := velocity.y
	var was_on_floor := is_on_floor()

	_apply_gravity(delta)
	_handle_jump(delta)
	_handle_movement(delta)
	move_and_slide()

	if is_on_floor() and not was_on_floor and fall_speed < -2.0:
		_land_offset = -minf(-fall_speed * landing_dip_amount, 0.18)
		Sfx.play("land", 0.1, linear_to_db(clampf(-fall_speed / 10.0, 0.3, 1.0)))
		if -fall_speed > 7.0:
			shake(clampf((-fall_speed - 7.0) / 10.0, 0.1, 0.6))
		if -fall_speed > safe_fall_speed:
			health.take_damage(roundi((-fall_speed - safe_fall_speed) * fall_damage_per_speed), {"cause": "fall"})


const BANDAGE_HEAL := 40
const BANDAGE := "res://data/items/bandage.tres"
var _bandage_ready := 0.0


## C: wraps a bandage (from your saddlebags) round the worst of it.
func use_bandage() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if dead or now < _bandage_ready:
		return false
	if health.health >= health.max_health:
		Notify.push(tr("Bandage"), tr("You're not hurt."), Notify.INFO)
		return false
	var item: ItemData = load(BANDAGE)
	if not PlayerInventory.remove_item(item, 1):
		Notify.push(tr("Bandage"), tr("No bandages left. Abe sells them at the general store."), Notify.BAD)
		return false
	_bandage_ready = now + 2.0
	var healed: int = health.heal(BANDAGE_HEAL)
	Notify.push(tr("Patched up"), tr("+%d health. %d bandages left.") % [healed, PlayerInventory.count(item)], Notify.GOOD)
	return true


## "*hic*" over your head, seen by everyone near.
func _hiccup() -> void:
	if avatar == null:
		return
	var hic := Label3D.new()
	hic.text = tr("*hic*")
	hic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hic.font_size = 40
	hic.pixel_size = 0.006
	hic.outline_size = 8
	hic.modulate = Color(1, 0.92, 0.7)
	hic.position = Vector3(0.2, 2.0, 0)
	avatar.add_child(hic)
	var t := hic.create_tween()
	t.tween_property(hic, "position:y", 2.6, 1.0)
	t.parallel().tween_property(hic, "modulate:a", 0.0, 1.0)
	t.tween_callback(hic.queue_free)


## A shot of whiskey: a little health back, a little less steady.
func drink(strength := 0.25, heal := 10) -> void:
	drunk = minf(1.0, drunk + strength)
	if heal > 0 and not dead:
		health.heal(heal)


func _process(delta: float) -> void:
	drunk = maxf(0.0, drunk - delta * 0.012)  # sober in about a minute and a half
	if controls_enabled and GameManager.current_menu == null and input.pressed("throw_dynamite"):
		Dynamite.throw_from(self)
	if controls_enabled and GameManager.current_menu == null and input.pressed("bandage"):
		use_bandage()
	binoculars = controls_enabled and mount == null and input.held("binoculars")
	if binoculars:
		spot_target()
	aiming = third_person and controls_enabled and input.held("secondary_action")
	_recover_recoil(delta)
	_update_camera(delta)
	_update_avatar(delta)


## Calls the nearest horse you own (or any free one) over.
func whistle() -> Node3D:
	var best: Node3D = null
	for h in get_tree().get_nodes_in_group("horses"):
		if h.rider == null and (h.owner_player == null or h.owner_player == self):
			if best == null or h.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
				best = h
	if best:
		best.call_to(self)
		Notify.push(tr("*whistle*"), tr("%s is coming.") % best.horse_name)
	return best


## Through the binoculars: is the bounty target near the middle of the view?
## Spotting them once tells you who and how far (the GDD's tracking step).
func spot_target() -> Node3D:
	var t: Node3D = Bounties.target if Bounties.status == "hunting" else null
	if t == null or not is_instance_valid(t):
		return null
	var to := t.global_position + Vector3(0, 1.2, 0) - camera.global_position
	if to.length() > 400.0 or to.normalized().dot(aim_direction()) < cos(deg_to_rad(8.0)):
		return null
	Bounties.set_lead(t.global_position, 3.0)  # seen with your own eyes
	if _spotted != t:
		_spotted = t
		Notify.push(tr("Spotted: %s") % Bounties.active.target_name, tr("About %d m away.") % roundi(to.length()), Notify.GOLD)
	return t


## Where shots and interaction traces start: on the view line, level with the head.
func aim_origin() -> Vector3:
	return camera.global_position - camera.global_basis.z * aim_offset


func aim_direction() -> Vector3:
	return -camera.global_basis.z


## The muzzle of the gun in the avatar's hand (third person), for tracers and flashes.
func avatar_muzzle() -> Node3D:
	if third_person and _avatar_gun and _avatar_gun.visible:
		return _avatar_gun.get_node_or_null("Muzzle") as Node3D
	return null


## Weapons kick the aim up; most of it drifts back so sustained fire stays controllable.
func add_recoil(pitch_degrees: float, yaw_degrees: float) -> void:
	var kick := Vector2(deg_to_rad(pitch_degrees), deg_to_rad(yaw_degrees))
	pitch = clampf(pitch + kick.x, deg_to_rad(-89), deg_to_rad(89))
	rotation.y += kick.y
	_recoil += kick * 0.75  # 25% stays: you have to pull down a little


func _recover_recoil(delta: float) -> void:
	var back := _recoil * minf(1.0, recoil_recovery * delta)
	pitch = clampf(pitch - back.x, deg_to_rad(-89), deg_to_rad(89))
	rotation.y -= back.y
	_recoil -= back


func _on_died(info: Dictionary) -> void:
	dead = true
	if mount and is_instance_valid(mount):  # shot out of the saddle: down you go, and the horse runs
		var src: Node3D = info.get("source") if is_instance_valid(info.get("source")) else null
		var horse: Node3D = mount
		horse.dismount()
		if horse.has_method("bolt"):
			horse.bolt(src.global_position if src else global_position - horse.global_basis.z)
	_recoil = Vector2.ZERO
	weapons.equip(null)
	Sfx.play("death")
	var t := create_tween().set_parallel()
	t.tween_property(head, "position:y", 0.35, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_death_roll", 1.2, 0.9)
	var delay := respawn_delay * (4.0 if Coop.is_online() else 1.0)  # co-op: time for a partner to revive you
	get_tree().create_timer(delay).timeout.connect(func() -> void:  # not await: safe on quit
		if dead:  # a partner may have picked us up already
			respawn())


## Co-op: a partner picked you up. Back on your feet where you fell, at half health.
func revive_here() -> void:
	if not dead:
		return
	health.revive()
	health.health = maxi(1, health.max_health / 2)
	head.position.y = 1.62
	_death_roll = 0.0
	dead = false
	Notify.push(tr("Back on your feet"), tr("Your partner picked you up."), Notify.GOOD)


## Wake up at the spawn point; the hospital of San Cordoba sends a bill.
func respawn() -> int:
	var fee := mini(Economy.cash, mini(hospital_fee_max, Economy.cash * hospital_fee_percent / 100))
	if fee > 0:
		Economy.spend(fee, "Ziekenhuisrekening", "hospital")
	global_transform = _spawn
	velocity = Vector3.ZERO
	pitch = 0.0
	head.position.y = 1.62
	_death_roll = 0.0
	reset_physics_interpolation()
	health.revive()
	dead = false
	respawned.emit(fee)
	return fee


func get_move_input() -> Vector2:
	if not controls_enabled:
		return Vector2.ZERO
	return input.move()


func is_sprinting() -> bool:
	return controls_enabled and input.held("sprint") and get_move_input().y < 0.0


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * gravity_scale * delta


func _handle_jump(delta: float) -> void:
	_coyote = coyote_time if is_on_floor() else _coyote - delta
	_jump_buffer -= delta
	if not controls_enabled:
		return
	if input.pressed("jump"):
		_jump_buffer = jump_buffer_time
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
	elif input.released("jump") and velocity.y > 0.0:
		velocity.y *= jump_cut


func _handle_movement(delta: float) -> void:
	var input := get_move_input()
	var target_speed := sprint_speed if is_sprinting() else walk_speed
	var target := (transform.basis * Vector3(input.x, 0.0, input.y)) * target_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)

	var rate: float
	if not is_on_floor():
		rate = air_acceleration
	elif input == Vector2.ZERO:
		rate = ground_deceleration
	else:
		rate = ground_acceleration
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


## Adds camera shake (hits, big guns, hard landings). Stacks up to 1.
func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


## Footstep sound for whatever the player stands on.
func surface_sound() -> String:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_collider() as Node
		if c and get_slide_collision(i).get_normal().y > 0.6:
			var n := String(c.name).to_lower()
			if c.has_meta("surface"):
				return "step_" + str(c.get_meta("surface"))
			if "pier" in n or "dock" in n or "deck" in n or "boat" in n or "jetty" in n or "tiki" in n:
				return "step_wood"
			break
	var zone := AudioZone.at(get_tree(), global_position, "footstep")  # carpet in the casino, sand on the beach...
	return "step_" + zone.footstep if zone else "step_stone"


func _update_camera(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var smooth := 1.0 - exp(-10.0 * delta)

	# Head bob: only while walking on the ground, scaled by speed.
	var bob_target := Vector3.ZERO
	if head_bob_enabled and is_on_floor() and horizontal_speed > 0.5 and mount == null:
		_bob_phase += horizontal_speed * head_bob_steps_per_meter * TAU * delta
		var strength := clampf(horizontal_speed / walk_speed, 0.0, 1.4) * head_bob_amount
		bob_target = Vector3(cos(_bob_phase * 0.5) * strength * 0.6, -absf(sin(_bob_phase)) * strength, 0.0)
		var side := signf(sin(_bob_phase))
		if side != _step_side:  # the bob dips once per step: play a footstep there
			_step_side = side
			Sfx.play(surface_sound(), 0.12, -4.0 if horizontal_speed < walk_speed + 0.5 else 0.0)
	_bob_offset = _bob_offset.lerp(bob_target, smooth)

	_land_offset = lerpf(_land_offset, 0.0, 1.0 - exp(-8.0 * delta))
	_tilt = lerpf(_tilt, -get_move_input().x * deg_to_rad(strafe_tilt_degrees), smooth)

	var target_fov := 14.0 if binoculars else aim_fov if aiming else fov + (sprint_fov_boost if is_sprinting() and horizontal_speed > walk_speed else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-6.0 * delta))

	trauma = maxf(0.0, trauma - delta * 1.6)
	var sh := trauma * trauma * camera_shake_scale
	var now := Time.get_ticks_msec() / 1000.0
	var shake_rot := Vector3(sin(now * 47.0) * 0.035, sin(now * 39.0 + 1.3) * 0.035, sin(now * 31.0 + 2.1) * 0.05) * sh
	if drunk > 0.0:  # the world won't hold still
		shake_rot += Vector3(sin(now * 0.9) * 0.03, sin(now * 0.6 + 1.0) * 0.05, sin(now * 0.75) * 0.08) * drunk
	var view_basis := Basis.from_euler(Vector3(pitch + shake_rot.x, rotation.y + shake_rot.y, _tilt + _death_roll + shake_rot.z))
	var eye := head.get_global_transform_interpolated().origin
	var cam_pos := eye + view_basis * _bob_offset + Vector3(0.0, _land_offset, 0.0)
	aim_offset = 0.0
	if third_person:
		_boom = lerpf(_boom, aim_camera_distance if aiming else camera_distance, 1.0 - exp(-10.0 * delta))
		var arm := view_basis * Vector3(shoulder_offset.x, shoulder_offset.y, _boom)
		var start := eye + Vector3(0.0, _land_offset * 0.5, 0.0)
		# Spring arm: walls and ceilings pull the camera in instead of blocking the view.
		var q := PhysicsRayQueryParameters3D.create(start, start + arm + arm.normalized() * 0.25)
		q.exclude = [get_rid()]
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var k := 1.0
		if hit:
			k = clampf((start.distance_to(hit.position) - 0.25) / arm.length(), 0.05, 1.0)
		cam_pos = start + arm * k
		aim_offset = maxf(0.0, (eye - cam_pos).dot(-view_basis.z))
	else:
		_boom = 0.0
	camera.global_transform = Transform3D(view_basis, cam_pos)
	var interactor := camera.get_node_or_null("Interactor") as Node3D
	if interactor:
		interactor.position = Vector3(0.0, 0.0, -aim_offset)
	weapons.visible = not third_person  # the first-person viewmodel


# ---------------------------------------------------------------- avatar
func _build_avatar() -> void:
	avatar = Node3D.new()
	avatar.name = "Avatar"
	avatar.top_level = true  # turns on its own; the body's yaw is the camera yaw
	add_child(avatar)
	var body := Node3D.new()
	body.name = "Body"
	avatar.add_child(body)
	_look = NpcModel.make_look(NpcProfile.new(), 1873)
	var look: Dictionary = _look
	look.merge({"height": 1.0, "width": 1.02, "belly": 0.0, "skin": NpcModel.SKINS[1], "hair": NpcModel.HAIRS[2],
		"hair_style": "short", "facial": "stubble", "shirt": Color(0.55, 0.22, 0.16), "pants": Color(0.3, 0.24, 0.18),
		"top": "shirt", "sleeves": "long", "legs": "long", "shoes": "boots", "hat": "cowboy",
		"hat_color": Color(0.36, 0.25, 0.15), "glasses": false, "extras": ["bandana", "holster"]}, true)
	NpcModel.build(body, look, StandardMaterial3D.new())
	_avatar_yaw = rotation.y + PI


var _look := {}
var gear := {}  ## slot -> the ItemData that counts (Gear.apply)


func _apply_gear() -> void:
	var on := Gear.apply(self, PlayerInventory)
	var key := func(d: Dictionary) -> String: return ",".join(Gear.SLOTS.map(func(k: String) -> String: return d[k].id if d.get(k) else ""))
	if not gear.is_empty() and key.call(on) == key.call(gear):
		return
	gear = on
	if avatar == null or _look.is_empty():
		return
	# dress the avatar: a vest over the shirt, the hat's own colour, a bedroll on the back
	var look := _look.duplicate(true)
	var extras: Array = ["bandana", "holster"]
	if on.body:
		extras.append("vest")
	look["extras"] = extras
	look["hat_color"] = Color(0.12, 0.1, 0.09) if on.hat else Color(0.36, 0.25, 0.15)
	if on.hat and (on.hat as ItemData).id == "legend_hat":  # a Legend's ivory Stetson
		look["hat_color"] = Color(0.9, 0.86, 0.76)
	var body := avatar.get_node("Body") as Node3D
	NpcModel.build(body, look, StandardMaterial3D.new())
	if on.bag:
		var roll := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.11
		cyl.bottom_radius = 0.11
		cyl.height = 0.5
		cyl.material = NpcModel.mat(Color(0.45, 0.3, 0.18))
		roll.mesh = cyl
		roll.name = "Bedroll"
		roll.rotation.z = PI / 2
		roll.position = Vector3(0, 1.1, -0.2)
		body.add_child(roll)
	_avatar_gun = null
	_on_weapon_changed(weapons.current)


func _on_weapon_changed(weapon: WeaponData) -> void:
	if _avatar_gun:
		_avatar_gun.queue_free()
		_avatar_gun = null
	if weapon == null or weapon.model == null or avatar == null:
		return
	_avatar_gun = weapon.model.instantiate()
	_avatar_gun.position = Vector3(0.3, 1.27, 0.34)
	_avatar_gun.rotation.y = PI
	_avatar_gun.scale = Vector3.ONE * 1.25
	for hand in ["Hand", "SupportHand"]:  # viewmodel hands: the avatar has its own arms
		if _avatar_gun.has_node(hand):
			_avatar_gun.get_node(hand).visible = false
	avatar.get_node("Body").add_child(_avatar_gun)


func _update_avatar(delta: float) -> void:
	if avatar == null:
		return
	avatar.visible = third_person or not input.is_local
	var move := get_move_input()
	var speed := Vector2(velocity.x, velocity.z).length()
	var armed := weapons.current != null and not weapons.current.is_melee()
	var target := _avatar_yaw
	if aiming or (armed and weapons.is_busy()) or not input.is_local:
		target = rotation.y + PI
	elif mount:
		target = mount.rotation.y
	elif move != Vector2.ZERO:
		target = rotation.y + atan2(move.x, move.y)
	_avatar_yaw = lerp_angle(_avatar_yaw, target, 1.0 - exp(-avatar_turn_speed * delta))
	var basis := Basis(Vector3.UP, _avatar_yaw) * Basis(Vector3.RIGHT, -_death_roll * 1.3)
	if drunk > 0.05 and mount == null and not dead:  # GDD §7: the whiskey shows - sway, lurch, hiccup
		var now := Time.get_ticks_msec() / 1000.0
		stagger = (sin(now * 1.7) * 0.6 + sin(now * 4.3) * 0.25) * 0.22 * drunk
		basis = basis * Basis(Vector3.FORWARD, stagger) * Basis(Vector3.RIGHT, absf(sin(now * 0.8)) * 0.12 * drunk)
		_hic -= delta
		if _hic <= 0.0 and drunk > 0.3:
			_hic = randf_range(3.0, 7.0) / drunk
			_hiccup()
	else:
		stagger = 0.0
	avatar.global_transform = Transform3D(basis, get_global_transform_interpolated().origin)
	var body := avatar.get_node("Body") as Node3D
	if mount:  # in the saddle: legs astride, no walking
		speed = 0.0
		for leg in [["LegL", -1.0], ["LegR", 1.0]]:
			var n := body.get_node_or_null(leg[0]) as Node3D
			if n:
				n.rotation = Vector3(-1.1, 0.0, leg[1] * 0.35)
	elif is_on_floor() and speed > 0.3:
		_walk_phase += speed * 1.9 * delta
	var stride := sin(_walk_phase * 2.0) * 0.55 * clampf(speed / walk_speed, 0.0, 1.3)
	if not is_on_floor():
		stride = 0.35
	var w := 1.0 - exp(-14.0 * delta)
	for leg in [["LegL", stride], ["LegR", -stride]]:
		var n := body.get_node_or_null(leg[0]) as Node3D
		if n and not mount:
			n.rotation.x = lerpf(n.rotation.x, leg[1], w)
			n.rotation.z = lerpf(n.rotation.z, 0.0, w)
	var swing := sin(_walk_phase * 2.0) * 0.5 * clampf(speed / walk_speed, 0.0, 1.2)
	var arm_r := body.get_node_or_null("ArmR") as Node3D
	var arm_l := body.get_node_or_null("ArmL") as Node3D
	var gun_up := _avatar_gun != null and armed
	if _avatar_gun:
		_avatar_gun.visible = true
	# Arms follow the aim pitch while a gun is up, swing while walking otherwise.
	var raise := -PI / 2.0 - pitch if gun_up and (aiming or weapons.is_busy()) else (-0.5 if gun_up else swing)
	if arm_r:
		arm_r.rotation.x = lerpf(arm_r.rotation.x, raise, w)
	if arm_l:
		arm_l.rotation.x = lerpf(arm_l.rotation.x, raise if gun_up and aiming and weapons.current.slot > 2 else -swing, w)
	if _avatar_gun and arm_r:  # the gun stays in the right hand
		var hand := arm_r.position + Basis(Vector3.RIGHT, arm_r.rotation.x) * Vector3(0.0, -0.58, 0.04)
		_avatar_gun.position = hand
		_avatar_gun.rotation = Vector3(-(arm_r.rotation.x + PI / 2.0), PI, 0.0)
	body.rotation.x = lerpf(body.rotation.x, 0.18 if is_sprinting() and speed > walk_speed else 0.0, w)
