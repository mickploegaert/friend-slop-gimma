extends Node
## Bounties autoload: the wanted posters, the one bounty you are working, and
## the hand-in at the sheriff (GDD core loop).
##
##   accept(id)    take a poster: the outlaw (and gang) appear at an outlaw camp
##   target        the outlaw NPC while the hunt is on
##   status        "", "hunting", "captured" (hogtied, alive) or "killed"
##   claim()       at the sheriff/bounty office: pays out, fame + honour
##
## Alive capture: wear the outlaw down below `SURRENDER_HEALTH` and they throw
## their hands up; press E to hogtie them. Shooting them dead pays less and
## costs honour (the Hero / Outlaw axis of the reputation tiers).

signal changed
signal lead_changed  ## the compass marker moved (a clue, rumour or sighting)
signal lead_found(pos: Vector3, radius: float)  ## a lead found here (co-op shares it with the posse)
signal clues_laid(fire: Vector3, prints: Vector3, hideout: Vector3, witness_id: String)  ## co-op builds them on clients
signal claimed(bounty: BountyData, alive: bool, paid: int)

const DIR := "res://data/bounties/"
const SURRENDER_HEALTH := 0.3
const HIDEOUT_NAMES := {"SilverMine": "the old silver mine", "DryGulchRanch": "the Dry Gulch ranch",
	"OutlawCamp": "the outlaw camp", "BlackstoneCanyon": "Blackstone Canyon"}

var posters: Array[BountyData] = []
var active: BountyData
var status := ""
var target: Node3D
var gang: Array[Node3D] = []
var completed: Dictionary = {}  ## id -> "alive" / "dead"
var lead := Vector3.INF  ## where you reckon the target is (compass marker); INF = no lead yet
var lead_radius := 0.0  ## how sure: metres of guesswork round `lead`
var clues: Array[Node3D] = []  ## campfire + tracks laid for this hunt
var witness: Node3D  ## a townsperson who saw the target ride out
var hideout_pos := Vector3.INF  ## where the target is headed / holed up (clues point here)
var travel_chance := 0.35  ## a target may still be on the trail out to the hideout (tests set 0 / 1)
var honor := 0  ## + brought in alive, - killed; names the 500 fame tier Hero or Outlaw


func _ready() -> void:
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			var b := load(DIR + f.trim_suffix(".remap")) as BountyData
			if b:
				posters.append(b)
	posters.sort_custom(func(a: BountyData, b: BountyData) -> bool: return a.reward < b.reward)


func find(id: String) -> BountyData:
	for b in posters:
		if b.id == id:
			return b
	return null


func available() -> Array[BountyData]:
	return posters.filter(func(b: BountyData) -> bool: return not completed.has(b.id) and b != active)


## Takes a poster and puts the outlaw at a camp. Returns false if busy.
func accept(id: String) -> bool:
	var b := find(id)
	if b == null or active != null or completed.has(id):
		return false
	var camp := _camp(b)
	if camp == null:
		return false
	active = b
	status = "hunting"
	target = _spawn_outlaw(camp, b, b.target_name, 0, true)
	for i in range(1, mini(b.danger, 4)):
		gang.append(_spawn_outlaw(camp, b, tr("%s's gang") % b.target_name, i, false))
	_lay_clues(target.home)
	if randf() < travel_chance and _send_on_the_trail(target, camp):
		Notify.push(tr("Bounty accepted"), tr("%s - riding out to %s right now. Catch them on the trail!") % [b.target_name, destination()], Notify.INFO)
	else:
		Notify.push(tr("Bounty accepted"), tr("%s - last seen %s") % [b.target_name, b.hint], Notify.INFO)
	changed.emit()
	return true


## Hand in at the sheriff. Returns the money paid (0 = nothing to claim).
func claim() -> int:
	if active == null or status not in ["captured", "killed"]:
		return 0
	var alive := status == "captured"
	var paid := active.alive_reward() if alive else active.dead_reward()
	paid = roundi(paid * (1.0 + HunterCamp.reward_bonus()))  # camp trophy wall
	Economy.earn(paid, tr("Bounty: %s") % active.target_name, "bounty")
	Progression.add_reputation(active.fame if alive else active.fame / 2, tr("Bounty brought in"))
	honor += 1 if alive else -1
	Factions.on_bounty(alive)
	completed[active.id] = "alive" if alive else "dead"
	var b := active
	_clear()
	claimed.emit(b, alive, paid)
	changed.emit()
	return paid


