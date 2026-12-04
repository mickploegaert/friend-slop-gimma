extends CharacterBody3D
## NPC of San Cordoba. Personality and role come from `profile` (NpcProfile);
## what it is doing right now is one behaviour module (systems/npc/behaviors).
## Performance: behaviours think a few times per second (staggered, slower when
## far from the player); events reach the NPC through NpcDirector, no scanning.

const BEHAVIORS := {
	"routine": preload("res://systems/npc/behaviors/routine.gd"),
	"talk": preload("res://systems/npc/behaviors/talk.gd"),
	"flee": preload("res://systems/npc/behaviors/flee.gd"),
	"cower": preload("res://systems/npc/behaviors/cower.gd"),
	"call_help": preload("res://systems/npc/behaviors/call_help.gd"),
	"respond": preload("res://systems/npc/behaviors/respond.gd"),
	"attack": preload("res://systems/npc/behaviors/attack.gd"),
	"scripted": preload("res://systems/npc/behaviors/scripted.gd"),
	"guard": preload("res://systems/npc/behaviors/guard.gd"),
	"travel": preload("res://systems/npc/behaviors/travel.gd"),
}
const VOICE := preload("res://systems/npc/components/npc_voice.gd")
const ANIMATOR := preload("res://systems/npc/components/npc_animator.gd")
const THINK_NEAR := 0.25
const THINK_FAR := 1.0
const FAR_DISTANCE := 50.0
const GUN_PATH := "res://world/weapons/pistol.tscn"

@export var profile: NpcProfile
@export var npc_id := ""  ## stable id for missions/bounties (NpcDirector.find_npc); empty = the node name
@export var npc_name := ""  ## empty = random from the profile
@export var lines: PackedStringArray = []  ## own talk lines; empty = the profile's
@export var shirt_color := Color(0, 0, 0, 0)  ## alpha 0 = the profile's
@export var shop: ShopData
@export var respawn_time := 45.0
@export var stay_home := false  ## named characters: ignore the routine, stay at their spot
@export var outfit := ""  ## "dealer": white shirt front, waistcoat and bow tie

var health: Health
var state := ""
var behavior: NpcBehavior
var threat: Node3D
var help_called := false
var pose := ""  # "", cower, phone
var voice: RefCounted  ## NpcVoice component: barks and E-dialogue (A1 split)
var animator: RefCounted  ## NpcAnimator component: walk cycle, poses, gestures (A1 split)
## The last thing this NPC said (read by tests).
var last_bark: String:
	get:
		return voice.last_bark if voice else ""
var home: Vector3
var far := false
var thinks := 0  # brain ticks so far (performance tests)
var combat_override := -1  ## NpcProfile.Combat for this NPC only (events); -1 = the profile's
var speed_mult := 1.0
var rest_behavior := "routine"  ## what a fight or scare ends in ("guard" for outlaw sentries)
var _steer := Vector3.INF  ## steer_to() target: walk straight there, no navmesh
var route := PackedVector3Array()  ## "travel": waypoints still to go
var route_index := 0
var arrive_behavior := "guard"  ## what "travel" turns into at the end of the route
var lead: Node3D  ## a captive on a rope: walks straight after this node (no navmesh needed)
var _slung_on: Node3D  ## the horse a captive is slung over while their captor rides
var puppet := false  ## co-op client: the host runs this NPC, we only show it (Coop moves it)

var _behaviors := {}
var _think := 0.0
var _moving := false
var _speed := 1.4
var _face: Node3D
var _face_time := 0.0
var _threat_pos := Vector3.ZERO
var _calm_at := 0.0
var _greet_at := -30.0
var _aim_warned_at := -30.0
var _crowded := 0.0
var _size := 1.0  ## body height factor from the look
var _gun: Node3D
var _hidden := false
var _layer := 1
var _shirt: StandardMaterial3D
var _flinch: Tween
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _home_step: RoutineStep

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var body: Node3D = $Body


func _init() -> void:
	voice = VOICE.new(self)
	animator = ANIMATOR.new(self)


