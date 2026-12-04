extends WorldEvent
## An NPC walks up and challenges you: a coin flip, or a race to a place.

const R := NpcProfile.Role
const ISLAND_PLACES := {"pier": "the end of the pier", "harbor": "the harbour", "tiki_bar": "Tiki Loco", "market": "the market",
	"plaza": "the casino plaza", "beach": "the beach", "alley": "the alley"}
const WESTERN_PLACES := {"pier": "the creek ford", "harbor": "the livery stable", "market": "the general store",
	"casino_entrance": "the saloon doors", "beach": "the creek", "alley": "the back lots", "mirador": "the lookout", "hotel": "the hotel"}
const OPENERS := ["Hey, you! Yeah, you. Care for a little wager?", "I'm feelin' lucky today, stranger. You?",
	"Bet you ain't got the nerve.", "Ma says gamblin's the devil's work. Ma ain't here."]

var npc: Node3D
var stake := 0
var variant := ""
var place_tag := ""
var place_pos := Vector3.ZERO
var race_time := 0.0
var racing := false
var _said := false


func can_start(d: Node) -> bool:
	npc = d.pick_npc([R.TOURIST, R.RESIDENT], 6.0, 30.0)
	return npc != null and Economy.cash >= 20


func start() -> bool:
	weight = 1.2
	stake = mini(pick([20, 30, 50, 75, 100, 150]), Economy.cash)
	variant = "coin"
	var p := player().global_position
	var tags := places().keys()
	tags.shuffle()
	for tag in tags:
		for spot in NpcDirector.places(tag):
			var d: float = p.distance_to(spot)
			if d > 25.0 and d < 80.0 and rng.randf() < 0.6:
				variant = "race"
				place_tag = tag
				place_pos = spot
				race_time = snappedf(d / 6.5 + 6.0, 1.0)
				break
		if variant == "race":
			break
	claim(npc)
	title = tr("A Wager!")
	description = tr("%s wants to bet you %s.") % [npc.npc_name, money(stake)]
	time_left = 45.0
	return true


func tick(_dt: float) -> void:
	if racing:
		if player().global_position.distance_to(place_pos) < 4.5:
			Economy.earn(stake * 2, "Wager won", "event_bet")
			finish("won", tr("Made it! %s pays you %s.") % [npc.npc_name, money(stake * 2)], Notify.GOOD)
		return
	if npc.is_dead() or npc.state != "scripted":
		finish("cancelled")
		return
	if approach(npc) and not _said:
		_said = true
		npc.say(tr(pick(OPENERS)), Color(1, 0.85, 0.5), true)


func on_talk(n: Node3D) -> void:
	if racing or n != npc:
		return
	if variant == "coin":
		ask(tr("%s flips a coin. Stake: %s. Call it right and you get double.") % [npc.npc_name, money(stake)],
			[tr("Heads"), tr("Tails"), tr("No thanks")], _coin)
	else:
		ask(tr("\"I'll bet %s you can't make it in %d seconds to %s.\" Win and you get %s.") % [money(stake), int(race_time), place_name(), money(stake * 2)],
			[tr("Deal! (%s)") % money(stake), tr("No thanks")], _race)


func _coin(choice: int) -> void:
	if choice < 0 or choice > 1:
		_decline()
		return
	if Economy.spend(stake, "Wager", "event_bet") != Economy.Result.OK:
		Notify.push(title, tr("You don't have enough money."), Notify.BAD)
		return
	var flip := rng.randi() % 2
	var side: String = [tr("Heads"), tr("Tails")][flip]
	if flip == choice:
		Economy.earn(stake * 2, "Wager won", "event_bet")
		npc.say(tr("%s?! That can't be!") % side, Color(1, 0.6, 0.5), true)
		finish("won", tr("%s! You win %s.") % [side, money(stake * 2)], Notify.GOOD)
	else:
		npc.say(tr("%s! Hahaha!") % side, Color(0.6, 1, 0.6), true)
		finish("lost", tr("%s. You lose %s.") % [side, money(stake)], Notify.BAD)


func _race(choice: int) -> void:
	if choice != 0:
		_decline()
		return
	if Economy.spend(stake, "Wager", "event_bet") != Economy.Result.OK:
		Notify.push(title, tr("You don't have enough money."), Notify.BAD)
		return
	racing = true
	time_left = race_time
	description = tr("Run to %s!") % place_name()
	npc.say(tr("Go! The clock's tickin'!"), Color(1, 0.85, 0.5), true)


func _decline() -> void:
	npc.say(tr(pick(["Yellow-belly!", "Pfft. Greenhorn.", "Suit yourself. More money for me."])), Color(0.85, 0.85, 0.85), true)
	finish("declined")


func timeout() -> void:
	if racing:
		finish("lost", tr("Too late! %s keeps your %s.") % [npc.npc_name, money(stake)], Notify.BAD)
	else:
		npc.say(tr("Forget it, then."), Color(0.85, 0.85, 0.85), true)
		finish("ignored")


func status() -> String:
	if racing:
		return tr("To %s: %d m") % [place_name(), int(player().global_position.distance_to(place_pos))]
	return tr("Talk to %s") % npc.npc_name


## The race destinations of this map (tag -> name).
func places() -> Dictionary:
	return WESTERN_PLACES if western() else ISLAND_PLACES


func place_name() -> String:
	return tr(places().get(place_tag, ISLAND_PLACES.get(place_tag, place_tag)))
