class_name Deer
extends CharacterBody3D
## Mule deer on Pine Ridge (GDD §6 "Pine Ridge: forest / hunting"). They graze
## round their spot, lift their heads when a rider comes near, and bolt from
## anyone who gets close or from gunfire. Shoot one and it drops; E on it skins
## it for a hide and some venison, which Abe buys at the general store. A while
## later the herd's back to full.
##
## Co-op: the host runs the herd. Partners' deer are puppets that follow the
## host's positions (Coop sends states() with the townsfolk); a partner's shot
## goes to the host like any other hit, and skinning is passed round so a
## carcass is only skinned once.

const ALERT_RANGE := 30.0  ## heads up at this distance (a rider: x MOUNTED)
const FLEE_RANGE := 17.0  ## and off they go at this one
const MOUNTED := 1.35  ## a horse is seen and heard further off
const WALK := 1.1
const RUN := 9.0
const WANDER := 12.0  ## grazing stays this close to home
const RESPAWN := 240.0  ## seconds before a dead deer's place is filled again
const ASLEEP := 170.0  ## nobody this close: they stand still (and cost nothing)
const HIDE := "res://data/items/deer_hide.tres"
const VENISON := "res://data/items/venison.tres"

enum { GRAZE, ALERT, FLEE, DEAD }

var home := Vector3.ZERO
var buck := false
var state := GRAZE
var skinned := false
var puppet := false  ## co-op partner: positions come from the host
var health: Health
var model: Node3D
var skin: CallbackInteractable

var _legs: Array[Node3D] = []
var _head: Node3D
var _gait := 0.0
var _target := Vector3.ZERO
var _timer := 0.0
var _threat := Vector3.ZERO
var _dead_for := 0.0
var _rng := RandomNumberGenerator.new()
var _sync_pos := Vector3.ZERO
var _sync_yaw := 0.0
var _sync_speed := 0.0
var _shape: CollisionShape3D


func _init() -> void:
	add_to_group("wildlife")


func _ready() -> void:
	_rng.seed = hash(name)
	_build()
	health = Health.new()
	health.name = "Health"
	health.max_health = 30
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(func(_info: Dictionary) -> void: _die())
	skin = CallbackInteractable.new()
	skin.name = "Skin"
	skin.prompt = tr("Skin the deer")
	skin.enabled = false
	skin.action = func(_i: Interactor) -> void: skin_it()
	add_child(skin)
	_target = home
	_timer = _rng.randf_range(1.0, 4.0)
	_sync_pos = global_position


func _physics_process(delta: float) -> void:
	if puppet:
		var k := minf(1.0, delta * 8.0)
		global_position = global_position.lerp(_sync_pos, k)
		rotation.y = lerp_angle(rotation.y, _sync_yaw, k)
		_animate(delta, _sync_speed)
		return
	if state == DEAD:
		_dead_for += delta
		if _dead_for >= RESPAWN and Players.distance_to_nearest(home) > 60.0:
			revive_at(home)
		return
	var me := global_position
	var near: Node3D = Players.nearest(me)
	var dist := me.distance_to(near.global_position) if near else INF
	if dist > ASLEEP:  # nobody about: just settle onto the ground
		if not is_on_floor():
			velocity = Vector3(0, velocity.y - 18.0 * delta, 0)
			move_and_slide()
		return
	var reach := MOUNTED if near and near.get("mount") != null else 1.0
	var want := Vector3.ZERO
	var speed := 0.0
	_timer -= delta
	match state:
		GRAZE:
			if dist < ALERT_RANGE * reach:
				state = ALERT
				_timer = _rng.randf_range(0.8, 1.6)
			elif _timer <= 0.0:  # stroll to another patch, or stand and eat
				_target = home + Vector3(_rng.randf_range(-WANDER, WANDER), 0, _rng.randf_range(-WANDER, WANDER))
				_timer = _rng.randf_range(4.0, 9.0)
			elif _flat(_target - me).length() > 0.6 and _timer < 6.0:
				want = _flat(_target - me).normalized()
				speed = WALK
		ALERT:
			if near:
				_face(_flat(near.global_position - me), delta * 4.0)
			if dist < FLEE_RANGE * reach or (_timer <= 0.0 and dist < ALERT_RANGE * reach * 0.8):
				flee(near.global_position)
			elif dist > ALERT_RANGE * reach + 6.0:
				state = GRAZE
				_timer = _rng.randf_range(1.0, 3.0)
		FLEE:
			var away := _flat(me - _threat).normalized()
			var back := _flat(home - me)
			if back.length() > 55.0:  # don't run off the ridge for good: curve back round
				away = (away + back.normalized() * 1.2).normalized()
			want = away
			speed = RUN
			if _timer <= 0.0:  # far enough: stop where it is, then drift back home grazing
				state = GRAZE
				_target = me
				_timer = _rng.randf_range(2.0, 5.0)
	if speed > 0.0:
		_face(want, delta * (10.0 if state == FLEE else 3.0))
	var fwd := global_basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	_animate(delta, speed)