func abandon() -> void:
	if active:
		Notify.push(tr("Bounty dropped"), active.target_name, Notify.BAD)
	_clear()
	changed.emit()


func hogtie() -> bool:
	if status != "hunting" or target == null or not target.get_meta("surrendered", false):
		return false
	status = "captured"
	target.say(tr("Alright, alright! I'll come quiet."), Color(1, 0.9, 0.6), true)
	target.set_meta("hogtied", true)
	target.pose = "cower"
	target.lead = Players.nearest(target.global_position)  # follows you on the rope
	Notify.push(tr("Outlaw hogtied"), tr("They follow you on the rope. Collect $%d at the sheriff's board.") % active.alive_reward(), Notify.GOOD)
	_set_target_prompt(tr("Hogtied - collect at the sheriff"), false)
	changed.emit()
	return true


## E on a surrendered target: hogtie, or - if they're the bribing kind - choose.
func _capture_pressed() -> void:
	if active == null or active.bribe <= 0:
		hogtie()
		return
	var dialogs := get_tree().get_nodes_in_group("choice_dialog")
	if dialogs.is_empty():
		hogtie()
		return
	var b := active
	dialogs[0].ask(b.target_name, tr("\"$%d in gold. Nobody needs to know. Just let me ride.\"") % b.bribe,
		[tr("Hogtie him"), tr("Take the $%d") % b.bribe], func(choice: int) -> void:
			if active != b:
				return
			if choice == 0:
				hogtie()
			elif choice == 1:
				take_bribe())


## A corrupt target paid you off (GDD: corrupt targets bribe). Money now, but
## honour and the law's trust drop, the outlaws like you more, and the poster
## counts as done ("bribed") - it never comes back.
func take_bribe() -> int:
	if active == null or status != "hunting" or active.bribe <= 0 or target == null or not target.get_meta("surrendered", false):
		return 0
	var b := active
	var paid := b.bribe
	Economy.earn(paid, tr("Bribe from %s") % b.target_name, "bribe")
	honor -= 2
	Factions.change(Factions.OUTLAWS, 3)
	Factions.change(Factions.LAW, -2)
	completed[b.id] = "bribed"
	_clear()
	Notify.push(tr("You let %s ride") % b.target_name, tr("$%d richer. The law won't forget.") % paid, Notify.BAD)
	changed.emit()
	return paid


## The finale: every poster done. Shows the ending your choices earned.
func all_done() -> bool:
	return not posters.is_empty() and completed.size() >= posters.size()


func finale() -> String:
	var e: Array = Factions.ENDINGS[Factions.ending()]
	Notify.push(tr(e[0]), tr(e[1]), Notify.GOLD)
	return Factions.ending()


## Fame tier name (GDD reputation: the 500 tier is named by alignment).
func title() -> String:
	var fame: int = Progression.reputation
	if fame >= 500:
		return tr("Hero of Red Creek") if honor >= 0 else tr("Notorious Outlaw")
	if fame >= 250:
		return tr("Seasoned Hunter")
	if fame >= 100:
		return tr("Known Gun")
	return tr("Drifter")


func save_data() -> Dictionary:
	return {"completed": completed, "honor": honor}


func load_data(d: Dictionary) -> void:
	completed = d.get("completed", {})
	honor = int(d.get("honor", 0))


## A lead from a clue, a rumour or a sighting: the compass marks `p`, give or
## take `radius` metres (the marker sits somewhere in that circle, not on the
## dot - a cold campfire is a hint, not a map).
func set_lead(p: Vector3, radius: float) -> void:
	if status != "hunting":
		return
	var a := randf() * TAU
	lead = p + Vector3(cos(a), 0.0, sin(a)) * randf() * radius * 0.6
	lead_radius = radius
	lead_changed.emit()
	lead_found.emit(lead, radius)


