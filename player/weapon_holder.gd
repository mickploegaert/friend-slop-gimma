class_name WeaponHolder
extends Node3D
## The player's hands. Child of the camera. Weapons you own are the weapon items
## in PlayerInventory. Ammo comes in units (magazines, a speedloader, boxes of
## shells) that keep their own fill in the inventory: a reload swaps the loaded
## magazine for the fullest spare one (the old one goes back if it still holds
## rounds, an empty one is dropped); the shotgun loads shells one by one.
## Keys: LMB fire, R reload, F inspect, 1-4 slots, wheel next/previous, X holster.

signal weapon_changed(weapon: WeaponData)
signal ammo_changed
signal hit_landed(damage: int, killed: bool, headshot: bool)
signal reload_started
signal reload_finished

## Viewmodels are drawn smaller than real size so they don't fill the screen
## (and poke through walls less).
const VIEW_SCALE := 0.65
const SWITCH_TIME := 0.35
const INSPECT_TIME := 2.4

var current: WeaponData
var magazines := {}  # item id -> rounds loaded
var reloading := false

var _model: Node3D
var _muzzle: Node3D
var _cooldown := 0.0
var _reload_left := 0.0
var _switch := 0.0  # > 0 while lowering/raising
var _armed := false  # trigger must be released after menus/pause/resume clicks
var _kick := 0.0
var _swing := 1.0  # melee swing progress, 1 = idle
var _reload_anim := 0.0
var _reload_old := 0  # rounds in the gun when the reload started (0 = empty magazine is dropped)
var _k_prev := 0.0  # reload progress last frame (sound/FX cues fire when it is crossed)
var _slide_locked := false  # pistol: slide stays back on an empty magazine
var _inspect := -1.0  # seconds into the inspect animation, < 0 = not inspecting
var _seen := {}  # weapon ids drawn before (the first draw shows the gun off)
var _outgoing: Node3D  # the previous weapon, being lowered
var _wall := 0.0  # 0..1, gun pulled back when you stand against a wall
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _bob := 0.0
var _rng := RandomNumberGenerator.new()

@onready var player: CharacterBody3D = owner
@onready var camera: Camera3D = get_parent()
@onready var input: PlayerInput = PlayerInput.of(owner)
@onready var inventory: Inventory = PlayerInventory  # per player once co-op exists (Phase 5b)


func _ready() -> void:
	_rng.randomize()
	inventory.changed.connect(_on_inventory_changed)


# ---------------------------------------------------------------- queries

func owned() -> Array[WeaponData]:
	var list: Array[WeaponData] = []
	for t in inventory.totals():
		var w := WeaponData.for_item(t.item)
		if w:
			list.append(w)
	list.sort_custom(func(a: WeaponData, b: WeaponData) -> bool:
		return a.slot < b.slot or (a.slot == b.slot and a.item.value < b.item.value))
	return list


func magazine() -> int:
	return magazines.get(current.item.id, 0) if current else 0


## Rounds left in all spare units of the current weapon's ammo.
func reserve() -> int:
	return inventory.total_rounds(current.ammo) if current and current.ammo else 0


## Spare units of the current weapon (rounds in each, fullest first), for the HUD.
func spares() -> Array:
	return inventory.rounds_in(current.ammo) if current and current.ammo else []


func can_reload() -> bool:
	if current == null or current.is_melee() or reloading or magazine() >= current.magazine_size:
		return false
	if current.reload_per_round:
		return reserve() > 0
	var f := spares()
	return not f.is_empty() and int(f[0]) > magazine()  # never swap for a worse magazine


## Loaded rounds per weapon, for the save file.
func save_data() -> Dictionary:
	return magazines.duplicate()


## Call after the inventory is loaded. Only weapons you own keep their rounds.
func load_data(d: Dictionary) -> void:
	equip(null)
	magazines.clear()
	for w in owned():
		if d.has(w.item.id):
			magazines[w.item.id] = clampi(int(d[w.item.id]), 0, w.magazine_size)
	ammo_changed.emit()


func can_use() -> bool:
	return player.controls_enabled and not GameManager.is_paused and GameManager.current_menu == null