## Off at a run, away from `from`.
func flee(from: Vector3) -> void:
	if state == DEAD or puppet:
		return
	state = FLEE
	_threat = from
	_timer = _rng.randf_range(5.0, 8.0)


## A bang nearby (NpcDirector passes gunshots on).
func spook(at: Vector3, _blast := false) -> void:
	flee(at)


func _on_damaged(_amount: int, info: Dictionary) -> void:
	var src: Variant = info.get("source")
	flee(src.global_position if src is Node3D else global_position - global_basis.z)


func is_dead() -> bool:
	return state == DEAD


func _die() -> void:
	state = DEAD
	_dead_for = 0.0
	velocity = Vector3.ZERO
	skin.enabled = not skinned
	(_shape.shape as BoxShape3D).size = Vector3(0.9, 0.5, 1.5)
	_shape.position.y = 0.25
	var t := model.create_tween()  # down on its side
	t.tween_property(model, "rotation:z", PI / 2, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(model, "position:y", 0.28, 0.45)


## Skins the carcass: a hide and venison into your bag.
func skin_it() -> bool:
	if state != DEAD or skinned:
		return false
	var hide: ItemData = load(HIDE)
	if PlayerInventory.add_item(hide, 1) <= 0:
		Notify.push(tr("Skin the deer"), tr("No room in your bag."), Notify.BAD)
		return false
	var meat := PlayerInventory.add_item(load(VENISON), 2 if buck else 1)
	Sfx.play("swing")  # (the knife)
	Notify.push(tr("Deer hide"), tr("A hide and %d cuts of venison. Abe pays for both at the general store.") % meat, Notify.GOOD)
	mark_skinned()
	Coop.wildlife_skinned(self)
	return true


func mark_skinned() -> void:
	skinned = true
	skin.enabled = false
	model.visible = false  # (what's left, the buzzards see to)


## Back on its feet at `at` (the herd's filled up again).
func revive_at(at: Vector3) -> void:
	global_position = at + Vector3(0, 0.3, 0)
	_sync_pos = global_position
	health.revive()
	state = GRAZE
	skinned = false
	skin.enabled = false
	model.visible = true
	model.rotation.z = 0.0
	model.position.y = 0.0
	(_shape.shape as BoxShape3D).size = Vector3(0.5, 1.3, 1.4)
	_shape.position.y = 0.75
	_timer = 1.0


# ------------------------------------------------------------------ co-op

## Host: the herd, for partners. 6 floats a deer: x, y, z, yaw, speed, flags (1 dead, 2 skinned).
static func states(tree: SceneTree) -> PackedFloat32Array:
	var data := PackedFloat32Array()
	for d: Deer in herd(tree):
		var flags := (1 if d.state == DEAD else 0) + (2 if d.skinned else 0)
		var p := d.global_position
		data.append_array([p.x, p.y, p.z, d.rotation.y, d.velocity.length(), flags])
	return data


## Partner: follow the host's herd.
static func apply_states(tree: SceneTree, data: PackedFloat32Array) -> void:
	var deer := herd(tree)
	for i in mini(deer.size(), data.size() / 6):
		var d := deer[i]
		var o := i * 6
		d.puppet = true
		d._sync_pos = Vector3(data[o], data[o + 1], data[o + 2])
		d._sync_yaw = data[o + 3]
		d._sync_speed = data[o + 4]
		var flags := int(data[o + 5])
		if flags & 1 and d.state != DEAD:
			d.health.take_damage(d.health.health, {})
		elif not flags & 1 and d.state == DEAD:
			d.revive_at(d._sync_pos)
		if flags & 2 and not d.skinned:
			d.mark_skinned()


## Every deer, in a fixed order (the same on every machine).
static func herd(tree: SceneTree) -> Array[Deer]:
	var out: Array[Deer] = []
	for n in tree.get_nodes_in_group("wildlife"):
		if n is Deer:
			out.append(n)
	out.sort_custom(func(a: Deer, b: Deer) -> bool: return String(a.name) < String(b.name))
	return out


# ------------------------------------------------------------------ looks

func _face(dir: Vector3, weight: float) -> void:
	if dir.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(weight, 0.0, 1.0))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _animate(delta: float, speed: float) -> void:
	if state == DEAD or model == null:
		return
	_gait += delta * (3.0 + speed * 1.6)
	var swing := clampf(speed / 3.0, 0.0, 1.0) * (0.75 if speed > 4.0 else 0.4)
	for i in _legs.size():  # diagonal pairs together
		var phase := 0.0 if i == 0 or i == 3 else PI
		_legs[i].rotation.x = sin(_gait + phase) * swing
	model.position.y = absf(sin(_gait)) * 0.12 if speed > 4.0 else 0.0  # bounding
	var grazing := state == GRAZE and speed < 0.1
	_head.rotation.x = lerpf(_head.rotation.x, 1.45 if grazing else (-0.3 if state == ALERT else 0.15), minf(1.0, delta * 3.0))


