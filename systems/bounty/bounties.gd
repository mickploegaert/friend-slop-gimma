extends Node
## Bounties autoload: the wanted posters, the one bounty you are working, and
## the hand-in at the sheriff (GDD core loop).
##
##   accept(id)    take a poster: the outlaw (and gang) appear at an outlaw camp
##   target        the outlaw NPC while the hunt is on
##   status        "", "hunting", "captured" (hogtied, alive), "dead" (down, no
##                 proof yet: take his hat off the ground) or "killed" (proof in hand)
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
const HIDEOUT_NAMES := {
	"HighNoon": "Main Street",
	"LastTrain": "the evening train","SilverMine": "the old silver mine", "DryGulchRanch": "the Dry Gulch ranch",
	"OutlawCamp": "the outlaw camp", "BlackstoneCanyon": "Blackstone Canyon", "PineRidgeCabin": "the trapper's cabin on Pine Ridge"}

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
var hideout := ""  ## the camp the target is at or riding to (smart ones move)
var duel: Duel  ## an aggressive target's call-out
var _temper_done := false  ## the target's temper has shown itself this hunt
var _train_called := false  ## the train target has called you out (GDD §5 "duel on the train")
var _train_answered := false  ## ...and you've answered (faced him, or not)
var _interrogated := false  ## a caught thief has been pressed about the loot this hunt
var stash: Node3D  ## where he says he hid it (GDD §5 Thief: "interrogate")
const LOOT_SHARE := 0.25  ## digging up the loot pays this share of the poster, on the spot

## GDD §22 "target personalities + modifiers + events" and §5 "a possible
## twist": an ordinary poster rolls a modifier for this hunt, and maybe a twist
## that shows itself a minute or two in. Bosses, story and secret posters, and
## the set pieces (train, card table, High Noon) play as written.
const MODIFIERS := {
	"wounded": "Wounded: took a bullet in the last scrape. Slower, and drops sooner.",
	"hired_guns": "Hired guns: paid for another gun at the hideout.",
	"skittish": "Skittish: won't sit still for long. Don't dawdle.",
	"armed": "Armed to the teeth: hits harder. The poster pays $%d more.",
}
const TWISTS := ["raise", "rivals"]
var modifier := ""  ## this hunt's modifier ("" none)
var twist := ""  ## this hunt's twist, until it happens
var reward_bonus := 0  ## dollars on top of the poster this hunt
var modifier_chance := 0.5
var twist_chance := 0.3
var _twist_in := 0.0
var _camp_node: Node3D  ## this hunt's hideout (a hired gun joins him there)
const PATIENCE := 480.0  ## GDD §12: leave a target alone this long (seconds, nobody near) and they move on
var waited := 0.0
var _moved_on := false
var _persuade_tried := false
var _boss_phase := 0
var _temper_tick := 0.0
var travel_chance := 0.35
const HOSTAGE_BONUS := 75  ## per miner brought out alive
const HOSTAGE_LOSS := 100  ## docked per miner the gang killed
const HOSTAGE_CLOCK := 6.0  ## seconds after the gang spots you before they shoot one
var hostages: Array[Node3D] = []
var _hostage_clock := 0.0
var _hostage_warned := false  ## a target may still be on the trail out to the hideout (tests set 0 / 1)
var honor := 0  ## + brought in alive, - killed; names the 500 fame tier Hero or Outlaw
var proof: Node3D  ## the dead target's hat on the ground, while status is "dead"
var _dead_at := Vector3.INF


func _ready() -> void:
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			var b := load(DIR + f.trim_suffix(".remap")) as BountyData
			if b:
				posters.append(b)
	posters.sort_custom(func(a: BountyData, b: BountyData) -> bool: return a.reward < b.reward)
	duel = Duel.new()
	duel.name = "BountyDuel"
	add_child(duel)
	duel.finished.connect(_on_duel_finished)
	changed.connect(_sync_proof)


## The target's temper (BountyData.temper), checked a few times a second on
## the host: scared ones bolt, smart ones slip away, aggressive ones call you out.
func _process(dt: float) -> void:
	if status != "hunting" or not is_instance_valid(target) or target.is_dead() or target.get_meta("surrendered", false) or Coop.is_client():
		return
	_temper_tick -= dt
	if _temper_tick > 0.0:
		return
	_temper_tick = 0.3
	var p: Node3D = Players.nearest(target.global_position)
	if p == null:
		return
	var d: float = p.global_position.distance_to(target.global_position)
	if target.has_meta("on_train"):
		_ride_the_train(p, d)
	if not hostages.is_empty():
		_guard_hostages()
	_patience(d)
	if twist != "":
		_twist_in -= 0.3
		if _twist_in <= 0.0:
			fire_twist()
	if target.get_meta("fleeing", false) and d < 4.0:
		surrender()  # run down
		return
	if _temper_done:
		return
	match active.temper:
		"aggressive":
			if d < 22.0 and target.can_see(p):
				_temper_done = true
				challenge(p)
		"scared":
			if d < 24.0 and (d < 9.0 or target.can_see(p)):
				_temper_done = true
				bolt(p)
		"smart":
			var hurt: bool = float(target.health.health) / target.health.max_health < 0.8
			if hurt or gang.any(func(g: Node3D) -> bool: return not is_instance_valid(g) or g.is_dead()):
				_temper_done = true
				relocate()