## A partner's lead (co-op): taken as it is, not passed on again.
func take_shared_lead(p: Vector3, radius: float) -> void:
	lead = p
	lead_radius = radius
	lead_changed.emit()


## What the witness says when you talk to them.
func witness_line() -> String:
	if active == null or status != "hunting" or hideout_pos == Vector3.INF or not is_instance_valid(witness):
		return ""
	var to: Vector3 = hideout_pos - witness.global_position
	set_lead(hideout_pos, 40.0)
	return tr("%s? Rode out of here this morning, headed %s. Toward %s, I'd wager.") % [active.target_name, RedCreekTown.compass(to), destination()]


## True while the target is still out on the trail ("travel").
func on_the_move() -> bool:
	return is_instance_valid(target) and target.route_index < target.route.size() and target.route.size() > 0


## Where the active target is headed / holed up ("the old silver mine").
func destination() -> String:
	return tr(HIDEOUT_NAMES.get(active.hideout, "their hideout")) if active else ""


# ------------------------------------------------------------------ internals
## Clues for the hunt (GDD §4): a cold campfire off the trail to the hideout,
## prints leading on from it, and a townsperson who saw the target ride out.
func _lay_clues(home: Vector3) -> void:
	var region := get_tree().get_first_node_in_group("world_region")
	if region == null or not region.has_method("trail_to"):
		return
	var trail: Array = region.trail_to(home)
	var a: Vector3 = trail[0]
	var e: Vector3 = trail[1]
	var side: Vector3 = (e - a).cross(Vector3.UP).normalized() * (7.0 if randf() < 0.5 else -7.0)
	var fire_pos: Vector3 = a.lerp(e, randf_range(0.55, 0.75)) + side
	var on: Vector3 = home - fire_pos
	on.y = 0.0
	var prints_pos: Vector3 = fire_pos + on.normalized() * 2.5
	var folks := get_tree().get_nodes_in_group("npcs").filter(_could_witness)
	var witness_id: String = folks[randi() % folks.size()].npc_id if not folks.is_empty() else ""
	build_clues(fire_pos, prints_pos, home, witness_id)
	clues_laid.emit(fire_pos, prints_pos, home, witness_id)


func _could_witness(n: Node) -> bool:
	return n.profile != null and n.profile.role in [NpcProfile.Role.RESIDENT, NpcProfile.Role.TOURIST] \
		and not n.is_in_group("outlaws") and n.shop == null and n.npc_id != ""


## Puts the clues in the world (the host's own, or the host's sent to a co-op partner).
func build_clues(fire_pos: Vector3, prints_pos: Vector3, hideout: Vector3, witness_id: String) -> void:
	_clear_clues()
	var region := get_tree().get_first_node_in_group("world_region")
	if region == null:
		return
	hideout_pos = hideout
	for k in [["campfire", fire_pos], ["tracks", prints_pos]]:
		var c := TrackClue.new()
		c.kind = k[0]
		c.points_to = hideout
		region.add_child(c)
		c.global_position = k[1]
		clues.append(c)
	witness = NpcDirector.find_npc(witness_id) if witness_id != "" else null
	if witness:
		witness.set_meta("witness", true)


## Puts the target on the trail from town towards its camp: it starts a stretch
## out of town and travels the rest (Phase 4 "travel"). False if this map has
## no trails (the island).
func _send_on_the_trail(npc: Node3D, camp: Node3D) -> bool:
	var region := get_tree().get_first_node_in_group("world_region")
	if region == null or not region.has_method("trail_from"):
		return false
	var home: Vector3 = npc.home
	var trail: Array = region.trail_to(home)
	var start: Vector3 = (trail[0] as Vector3).lerp(trail[1], randf_range(0.15, 0.35))
	npc.global_position = start + Vector3(0, 0.4, 0)
	npc.reset_physics_interpolation()
	npc.route = PackedVector3Array([trail[1], home]) if (trail[1] as Vector3).distance_to(home) > 15.0 else PackedVector3Array([home])
	npc.route_index = 0
	npc.arrive_behavior = npc.rest_behavior  # the leader goes back to their usual at the hideout
	npc.home = home
	npc.set_behavior("travel")
	return camp != null