# ---------------------------------------------------------------- selection

func equip(weapon: WeaponData) -> void:
	if weapon == current:
		return
	if weapon and (inventory.count(weapon.item) == 0 or player.dead):
		return
	_cancel_reload()
	current = weapon
	_inspect = -1.0
	_slide_locked = false
	if _outgoing:
		_outgoing.queue_free()
	if _model:  # holster: the old weapon drops out of view, then goes
		_outgoing = _model
		var t := _outgoing.create_tween().set_parallel()
		t.tween_property(_outgoing, "position:y", _outgoing.position.y - 0.32, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(_outgoing, "rotation:x", _outgoing.rotation.x - 0.9, 0.16)
		t.chain().tween_callback(_outgoing.queue_free)
		_model = null
		_muzzle = null
	if weapon and weapon.model:
		_model = weapon.model.instantiate()
		add_child(_model)
		_model.scale = Vector3.ONE * VIEW_SCALE
		_muzzle = _model.get_node_or_null("Muzzle")
		for g in _model.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for n in _model.find_children("*", "Node3D", true, false):
			n.set_meta("base", n.position)
	_switch = SWITCH_TIME
	_swing = 1.0
	if weapon and not _seen.has(weapon.item.id):  # first time in your hands: have a look at it
		_seen[weapon.item.id] = true
		_inspect = -SWITCH_TIME
	_cooldown = 0.25  # the new weapon is ready once raised; no carry-over
	if weapon:
		Sfx.play("reload_out", 0.1)
	weapon_changed.emit(weapon)
	ammo_changed.emit()


func select_slot(slot: int) -> bool:
	var in_slot := owned().filter(func(w: WeaponData) -> bool: return w.slot == slot)
	if in_slot.is_empty():
		return false
	var i := in_slot.find(current)
	equip(in_slot[(i + 1) % in_slot.size()])  # pressing again cycles within the slot
	return true


func cycle(direction: int) -> void:
	var list: Array = owned()
	list.push_front(null)  # holstered
	var i := list.find(current)
	equip(list[posmod(i + direction, list.size())])


# ---------------------------------------------------------------- actions

func fire() -> bool:
	if current == null or _cooldown > 0.0 or _switch > 0.0:
		return false
	if current.is_melee():
		_melee(current)
		return true
	if reloading:
		if current.reload_per_round and magazine() > 0:
			_cancel_reload()  # shotgun: firing interrupts loading shells
		else:
			return false
	if magazine() <= 0:
		Sfx.play("dry_fire")
		_cooldown = 0.25
		_armed = false
		start_reload()
		return false
	_inspect = -1.0
	magazines[current.item.id] = magazine() - 1
	_cooldown = 1.0 / current.fire_rate
	var origin := _aim_origin()
	var forward := -camera.global_basis.z
	var muzzle_node: Node3D = player.avatar_muzzle() if player.has_method("avatar_muzzle") else null
	if muzzle_node == null:
		muzzle_node = _muzzle
	var muzzle_pos := muzzle_node.global_position if muzzle_node else origin
	for i in current.pellets:
		_shoot_ray(origin, _spread(forward, current.spread_degrees), muzzle_pos)
	if muzzle_node:
		WeaponFx.muzzle_flash(muzzle_node, 0.3 if current.pellets > 1 else 0.2)
	Sfx.play(current.fire_sound, 0.06)
	NpcDirector.report("gunshot", player.global_position, player, 35.0)
	player.add_recoil(current.recoil_pitch_degrees, _rng.randf_range(-1, 1) * current.recoil_yaw_degrees)
	_kick = 1.0
	player.shake(0.3 if current.pellets > 1 else current.recoil_pitch_degrees * 0.05)
	_fire_parts()
	ammo_changed.emit()
	return true


func start_reload() -> bool:
	if not can_reload():
		return false
	reloading = true
	_inspect = -1.0
	_reload_left = current.reload_time * Fame.reload_mult()  # fame: Gunslingers reload quicker
	_reload_old = magazine()
	_k_prev = 0.0
	if current.reload_per_round:
		Sfx.play("reload_out", 0.05)
	reload_started.emit()
	return true


## F: turn the gun to have a look at it (only when nothing else is going on).
func inspect() -> bool:
	if current == null or reloading or _switch > 0.0 or _swing < 1.0:
		return false
	_inspect = 0.0
	return true


# ---------------------------------------------------------------- internals

func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_switch = maxf(0.0, _switch - delta)
	if reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reload_step()
	if input and can_use():
		_handle_input()
	else:
		_armed = false
	_animate(delta)


func _handle_input() -> void:
	if not input.held("primary_action"):
		_armed = true
	elif _armed and current and fire():
		# semi-auto: one shot per click; automatic and melee keep going while held
		_armed = current != null and (current.automatic or current.is_melee())
	if input.pressed("reload"):
		start_reload()
	if input.pressed("inspect"):
		inspect()
	for s in 4:
		if input.pressed("weapon_%d" % (s + 1)):
			select_slot(s + 1)
	if input.pressed("weapon_next"):
		cycle(1)
	if input.pressed("weapon_prev"):
		cycle(-1)
	if input.pressed("holster"):
		equip(null)


func _reload_step() -> void:
	if current == null:
		_cancel_reload()
		return
	var id := current.item.id
	if current.reload_per_round:
		if inventory.take_rounds(current.ammo, 1) == 1:
			magazines[id] = magazine() + 1
			Sfx.play("reload_in", 0.05)
	else:
		var old := magazine()
		var fresh := inventory.take_unit(current.ammo)
		if fresh >= 0:
			magazines[id] = fresh
			if old > 0:  # a part-used magazine goes back in your pocket
				inventory.add_unit(current.ammo, old)
	if current.reload_per_round and magazine() < current.magazine_size and reserve() > 0:
		_reload_left = current.reload_time * Fame.reload_mult()
		_k_prev = 0.0
	else:
		reloading = false
		reload_finished.emit()
	ammo_changed.emit()


func _cancel_reload() -> void:
	if reloading:
		reloading = false
		reload_finished.emit()


# ---------------------------------------------------------------- moving parts

func _part(name: String) -> Node3D:
	return _model.get_node_or_null(name) as Node3D if _model else null


## Slide/bolt cycle, revolver cylinder turn + hammer, shotgun pump, ejected shell.
## The pistol slide locks back on the last round until the next reload.
func _fire_parts() -> void:
	var lock := magazine() == 0 and _part("Slide") != null
	for name in ["Slide", "Bolt"]:
		var p := _part(name)
		if p:
			var base: Vector3 = p.get_meta("base")
			var t := p.create_tween()
			t.tween_property(p, "position", base + Vector3(0, 0, 0.024), 0.03)
			if not (lock and name == "Slide"):
				t.tween_property(p, "position", base, 0.07)
			_eject_shell(p.global_position, 0.008)
	_slide_locked = _slide_locked or lock
	var cyl := _part("Cylinder")
	if cyl:
		cyl.create_tween().tween_property(cyl, "rotation:z", cyl.rotation.z + TAU / 6.0, 0.14).set_trans(Tween.TRANS_QUAD)
	var hammer := _part("Hammer")
	if hammer:
		var t := hammer.create_tween()
		t.tween_property(hammer, "rotation:x", 0.5, 0.03)
		t.tween_property(hammer, "rotation:x", 0.0, 0.18)
	var pump := _part("Pump")
	if pump:
		var base: Vector3 = pump.get_meta("base")
		var t := pump.create_tween()
		t.tween_interval(0.22)
		t.tween_callback(func() -> void:
			Sfx.play("reload_out", 0.05)
			_eject_shell(_model.global_position + _model.global_basis.y * 0.03, 0.014))
		t.tween_property(pump, "position", base + Vector3(0, 0, 0.08), 0.1).set_trans(Tween.TRANS_QUAD)
		t.tween_property(pump, "position", base, 0.12).set_trans(Tween.TRANS_QUAD)
	if _muzzle:
		WeaponFx.muzzle_smoke(_muzzle, 0.6 if current.pellets > 1 else 0.3)


## True once, on the frame the reload progress passes `at`.
func _cue(k: float, at: float) -> bool:
	return _k_prev < at and k >= at


func _ease(a: float, b: float, k: float) -> float:
	return smoothstep(a, b, k)


## Hands and parts during a reload, from its progress k (0..1); returns the
## gun's [position, rotation] with the reload added. Recomputed every frame,
## so a cancelled reload just falls back to the rest pose.
func _reload_pose(k: float, pos: Vector3, rot: Vector3) -> Array:
	var arm := _part_deep("ArmL")
	var mag := _part("Magazine")
	var cyl := _part("Cylinder")
	var arm_base: Vector3 = arm.get_meta("base") if arm else Vector3.ZERO
	if current.reload_per_round:  # shotgun: shell after shell into the loading port
		var env := _reload_anim
		rot += Vector3(0.15, 0.0, -0.35) * env
		pos += Vector3(0.0, 0.04, 0.03) * env
		if arm:
			var shell := arm.get_node_or_null("Shell") as Node3D
			var port := Vector3(0, -0.005, 0.24)  # under the receiver, in pump space
			var at_port := port - arm.basis * (shell.position if shell else Vector3.ZERO)
			var down := arm_base + Vector3(-0.05, -0.32, 0.12)
			var p := arm_base.lerp(down, _ease(0.0, 0.3, k))
			p = p.lerp(at_port, _ease(0.35, 0.65, k))
			p += Vector3(0, 0.022, 0) * _ease(0.68, 0.8, k)
			p = p.lerp(arm_base, _ease(0.85, 1.0, k))
			arm.position = p if reloading else arm_base
			if shell:
				shell.visible = reloading and k > 0.3 and k < 0.8
		return [pos, rot]
	if cyl:  # revolver: swing out, dump the cases, speedloader, close
		var e := _ease(0.0, 0.12, k) * (1.0 - _ease(0.88, 1.0, k))
		rot += Vector3(0.35, 0.0, 0.85) * e
		pos += Vector3(-0.05, 0.05, 0.04) * e
		var sw := _ease(0.1, 0.2, k) * (1.0 - _ease(0.78, 0.86, k))
		var cbase: Vector3 = cyl.get_meta("base")
		cyl.position = cbase + Vector3(-0.034, -0.012, 0) * sw
		if _cue(k, 0.12):
			Sfx.play("reload_out", 0.1)
		if _cue(k, 0.26):
			for i in 6:
				_eject_shell(cyl.global_position + _model.global_basis.z * 0.02, 0.007, true)
		if _cue(k, 0.66):
			Sfx.play("reload_in", 0.05)
		if _cue(k, 0.84):
			Sfx.play("reload_out", 0.15, 3.0)
		if arm:
			var loader := arm.get_node_or_null("Loader") as Node3D
			var rear := cbase + Vector3(-0.034, -0.012, 0.05)
			var at_cyl := rear - arm.basis * (loader.position if loader else Vector3.ZERO)
			var down := arm_base + Vector3(-0.05, -0.36, 0.12)
			var p := arm_base.lerp(down, _ease(0.2, 0.4, k))
			p = p.lerp(at_cyl, _ease(0.42, 0.62, k))
			p += Vector3(0, 0, -0.02) * _ease(0.62, 0.68, k)
			p = p.lerp(arm_base, _ease(0.72, 0.86, k))
			arm.position = p if reloading else arm_base
			if loader:
				loader.visible = reloading and k > 0.36 and k < 0.72
				loader.rotation.z = 0.6 * _ease(0.66, 0.7, k)
		return [pos, rot]
	if mag:  # magazine swap: hand to the well, old one out, new one in, slide release
		var e := _ease(0.0, 0.15, k) * (1.0 - _ease(0.86, 1.0, k))
		rot += Vector3(0.2, 0.15, 0.45) * e
		pos += Vector3(-0.04, 0.03, 0.02) * e
		var d := 0.0  # how far the hand (and magazine) are below the well
		d = lerpf(d, 0.06, _ease(0.12, 0.25, k))
		d = lerpf(d, 0.42, _ease(0.25, 0.42, k))
		d = lerpf(d, 0.05, _ease(0.5, 0.72, k))
		d = lerpf(d, 0.0, _ease(0.72, 0.8, k))
		var mbase: Vector3 = mag.get_meta("base")
		var out := mag.basis * Vector3(0, -1, 0)
		var dropped := _reload_old == 0 and k >= 0.25 and k < 0.5
		mag.position = mbase + out * (d if reloading else 0.0)
		mag.visible = not (reloading and (dropped or (k > 0.38 and k < 0.5)))
		if _cue(k, 0.13):
			Sfx.play("reload_out", 0.05)
		if _cue(k, 0.25) and _reload_old == 0:
			_drop_magazine(mag)
		if _cue(k, 0.78):
			Sfx.play("reload_in", 0.05)
		if _cue(k, 0.88) and _slide_locked:
			_release_slide()
		if arm:
			var grab := mbase + out * -0.012 - arm_base + Vector3(-0.012, -0.03, 0.02)
			var hold := _ease(0.04, 0.12, k) * (1.0 - _ease(0.8, 0.92, k))
			arm.position = arm_base + (grab + out * d) * hold if reloading else arm_base
		return [pos, rot]
	return [pos, rot]


func _part_deep(name: String) -> Node3D:
	return _model.find_child(name, true, false) as Node3D if _model else null


func _release_slide() -> void:
	_slide_locked = false
	var slide := _part("Slide")
	if slide:
		slide.create_tween().tween_property(slide, "position", slide.get_meta("base"), 0.05)
	Sfx.play("reload_out", 0.1, 2.0)


## The empty magazine falls out of the gun onto the ground (and stays a moment).
func _drop_magazine(mag: Node3D) -> void:
	var mi := mag as MeshInstance3D
	if mi == null or not is_inside_tree():
		return
	var copy := MeshInstance3D.new()
	copy.mesh = mi.mesh
	copy.material_override = mi.material_override
	var world := get_tree().current_scene if get_tree().current_scene else player.get_parent()
	world.add_child(copy)
	copy.global_transform = Transform3D(mi.global_basis.orthonormalized(), mi.global_position)  # real size, not view-scaled
	var from := copy.global_position
	var vel := player.velocity + camera.global_basis.y * -0.4 + camera.global_basis.x * 0.3
	var floor_y := player.global_position.y + 0.02
	var spin := Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
	var b0 := copy.global_basis
	var t := copy.create_tween()
	t.tween_method(func(time: float) -> void:
		var p := from + vel * time + Vector3(0, -4.9 * time * time, 0)
		if p.y <= floor_y:
			p.y = floor_y
		else:
			copy.global_basis = b0.rotated(spin.normalized(), spin.length() * time)
		copy.global_position = p, 0.0, 1.2, 1.2)
	t.tween_interval(2.0)
	t.tween_callback(copy.queue_free)


## A brass casing flies out to the right and drops (pure feedback, no physics).
## drop: falls straight down instead (revolver cases pushed out of the cylinder).
func _eject_shell(from: Vector3, size: float, drop := false) -> void:
	if not is_inside_tree():
		return
	var shell := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size, size * 2.4)
	shell.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.65, 0.25) if size < 0.012 else Color(0.8, 0.15, 0.12)
	m.metallic = 0.7
	m.roughness = 0.3
	shell.material_override = m
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var world := get_tree().current_scene if get_tree().current_scene else player.get_parent()
	world.add_child(shell)
	shell.global_position = from
	var vel := camera.global_basis.x * randf_range(1.2, 1.8) + camera.global_basis.y * randf_range(0.8, 1.2) + player.velocity
	if drop:
		vel = Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.3), randf_range(-0.3, 0.3)) + player.velocity
	var spin := Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	var t := shell.create_tween()
	t.tween_method(func(k: float) -> void:
		var time := k * 0.6
		shell.global_position = from + vel * time + Vector3(0, -4.9 * time * time, 0)
		shell.rotation = spin * time, 0.0, 1.0, 0.6)
	t.tween_callback(shell.queue_free)