## Gang Leader: miners kneel tied up by the fire, each with a "cut loose" prompt.
func _take_hostages(camp: Node3D, count: int) -> void:
	for i in count:
		var npc := (load("res://npcs/npc.tscn") as PackedScene).instantiate()
		var prof: NpcProfile = WesternBarks.profile("resident").duplicate()
		prof.bravery = 0.9  # tied up: they can only duck
		prof.calls_help = false
		npc.profile = prof
		npc.npc_name = tr("Miner")
		npc.npc_id = "hostage_%s_%d" % [active.id, i]
		npc.stay_home = true
		npc.respawn_time = 1.0e9
		camp.get_parent().add_child(npc)
		var at: Vector3 = camp.global_position + camp.global_basis * Vector3(-1.2 + i * 2.4, 0.2, -5.0)
		npc.global_position = at
		npc.home = at
		npc.set_behavior("scripted")
		npc.pose = "cower"
		npc.set_meta("hostage", true)
		for c in npc.get_children():
			if c is Interactable:
				npc.remove_child(c)
				c.queue_free()
		var cut := CallbackInteractable.new()
		cut.name = "CutLoose"
		cut.prompt = tr("Cut the miner loose")
		var hid: String = npc.npc_id
		cut.action = func(_i: Interactor) -> void: Coop.bounty_action("free_hostage", hid)
		npc.add_child(cut)
		hostages.append(npc)
	_hostage_clock = 0.0
	_hostage_warned = false


## Cuts a miner loose: he runs for town (worth a bonus at hand-in).
func free_hostage(npc: Node3D) -> bool:
	if not is_instance_valid(npc) or npc.is_dead() or not npc.get_meta("hostage", false):
		return false
	npc.set_meta("hostage", false)
	npc.pose = ""
	var cut := npc.get_node_or_null("CutLoose") as Interactable
	if cut:
		cut.enabled = false
	npc.say(tr("Bless you! I'm getting out of here!"), Color(0.7, 1, 0.7), true)
	var home_dir: Vector3 = -npc.global_position
	home_dir.y = 0.0
	npc.steer_to(npc.global_position + home_dir.normalized() * 30.0, true)  # off toward town
	Notify.push(tr("Miner freed"), tr("+$%d when you bring %s in.") % [HOSTAGE_BONUS, active.target_name if active else tr("the boss")], Notify.GOOD)
	return true


func hostages_tied() -> Array:
	return hostages.filter(func(h: Node3D) -> bool: return is_instance_valid(h) and not h.is_dead() and h.get_meta("hostage", false))


## The gang knows you're here: they start on the miners unless you're quick.
func _guard_hostages() -> void:
	var tied := hostages_tied()
	if tied.is_empty():
		return
	var shooters: Array = ([target] + gang).filter(func(g: Node3D) -> bool: return is_instance_valid(g) and not g.is_dead() and g.state == "attack" and not g.get_meta("surrendered", false))
	if shooters.is_empty():
		return
	if not _hostage_warned:
		_hostage_warned = true
		shooters[0].say(tr("Back off, or the miners get it!"), Color(1, 0.45, 0.35), true)
	_hostage_clock += 0.3
	if _hostage_clock >= HOSTAGE_CLOCK:
		_hostage_clock = 0.0
		var victim: Node3D = tied[0]
		Sfx.play("shot_revolver", 0.05)
		Combat.hit(victim, 9999, {"source": shooters[0], "cause": "execution"})
		Notify.push(tr("A miner is dead"), tr("They meant it. Be quicker - or quieter."), Notify.BAD)


## Last Train: the compass follows the train. Walk into the coach (or show
## yourself at a window) and he calls you out to a duel there on the train
## (GDD §5); turn him down, or lose, and the whole party goes for their guns.
func _ride_the_train(p: Node3D, d: float) -> void:
	lead = target.global_position
	lead_radius = 6.0 if d < 60.0 else 20.0
	lead_changed.emit()
	var party: Array = []  # whoever's still sitting quiet in the coach
	for n in [target] + gang:
		if is_instance_valid(n) and not n.is_dead() and n.state == "scripted" and not n.get_meta("surrendered", false):
			party.append(n)
	if party.is_empty():
		return
	if _train_called and (not _train_answered or duel.phase in [Duel.Phase.STEADY, Duel.Phase.DRAW]):
		return  # the duel's on: the boys stay out of it
	if not party.any(func(n: Node3D) -> bool: return n.global_position.distance_to(p.global_position) < 9.0 and n.can_see(p)):
		return
	if not _train_called and target in party:  # GDD §5 Train Robber: "duel on the train" - between the benches
		_train_called = true
		target.say(tr("On my train? Then we settle it here, friend. Just you and me."), Color(1, 0.8, 0.6), true)
		challenge(p)
		return
	party[0].say(tr("Lawman on the train!"), Color(1, 0.5, 0.4), true)
	for n in party:
		if is_instance_valid(n) and not n.is_dead():
			n.rest_behavior = "guard"
			n.engage(p)


