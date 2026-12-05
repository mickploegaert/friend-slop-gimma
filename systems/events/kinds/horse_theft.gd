extends WorldEvent
## Horse thief (GDD §12). A drifter swings up on one of Eli's horses at the
## stables and gallops for Dry Gulch ranch, where the thieves keep their stock.
## Shoot him or lasso him out of the saddle before he's clear of town and Eli
## pays you, with the horse back in its stall. Let him go and the stables are a
## horse short for the day (Eli finds it later). Red Creek only.

const STABLES := Vector3(28.5, 0, 6.0)  ## where Eli's horses stand
const RANCH := Vector3(-30, 0, 135)  ## Dry Gulch: horse thieves' country
const REWARD := 40
const GONE := 140.0  ## this far from the stables and he's away
const SHOUTS := ["Horse thief! Somebody stop him!", "He's got %s! Stop that man!", "Thief! THIEF!"]

var thief: Node3D
var horse: Horse
var _stall: Transform3D
var _downed_by: Node3D


func can_start(_d: Node) -> bool:
	if not western() or director.get_tree().get_first_node_in_group("world_region") == null:
		return false
	var p := player()
	return p != null and p.global_position.distance_to(STABLES) < 100.0 and _stable_horse() != null


## One of Eli's horses standing at the stables, nobody on it.
func _stable_horse() -> Horse:
	var best: Horse = null
	for h in director.get_tree().get_nodes_in_group("horses"):
		var hh := h as Horse
		if hh == null or hh.owned_by != "Eli" or hh.rider != null or hh.owner_player != null or hh.puppet:
			continue
		var d := hh.global_position.distance_to(STABLES)
		if d < 40.0 and (best == null or d < best.global_position.distance_to(STABLES)):
			best = hh  # the nearest (gunfire may have shied them off a way)
	return best


func start() -> bool:
	horse = _stable_horse()
	if horse == null:
		return false
	cooldown = 900.0
	weight = 0.6
	time_left = 90.0
	_stall = horse.global_transform
	thief = spawn_npc("criminal", tr("Horse thief"), horse.global_position + horse.global_basis.x * 1.2)
	thief.add_to_group("outlaws")
	thief.set_meta("fleeing", true)
	thief.set_meta("bolting", true)  # in the saddle he rides on, whatever happens round him
	thief.set_meta("horse", horse)
	thief.set_meta("rides", true)
	thief.lines = PackedStringArray([tr("She's mine now, mister!")])
	var trail: Array = RedCreekTown.trail_to(RANCH)
	thief.route = PackedVector3Array([trail[0], trail[1]])
	thief.route_index = 0
	thief.arrive_behavior = "guard"
	thief.set_behavior("travel")  # swings up on the horse and goes
	var eli := NpcDirector.find_npc("stable_boy_eli")
	var shout: String = tr(pick(SHOUTS))
	if "%s" in shout:
		shout = shout % horse.horse_name
	if eli:
		eli.say(shout, Color(1, 0.8, 0.5), true)
	NpcDirector.report("theft", STABLES, thief, 30.0)
	NpcDirector.npc_knocked_out.connect(_on_knockout)
	title = tr("Horse Thief!")
	description = tr("Somebody's riding off on %s from the stables, headed for Dry Gulch. Eli pays %s to have the horse back.") % [horse.horse_name, money(REWARD)]
	Notify.push(title, description, Notify.EVENT)
	return true


## Down, roped out of the saddle, or hands up: he's stopped.
func stopped() -> bool:
	return not is_instance_valid(thief) or thief.is_dead() or thief.get_meta("surrendered", false) \
		or thief.get_meta("hogtied", false) or (thief.get_node_or_null("Mount") == null and thief.state == "scripted")


## Stopped by a rider? (A lasso, a surrender or a hogtie always is; a body
## only if a rider's bullet put it there.)
func by_rider() -> bool:
	if is_instance_valid(thief) and thief.is_dead():
		return Players.is_player(_downed_by)
	return true


func _on_knockout(npc: Node3D, by: Node3D) -> void:
	if npc == thief:
		_downed_by = by


func tick(_dt: float) -> void:
	if not is_instance_valid(thief):
		_settle(false)
		return
	if stopped():
		_settle(true)
		return
	var flat := Vector2(thief.global_position.x - STABLES.x, thief.global_position.z - STABLES.z).length()
	if flat > GONE:
		thief.set_meta("got_away", true)
		thief.visible = false
		thief.collision_layer = 0
		thief.set_process(false)
		thief.set_physics_process(false)
		_settle(false)


func _settle(caught: bool) -> void:
	if outcome != "":
		return
	if caught and not by_rider():
		finish("stopped_by_town", tr("Somebody in town brought the thief down. Eli gets %s back.") % horse.horse_name, Notify.INFO)
	elif caught:
		Economy.earn(REWARD, "Eli's thanks for %s" % horse.horse_name, "event_horse_thief")
		Factions.change(Factions.LAW, 1)
		Progression.add_reputation(5, tr("Stopped a horse thief"))
		finish("stopped", tr("Eli gets %s back and presses %s into your hand.") % [horse.horse_name, money(REWARD)], Notify.GOOD)
	else:
		finish("escaped", tr("The thief rode off with %s. Eli kicks the water trough.") % horse.horse_name, Notify.BAD)


func timeout() -> void:
	_settle(stopped())


## The horse goes home (stopped: Eli leads it back; escaped: it turns up again
## later, the way stolen horses in Red Creek do) unless a player's riding it.
func _cleanup() -> void:
	if NpcDirector.npc_knocked_out.is_connected(_on_knockout):
		NpcDirector.npc_knocked_out.disconnect(_on_knockout)
	if is_instance_valid(thief):
		thief.remove_meta("bolting")
		if thief.get_node_or_null("Mount"):
			thief.set_behavior("scripted")  # puts the horse down where it stands
		free_later([thief])
	if is_instance_valid(horse) and horse.rider == null:
		var stalls := _stall_parent()
		if stalls and horse.get_parent() != stalls:
			horse.reparent(stalls)
		horse.name = horse.horse_name  # dismounting renamed it after the thief
		horse.global_transform = _stall
		horse.halt()
		horse.reset_physics_interpolation()


func _stall_parent() -> Node:
	var town := director.get_tree().get_first_node_in_group("world_region")
	return town.get_node_or_null("Horses") if town else null


func status() -> String:
	return tr("Catch the horse thief") if not stopped() else ""
