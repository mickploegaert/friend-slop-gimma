class_name CardShark
extends Node
## The Card Shark (GDD §16): "a cheat sits in the saloon. Players can catch him,
## beat him at cards, or follow him to his gang." The target of a poster with
## `deals_at` sits at that table in town while his gang waits at the hideout.
## Walk up and press E:
##   - Call him a cheat. Only stands up if you've just seen him palm a card (a
##     few seconds back, from within 6 m): the room saw it too, and he folds.
##     Without proof he takes offence and walks out, to his gang.
##   - Play him one hand for $25 (five cards each, face up). Win and he can't
##     cover the pot: he comes quietly rather than face Mara over the debt. He
##     cheats when he's losing (an ace from his cuff) - call him on it then.
##   - Or let him be and follow him: after a while he rides for his gang anyway,
##     and the fight's at the camp.
## Runs on the host (the bounty does).

const STAKE := 25
const SEE := 6.0  ## close enough to see his hands
const FRESH := 4.0  ## seconds a palmed card stays fresh enough to call
const SIT_FOR := 240.0  ## then he cashes out and rides for his gang
const TELL_EVERY := Vector2(7.0, 12.0)

var shark: Node3D
var table: Node3D
var camp_home := Vector3.INF  ## where his gang waits (his spot at the hideout)
var leaving := false
var rng := RandomNumberGenerator.new()
var _tell := 6.0
var _tell_at := -100.0  ## when he last palmed a card (seconds, Time)
var _seen := false  ## a rider was close enough to see that one
var _sat := 0.0


## Sits `target` down at `at_table` (the poker table) with a CardShark brain.
static func seat(target: Node3D, at_table: Node3D) -> CardShark:
	var cs := CardShark.new()
	cs.name = "CardShark"
	cs.shark = target
	cs.table = at_table
	cs.camp_home = target.home
	cs.rng.randomize()
	target.add_child(cs)
	var spot := at_table.to_global(Vector3(0, 0.05, -1.15))
	target.global_position = spot
	target.home = spot
	target.reset_physics_interpolation()
	target.rest_behavior = "scripted"
	target.set_behavior("scripted")
	target.stop()
	target.set_meta("dealing", true)
	target.face(at_table, 9999.0)
	return cs


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(dt: float) -> void:
	if leaving or not is_instance_valid(shark) or shark.is_dead() or shark.get_meta("surrendered", false):
		return
	_sat += dt
	if _sat > SIT_FOR:
		ride_off(tr("%s cashes out and heads for the door. Follow him: he's riding for his gang."))
		return
	_tell -= dt
	if _tell <= 0.0:
		_tell = rng.randf_range(TELL_EVERY.x, TELL_EVERY.y)
		palm()


## The tell: a card goes up his sleeve. Anybody close enough sees it.
func palm(what := "") -> void:
	_tell_at = _now()
	_seen = Players.distance_to_nearest(shark.global_position) <= SEE
	shark.say(what if what != "" else tr("*slips a card into his cuff*"), Color(0.75, 0.75, 0.75), true)


func caught_in_the_act() -> bool:
	return _seen and _now() - _tell_at <= FRESH


## E on him: the choice.
func offer() -> void:
	var dialogs := get_tree().get_nodes_in_group("choice_dialog")
	if dialogs.is_empty():
		return
	dialogs[0].ask(shark.npc_name, tr("\"Pull up a chair, friend. Friendly stakes, friendly game.\""),
		[tr("Call him a cheat"), tr("Play a hand ($%d)") % STAKE, tr("Leave him be")], func(choice: int) -> void:
			if choice == 0:
				accuse()
			elif choice == 1:
				play_hand())


## Call him out. True if it stuck.
func accuse() -> bool:
	if leaving or Bounties.target != shark:
		return false
	if caught_in_the_act():
		shark.say(tr("Now hold on, that card was... aw, hell."), Color(1, 0.8, 0.5), true)
		Notify.push(tr("Caught cheating"), tr("The whole room saw the card in his cuff. %s folds.") % shark.npc_name, Notify.GOOD)
		_fold()
		return true
	ride_off(tr("\"Them's fighting words, and you can't prove a one of 'em.\" %s walks out on you: follow him to his gang."))
	return false


## One hand, five cards each, face up. "won" / "lost" / "broke" (can't stake).
func play_hand() -> String:
	if leaving or Bounties.target != shark:
		return ""
	if Economy.spend(STAKE, tr("Hand of cards with %s") % shark.npc_name, "gamble") != Economy.Result.OK:
		Notify.push(shark.npc_name, tr("\"Come back when you've got $%d, friend.\"") % STAKE, Notify.BAD)
		return "broke"
	var game := PokerGame.new(PackedStringArray([tr("You"), shark.npc_name]), rng.randi())
	game.deal()
	var yours: Array = game.hands[0]
	var his: Array = game.hands[1]
	var result := PokerGame.beats(PokerGame.evaluate(yours), PokerGame.evaluate(his))
	if result > 0 and rng.randf() < 0.6:  # losing: an ace from his cuff
		his[his.size() - 1] = 12  # (ace of the first suit)
		result = PokerGame.beats(PokerGame.evaluate(yours), PokerGame.evaluate(his))
		palm(tr("*an ace slides out of his cuff*"))
	var show := func(h: Array) -> String: return ", ".join(h.map(func(c: int) -> String: return PokerGame.card_name(c)))
	if result > 0:
		Economy.earn(STAKE * 2, tr("Hand of cards with %s") % shark.npc_name, "gamble")
		Notify.push(tr("You win the hand"), tr("Yours: %s. His: %s. He can't cover the pot - and won't face Mara over the debt.") % [show.call(yours), show.call(his)], Notify.GOOD)
		_fold()
		return "won"
	Notify.push(tr("He rakes in the pot"), tr("Yours: %s. His: %s.") % [show.call(yours), show.call(his)], Notify.BAD)
	shark.say(tr("Better luck next time, friend."), Color(1, 0.9, 0.6), true)
	return "lost"


func _fold() -> void:
	shark.remove_meta("dealing")
	Bounties.surrender()


## Up from the table and out on foot to his gang at the hideout: follow him.
func ride_off(message: String) -> void:
	if leaving:
		return
	leaving = true
	shark.remove_meta("dealing")
	var home: Vector3 = camp_home
	var region := get_tree().get_first_node_in_group("world_region")
	var route := PackedVector3Array()
	if region and region.has_method("trail_to"):
		var trail: Array = region.trail_to(home)
		route = PackedVector3Array([trail[0], trail[1], home])
	else:
		route = PackedVector3Array([home])
	# out of the saloon by the town's walkways first (a straight line hits the wall)
	var path := NavigationServer3D.map_get_path(shark.get_world_3d().navigation_map, shark.global_position, route[0], true)
	var lanes := PackedVector3Array()
	for i in range(1, path.size()):
		if lanes.is_empty() or path[i].distance_to(lanes[lanes.size() - 1]) > 1.0:
			lanes.append(path[i])
	route = lanes + route
	shark.home = home
	shark.route = route
	shark.route_index = 0
	shark.rest_behavior = "guard"
	shark.arrive_behavior = "guard"
	shark.set_meta("walking_out", true)  # he walks out on you, no gunplay unless you start it
	shark.set_behavior("travel")
	shark.say(tr("I'm done here."), Color(1, 0.9, 0.6), true)
	Bounties._temper_done = false  # on the trail and at the camp he's himself again
	Bounties.set_lead(home, 30.0)
	Notify.push(shark.npc_name, message % shark.npc_name if message.contains("%s") else message, Notify.EVENT)