## Scared: runs straight away from `from` for a good stretch, not looking back.
func bolt(from: Node3D) -> void:
	var away: Vector3 = target.global_position - from.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	target.set_meta("fleeing", true)
	target.speed_mult = 1.2
	target.route = PackedVector3Array([target.global_position + _escape_direction(away) * 45.0])
	target.route_index = 0
	target.arrive_behavior = target.rest_behavior
	target.set_behavior("travel")
	target.say(tr("Not me! You got the wrong man!"), Color(1, 0.85, 0.6), true)
	Notify.push(tr("%s is running!") % active.target_name, tr("Run them down - a scared one gives up the moment you catch them."), Notify.INFO)


## The clearest way out roughly along `away`: the open direction (no wall, rock or
## barn within 12 m at knee, waist or chest height: fence rails and troughs
## count) closest to straight away from the threat.
func _escape_direction(away: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = target.get_world_3d().direct_space_state
	var best := away
	var best_score := -INF
	var body := PhysicsShapeQueryParameters3D.new()  # a body-wide sweep: shafts and wheels slip between rays
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	body.shape = ball
	body.exclude = [target.get_rid()]
	for i in 16:
		var dir := away.rotated(Vector3.UP, (i - 8) * TAU / 16.0)
		var room := 12.0
		for h in [0.35, 1.4]:
			var from: Vector3 = target.global_position + Vector3(0, h, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * 12.0)
			q.exclude = [target.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				room = minf(room, from.distance_to(hit.position))
		body.transform = Transform3D(Basis(), target.global_position + Vector3(0, 0.85, 0))
		body.motion = dir * 12.0
		var swept := space.cast_motion(body)
		room = minf(room, swept[0] * 12.0)
		var score: float = room + dir.dot(away) * 4.0
		if score > best_score:
			best_score = score
			best = dir
	return best


## Nobody's come for them in a long while: the target gets restless and moves
## to another hideout (once per hunt). Word gets back to town.
func _patience(d: float) -> void:
	if _moved_on or d < 120.0 or on_the_move() or target.has_meta("on_train") or target.has_meta("dealing") or not hostages.is_empty() 			or active.hideout in ["HighNoon", "LastTrain"] or target.state == "attack":
		return
	waited += 0.3
	if waited < PATIENCE * (0.35 if modifier == "skittish" else 1.0):
		return
	_moved_on = true
	var was := destination()
	relocate()
	if hideout != active.hideout:
		Notify.push(tr("%s moved on") % active.target_name, tr("Word is they got tired of waiting at %s and rode for %s.") % [was, destination()], Notify.EVENT)
		changed.emit()


## Smart: slips off to the nearest other hideout while the gang holds you up.
func relocate() -> void:
	var best: Node3D = null
	for c in get_tree().get_nodes_in_group("bounty_camps"):
		if c.name != hideout and (best == null or c.global_position.distance_to(target.global_position) < best.global_position.distance_to(target.global_position)):
			best = c
	if best == null:
		return
	hideout = best.name
	hideout_pos = best.global_position
	target.route = PackedVector3Array([best.global_position + Vector3(1.5, 0, 1.5)])
	target.route_index = 0
	target.arrive_behavior = target.rest_behavior
	target.set_behavior("travel")
	for g in gang:
		if is_instance_valid(g) and not g.is_dead():
			g.say(tr("Boss is lightin' out the back!"), Color(1, 0.6, 0.5), true)
			break


## Aggressive: stops, waves the gang off and calls you out.
func challenge(p: Node3D) -> void:
	target.set_behavior("scripted")
	target.stop()
	target.face(p, 4.0)
	for g in gang:
		if is_instance_valid(g) and not g.is_dead():
			g.set_behavior("scripted")
			g.stop()
	target.say(tr("You and me, bounty hunter. Right here. Boys, stay outta this."), Color(1, 0.8, 0.6), true)
	WorldEvents.ask(tr("%s calls you out") % active.target_name,
		tr("A quick-draw duel. Win and he's yours - winged, alive. Lose and you take a bullet, and the gang's still here."),
		[tr("Face him"), tr("Shoot it out with the lot of them")], _on_challenge_answer)


func _on_challenge_answer(choice: int) -> void:
	_train_answered = true
	if status != "hunting" or not is_instance_valid(target) or target.is_dead():
		return
	if choice == 0 and duel.start(target, 0, 0.55 - active.danger * 0.04):
		return
	_release_gang()
	target.engage(Players.nearest(target.global_position))


func _on_duel_finished(won: bool, _reason: String) -> void:
	if duel.opponent != target or not is_instance_valid(target):
		return
	_release_gang()
	if won:
		var h: Health = target.health
		var wing: int = h.health - floori(h.max_health * SURRENDER_HEALTH)
		if wing > 0 and not target.get_meta("surrendered", false):
			Combat.hit(target, wing, {"source": Players.nearest(target.global_position), "cause": "duel"})
		if not target.get_meta("surrendered", false):
			surrender()
	else:
		target.engage(Players.nearest(target.global_position))


func _release_gang() -> void:
	for g in gang:
		if is_instance_valid(g) and not g.is_dead() and g.state == "scripted":
			g.set_behavior(g.rest_behavior)


func find(id: String) -> BountyData:
	for b in posters:
		if b.id == id:
			return b
	return null


func available() -> Array[BountyData]:
	return posters.filter(func(b: BountyData) -> bool: return not completed.has(b.id) and b != active and b.story_act <= Story.act() and is_known(b) and Progression.reputation >= b.min_fame and Demo.allows(b))


## Secret posters only count once you've bought the name.
func is_known(b: BountyData) -> bool:
	return not b.secret or Story.flag("secret_" + b.id) > 0


## Posters nobody's sold you yet (the secret offer event picks from these).
func secrets_left() -> Array[BountyData]:
	return posters.filter(func(b: BountyData) -> bool: return b.secret and not is_known(b) and not completed.has(b.id) and Demo.allows(b))


## Takes a poster and puts the outlaw at a camp. Returns false if busy.
func accept(id: String) -> bool:
	var b := find(id)
	if b == null or active != null or completed.has(id) or b.story_act > Story.act() or not is_known(b) or Progression.reputation < b.min_fame 			or not Demo.allows(b):
		return false
	var camp := _camp(b)
	if camp == null:
		return false
	active = b
	status = "hunting"
	Sfx.play("cue_" + b.temper)  # GDD §15: a cue for each kind of wanted target
	hideout = camp.name
	_temper_done = false
	waited = 0.0
	_moved_on = false
	_persuade_tried = false
	_train_called = false
	_train_answered = false
	_interrogated = false
	modifier = ""
	twist = ""
	reward_bonus = 0
	_camp_node = camp
	target = _spawn_outlaw(camp, b, b.target_name, 0, true)
	_boss_phase = 0
	if b.unarmed:  # a runaway: no gun, no fight in them - and no running to the law either
		var shy: NpcProfile = WesternBarks.profile("resident").duplicate()
		shy.bravery = 0.9
		shy.calls_help = false
		shy.aggressive = false
		target.profile = shy
		target.combat_override = NpcProfile.Combat.NONE
	if b.persuade_answer >= 0:
		_set_target_prompt(tr("Talk %s round") % b.target_name, true)
	for i in range(1, (mini(b.danger, 4) if b.gang < 0 else b.gang + 1)):
		gang.append(_spawn_outlaw(camp, b, tr("%s's gang") % b.target_name, i, false))
	if camp.is_in_group("train_camps"):  # Last Train: they ride the coach, no trail to read
		for n in [target] + gang:
			n.set_meta("on_train", true)
			n.rest_behavior = "scripted"
			n.set_behavior("scripted")
		lead = target.global_position
		lead_radius = 30.0
		lead_changed.emit()
		Notify.push(tr("Bounty accepted"), tr("%s - %s") % [b.target_name, b.hint], Notify.INFO)
		changed.emit()
		return true
	if b.hostages > 0:
		_take_hostages(camp, b.hostages)
	if b.deals_at != "":  # GDD §16 The Card Shark: he's at the tables in town, his gang at the camp
		var region := get_tree().get_first_node_in_group("world_region")
		var table := region.get_node_or_null(b.deals_at) as Node3D if region else null
		if table:
			CardShark.seat(target, table)
			_temper_done = true  # no temper at the table: you deal with him there, or follow him out
			_set_target_prompt(tr("Sit down with %s") % b.target_name, true)
			set_lead(table.global_position, 5.0)
			Notify.push(tr("Bounty accepted"), tr("%s - %s") % [b.target_name, b.hint], Notify.INFO)
			changed.emit()
			return true
	if camp.is_in_group("street_camps"):  # High Noon: he waits in the open, no trail to read
		set_lead(target.home, 4.0)
		Notify.push(tr("Bounty accepted"), tr("%s - %s") % [b.target_name, b.hint], Notify.INFO)
		changed.emit()
		return true
	_roll_modifier(b, camp)
	_lay_clues(target.home)
	if Story.flag("pike") == 1:  # your partner Jonah Pike already knows where they hole up
		set_lead(target.home, 12.0)
		Notify.push(tr("Jonah Pike"), tr("\"Your man's at %s. Don't forget my half.\"") % destination(), Notify.INFO)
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
	paid += reward_bonus if alive else reward_bonus * active.dead_percent / 100  # the hunt's modifier or twist
	paid = roundi(paid * (1.0 + HunterCamp.reward_bonus()))  # camp trophy wall
	if not hostages.is_empty():  # Gang Leader: the mine company pays for its men
		var saved := hostages.filter(func(h: Node3D) -> bool: return is_instance_valid(h) and not h.is_dead() and not h.get_meta("hostage", false)).size()
		var lost := hostages.filter(func(h: Node3D) -> bool: return not is_instance_valid(h) or h.is_dead()).size()
		paid = maxi(0, paid + saved * HOSTAGE_BONUS - lost * HOSTAGE_LOSS)
		honor += saved - lost
		Factions.change(Factions.LAW, saved)
	var owed := Progression.stat("debt_bounty_cut")  # lost a "future mission" at high card
	if owed > 0:
		var cut := roundi(paid * owed / 100.0)
		paid -= cut
		Progression.add_stat("debt_bounty_cut", -owed)
		Notify.push(tr("\"Lucky\" Lou collects"), tr("A bet's a bet: he takes %s of this one.") % Economy.format_money(cut), Notify.BAD)
	Economy.earn(paid, tr("Bounty: %s") % active.target_name, "bounty")
	Progression.add_reputation(active.fame if alive else active.fame / 2, tr("Bounty brought in"))
	honor += 1 if alive else -1
	Factions.on_bounty(alive)
	completed[active.id] = "alive" if alive else "dead"
	var b := active
	_clear()
	Sfx.play("bounty_sting")  # GDD §15: the bounty-complete sting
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
	if target.get_parent() is AnimatableBody3D:  # off the train with you: no longer riding the car
		target.reparent(get_tree().current_scene)
		target.remove_meta("on_train")
	target.lead = Players.nearest(target.global_position)  # follows you on the rope
	Notify.push(tr("Outlaw hogtied"), tr("They follow you on the rope. Collect $%d at the sheriff's board.") % active.alive_reward(), Notify.GOOD)
	_set_target_prompt(tr("Hogtied - collect at the sheriff"), false)
	changed.emit()
	return true


## E on a surrendered target: hogtie, or - if they're the bribing kind - choose.
func _capture_pressed() -> void:
	var shark: CardShark = target.get_node_or_null("CardShark") if is_instance_valid(target) else null
	if shark and not target.get_meta("surrendered", false) and not shark.leaving:
		shark.offer()
		return
	if active and active.persuade_answer >= 0 and is_instance_valid(target) and not target.get_meta("surrendered", false):
		_persuade()
		return
	if active and active.id == "silas_crow":  # the end of the story: what do you do with him?
		Story.crow_choice()
		return
	if active and active.maybe_innocent:
		_wrong_man_choice()
		return
	if active and active.greedy and not _interrogated and target and target.get_meta("surrendered", false) 			and not target.get_meta("stunned", false):  # GDD §5 Thief: press him about the loot first
		var ask := get_tree().get_nodes_in_group("choice_dialog")
		if not ask.is_empty():
			var thief := active
			ask[0].ask(thief.target_name, tr("\"Alright, you got me. Easy with that thing.\""),
				[tr("Hogtie him"), tr("Where's what you stole?")], func(choice: int) -> void:
					if active != thief:
						return
					if choice == 1:
						interrogate()
					elif choice == 0:
						_interrogated = true
						_capture_pressed())
			return
	if active == null or active.bribe <= 0 or (target and target.get_meta("stunned", false)):  # out cold: no bribe
		hogtie()
		return
	if Coop.is_online() and Players.all().size() > 1:  # GDD §11: the posse decides who keeps it
		Coop.bribe_vote()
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


func _roll_modifier(b: BountyData, camp: Node3D) -> void:
	if b.boss or b.secret or b.story_act > 0 or b.unarmed:  # (a runaway with no gun stays a runaway with no gun)
		return
	if randf() < modifier_chance:
		apply_modifier(MODIFIERS.keys().pick_random(), camp)
	if randf() < twist_chance:
		twist = TWISTS.pick_random()
		_twist_in = randf_range(60.0, 150.0)


## Puts modifier `kind` on this hunt's target (see MODIFIERS).
func apply_modifier(kind: String, camp: Node3D = null) -> void:
	if active == null or not is_instance_valid(target) or not MODIFIERS.has(kind):
		return
	modifier = kind
	match kind:
		"wounded":
			target.health.max_health = roundi(target.health.max_health * 0.6)
			target.health.revive()
			target.speed_mult = 0.75
		"hired_guns":
			var at: Node3D = camp if camp else _camp_node
			if is_instance_valid(at):
				gang.append(_spawn_outlaw(at, active, tr("A hired gun"), gang.size() + 1, false))
		"armed":
			target.profile = target.profile.duplicate()
			target.profile.damage = roundi(target.profile.damage * 1.5)
			reward_bonus += roundi(active.reward * 0.2)
	Notify.push(tr("On the poster: %s") % active.target_name, modifier_note(), Notify.INFO)
	changed.emit()


## What the poster says about this hunt's modifier ("" none).
func modifier_note() -> String:
	if active == null or not MODIFIERS.has(modifier):
		return ""
	var text := tr(MODIFIERS[modifier])
	return text % roundi(active.reward * 0.2) if modifier == "armed" else text


## The twist, a minute or two into the hunt.
func fire_twist() -> void:
	if active == null or twist == "":
		return
	match twist:
		"raise":
			var more := roundi(active.reward * 0.25)
			reward_bonus += more
			Notify.push(tr("The poster just went up"), tr("Somebody wants %s bad: $%d more on the poster.") % [active.target_name, more], Notify.GOLD)
		"rivals":
			if WorldEvents.start("rivals") == null:  # not now (you're too close already): a little later
				_twist_in = 20.0
				return
	twist = ""
	changed.emit()


## GDD §5 Thief, "interrogate": a caught thief gives up where he stashed the
## loot, somewhere off his hideout. Dig it up (E) and it goes back to its
## owners, who pay a share of the poster on the spot. Returns the stash.
func interrogate() -> Node3D:
	if active == null or not is_instance_valid(target) or _interrogated:
		return null
	_interrogated = true
	var around: Vector3 = target.home if is_instance_valid(target) else Vector3.ZERO
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var at := around + dir * randf_range(16.0, 24.0)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 60, 0), at - Vector3(0, 30, 0), 1)
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		at = hit.position
	var pay := roundi(active.reward * LOOT_SHARE)
	stash = _make_stash(at, pay, active.target_name)
	target.say(tr("Buried it in a strongbox, a stone's throw off the camp. Don't tell nobody I told you."), Color(1, 0.9, 0.6), true)
	set_lead(at, 4.0)
	Notify.push(tr("He talks"), tr("The loot's buried near %s. Dig it up for $%d from its owners - then hogtie him.") % [destination(), pay], Notify.INFO)
	return stash