func _ready() -> void:
	if get_tree().root.has_meta("building"):
		set_process(false)
		set_physics_process(false)
		return  # inside the world builder (navmesh bake): don't touch the scene
	add_to_group("npcs")
	if npc_id == "":
		npc_id = String(name)
	NpcDirector.register(self)
	if profile == null:
		profile = NpcProfile.new()
	home = global_position
	if npc_name == "":
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(global_position)  # stable name per placement
		npc_name = profile.names[rng.randi() % profile.names.size()]
	_layer = collision_layer
	_think = randf() * THINK_NEAR  # stagger NPCs across frames
	_setup_looks()
	_setup_interaction()
	health = Health.new()
	health.name = "Health"
	health.max_health = profile.max_health
	health.head_height = 1.45
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	set_behavior("routine")


# ---------------------------------------------------------------- brain

func set_behavior(name: String) -> void:
	if name == state and behavior:
		return
	if behavior:
		behavior.exit(self)
	if not _behaviors.has(name):
		_behaviors[name] = BEHAVIORS[name].new()
	state = name
	behavior = _behaviors[name]
	behavior.time = 0.0
	behavior.enter(self)


func _process(delta: float) -> void:
	if is_dead():
		return
	if puppet:
		_animate(delta)
		return
	_think -= delta
	if _think > 0.0:
		_animate(delta)
		return
	var p := Players.nearest(global_position)
	far = p != null and global_position.distance_to(p.global_position) > FAR_DISTANCE
	var dt := (THINK_FAR if far else THINK_NEAR) - _think
	_think = THINK_FAR if far else THINK_NEAR
	thinks += 1
	if not far and p:
		_react_to_player(p, dt)
	behavior.time += dt
	var next := behavior.tick(self, dt)
	if next != "":
		set_behavior(next)
	_animate(delta)


## Something happened nearby (NpcDirector.report) or to us ("attacked").
func perceive(event: Dictionary) -> void:
	if is_dead() or _hidden and event.kind != "attacked":
		return
	var who: Node3D = event.get("instigator") if is_instance_valid(event.get("instigator")) else null
	var kind: String = event.kind
	if profile.responder:
		if Players.is_player(who):
			if kind == "threat" and Time.get_ticks_msec() / 1000.0 - _aim_warned_at > 6.0:
				_aim_warned_at = Time.get_ticks_msec() / 1000.0
				say_random(profile.lines_weapon, Color(0.6, 0.8, 1), true)  # first a warning
			else:
				engage(who)
		return
	if profile.aggressive:
		if kind == "attacked" or kind == "threat" or (kind != "fight" and global_position.distance_to(event.position) < 12.0):
			engage(who)
		return
	if profile.bravery >= 0.95 and kind != "attacked":
		say_random(profile.lines_calm, Color(0.8, 1, 0.8), true)  # the island has seen worse
		return
	threat = who
	_threat_pos = event.position
	_calm_at = _now() + profile.calm_time
	if kind == "threat" and state == "routine":
		say_random(profile.lines_weapon, Color(1, 0.8, 0.5), true)
	if state in ["flee", "cower", "call_help"]:
		return
	if profile.calls_help and not help_called:
		set_behavior("call_help")
	elif profile.bravery < 0.5 or kind in ["attacked", "murder"]:
		set_behavior("flee")
	else:
		set_behavior("cower")


## Fight `target` if we can fight, otherwise run.
func engage(target: Node3D) -> void:
	if target == null or is_dead():
		return
	threat = target
	_threat_pos = target.global_position
	_calm_at = _now() + profile.calm_time
	set_behavior("attack" if combat_kind() != NpcProfile.Combat.NONE else "flee")


## Called by NpcDirector for police/guards.
func respond(position: Vector3, target: Node3D) -> void:
	threat = target
	_threat_pos = position
	set_behavior("respond")


func _react_to_player(p: Node3D, dt: float) -> void:
	var d := global_position.distance_to(p.global_position)
	if d > 8.0 or _hidden:
		_crowded = 0.0
		return
	var now := _now()
	# a gun pointed at me?
	var holder: WeaponHolder = p.get("weapons")
	if holder and holder.current and not holder.current.is_melee() and d < 7.0 and now - _aim_warned_at > 4.0:
		var cam: Camera3D = p.camera
		var to_me := (global_position + Vector3(0, 1.2, 0) - cam.global_position).normalized()
		if -cam.global_basis.z.dot(to_me) > 0.97:
			if not profile.responder:
				_aim_warned_at = now
			perceive({"kind": "threat", "position": p.global_position, "instigator": p})
			return
	if state != "routine":
		return
	if d < 3.2 and now - _greet_at > 25.0:
		_greet_at = now
		face(p, 2.5)
		if randf() < profile.greet_chance:
			say_random(profile.lines_greet)
	if profile.aggressive:
		_crowded = _crowded + dt if d < 2.5 else maxf(0.0, _crowded - dt)
		if _crowded > 1.5 and _crowded - dt <= 1.5:
			say_random(profile.lines_angry, Color(1, 0.5, 0.3), true)
		if _crowded > 4.0:
			engage(p)


