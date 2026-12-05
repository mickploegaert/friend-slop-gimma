extends WorldEvent
## Saloon brawl (GDD §11 and §12: "a duel turns into a full saloon brawl", "a
## player shoots a lamp and a fight breaks out"). Starts when somebody shoots
## one of the saloon's lamps, or now and then on its own while you're in
## there. Four brawlers (regulars, topped up with rowdy drifters) go at each
## other with their fists, and at whoever shot the lamp. Every one a rider
## puts on the floor is worth $10 from Kitty, less $5 for the lamp if it was
## you. Fists only on their side; nobody dies of it, they're out cold.

const R := NpcProfile.Role
const SIZE := 4  ## brawlers
const PER_KO := 10
const LAMP_BILL := 5
const SHOUTS := ["SALOON FIGHT!", "You spilled my drink!", "Who threw that?!", "Get off my hat!", "That's MY bottle!",
	"I'll learn you some manners!", "Somebody hold my whiskey!"]
const KITTY := ["Not the mirror! Not AGAIN!", "Take it outside, you animals!", "Somebody's paying for that!"]

var brawlers: Array[Node3D] = []
var cause: Node3D  ## who shot the lamp (null: it just started)
var spill := false  ## GDD §11 "a duel turns into a saloon brawl": a foul in the street, and the saloon empties onto it
var floored := 0  ## knocked out by riders
var _drifters: Array[Node3D] = []
var _retarget := 0.0
var _shout := 0.0


func _saloon() -> Node3D:
	var town := director.get_tree().get_first_node_in_group("world_region")
	return town.get_node_or_null("Saloon") as Node3D if town else null


## Inside the saloon's ground floor.
func inside(p: Vector3) -> bool:
	var s := _saloon()
	if s == null:
		return false
	var l := s.to_local(p)
	return absf(l.x) < 7.3 and absf(l.z) < 5.8 and l.y < 2.0 and l.y > -1.0


func can_start(d: Node) -> bool:
	if not western() or _saloon() == null:
		return false
	for e in d.active:
		if e.id == id:
			return false
	var who: Node3D = d.get_meta("brawl_cause") if d.has_meta("brawl_cause") else player()
	if d.get_meta("brawl_spill", false):  # out in the street in front of the saloon
		return is_instance_valid(who)
	return is_instance_valid(who) and inside(who.global_position)


func start() -> bool:
	cooldown = 600.0
	weight = 0.5
	time_left = 75.0
	cause = director.get_meta("brawl_cause") if director.has_meta("brawl_cause") else null
	director.remove_meta("brawl_cause")
	spill = director.get_meta("brawl_spill", false)
	director.remove_meta("brawl_spill")
	if not Players.is_player(cause):
		cause = null
	var saloon := _saloon()
	for n in director.get_tree().get_nodes_in_group("npcs"):
		if brawlers.size() >= SIZE - 1:  # always at least one stranger in it
			break
		if n.is_dead() or n.has_meta("event") or n.shop or not n.visible or n.state != "routine" \
				or not n.profile.role in [R.RESIDENT, R.CRIMINAL, R.TOURIST] or not inside(n.global_position):
			continue
		claim(n)
		brawlers.append(n)
	var i := 0
	while brawlers.size() < SIZE:  # rowdy drifters off the trail, stood at the bar
		var at := saloon.to_global(Vector3(-4.6 + i * 1.3, 0.2, -2.0))
		if spill:  # ...or piling out of the doors into the street
			at = saloon.to_global(Vector3(-3.0 + i * 2.0, 0.2, 10.0))
		var d := spawn_npc("criminal", tr("Rowdy drifter"), at, false)
		if not spill:
			d.global_position = at  # (spawn_npc stands them on the roof otherwise)
		at = d.global_position
		d.home = at
		d.reset_physics_interpolation()
		claim(d)
		brawlers.append(d)
		_drifters.append(d)
		i += 1
	for b in brawlers:
		b.combat_override = NpcProfile.Combat.MELEE
		b.set_meta("brawling", true)
	_assign()
	var kitty := NpcDirector.find_npc("miss_kitty")
	if kitty:
		kitty.say(tr(pick(KITTY)), Color(1, 0.75, 0.6), true)
	if spill:
		brawlers[0].say(tr("FOUL! He drew early! Get him, boys!"), Color(1, 0.6, 0.4), true)
	else:
		brawlers[0].say(tr("Who shot the lamp?! YOU!") if cause else tr(pick(SHOUTS)), Color(1, 0.6, 0.4), true)
	title = tr("Saloon Brawl!")
	description = tr("Fists are flying in the saloon. Kitty pays %s for every brawler you put on the floor.") % money(PER_KO)
	if spill:
		description = tr("You fouled the duel and the saloon's emptied into the street. Kitty pays %s for every brawler you put on the floor.") % money(PER_KO)
	Notify.push(title, description, Notify.EVENT)
	NpcDirector.npc_knocked_out.connect(_on_knockout)
	return true