func _make_stash(at: Vector3, pay: int, thief: String) -> Node3D:
	var box := StaticBody3D.new()
	box.name = "LootStash"
	var p := NpcModel.Parts.new()
	p.box(NpcModel.mat(Color(0.35, 0.22, 0.12)), Vector3(0, 0.15, 0), Vector3(0.7, 0.3, 0.45))
	p.box(NpcModel.mat(Color(0.25, 0.25, 0.27), 0.4, 0.8), Vector3(0, 0.15, 0), Vector3(0.72, 0.06, 0.47))
	p.box(NpcModel.mat(Color(0.5, 0.38, 0.22)), Vector3(0, 0.02, 0), Vector3(1.2, 0.04, 1.0))  # turned earth
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	box.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 0.3, 0.45)
	cs.shape = shape
	cs.position.y = 0.15
	box.add_child(cs)
	var dig := CallbackInteractable.new()
	dig.name = "Dig"
	dig.prompt = tr("Dig up the stolen loot")
	dig.action = func(_i: Interactor) -> void:
		Economy.earn(pay, tr("Returned %s's loot") % thief, "bounty")
		honor += 1
		Notify.push(tr("Loot returned"), tr("Back to its owners. They pay $%d.") % pay, Notify.GOLD)
		box.queue_free()
	box.add_child(dig)
	var region := get_tree().get_first_node_in_group("world_region")
	(region if region else get_tree().current_scene).add_child(box)
	box.global_position = at
	return box


