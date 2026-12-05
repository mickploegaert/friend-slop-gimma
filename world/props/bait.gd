class_name Bait
extends Node3D
## Fool's gold on the ground (GDD §5 Thief: "chase, interrogate, lure, duel").
## Set it down within sight of a greedy target's hideout and get clear (no
## rider within 12 m): he leaves his gang and walks out to it, kneels and
## counts it. Get close while he's counting (3.5 m) and he's caught
## red-handed: he gives up. Spot him on the way out and he still comes, eyes on
## the gold. Give him 8 seconds and he pockets it and goes back.
## Co-op: the bounty runs on the host, so a sack set down on any machine goes
## down on every machine (Coop.share_bait); only the host's copy lures, and
## when it's gone the partners' copies go too.

const ITEM := "res://data/items/bait.tres"
const LURE_RANGE := 70.0  ## a target this close to the sack can see it glint
const HIDE := 12.0  ## a rider closer than this and he smells a trap
const GRAB := 3.5  ## this close while he counts it: caught red-handed
const COUNT_TIME := 8.0

var state := "waiting"  ## waiting / coming / counting
var who: Node3D
var _t := 0.0
var _look := 0.0


## Sets a sack down 1.5 m in front of `player` (one from the saddlebags).
static func drop_from(player: Node3D) -> Bait:
	var item := load(ITEM) as ItemData
	if player == null or not PlayerInventory.remove_item(item, 1):
		return null
	var bait := Bait.new()
	bait.name = "Bait"
	player.get_parent().add_child(bait)
	var ahead: Vector3 = -player.global_basis.z
	ahead.y = 0.0
	bait.global_position = player.global_position + ahead.normalized() * 1.5
	bait.notify_dropped()
	Coop.share_bait(bait.global_position)
	return bait


func notify_dropped() -> void:
	Notify.push(tr("Fool's gold"), tr("It glints nicely. Now get out of sight (%d m back) and wait for a thief.") % int(HIDE), Notify.INFO)


## A copy of a sack set down on another machine.
static func place(parent: Node, pos: Vector3) -> Bait:
	var bait := Bait.new()
	bait.name = "Bait"
	parent.add_child(bait)
	bait.global_position = pos
	return bait


func _ready() -> void:
	add_to_group("bait")
	var sack := NpcModel.mat(Color(0.55, 0.43, 0.27), 0.95)
	var gold := NpcModel.mat(Color(0.95, 0.75, 0.25), 0.25, 0.8)
	var p := NpcModel.Parts.new()
	p.box(sack, Vector3(0, 0.14, 0), Vector3(0.34, 0.28, 0.26))
	p.box(sack, Vector3(0, 0.31, 0), Vector3(0.12, 0.08, 0.1))  # the tied neck
	for n in [Vector3(0.24, 0.03, 0.05), Vector3(0.3, 0.025, -0.08), Vector3(0.19, 0.03, -0.14)]:  # spilled nuggets
		p.box(gold, n, Vector3(0.06, 0.05, 0.05))
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	add_child(mi)
	var glint := OmniLight3D.new()
	glint.light_color = Color(1.0, 0.85, 0.4)
	glint.light_energy = 0.6
	glint.omni_range = 1.6
	glint.position = Vector3(0.25, 0.25, 0)
	add_child(glint)


func _exit_tree() -> void:
	if Coop.is_online() and multiplayer.is_server():
		Coop.bait_gone(global_position)


func _physics_process(dt: float) -> void:
	if Coop.is_client():  # the host's copy does the luring
		return
	_t += dt
	_look -= dt
	match state:
		"waiting":
			if _look <= 0.0:
				_look = 0.5
				_check_for_thief()
		"coming":
			if not _still_on():
				_give_up()
				return
			if Players.distance_to_nearest(who.global_position) < GRAB:
				_caught()
				return
			var flat := who.global_position - global_position
			flat.y = 0.0
			if flat.length() < 2.2:  # within reach of the sack
				who.stop()
				who.face(self, COUNT_TIME)
				who.pose = "cower"  # down on his knees over it
				who.say(tr("Gold! Real gold, just lyin' here!"), Color(1, 0.9, 0.5), true)
				state = "counting"
				_t = 0.0
			elif _look <= 0.0:
				_look = 0.5
				if who.arrived():  # snagged on the straight line: let the navmesh find a way round
					who.move_to(global_position)
				else:
					who.steer_to(global_position, false)
		"counting":
			if not _still_on():
				_give_up()
				return
			if Players.distance_to_nearest(who.global_position) < GRAB:
				_caught()
			elif _t > COUNT_TIME:
				who.pose = ""
				who.say(tr("Heh. Wait... FOOL'S gold?!"), Color(1, 0.6, 0.4), true)
				who.set_behavior(who.rest_behavior)
				queue_free()


## A greedy target at his post, near enough to see it, and nobody about.
func _check_for_thief() -> void:
	var t: Node3D = Bounties.target
	if t == null or not is_instance_valid(t) or Bounties.status != "hunting" or Bounties.active == null or not Bounties.active.greedy:
		return
	if t.is_dead() or t.get_meta("surrendered", false) or not t.state in ["guard", "routine"]:
		return
	if t.global_position.distance_to(global_position) > LURE_RANGE or Players.distance_to_nearest(global_position) < HIDE:
		return
	who = t
	who.set_behavior("scripted")
	who.say(tr("Well now... what's that shinin' over there?"), Color(1, 0.9, 0.6), true)
	who.steer_to(global_position, false)
	state = "coming"
	_look = 0.5


func _still_on() -> bool:
	return is_instance_valid(who) and not who.is_dead() and not who.get_meta("surrendered", false) and Bounties.target == who


func _caught() -> void:
	Notify.push(tr("Caught red-handed"), tr("%s's got both hands in a sack of fool's gold.") % Bounties.active.target_name, Notify.GOOD)
	Bounties.surrender()
	queue_free()


func _give_up() -> void:
	if is_instance_valid(who) and not who.is_dead() and not who.get_meta("surrendered", false):
		who.pose = ""
	queue_free()
