extends WorldEvent
## A secret bounty offer (GDD §12). One of the Broker's runners sidles up: some
## names never make it onto the sheriff's board, and he sells them. Pay and a
## new poster - one only you know about - goes up on the board. Red Creek only.

const PRICE := 60
const PITCHES := ["Some names never make the sheriff's board. I sell 'em.", "Psst. There's a bounty nobody's posted. Interested?",
	"The Broker sends his regards - and a name worth more than any on that board."]

var stranger: Node3D
var poster: BountyData
var _asked := false
var _walk := 0.0


func can_start(_d: Node) -> bool:
	if not western() or player() == null or Bounties.secrets_left().is_empty():
		return false
	var p := player()
	return Vector2(p.global_position.x, p.global_position.z).length() < 60.0  # in town


func start() -> bool:
	cooldown = 900.0
	weight = 0.6
	time_left = 90.0
	poster = pick(Bounties.secrets_left())
	var p := player()
	var behind: Vector3 = p.global_basis.z
	behind.y = 0.0
	stranger = spawn_npc("criminal", tr("Man in a grey duster"), p.global_position + behind.normalized() * 9.0, false)
	var walkable: Vector3 = stranger.closest_walkable(stranger.global_position)  # not inside a wall or a porch
	if walkable.distance_to(p.global_position) < 20.0:
		stranger.global_position = walkable + Vector3(0, 0.1, 0)
		stranger.reset_physics_interpolation()
	stranger.lines = PackedStringArray([tr("Keep your voice down.")])
	claim(stranger)
	title = tr("A Secret Offer")
	description = tr("A stranger in a grey duster wants a quiet word.")
	return true


func tick(dt: float) -> void:
	if not is_instance_valid(stranger) or stranger.is_dead():
		finish("ended", tr("The stranger's gone."))
		return
	_walk += dt
	if not _asked and _walk > 6.0 and stranger.global_position.distance_to(player().global_position) > 2.6:
		_walk = 0.0  # stuck behind something: he finds another way round (slips out of the crowd beside you)
		var side: Vector3 = player().global_basis.x * 2.0
		stranger.global_position = stranger.closest_walkable(player().global_position + side) + Vector3(0, 0.1, 0)
		stranger.reset_physics_interpolation()
	if not _asked and approach(stranger):
		_asked = true
		stranger.say(tr(pick(PITCHES)), Color(0.8, 0.8, 0.9), true)
		ask(tr("\"A name, a price and a place - %s for the lot. Nobody else hears it.\"") % money(PRICE),
			[tr("Pay %s") % money(PRICE), tr("Not interested")], _on_answer)


## 0 = pay, 1 = no (tests call this directly).
func _on_answer(choice: int) -> void:
	if outcome != "":
		return
	if choice != 0:
		stranger.say(tr("Suit yourself. Offer won't come twice."), Color(0.8, 0.8, 0.9), true)
		finish("declined", tr("You sent the stranger on his way."))
		return
	if Economy.spend(PRICE, "A secret bounty", "event_secret") != Economy.Result.OK:
		Notify.push(title, tr("Not enough money"), Notify.BAD)
		finish("declined", tr("The stranger doesn't do credit."))
		return
	Story.set_flag("secret_" + poster.id, 1)
	Bounties.changed.emit()
	stranger.say(tr("%s. That's all you'll get from me.") % poster.target_name, Color(0.8, 0.8, 0.9), true)
	finish("bought", tr("A new poster on the board: %s, %s.") % [poster.target_name, money(poster.reward)], Notify.GOLD)


func timeout() -> void:
	finish("ended", tr("The stranger lost patience and slipped away."))


func _cleanup() -> void:
	if is_instance_valid(stranger) and player():
		run_from_player(stranger)
	free_later([stranger], 8.0)