## Runaway (GDD §5: "convince, take alive"): say the right thing and they come
## quietly; the wrong thing and they bolt.
func _persuade() -> void:
	var b := active
	if _persuade_tried:
		return
	target.set_behavior("scripted")
	target.stop()
	target.face(Players.nearest(target.global_position), 6.0)
	WorldEvents.ask(b.target_name, b.persuade_question, Array(b.persuade), func(choice: int) -> void: persuade_answer(b, choice))


## The answer to the runaway (tests call this directly).
func persuade_answer(b: BountyData, choice: int) -> bool:
	if active != b or not is_instance_valid(target) or _persuade_tried:
		return false
	_persuade_tried = true
	if choice == b.persuade_answer:
		surrender()
		honor += 1
		return true
	_temper_done = true
	_set_target_prompt(tr("Catch %s") % b.target_name, false)
	var p := Players.nearest(target.global_position)
	bolt(p if p else target)
	return false


## High Value: the fight comes in phases (see BountyData.boss).
func _boss_check() -> void:
	var h: Health = target.health
	var share := float(h.health) / h.max_health
	if _boss_phase == 0 and share <= 0.5:
		_boss_phase = 1
		h.heal(roundi(h.max_health * 0.25))  # patches up behind cover
		target.say(tr("Boys! Get out here!"), Color(1, 0.45, 0.35), true)
		var camp := _camp(active)
		var back: Vector3 = target.global_position + (target.global_position - Players.nearest(target.global_position).global_position).normalized() * 12.0
		target.steer_to(back, true)
		for i in 2:
			var g := _spawn_outlaw(camp, active, tr("%s's gang") % active.target_name, 10 + i, false)
			g.global_position = back + Vector3(-3.0 + i * 6.0, 0.3, 0)
			g.home = g.global_position
			g.reset_physics_interpolation()
			gang.append(g)
			g.engage(Players.nearest(g.global_position))
		Notify.push(tr("%s falls back") % active.target_name, tr("He's patched up and whistled in more guns."), Notify.BAD)
	elif _boss_phase == 1 and share <= 0.25:
		_boss_phase = 2
		var p := Players.nearest(target.global_position)
		if p:
			challenge(p)  # the finale: man to man