## Shots start on the view line level with the head, so in third person the
## camera boom behind the player can't hit cover between camera and player.
func _aim_origin() -> Vector3:
	return player.aim_origin() if player.has_method("aim_origin") else camera.global_position


## True while a shot, swing or reload is still going (the avatar keeps its gun up).
func is_busy() -> bool:
	return current != null and (_cooldown > 0.0 or reloading or _swing < 1.0)


func _spread(forward: Vector3, degrees: float) -> Vector3:
	degrees = (degrees + 2.0 * float(player.get("drunk") if player.get("drunk") != null else 0.0)) * (0.6 if player.get("aiming") else 1.0)
	if degrees <= 0.0:
		return forward
	# uniform inside a cone
	var angle := deg_to_rad(degrees) * sqrt(_rng.randf())
	var around := _rng.randf() * TAU
	var side := forward.cross(Vector3.UP if absf(forward.y) < 0.99 else Vector3.RIGHT).normalized()
	return forward.rotated(side, angle).rotated(forward, around).normalized()


func _query(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


func _shoot_ray(origin: Vector3, dir: Vector3, muzzle_pos: Vector3) -> void:
	var end := origin + dir * current.max_range
	var hit := _query(origin, end)
	if hit:
		end = hit.position
	WeaponFx.tracer(get_tree(), muzzle_pos, end)
	if hit:
		_apply_hit(current, hit.collider, hit.position, hit.normal, dir, false)


func _melee(weapon: WeaponData) -> void:
	_cooldown = 1.0 / weapon.fire_rate
	_swing = 0.0
	Sfx.play("swing", 0.1)
	# A connection (unlike await) is dropped safely if we are freed mid-swing.
	get_tree().create_timer(weapon.melee_hit_delay).timeout.connect(_melee_hit.bind(weapon))


func _melee_hit(weapon: WeaponData) -> void:
	if current != weapon:
		return
	var origin := _aim_origin()
	var forward := -camera.global_basis.z
	var best := {}
	for yaw in [0.0, -10.0, 10.0]:  # forgiving: three rays in a small fan
		var h := _query(origin, origin + forward.rotated(camera.global_basis.y, deg_to_rad(yaw)) * weapon.max_range)
		if h and (best.is_empty() or (Health.find_on(h.collider) and not Health.find_on(best.collider))):
			best = h
	if best:
		Sfx.play("melee_hit", 0.1)
		_apply_hit(weapon, best.collider, best.position, best.normal, forward, true)
		NpcDirector.report("fight", best.position, player, 10.0)
		player.add_recoil(-weapon.recoil_pitch_degrees, 0.0)


func _apply_hit(weapon: WeaponData, collider: Object, pos: Vector3, normal: Vector3, dir: Vector3, melee: bool) -> void:
	var health := Health.find_on(collider as Node)
	if collider is RigidBody3D:
		(collider as RigidBody3D).apply_impulse(dir * weapon.impact_force, pos - (collider as RigidBody3D).global_position)
	WeaponFx.impact(get_tree(), pos, normal, health != null, melee)
	if health:
		var info := {"position": pos, "direction": dir, "source": player, "weapon": weapon, "stun": weapon.stuns}
		var dealt := 0
		if Coop.is_client():  # co-op: the host applies damage, we only show the marker
			Coop.hit(collider as Node, weapon.damage, weapon.stuns)
			dealt = weapon.damage if Combat.can_damage(player, collider as Node) else 0
		else:
			dealt = Combat.hit(collider, weapon.damage, info)
		if dealt > 0:
			hit_landed.emit(dealt, health.is_dead(), info.get("headshot", false))
			Sfx.play("hitmarker")


func _on_inventory_changed() -> void:
	# Weapons that left the inventory (sold, dropped): unload their magazine back.
	for id in magazines.keys():
		var still_owned := owned().any(func(w: WeaponData) -> bool: return w.item.id == id)
		if not still_owned:
			var found := WeaponData.all().filter(func(x: WeaponData) -> bool: return x.item.id == id)
			var w: WeaponData = found.front() if not found.is_empty() else null  # null: weapon data renamed/removed
			var rounds: int = magazines[id]
			magazines.erase(id)
			if rounds > 0 and w and w.ammo:
				if w.reload_per_round:
					inventory.add_rounds(w.ammo, rounds)
				else:
					inventory.add_unit(w.ammo, rounds)
	if current and inventory.count(current.item) == 0:
		equip(null)
	ammo_changed.emit()


## Procedural viewmodel: sway, bob, kick, draw, reload choreography, inspect,
## melee swing, pulled back against walls.
func _animate(delta: float) -> void:
	if _model == null or current == null:
		return
	var look := Vector2(player.rotation.y, player.pitch)
	var d := look - _last_look
	_last_look = look
	_sway = _sway.lerp(Vector2(clampf(d.x * 3.0, -0.06, 0.06), clampf(-d.y * 3.0, -0.05, 0.05)), 1.0 - exp(-12.0 * delta))
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor():
		_bob += speed * delta * 1.9
	var bob_amt := clampf(speed / 5.0, 0.0, 1.5) * 0.012
	_kick = move_toward(_kick, 0.0, delta * 9.0)
	_swing = minf(1.0, _swing + delta / maxf(0.2, 1.0 / current.fire_rate))
	_reload_anim = move_toward(_reload_anim, 1.0 if reloading else 0.0, delta * 5.0)
	var wall_target := 0.0
	var hit := _query(camera.global_position, camera.global_position - camera.global_basis.z * 0.75)
	if hit:
		wall_target = clampf(1.0 - (camera.global_position.distance_to(hit.position) - 0.3) / 0.45, 0.0, 1.0)
	_wall = move_toward(_wall, wall_target, delta * 4.0)

	var pos := current.view_offset
	pos += Vector3(_sway.x, _sway.y, 0)
	pos += Vector3(cos(_bob) * bob_amt, -absf(sin(_bob)) * bob_amt, 0)
	pos.z += _kick * current.kick
	var rot := current.view_rotation_degrees * (PI / 180.0)
	rot.x += _kick * 0.25 * (2.0 if current.pellets > 1 else 1.0)
	rot.y += _sway.x * 1.5
	# draw: the gun comes up from below, muzzle rising
	var sw := _switch / SWITCH_TIME
	pos.y -= 0.3 * sw * sw
	rot.x -= 0.9 * sw
	rot.z += 0.3 * sw
	# reload
	var k := clampf(1.0 - _reload_left / maxf(0.01, current.reload_time * Fame.reload_mult()), 0.0, 1.0) if reloading else 0.0
	if not current.is_melee():
		var r := _reload_pose(k, pos, rot)
		pos = r[0]
		rot = r[1]
	_k_prev = k
	# inspect (also after the very first draw of a weapon)
	if _inspect > -1.0:  # -SWITCH_TIME after a first draw: starts once the gun is up
		_inspect += delta
		var q := clampf(_inspect / INSPECT_TIME, 0.0, 1.0)
		var env := _ease(0.0, 0.18, q) * (1.0 - _ease(0.85, 1.0, q))
		var side_a := Vector3(0.1, 0.95, 0.4)  # left side towards you
		var side_b := Vector3(0.45, -0.3, -0.55)  # tipped over: top and right side
		rot += side_a.lerp(side_b, _ease(0.42, 0.62, q)) * env
		pos += Vector3(-0.08, 0.035, 0.05) * env
		if _inspect >= INSPECT_TIME:
			_inspect = -1.0
	# against a wall: pull back and point the muzzle up
	pos.z += 0.12 * _wall
	pos.y -= 0.02 * _wall
	rot.x += 0.55 * _wall
	if current.is_melee() and _swing < 1.0:
		# wind up (0-0.25), strike across (0.25-0.55), recover
		var s := _swing
		var strike := smoothstep(0.2, 0.5, s) - smoothstep(0.55, 1.0, s)
		var wind := smoothstep(0.0, 0.2, s) * (1.0 - smoothstep(0.2, 0.35, s))
		rot += Vector3(-0.9 * strike + 0.5 * wind, 1.1 * strike - 0.4 * wind, 0.6 * strike)
		pos += Vector3(-0.22 * strike, 0.04 * wind, -0.12 * strike)
	_model.position = pos
	_model.rotation = rot
