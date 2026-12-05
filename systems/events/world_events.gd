extends Node
## WorldEvents autoload: decides when random events happen and keeps track of
## the active ones. Rules so they stay special:
## - at most MAX_ACTIVE at once (no overlapping chaos),
## - at least MIN_GAP seconds of quiet after an event ends,
## - each kind has its own cooldown and never happens twice in a row,
## - only a START_CHANCE per check, and never while a menu is open or the player is dead.

signal event_started(event: WorldEvent)
signal event_ended(event: WorldEvent)

const KINDS := {
	"bet": preload("res://systems/events/kinds/bet_challenge.gd"),
	"deal": preload("res://systems/events/kinds/special_deal.gd"),
	"fight": preload("res://systems/events/kinds/npc_fight.gd"),
	"casino": preload("res://systems/events/kinds/casino_fiesta.gd"),
	"scam": preload("res://systems/events/kinds/scam.gd"),
	"chase": preload("res://systems/events/kinds/chase.gd"),
	"duel": preload("res://systems/events/kinds/street_duel.gd"),
	"caravan": preload("res://systems/events/kinds/golden_caravan.gd"),
	"race": preload("res://systems/events/kinds/horse_race.gd"),
	"ambush": preload("res://systems/events/kinds/outlaw_ambush.gd"),
	"robbery": preload("res://systems/events/kinds/bank_robbery.gd"),
	"rivals": preload("res://systems/events/kinds/rival_hunters.gd"),
	"secret": preload("res://systems/events/kinds/secret_offer.gd"),
	"stakes": preload("res://systems/events/kinds/high_stakes.gd"),
	"theft": preload("res://systems/events/kinds/horse_theft.gd"),
	"brawl": preload("res://systems/events/kinds/saloon_brawl.gd"),
}
const MAX_ACTIVE := 1
const MIN_GAP := 120.0
const CHECK_INTERVAL := 15.0
const START_CHANCE := 0.35
const FIRST_DELAY := 60.0  ## quiet at the start of a session
const HISTORY_SIZE := 30

var enabled := true
var active: Array[WorldEvent] = []
var history: Array[Dictionary] = []  ## {id, title, outcome, time}
var rng := RandomNumberGenerator.new()

var _quiet := FIRST_DELAY  # seconds since the last event ended (counts toward MIN_GAP)
var _check := CHECK_INTERVAL
var _cooldowns := {}  # id -> seconds left
var _last_kind := ""


func _ready() -> void:
	rng.randomize()
	_quiet = MIN_GAP - FIRST_DELAY


func _process(delta: float) -> void:
	step(delta)


## One scheduler step; tests call this to simulate long play sessions quickly.
func step(dt: float) -> void:
	for id in _cooldowns.keys():
		_cooldowns[id] -= dt
	for ev in active.duplicate():
		ev.time_left -= dt
		if ev.outcome == "":
			ev.tick(dt)
		if ev.outcome == "" and ev.time_left <= 0.0:
			ev.timeout()
	if not active.is_empty():
		return
	_quiet += dt
	if not enabled or _quiet < MIN_GAP or _blocked():
		return
	_check -= dt
	if _check > 0.0:
		return
	_check = CHECK_INTERVAL
	if rng.randf() < START_CHANCE:
		start_random()


func start_random() -> WorldEvent:
	var options := []
	var total := 0.0
	for id in KINDS:
		if id == _last_kind or _cooldowns.get(id, 0.0) > 0.0:
			continue
		var ev: WorldEvent = KINDS[id].new()
		_setup(ev, id)
		if ev.can_start(self):
			options.append(ev)
			total += ev.weight
	var roll := rng.randf() * total
	for ev in options:
		roll -= ev.weight
		if roll <= 0.0:
			return _begin(ev)
	return null


## Starts a specific kind now (tests, debug). Ignores timing rules, not MAX_ACTIVE.
func start(id: String, seed := -1) -> WorldEvent:
	if active.size() >= MAX_ACTIVE or not KINDS.has(id):
		return null
	var ev: WorldEvent = KINDS[id].new()
	_setup(ev, id)
	if seed >= 0:
		ev.rng.seed = seed
	if not ev.can_start(self):
		return null
	return _begin(ev)


func end(ev: WorldEvent) -> void:
	if not active.has(ev):
		return
	active.erase(ev)
	_cooldowns[ev.id] = ev.cooldown
	_last_kind = ev.id
	_quiet = 0.0
	_check = CHECK_INTERVAL
	history.append({"id": ev.id, "title": ev.title, "outcome": ev.outcome, "time": Time.get_unix_time_from_system()})
	if history.size() > HISTORY_SIZE:
		history.pop_front()
	if ev.outcome != "ignored":
		Progression.add_stat("events_done")
	event_ended.emit(ev)


func cooldown_left(id: String) -> float:
	return maxf(0.0, _cooldowns.get(id, 0.0))


## Ends everything and forgets timers (tests, loading a save).
func reset() -> void:
	for ev in active.duplicate():
		ev.finish("cancelled")
	history.clear()
	_cooldowns.clear()
	_last_kind = ""
	_quiet = 0.0
	_check = CHECK_INTERVAL


# ---------------------------------------------------------------- helpers for events

## A free NPC of one of `roles` between min_d and max_d metres from the player.
func pick_npc(roles: Array, min_d: float, max_d: float, near: Vector3 = Vector3.INF, exclude: Array = []) -> Node3D:
	var p := Players.local()
	if p == null:
		return null
	var center := p.global_position if near == Vector3.INF else near
	var found := []
	for n in get_tree().get_nodes_in_group("npcs"):
		if n in exclude or n.is_dead() or n.has_meta("event") or n.has_meta("leaving") or n.stay_home or n.shop or not n.visible:
			continue
		if n.state != "routine" or not n.profile.role in roles:
			continue
		var d: float = n.global_position.distance_to(center)
		if d >= min_d and d <= max_d:
			found.append(n)
	return found[rng.randi() % found.size()] if not found.is_empty() else null


func ask(title: String, text: String, options: Array, callback: Callable) -> void:
	var dialogs := get_tree().get_nodes_in_group("choice_dialog")
	if dialogs.is_empty():
		callback.call(-1)
	else:
		dialogs[0].ask(title, text, options, callback)


func _setup(ev: WorldEvent, id: String) -> void:
	ev.id = id
	ev.director = self
	ev.rng.seed = rng.randi()


func _begin(ev: WorldEvent) -> WorldEvent:
	if not ev.start():
		for n in ev.npcs:
			ev.release(n)
		return null
	active.append(ev)
	Notify.push(ev.title, ev.description, Notify.EVENT)
	Sfx.play("event")
	event_started.emit(ev)
	return ev


func _blocked() -> bool:
	var p := Players.local()
	# co-op: only the host rolls events (its NPCs are the ones everybody sees)
	return p == null or p.dead or GameManager.current_menu != null or Coop.is_client()