## The Wrong Man (GDD §16): he swears he was framed, and a witness backs him.
func _wrong_man_choice() -> void:
	var b := active
	WorldEvents.ask(b.target_name, tr("\"I never robbed that office! A man with a crow ring on his hand paid the clerk to swear it was me. Ask Wilma - she saw him.\""),
		[tr("Tell it to the judge (hogtie him)"), tr("Let him go - and remember the crow ring")], func(choice: int) -> void:
			if active != b:
				return
			if choice == 0:
				hogtie()
			elif choice == 1:
				let_innocent_go())


## Lets the wrong man walk: no pay, a clearer conscience, and a story clue.
func let_innocent_go() -> void:
	if active == null or not active.maybe_innocent or target == null or not target.get_meta("surrendered", false):
		return
	var b := active
	honor += 2
	Factions.change(Factions.LAW, -1)
	Progression.add_reputation(b.fame / 2, tr("Cleared an innocent man"))
	Story.set_flag("clue_ring", 1)
	completed[b.id] = "cleared"
	_clear()
	Notify.push(tr("%s walks free") % b.target_name, tr("No pay - but now you know: whoever writes the posters wears a crow ring."), Notify.GOLD)
	changed.emit()


## A corrupt target paid you off (GDD: corrupt targets bribe). Money now, but
## honour and the law's trust drop, the outlaws like you more, and the poster
## counts as done ("bribed") - it never comes back.
## `cut`: what this machine keeps (-1: the lot). A co-op vote may split it or
## hand it to the partner who caught him (Coop._settle_vote).
func take_bribe(cut := -1) -> int:
	if active == null or status != "hunting" or active.bribe <= 0 or target == null or not target.get_meta("surrendered", false):
		return 0
	var b := active
	var paid := b.bribe if cut < 0 else cut
	completed[b.id] = "bribed"
	_clear()
	bribe_share(b.target_name, paid)
	changed.emit()
	return paid


