extends WorldEvent
## A street duel (GDD §7: "live bets (duel)"; plan: betting on duels). Two
## townsfolk fall out and agree to settle it with pistols at ten paces. They
## walk apart on the street, a crowd's bookie calls the odds, and anyone close
## enough can back one of them. Then: steady... DRAW! The quicker hand wins and
## the other goes down winged (nobody dies - the doc's busy enough).
## Red Creek only.

const R := NpcProfile.Role
const GAME := "duel_bet"
const STAKES := [10, 25, 50]
const BET_RANGE := 30.0  ## how close you have to be to get the bookie's attention
const CALLOUTS := ["You cheated me at cards, %s!", "That was my horse you sold, %s!", "Nobody calls me yellow, %s!",
	"You been sweet on my sister, %s?", "Your dog dug up my garden for the last time, %s!"]
const ANSWERS := ["Name the time, then.", "Main Street. Ten paces.", "I'll see you in the street.", "Draw when you're ready, old man."]

var a: Node3D  ## the favourite
var b: Node3D  ## the underdog
var fav_chance := 0.6  ## chance `a` wins the draw
var pays_a := 1.5  ## payout per dollar staked (stake included)
var pays_b := 2.4
var backed: Node3D = null
var stake := 0
var phase := "gather"  ## gather / standoff / steady / done
var winner: Node3D = null
var _t := 0.0
var _asked := false
var _spots: Array[Vector3] = []
var _steady := 2.0
var _answered := false


func can_start(d: Node) -> bool:
	if not western():
		return false
	# townsfolk who keep to their porch will still step into the street for this
	var p := player()
	if p == null:
		return false
	var pool: Array = d.get_tree().get_nodes_in_group("npcs").filter(func(n: Node3D) -> bool:
		return not n.is_dead() and n.visible and n.state == "routine" and n.shop == null and not n.has_meta("event") \
			and not n.has_meta("leaving") and not n.has_meta("bounty") and not n.is_in_group("outlaws") and n.profile.role in [R.RESIDENT, R.TOURIST, R.CRIMINAL] \
			and n.global_position.distance_to(p.global_position) < 60.0)
	pool.shuffle()
	for first in pool:
		for second in pool:
			if second != first and first.global_position.distance_to(second.global_position) < 30.0:
				a = first
				b = second
				return true
	return false


func start() -> bool:
	cooldown = 300.0
	weight = 1.1
	claim(a)
	claim(b)
	fav_chance = rng.randf_range(0.55, 0.72)
	pays_a = snappedf(0.95 / fav_chance, 0.1)
	pays_b = snappedf(0.95 / (1.0 - fav_chance), 0.1)
	var mid: Vector3 = (a.global_position + b.global_position) * 0.5
	var axis: Vector3 = b.global_position - a.global_position
	axis.y = 0.0
	axis = axis.normalized() if axis.length() > 0.1 else Vector3.RIGHT
	_spots = [mid - axis * 5.0, mid + axis * 5.0]
	a.move_to(_spots[0])
	b.move_to(_spots[1])
	a.say(tr(pick(CALLOUTS)) % b.npc_name, Color(1, 0.7, 0.5), true)
	title = tr("A Duel in the Street!")
	description = tr("%s and %s are settling it with pistols. Odds on %s pay %sx, on %s %sx.") % [a.npc_name, b.npc_name, a.npc_name, pays_a, b.npc_name, pays_b]
	time_left = 60.0
	return true