# ---------------------------------------------------------------- used by behaviours

func current_step() -> RoutineStep:
	if stay_home:
		if _home_step == null:
			_home_step = RoutineStep.new()
		return _home_step
	return profile.step_at(NpcDirector.hour())


func place_point(tag: String, radius: float) -> Vector3:
	if tag == "@home" and radius <= 0.0:
		return home  # exactly the placed spot, even if the navmesh is eroded there
	var base := home
	if tag != "@home":
		var spots: Array = NpcDirector.places(tag)
		if not spots.is_empty():
			base = spots[randi() % spots.size()]
	if radius > 0.0:
		base += Vector3(randf_range(-radius, radius), 0, randf_range(-radius, radius))
	return closest_walkable(base)


func closest_walkable(p: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_regions(map).is_empty():
		return p
	return NavigationServer3D.map_get_closest_point(map, p)


func move_to(p: Vector3, run := false) -> void:
	_steer = Vector3.INF
	if global_position.distance_to(p) < 0.6:
		stop()  # already there
		return
	agent.target_position = p
	_speed = (profile.run_speed if run else profile.walk_speed) * speed_mult
	_moving = true
	_stuck = 0.0


## Walks (or runs) straight to `p`, ignoring the navmesh: for short dashes the
## caller has checked are clear (cover). arrived() turns true on getting there.
func steer_to(p: Vector3, run := true) -> void:
	_moving = false
	_stuck = 0.0
	_steer = p
	_speed = (profile.run_speed if run else profile.walk_speed) * speed_mult


func stop() -> void:
	_moving = false
	_steer = Vector3.INF
	velocity.x = 0.0
	velocity.z = 0.0


func arrived() -> bool:
	return not _moving and _steer == Vector3.INF


func idle(_dt: float) -> void:
	if randf() < 0.004 and not profile.lines_idle.is_empty():
		say_random(profile.lines_idle, Color(0.85, 0.85, 0.85))


func face(target: Node3D, seconds := 0.6) -> void:
	_face = target
	_face_time = seconds


func threat_position() -> Vector3:
	return threat.global_position if is_instance_valid(threat) else _threat_pos


func is_calm() -> bool:
	return _now() >= _calm_at


func target_alive() -> bool:
	if not is_instance_valid(threat):
		return false
	var h := Health.find_on(threat)
	return h != null and not h.is_dead()


## One raycast, only when a behaviour asks (not per frame).
func can_see(target: Node3D) -> bool:
	var from := global_position + Vector3(0, 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == target


func attack(target: Node3D) -> void:
	var h := Health.find_on(target)
	if h == null:
		return
	var info := {"source": self, "direction": (target.global_position - global_position).normalized(), "cause": profile.id}
	if combat_kind() == NpcProfile.Combat.MELEE:
		Sfx.play("swing", 0.1)
		_punch()
		if randf() < 0.8:
			Combat.hit(target, profile.damage, info)
			Sfx.play("melee_hit", 0.1)
		return
	# ranged: hit chance drops with distance
	Sfx.play("shot_pistol", 0.1)
	var muzzle := _gun.get_node("Muzzle") as Node3D if _gun else null
	if muzzle:
		WeaponFx.muzzle_flash(muzzle, 0.25)
	var dist := global_position.distance_to(target.global_position)
	var chance := profile.accuracy * clampf(1.2 - dist / 30.0, 0.2, 1.0)
	var aim := target.global_position + Vector3(0, 1.2, 0)
	if randf() < chance:
		Combat.hit(target, profile.damage, info)
	else:
		aim += Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 1.0), randf_range(-1.5, 1.5))
	WeaponFx.tracer(get_tree(), muzzle.global_position if muzzle else global_position + Vector3(0, 1.4, 0), aim)
	NpcDirector.report("gunshot", global_position, self, 25.0)


func weapon_shown() -> bool:
	return _gun != null and _gun.visible