## Letting a target ride for money: your share (maybe nothing, if a partner
## kept it), and the law's long memory either way.
func bribe_share(target_name: String, paid: int) -> void:
	if paid > 0:
		Economy.earn(paid, tr("Bribe from %s") % target_name, "bribe")
		honor -= 2
	Factions.change(Factions.OUTLAWS, 3)
	Factions.change(Factions.LAW, -2)
	if paid > 0:
		Notify.push(tr("You let %s ride") % target_name, tr("$%d richer. The law won't forget.") % paid, Notify.BAD)
	else:
		Notify.push(tr("The posse let %s ride") % target_name, tr("Your partner kept the gold. The law won't forget you were there."), Notify.BAD)


## Story endings that don't hand the target in (Story.final_choice): the poster
## counts as done with `result`, the outlaw rides off.
func release_target(result: String, text: String) -> void:
	if active == null:
		return
	var b := active
	completed[b.id] = result
	_clear()
	Notify.push(b.target_name, text, Notify.GOLD)
	changed.emit()


## The finale: every poster done. Shows the ending your choices earned.
func all_done() -> bool:
	return not posters.is_empty() and completed.size() >= posters.size()


func finale() -> String:
	var e: Array = Factions.ENDINGS[Factions.ending()]
	Notify.push(tr(e[0]), tr(e[1]), Notify.GOLD)
	return Factions.ending()


## Fame tier name (GDD reputation: the 500 tier is named by alignment).
func title() -> String:
	return Fame.title()


func save_data() -> Dictionary:
	return {"completed": completed, "honor": honor}


func load_data(d: Dictionary) -> void:
	completed = d.get("completed", {})
	honor = int(d.get("honor", 0))
	changed.emit()  # boards, the HUD and the jail catch up with a loaded game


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
	return tr(HIDEOUT_NAMES.get(hideout if hideout != "" else active.hideout, "their hideout")) if active else ""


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
		and not n.is_in_group("outlaws") and not n.is_in_group("story_cast") and n.shop == null and n.npc_id != "" and not n.is_dead()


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
	npc.set_meta("rides", true)  # on horseback down the trail
	npc.set_behavior("travel")
	return camp != null
func _camp(b: BountyData = null) -> Node3D:
	var camps := get_tree().get_nodes_in_group("bounty_camps")
	for c in get_tree().get_nodes_in_group("train_camps") + get_tree().get_nodes_in_group("street_camps") + camps:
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
		if marker and marker.has_meta("perch"):  # a rifleman up on a ledge: stays up there
			npc.set_meta("perch", true)
			npc.rotation.y = marker.global_rotation.y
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
	if info.get("stun", false) and h.health <= 0:  # GDD §5 Wanted Alive: "lasso, stun, ambush"
		h.health = 1  # (before Health checks for death: the blow lays him out instead)
		stun()
		return
	if active.boss and _boss_phase < 2 and h.health > 0:
		_boss_check()
		return
	var give_up: float = 0.6 if active.temper == "scared" else SURRENDER_HEALTH  # scared ones fold early
	if h.health > 0 and float(h.health) / h.max_health <= give_up and not info.get("headshot", false):
		surrender()