func standing() -> Array:
	return brawlers.filter(func(b: Node3D) -> bool: return is_instance_valid(b) and not b.is_dead())


## Everyone without someone to hit picks someone: the lamp-shooter first,
## then mostly each other, now and then a rider who's in the room.
func _assign() -> void:
	var up := standing()
	var riders := Players.all().filter(func(p: Node3D) -> bool: return not p.get("dead") and inside(p.global_position))
	for b in up:
		var t: Node3D = b.threat if is_instance_valid(b.threat) else null
		if t and b.state == "attack" and not (t.has_method("is_dead") and t.is_dead()) and not (Players.is_player(t) and t.get("dead")):
			continue
		var others := up.filter(func(o: Node3D) -> bool: return o != b)
		var pick_one: Node3D = null
		if cause and b == up[0] and cause in riders:
			pick_one = cause
		elif not riders.is_empty() and (others.is_empty() or rng.randf() < 0.3):
			pick_one = riders[rng.randi() % riders.size()]
		elif not others.is_empty():
			pick_one = others[rng.randi() % others.size()]
		if pick_one:
			b.engage(pick_one)


func tick(dt: float) -> void:
	_retarget -= dt
	_shout -= dt
	if _retarget <= 0.0:
		_retarget = 1.5
		_assign()
	var up := standing()
	if up.is_empty():
		_end()
		return
	if _shout <= 0.0:
		_shout = rng.randf_range(2.5, 5.0)
		up[rng.randi() % up.size()].say(tr(pick(SHOUTS)), Color(1, 0.6, 0.4), true)
	description = tr("Saloon brawl: %d still standing. Kitty pays %s a head.") % [up.size(), money(PER_KO)]


func _on_knockout(npc: Node3D, by: Node3D) -> void:
	if not npc in brawlers:
		return
	if Players.is_player(by):
		floored += 1
	if standing().is_empty():
		_end()


func _bill() -> String:
	if spill or cause == null or cause != player() or Economy.cash <= 0:  # (no lamp broken in a street fight)
		return ""
	Economy.spend(mini(LAMP_BILL, Economy.cash), tr("Kitty's lamp"), "event_brawl")
	return tr(" She keeps %s back for the lamp.") % money(LAMP_BILL)


func _end() -> void:
	if outcome != "":
		return
	if floored > 0:
		var pay := floored * PER_KO
		Economy.earn(pay, "Kitty, for clearing the saloon", "event_brawl")
		Progression.add_reputation(2 * floored, tr("Won a saloon brawl"))
		finish("won", tr("The last brawler hits the sawdust. Kitty pays %s for the %d you put there.") % [money(pay), floored] + _bill(), Notify.GOOD)
	else:
		finish("over", tr("The brawl's over. Kitty sweeps up the glass.") + _bill(), Notify.INFO)


func timeout() -> void:
	finish("fizzled", tr("The brawl runs out of steam, and somebody starts the piano again.") + _bill())


func _cleanup() -> void:
	if NpcDirector.npc_knocked_out.is_connected(_on_knockout):
		NpcDirector.npc_knocked_out.disconnect(_on_knockout)
	for b in brawlers:
		if is_instance_valid(b):
			b.remove_meta("brawling")
			b.combat_override = -1
			b.threat = null
			if not b.is_dead() and not b in _drifters:
				b.set_behavior("routine")
	for d in _drifters:  # they sleep it off, then ride on
		if is_instance_valid(d) and not d.is_dead():
			d.set_behavior("scripted")
	free_later(_drifters, 20.0)


func status() -> String:
	return description