func _build() -> void:
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	var coat := NpcModel.mat(Color(0.55, 0.38, 0.24) if not buck else Color(0.5, 0.34, 0.21), 0.95)
	var pale := NpcModel.mat(Color(0.86, 0.8, 0.7), 0.95)
	var dark := NpcModel.mat(Color(0.12, 0.1, 0.09), 0.9)
	var horn := NpcModel.mat(Color(0.78, 0.72, 0.6), 0.9)
	var p := NpcModel.Parts.new()
	p.box(coat, Vector3(0, 0.98, 0), Vector3(0.44, 0.48, 1.2))  # the body, nose toward +z
	p.box(pale, Vector3(0, 0.74, 0.05), Vector3(0.38, 0.06, 0.9))  # belly
	p.box(coat, Vector3(0, 1.0, -0.55), Vector3(0.4, 0.42, 0.25))  # haunch
	p.box(pale, Vector3(0, 1.08, -0.68), Vector3(0.26, 0.3, 0.04))  # the white rump
	p.box(pale, Vector3(0, 1.12, -0.71), Vector3(0.09, 0.2, 0.06))  # tail
	var body := MeshInstance3D.new()
	body.mesh = p.commit()
	model.add_child(body)
	_head = Node3D.new()  # neck and head swing from the shoulder: down to graze, up to listen
	_head.position = Vector3(0, 1.12, 0.5)
	model.add_child(_head)
	var h := NpcModel.Parts.new()
	h.box(coat, Vector3(0, 0.2, 0.06), Vector3(0.2, 0.5, 0.24), Basis(Vector3.RIGHT, 0.55))  # neck
	var o := Vector3(0, 0.38, 0.2)  # the head, at the top of the neck
	h.box(coat, o + Vector3(0, 0.02, 0.12), Vector3(0.2, 0.2, 0.36))
	h.box(dark, o + Vector3(0, -0.02, 0.31), Vector3(0.1, 0.09, 0.04))  # nose
	h.box(pale, o + Vector3(0, -0.07, 0.18), Vector3(0.14, 0.04, 0.22))  # muzzle
	for s in [-1.0, 1.0]:
		h.box(coat, o + Vector3(s * 0.15, 0.13, 0.0), Vector3(0.16, 0.08, 0.04), Basis(Vector3.BACK, s * 0.4))  # big mule-deer ears
		h.box(dark, o + Vector3(s * 0.1, 0.06, 0.17), Vector3(0.03, 0.04, 0.04))  # eyes
		if buck:
			h.box(horn, o + Vector3(s * 0.08, 0.24, 0.02), Vector3(0.04, 0.26, 0.04), Basis(Vector3.BACK, s * 0.35))
			h.box(horn, o + Vector3(s * 0.17, 0.36, 0.08), Vector3(0.035, 0.035, 0.24), Basis(Vector3.UP, s * 0.3))
			for k in 2:
				h.box(horn, o + Vector3(s * (0.14 + k * 0.05), 0.43, 0.02 + k * 0.1), Vector3(0.03, 0.16, 0.03))
	var head := MeshInstance3D.new()
	head.mesh = h.commit()
	_head.add_child(head)
	for at in [Vector3(-0.14, 0.78, 0.44), Vector3(0.14, 0.78, 0.44), Vector3(-0.14, 0.82, -0.48), Vector3(0.14, 0.82, -0.48)]:
		var hip := Node3D.new()  # legs swing from the shoulder and hip
		hip.position = at
		model.add_child(hip)
		var leg := NpcModel.Parts.new()
		leg.box(coat, Vector3(0, -0.2, 0), Vector3(0.1, 0.42, 0.11))
		leg.box(coat, Vector3(0, -0.56, 0), Vector3(0.06, 0.34, 0.06))
		leg.box(dark, Vector3(0, -0.76, 0.01), Vector3(0.07, 0.06, 0.08))  # hoof
		var mi := MeshInstance3D.new()
		mi.mesh = leg.commit()
		hip.add_child(mi)
		_legs.append(hip)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 1.3, 1.4)
	_shape.shape = box
	_shape.position.y = 0.75
	add_child(_shape)