func show_weapon(on: bool) -> void:
	if combat_kind() != NpcProfile.Combat.RANGED:
		return
	if on and _gun == null:
		_gun = (load(GUN_PATH) as PackedScene).instantiate()
		_gun.position = Vector3(0.32, 1.25, 0.3)
		_gun.rotation.y = PI
		_gun.scale = Vector3.ONE * 1.3
		for hand in ["Hand", "SupportHand"]:  # the viewmodel hands; the NPC has its own arms
			if _gun.has_node(hand):
				_gun.get_node(hand).visible = false
		body.add_child(_gun)
	if _gun:
		_gun.visible = on


func set_hidden(on: bool) -> void:
	if on == _hidden:
		return
	_hidden = on
	visible = not on
	collision_layer = 0 if on else _layer
	_set_interactable(not on, tr("%s isn't here right now.") % npc_name)


## Chatter (greetings, idle) is throttled; important reactions pass with force.
func say(text: String, color := Color.WHITE, force := false) -> void:
	voice.say(text, color, force)


func say_random(pool: PackedStringArray, color := Color.WHITE, force := false) -> void:
	voice.say_random(pool, color, force)


## What we say when the player presses E: depends on our mood.
func dialogue_line() -> String:
	return voice.dialogue_line()


func display_name() -> String:
	return "%s (%s)" % [npc_name, profile.title.to_lower()] if profile.title != "" else npc_name


func combat_kind() -> int:
	return combat_override if combat_override >= 0 else profile.combat


func is_dead() -> bool:
	return health != null and health.is_dead()


# ---------------------------------------------------------------- motor + animation

func _physics_process(delta: float) -> void:
	if is_dead() or _hidden or puppet:
		return
	var v := Vector3.ZERO
	var horse: Node3D = lead.get("mount") if is_instance_valid(lead) else null
	if horse != _slung_on:
		_sling(horse)
	if _slung_on:  # thrown over the hunter's horse, behind the saddle
		global_transform = Transform3D(_slung_on.global_basis * Basis(Vector3(0, 0, 1), PI / 2),
			_slung_on.global_transform * Vector3(0.9, 1.3, -0.6))
		return
	if is_instance_valid(lead):  # led on a rope: keep a couple of metres behind
		var pull := lead.global_position - global_position
		pull.y = 0.0
		var gap := pull.length()
		if gap > 20.0:  # left behind (the rider galloped off): dragged along
			global_position = lead.global_position - pull.normalized() * 3.0
			reset_physics_interpolation()
		elif gap > 2.6:
			v = pull.normalized() * (4.5 if gap > 6.0 else 1.8)
	elif _steer != Vector3.INF:  # straight run (to cover): no path, just go
		var to := _steer - global_position
		to.y = 0.0
		if to.length() < 0.45:
			_steer = Vector3.INF
		else:
			v = to.normalized() * _speed
			_stuck = _stuck + delta if global_position.distance_to(_last_pos) < _speed * delta * 0.25 else 0.0
			if _stuck > 1.2:
				_steer = Vector3.INF
	elif _moving:
		if agent.is_navigation_finished():
			_moving = false
		else:
			var to := agent.get_next_path_position() - global_position
			to.y = 0.0
			if to.length() > 0.05:
				v = to.normalized() * _speed
			# stuck (blocked by the player, a bad path): give up, the behaviour picks again
			_stuck = _stuck + delta if global_position.distance_to(_last_pos) < _speed * delta * 0.25 else 0.0
			if _stuck > 1.5:
				_moving = false
	_last_pos = global_position
	velocity.x = v.x
	velocity.z = v.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	if v.length() > 0.1 or velocity.y != 0.0 or not is_on_floor():
		move_and_slide()
	var look := v
	_face_time -= delta
	if look.length() < 0.1 and _face_time > 0.0 and is_instance_valid(_face):
		look = _face.global_position - global_position
	if Vector2(look.x, look.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), 1.0 - exp(-10.0 * delta))


