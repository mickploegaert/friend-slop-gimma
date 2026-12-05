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
const MOTOR := preload("res://systems/npc/components/npc_motor.gd")
const COMBAT := preload("res://systems/npc/components/npc_combat.gd")
const LOOKS := preload("res://systems/npc/components/npc_looks.gd")
const INTERACTION := preload("res://systems/npc/components/npc_interaction.gd")
const THINK_NEAR := 0.25
const THINK_FAR := 1.0
const FAR_DISTANCE := 50.0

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
var motor: RefCounted  ## NpcMotor: navmesh walking, straight runs, rope/sling, facing
var combat: RefCounted  ## NpcCombat: attacks, the gun, sight, getting hurt/knocked out
var looks: RefCounted  ## NpcLooks: the body, the shirt and its hit flash
var interaction: RefCounted  ## NpcInteraction: talk/shop prompt, hiding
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
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _home_step: RoutineStep

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var body: Node3D = $Body


func _init() -> void:
	voice = VOICE.new(self)
	animator = ANIMATOR.new(self)
	motor = MOTOR.new(self)
	combat = COMBAT.new(self)
	looks = LOOKS.new(self)
	interaction = INTERACTION.new(self)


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
	looks.setup()
	interaction.setup()
	health = Health.new()
	health.name = "Health"
	health.max_health = profile.max_health
	health.head_height = 1.45
	add_child(health)
	health.damaged.connect(combat.on_damaged)
	health.died.connect(combat.on_died)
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
	if has_meta("bolting") and has_node("Mount"):  # a horse thief in the saddle: rides on regardless
		return
	if has_meta("walking_out") and kind != "attacked":  # the Card Shark walking out on you: only a shot at him stops him
		return
	if has_meta("brawling"):  # in a saloon brawl: hit back whoever hit you, mind nothing else
		var grudge: bool = is_instance_valid(threat) and Players.is_player(threat) and not threat.get("dead")
		if kind == "attacked" and who and who != self and not grudge:  # (one who's after a rider stays after him)
			engage(who)
		return
	if kind != "attacked" and who and (who == self or (who.is_in_group("outlaws") and is_in_group("outlaws"))):
		return  # our own side's shooting: no reason to turn on each other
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
	return motor.closest_walkable(p)


func move_to(p: Vector3, run := false) -> void:
	motor.move_to(p, run)


## Walks (or runs) straight to `p`, ignoring the navmesh (cover dashes, trails).
func steer_to(p: Vector3, run := true) -> void:
	motor.steer_to(p, run)


func stop() -> void:
	motor.stop()


func arrived() -> bool:
	return motor.arrived()


func idle(_dt: float) -> void:
	if randf() < 0.004 and not profile.lines_idle.is_empty():
		say_random(profile.lines_idle, Color(0.85, 0.85, 0.85))


func face(target: Node3D, seconds := 0.6) -> void:
	motor.face(target, seconds)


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
	return combat.can_see(target)


func attack(target: Node3D) -> void:
	combat.attack(target)


func weapon_shown() -> bool:
	return combat.weapon_shown()


func show_weapon(on: bool) -> void:
	combat.show_weapon(on)


func set_hidden(on: bool) -> void:
	interaction.set_hidden(on)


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
	return combat.kind()


const GUN_REACH := 14.0  ## shooting distance for someone handed a gun their profile doesn't carry
const PERCH_REACH := 28.0  ## a rifleman up on a ledge reaches further


## How close this NPC has to be to hit: their profile's reach, unless an event
## or a bounty handed them a gun (outlaws are "criminal" brawlers by profile).
func attack_reach() -> float:
	var k := combat_kind()
	var reach := profile.attack_range if k == profile.combat else (GUN_REACH if k == NpcProfile.Combat.RANGED else 1.7)
	if k == NpcProfile.Combat.RANGED:
		reach = maxf(reach, GUN_REACH)
		if has_meta("perch"):
			reach = PERCH_REACH
	return reach


func is_dead() -> bool:
	return health != null and health.is_dead()


# ---------------------------------------------------------------- motor + animation

func _physics_process(delta: float) -> void:
	if is_dead() or _hidden or puppet:
		return
	motor.step(delta)


func _animate(delta: float) -> void:
	animator.animate(delta)


## Reach out with the right arm (dealing a card, pushing chips). Negative = forward.
func gesture(angle := -1.2, seconds := 0.35) -> void:
	animator.gesture(angle, seconds)


func respawn() -> void:
	combat.respawn()


func _set_interactable(on: bool, message := "") -> void:
	interaction.set_enabled(on, message)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
