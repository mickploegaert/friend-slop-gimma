extends CharacterBody3D
## First-person controller.
## Extend via `camera` (weapons/interaction raycasts attach there) and
## `controls_enabled` (set false when e.g. entering a vehicle or a menu).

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

signal respawned(fee: int)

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
	camera.fov = fov
	_spawn = global_transform
	health.died.connect(_on_died)
	health.damaged.connect(func(a: int, _i: Dictionary) -> void:
		Sfx.play("hurt", 0.1)
		shake(clampf(a / 40.0, 0.15, 0.6)))


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		rotation.y -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - deg_to_rad(motion.relative.y * mouse_sensitivity), deg_to_rad(-89), deg_to_rad(89))


func _physics_process(delta: float) -> void:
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


func _process(delta: float) -> void:
	_recover_recoil(delta)
	_update_camera(delta)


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


func _on_died(_info: Dictionary) -> void:
	dead = true
	_recoil = Vector2.ZERO
	weapons.equip(null)
	Sfx.play("death")
	var t := create_tween().set_parallel()
	t.tween_property(head, "position:y", 0.35, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_death_roll", 1.2, 0.9)
	get_tree().create_timer(respawn_delay).timeout.connect(respawn)  # not await: safe on quit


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
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


func is_sprinting() -> bool:
	return controls_enabled and Input.is_action_pressed("sprint") and get_move_input().y < 0.0


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * gravity_scale * delta


func _handle_jump(delta: float) -> void:
	_coyote = coyote_time if is_on_floor() else _coyote - delta
	_jump_buffer -= delta
	if not controls_enabled:
		return
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
	elif Input.is_action_just_released("jump") and velocity.y > 0.0:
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
	if AudioDirector.in_casino(global_position):
		return "step_carpet"
	if global_position.z > 13.5 and global_position.x < 34.0:
		return "step_sand"
	return "step_stone"


func _update_camera(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var smooth := 1.0 - exp(-10.0 * delta)

	# Head bob: only while walking on the ground, scaled by speed.
	var bob_target := Vector3.ZERO
	if head_bob_enabled and is_on_floor() and horizontal_speed > 0.5:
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

	var target_fov := fov + (sprint_fov_boost if is_sprinting() and horizontal_speed > walk_speed else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-6.0 * delta))

	trauma = maxf(0.0, trauma - delta * 1.6)
	var sh := trauma * trauma * camera_shake_scale
	var now := Time.get_ticks_msec() / 1000.0
	var shake_rot := Vector3(sin(now * 47.0) * 0.035, sin(now * 39.0 + 1.3) * 0.035, sin(now * 31.0 + 2.1) * 0.05) * sh
	var view_basis := Basis.from_euler(Vector3(pitch + shake_rot.x, rotation.y + shake_rot.y, _tilt + _death_roll + shake_rot.z))
	var eye := head.get_global_transform_interpolated().origin
	camera.global_transform = Transform3D(view_basis, eye + view_basis * _bob_offset + Vector3(0.0, _land_offset, 0.0))
