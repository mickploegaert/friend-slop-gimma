extends WorldEvent
## A horse race (GDD §7: "live bets (duel, horse race)"). Three local riders
## line up at the east end of Main Street and race 90 m down the canyon trail.
## Anyone close to the start can back a horse at the odds called; the race is
## run for real (each horse's pace wobbles every second), first past the post
## pays. Red Creek only.

const GAME := "horse_race"
const STAKES := [10, 25]
const START := Vector3(55, 0, 2)
const FINISH := Vector3(135, 0, 38)  ## the canyon mouth, down the trail (kept clear of mesas)
const BET_RANGE := 40.0
const RUNNERS := [["Lightning", 0, Color(0.7, 0.15, 0.12)], ["Old Molasses", 1, Color(0.15, 0.3, 0.6)], ["Sidewinder", 4, Color(0.85, 0.7, 0.2)]]

var horses: Array[Horse] = []
var chance: Array[float] = []  ## each runner's chance to win (sets the odds)
var pays: Array[float] = []  ## payout per dollar, stake included
var dist: Array[float] = []  ## metres run
var pace: Array[float] = []
var lanes: Array[Vector3] = []
var backed := -1
var stake := 0
var phase := "parade"  ## parade / off / done
var winner := -1
var _t := 0.0
var _asked := false
var _wobble := 0.0


func can_start(_d: Node) -> bool:
	return western() and Players.local() != null


func start() -> bool:
	cooldown = 420.0
	weight = 0.9
	time_left = 90.0
	var w := [rng.randf_range(1.0, 2.0), rng.randf_range(0.6, 1.4), rng.randf_range(0.4, 1.0)]
	var total: float = w[0] + w[1] + w[2]
	var region: Node3D = director.get_tree().get_first_node_in_group("world_region")
	var parent: Node = region if region else director.get_tree().current_scene
	var across := (FINISH - START).normalized().cross(Vector3.UP)
	for i in RUNNERS.size():
		chance.append(w[i] / total)
		pays.append(snappedf(0.9 / chance[i], 0.1))
		dist.append(0.0)
		pace.append(0.0)
		var h := Horse.new()
		h.name = "Racer%d" % i
		h.horse_name = RUNNERS[i][0]
		h.coat = RUNNERS[i][1]
		h.puppet = true  # we move it; it only animates its gait
		parent.add_child(h)
		lanes.append(across * (i - 1) * 2.2 + Vector3(0, 0.05, 0))
		h.global_position = START + lanes[i]
		h.look_at(h.global_position + (FINISH - START), Vector3.UP, true)
		h.get_node("Interactable").enabled = false
		_jockey(h, RUNNERS[i][2])
		horses.append(h)
	title = tr("Horse Race!")
	description = tr("A race at the east end of Main Street, down to the canyon mouth. %s pays %sx, %s %sx, %s %sx.") % [
		tr(RUNNERS[0][0]), pays[0], tr(RUNNERS[1][0]), pays[1], tr(RUNNERS[2][0]), pays[2]]
	Notify.push(title, description, Notify.EVENT)
	return true


## A rider in racing silks, legs astride.
func _jockey(h: Horse, silks: Color) -> void:
	var body := Node3D.new()
	body.name = "Jockey"
	body.position = Vector3(0, 0.55, -0.1)
	h.add_child(body)
	var look: Dictionary = NpcModel.make_look(NpcProfile.new(), rng.randi())
	look["shirt"] = silks
	look["hat"] = "cowboy"
	NpcModel.build(body, look, StandardMaterial3D.new())
	for leg in [["LegL", -1.0], ["LegR", 1.0]]:
		var n := body.get_node_or_null(leg[0]) as Node3D
		if n:
			n.rotation = Vector3(-1.1, 0.0, leg[1] * 0.35)


func tick(dt: float) -> void:
	_t += dt
	var p := player()
	if not _asked and phase == "parade" and p and p.global_position.distance_to(START) < BET_RANGE:
		_asked = true
		_offer()
	if phase == "parade":
		if _t > (16.0 if _asked and backed < 0 and _dialog_open() else 8.0):
			phase = "off"
			Sfx.play("shot_revolver", 0.0)  # the starter's pistol
			Notify.push(title, tr("And they're off!"), Notify.INFO)
		return
	if phase != "off":
		return
	_wobble -= dt
	if _wobble <= 0.0:  # every second each horse finds or loses a stride
		_wobble = 1.0
		for i in horses.size():
			pace[i] = 13.0 + chance[i] * 3.0 + rng.randf_range(-1.6, 1.6)
	var length := START.distance_to(FINISH)
	for i in horses.size():
		dist[i] = minf(length, dist[i] + pace[i] * dt)
		var h := horses[i]
		h.global_position = START.lerp(FINISH, dist[i] / length) + lanes[i]
		h.puppet_speed = pace[i]
		if dist[i] >= length and winner < 0:
			winner = i
	if winner >= 0:
		_result()


func _dialog_open() -> bool:
	var d := director.get_tree().get_first_node_in_group("choice_dialog") if director else null
	return d != null and d.visible


func _offer() -> void:
	var options := []
	for i in RUNNERS.size():
		for s in STAKES:
			options.append(tr("$%d on %s (pays $%d)") % [s, tr(RUNNERS[i][0]), roundi(s * pays[i])])
	options.append(tr("Just watch"))
	director.ask(tr("Horse race - place your bets!"), tr("Three horses, ninety metres, one winner."), options, _on_bet)


## Index into the options from _offer (tests call it directly).
func _on_bet(choice: int) -> void:
	if outcome != "" or phase != "parade" or choice < 0 or choice >= RUNNERS.size() * STAKES.size():
		return
	var runner: int = choice / STAKES.size()
	var amount: int = STAKES[choice % STAKES.size()]
	if not Wagers.place(GAME, amount, "Horse race bet on %s" % RUNNERS[runner][0]):
		Notify.push(title, tr("Not enough money"), Notify.BAD)
		return
	backed = runner
	stake = amount
	description = tr("You've got $%d on %s.") % [stake, tr(RUNNERS[runner][0])]


func _result() -> void:
	phase = "done"
	var name_: String = tr(RUNNERS[winner][0])
	for h in horses:
		h.puppet_speed = 0.0
	if backed < 0:
		finish("watched", tr("%s wins by a nose!") % name_)
	elif backed == winner:
		var win := roundi(stake * pays[winner])
		Wagers.pay(GAME, win, "Horse race win")
		finish("won", tr("%s wins! You collect %s.") % [name_, money(win)], Notify.GOOD)
	else:
		finish("lost", tr("%s wins. Your %s stays with the bookie.") % [name_, money(stake)], Notify.BAD)


func timeout() -> void:
	if phase != "done":
		winner = dist.find(dist.max()) if not dist.is_empty() else 0
		_result()


func _cleanup() -> void:
	var tree := director.get_tree() if director else null
	var leftovers: Array = horses.duplicate()
	if tree:
		tree.create_timer(8.0).timeout.connect(func() -> void:
			for h in leftovers:
				if is_instance_valid(h):
					h.queue_free())
	else:
		for h in leftovers:
			h.queue_free()


func status() -> String:
	return description