func _camp(b: BountyData = null) -> Node3D:
	var camps := get_tree().get_nodes_in_group("bounty_camps")
	for c in camps:
		if b and c.name == b.hideout:
			return c as Node3D
	return camps[randi() % camps.size()] as Node3D if not camps.is_empty() else null


func _spawn_outlaw(camp: Node3D, b: BountyData, display: String, index: int, leader: bool) -> Node3D:
	var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	npc.profile = WesternBarks.profile("criminal")
	npc.npc_name = display
	npc.npc_id = "bounty_%s_%d" % [b.id, index]
	npc.stay_home = true
	npc.respawn_time = 1.0e9  # outlaws don't come back
	npc.lines = b.taunts if leader else PackedStringArray([tr("Keep walkin', stranger.")])
	var marker := camp.get_node_or_null("Spawn%d" % index) as Node3D
	camp.get_parent().add_child(npc)
	npc.global_position = marker.global_position if marker else camp.global_position + Vector3(index * 2.0, 0.1, 0)
	npc.home = npc.global_position  # _ready ran before the move: post them at the camp, not where they were built
	npc.combat_override = NpcProfile.Combat.RANGED
	npc.health.max_health = b.health if leader else 60 + b.danger * 10
	npc.health.revive()
	npc.add_to_group("outlaws")
	if not leader:  # the gang stands watch round the camp and shoots on sight
		npc.rest_behavior = "guard"
		npc.set_behavior("guard")
	if leader:
		npc.add_to_group("bounty_targets")
		npc.health.damaged.connect(_on_target_damaged)
		npc.health.died.connect(_on_target_died)
	return npc


func _on_target_damaged(_amount: int, info: Dictionary) -> void:
	if target == null or status != "hunting" or target.get_meta("surrendered", false):
		return
	var h: Health = target.health
	if h.health > 0 and float(h.health) / h.max_health <= SURRENDER_HEALTH and not info.get("headshot", false):
		target.set_meta("surrendered", true)
		target.set_behavior("scripted")
		target.stop()
		target.pose = "cower"
		var lines := active.surrender_lines if not active.surrender_lines.is_empty() else PackedStringArray([tr("Don't shoot! I give up!")])
		target.say(lines[randi() % lines.size()], Color(1, 0.9, 0.6), true)
		_set_target_prompt(tr("Hogtie %s") % active.target_name, true)
		if active.bribe > 0:
			Notify.push(tr("%s surrenders") % active.target_name, tr("He offers $%d to let him ride. Press E to decide.") % active.bribe, Notify.INFO)
		else:
			Notify.push(tr("%s surrenders") % active.target_name, tr("Press E to hogtie - alive pays full."), Notify.INFO)
		changed.emit()


func _on_target_died(_info: Dictionary) -> void:
	if status != "hunting":
		return
	status = "killed"
	Notify.push(tr("%s is dead") % active.target_name, tr("Dead pays $%d at the sheriff.") % active.dead_reward(), Notify.INFO)
	changed.emit()


## Swaps the outlaw's talk prompt for the hogtie action.
func _set_target_prompt(text: String, on: bool) -> void:
	if target == null:
		return
	var cap := target.get_node_or_null("Capture") as CallbackInteractable
	if cap == null:
		for c in target.get_children():
			if c is Interactable:
				target.remove_child(c)
				c.queue_free()
		cap = CallbackInteractable.new()
		cap.name = "Capture"
		cap.action = func(_i: Interactor) -> void: _capture_pressed()
		target.add_child(cap)
	cap.prompt = text
	cap.enabled = on
	cap.disabled_message = text


## Clues, witness and lead gone (the hunt is over, or new clues replace them).
func _clear_clues() -> void:
	for c in clues:
		if is_instance_valid(c):
			c.queue_free()
	clues.clear()
	if is_instance_valid(witness):
		witness.remove_meta("witness")
	witness = null
	hideout_pos = Vector3.INF
	lead = Vector3.INF
	lead_radius = 0.0
	lead_changed.emit()


func _clear() -> void:
	_clear_clues()
	for n in gang:
		if is_instance_valid(n):
			n.queue_free()
	gang.clear()
	if is_instance_valid(target):
		target.queue_free()
	target = null
	active = null
	status = ""