## Laid out by an ax handle: on his knees, seeing stars, no fight (or bribe)
## left in him. Hogtie him before he comes round; alive pays full.
func stun() -> void:
	if target == null or status != "hunting" or target.get_meta("surrendered", false):
		return
	target.set_meta("stunned", true)
	surrender(true)


## The target gives up: hands up, kneels, waits to be hogtied (or bribes).
## `dazed`: knocked senseless rather than giving up (no words, no bribe).
func surrender(dazed := false) -> void:
	if target == null or status != "hunting" or target.get_meta("surrendered", false):
		return
	target.set_meta("surrendered", true)
	target.remove_meta("fleeing")
	target.speed_mult = 1.0
	target.set_behavior("scripted")
	target.stop()
	target.pose = "cower"
	_set_target_prompt(tr("Hogtie %s") % active.target_name, true)
	if dazed:
		target.say(tr("Ugh... my head..."), Color(0.85, 0.85, 0.85), true)
		Notify.push(tr("%s is out cold") % active.target_name, tr("Seeing stars on his knees. Press E to hogtie him before he comes round - alive pays full."), Notify.GOOD)
		changed.emit()
		return
	var lines := active.surrender_lines if not active.surrender_lines.is_empty() else PackedStringArray([tr("Don't shoot! I give up!")])
	target.say(lines[randi() % lines.size()], Color(1, 0.9, 0.6), true)
	if active.bribe > 0:
		Notify.push(tr("%s surrenders") % active.target_name, tr("He offers $%d to let him ride. Press E to decide.") % active.bribe, Notify.INFO)
	else:
		Notify.push(tr("%s surrenders") % active.target_name, tr("Press E to hogtie - alive pays full."), Notify.INFO)
	changed.emit()


func _on_target_died(_info: Dictionary) -> void:
	if status != "hunting":
		return
	status = "dead"
	_dead_at = target.global_position if is_instance_valid(target) else Vector3.INF
	Notify.push(tr("%s is dead") % active.target_name, tr("The sheriff wants proof: take his hat (E), then collect $%d.") % active.dead_reward(), Notify.INFO)
	changed.emit()


## GDD core loop: bring back the target or proof. The dead man's hat lies by
## the body until somebody picks it up (any rider: the host does it).
func take_proof() -> bool:
	if status != "dead" or active == null:
		return false
	status = "killed"
	Sfx.play("swing")  # snatched off the ground
	Notify.push(tr("Proof"), tr("%s's hat is in your saddlebag. Dead pays $%d at the sheriff.") % [active.target_name, active.dead_reward()], Notify.GOOD)
	changed.emit()
	return true


## The hat appears while the target is "dead" and goes once it's taken (on
## every machine: clients follow the host's status).
func _sync_proof() -> void:
	if status != "dead" or active == null:
		if is_instance_valid(proof):
			proof.queue_free()
		proof = null
		return
	if is_instance_valid(proof):
		return
	var body := target if is_instance_valid(target) else NpcDirector.find_npc("bounty_%s_0" % active.id, true)
	var at: Vector3 = body.global_position if is_instance_valid(body) else _dead_at
	if at == Vector3.INF:
		take_proof.call_deferred()  # nothing left to show: the sheriff takes your word
		return
	var world := (body.get_parent() if is_instance_valid(body) else get_tree().current_scene) as Node
	if world == null:
		return
	proof = _proof_hat(body)
	world.add_child(proof)
	proof.global_position = at + Vector3(0.7, 0.02, 0.5)
	proof.rotation.y = randf() * TAU


func _proof_hat(body: Node3D) -> StaticBody3D:
	var hat := StaticBody3D.new()
	hat.name = "ProofHat"
	var worn := body.get_node_or_null("Body/Hat") as Node3D if is_instance_valid(body) else null
	var look: Node3D
	if worn and worn.scene_file_path != "":  # a kit hat (placed by its node): his own, tint and all
		look = worn.duplicate() as Node3D
	else:
		look = (load("res://assets/models/wild_west/clutter/hat_a.fbx") as PackedScene).instantiate()
	if worn:
		worn.visible = false  # it fell off
	look.transform = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0.05, 0))  # tipped over in the dirt
	hat.add_child(look)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.14, 0.5)
	cs.shape = box
	cs.position.y = 0.07
	hat.add_child(cs)
	var take := CallbackInteractable.new()
	take.name = "Interactable"
	take.prompt = tr("Take %s's hat (proof)") % active.target_name
	take.action = func(_i: Interactor) -> void: Coop.bounty_action("proof")
	hat.add_child(take)
	return hat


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
	modifier = ""
	twist = ""
	reward_bonus = 0
	for h in hostages:
		if is_instance_valid(h):
			h.queue_free()
	hostages.clear()
	hideout = ""
	_temper_done = false
	waited = 0.0
	_moved_on = false
	for n in gang:
		if is_instance_valid(n):
			n.queue_free()
	gang.clear()
	if is_instance_valid(target):
		target.queue_free()
	target = null
	active = null
	status = ""