## Put a rope-led captive over `horse`'s back (null: lift them down again).
func _sling(horse: Node3D) -> void:
	if _slung_on and is_instance_valid(_slung_on):
		remove_collision_exception_with(_slung_on)
	if horse:
		add_collision_exception_with(horse)
		if is_instance_valid(lead) and lead is PhysicsBody3D:
			add_collision_exception_with(lead)
	elif _slung_on:  # lifted down behind the horse, back on their feet
		var off: Vector3 = _slung_on.global_transform * Vector3(0, 0, -2.2) if is_instance_valid(_slung_on) else global_position
		global_transform = Transform3D(Basis(Vector3.UP, rotation.y), off + Vector3(0, 0.1, 0))
		if is_instance_valid(lead) and lead is PhysicsBody3D:
			remove_collision_exception_with(lead)
		reset_physics_interpolation()
	_slung_on = horse
	velocity = Vector3.ZERO


func _animate(delta: float) -> void:
	animator.animate(delta)


## Reach out with the right arm (dealing a card, pushing chips). Negative = forward.
func gesture(angle := -1.2, seconds := 0.35) -> void:
	animator.gesture(angle, seconds)


func _punch() -> void:
	var arm := body.get_node_or_null("ArmR") as Node3D
	if arm:
		var t := create_tween()
		t.tween_property(arm, "rotation:x", -1.6, 0.08)
		t.tween_property(arm, "rotation:x", 0.0, 0.2)


# ---------------------------------------------------------------- health

func _on_damaged(amount: int, info: Dictionary) -> void:
	if is_dead():
		return
	Sfx.play("npc_hurt", 0.15)
	var text: String = "HEADSHOT!" if info.get("headshot", false) else "AU!"
	WeaponFx.float_text(get_tree(), global_position + Vector3(0, 2.1, 0), "%s  -%d" % [text, amount], Color(1, 0.85, 0.3))
	_flash()
	var src: Node3D = info.get("source") if is_instance_valid(info.get("source")) else null  # the shooter may be gone
	NpcDirector.report("assault", global_position, src, 18.0)
	perceive({"kind": "attacked", "position": src.global_position if src else global_position, "instigator": src})


func _on_died(info: Dictionary) -> void:
	if _flinch:
		_flinch.kill()
	_shirt.emission_enabled = false
	if behavior:
		behavior.exit(self)
	state = "dead"
	behavior = null
	stop()
	Sfx.play("death", 0.1)
	WeaponFx.float_text(get_tree(), global_position + Vector3(0, 2.0, 0), "%s is knock-out" % npc_name, Color(1, 0.4, 0.4))
	var by: Node3D = info.get("source") if is_instance_valid(info.get("source")) else null
	NpcDirector.report("murder", global_position, by, 25.0)
	NpcDirector.npc_knocked_out.emit(self, by)
	collision_layer = 0
	_set_interactable(false, "%s ligt even uit te rusten." % npc_name)
	var away: Vector3 = info.get("direction", -global_basis.z)
	away = global_basis.inverse() * Vector3(away.x, 0, away.z).normalized()
	create_tween().tween_property(body, "rotation", Vector3(away.z * PI / 2, 0, -away.x * PI / 2), 0.45) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# a connection (unlike an await) is dropped safely if we are freed meanwhile
	get_tree().create_timer(respawn_time).timeout.connect(respawn)


func respawn() -> void:
	if not is_dead():
		return
	body.rotation = Vector3.ZERO
	global_position = home
	health.revive()
	collision_layer = _layer
	_set_interactable(true)
	threat = null
	help_called = false
	set_behavior("routine")
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash() -> void:
	if _flinch:
		_flinch.kill()
	_shirt.emission_enabled = true
	_shirt.emission = Color(1, 0.1, 0.1)
	_flinch = create_tween()
	_flinch.tween_property(_shirt, "emission_energy_multiplier", 0.0, 0.3).from(2.0)


# ---------------------------------------------------------------- setup

func _setup_looks() -> void:
	_shirt = StandardMaterial3D.new()
	_shirt.roughness = 0.85
	var look: Dictionary = NpcModel.make_look(profile, hash(npc_name + String(name)), shirt_color, outfit)
	NpcModel.build(body, look, _shirt)
	_size = look.height
	body.scale = Vector3.ONE * _size


func _setup_interaction() -> void:
	if shop:
		var counter := ShopCounter.new()
		counter.shop = shop
		var talk := $Talk
		remove_child(talk)  # only one Interactable per collider
		talk.queue_free()
		add_child(counter)
	else:
		$Talk.npc_name = display_name()


func _set_interactable(on: bool, message := "") -> void:
	for c in get_children():
		if c is Interactable:
			c.enabled = on
			if message != "":
				c.disabled_message = message


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