func tick(dt: float) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) or a.is_dead() or b.is_dead():
		finish("cancelled", tr("The duel's off."))
		return
	_t += dt
	var p := player()
	if not _asked and phase in ["gather", "standoff"] and p and p.global_position.distance_to(a.global_position) < BET_RANGE:
		_asked = true
		_offer_bet()
	match phase:
		"gather":
			if _t > 1.5 and not _answered:
				_answered = true
				b.say(tr(pick(ANSWERS)), Color(1, 0.75, 0.55), true)
			if (a.arrived() and b.arrived()) or _t > 10.0:
				phase = "standoff"
				_t = 0.0
				for n in [a, b]:
					n.stop()
				a.face(b, 30.0)
				b.face(a, 30.0)
		"standoff":  # a moment for bets (longer if someone's at the bookie's)
			if _t > (14.0 if _asked and backed == null and _dialog_open() else 6.0):
				phase = "steady"
				_t = 0.0
				_steady = rng.randf_range(1.5, 3.0)
				a.say(tr("Steady..."), Color(1, 0.9, 0.7))
		"steady":
			if _t > _steady:
				_draw()


func _dialog_open() -> bool:
	var d := director.get_tree().get_first_node_in_group("choice_dialog") if director else null
	return d != null and d.visible


func _offer_bet() -> void:
	var options := []
	for s in STAKES:
		options.append(tr("$%d on %s (pays $%d)") % [s, a.npc_name, roundi(s * pays_a)])
	for s in STAKES:
		options.append(tr("$%d on %s (pays $%d)") % [s, b.npc_name, roundi(s * pays_b)])
	options.append(tr("Just watch"))
	director.ask(tr("Place your bets!"), tr("The bookie's taking money on the duel: %s is the favourite.") % a.npc_name, options, _on_bet)


## Index into the options from _offer_bet (tests call this directly).
func _on_bet(choice: int) -> void:
	if outcome != "" or phase in ["done"] or choice < 0 or choice >= STAKES.size() * 2:
		return
	var who: Node3D = a if choice < STAKES.size() else b
	var amount: int = STAKES[choice % STAKES.size()]
	if not Wagers.place(GAME, amount, "Duel bet on %s" % who.npc_name):
		Notify.push(title, tr("Not enough money"), Notify.BAD)
		return
	backed = who
	stake = amount
	description = tr("You've got $%d on %s.") % [stake, who.npc_name]


func _draw() -> void:
	phase = "done"
	winner = a if rng.randf() < fav_chance else b
	var loser: Node3D = b if winner == a else a
	winner.combat_override = NpcProfile.Combat.RANGED  # everybody out West owns a pistol
	winner.show_weapon(true)
	winner.face(loser, 30.0)
	Sfx.play("shot_revolver", 0.05)
	loser.pose = "cower"  # winged: down on one knee
	loser.say(tr("Agh! My arm!"), Color(1, 0.5, 0.4), true)
	winner.say(tr("Anyone else?"), Color(1, 0.85, 0.6), true)
	var p := player()
	if p and p.has_method("shake") and p.global_position.distance_to(winner.global_position) < 20.0:
		p.shake(0.15)
	if backed == null:
		finish("watched", tr("%s was quicker. %s will live, but won't forget it.") % [winner.npc_name, loser.npc_name])
	elif backed == winner:
		var win := roundi(stake * (pays_a if winner == a else pays_b))
		Wagers.pay(GAME, win, "Duel bet on %s" % winner.npc_name)
		finish("won", tr("%s was quicker! The bookie pays you %s.") % [winner.npc_name, money(win)], Notify.GOOD)
	else:
		finish("lost", tr("%s was quicker. Your %s goes to the bookie.") % [winner.npc_name, money(stake)], Notify.BAD)


func timeout() -> void:
	if phase != "done":
		_draw()


func _cleanup() -> void:
	# the loser stays down a few seconds, the winner holsters, then back to the day
	if director:
		director.get_tree().create_timer(4.0).timeout.connect(_holster)
	else:
		_holster()


func _holster() -> void:
	for n in [a, b]:
		if is_instance_valid(n) and not n.is_dead():
			var was: int = n.combat_override
			n.combat_override = NpcProfile.Combat.RANGED
			n.show_weapon(false)
			n.combat_override = was
			if n.pose == "cower":
				n.pose = ""


func status() -> String:
	return description
