extends WorldEvent
## Outlaw ambush (GDD §12): out on the open trail, road agents come up out of
## the rocks ahead. Fight them (whatever's in their pockets is yours, and the
## law is grateful) or ride for it. Red Creek only.

const TOWN_RADIUS := 70.0  ## they don't try it this close to the sheriff
const ESCAPE := 90.0  ## put this much ground between you and them
const POCKETS := [12, 35]
const SHOUTS := ["Your money or your life!", "End of the line, friend!", "Hands where I can see 'em!", "Nice horse. We'll take it."]

var gang: Array[Node3D] = []
var loot := 0


func can_start(_d: Node) -> bool:
	if not western() or director.get_tree().get_first_node_in_group("world_region") == null:
		return false
	var p := player()
	if p == null:
		return false
	var h := Health.find_on(p)
	return Vector2(p.global_position.x, p.global_position.z).length() > TOWN_RADIUS and (h == null or not h.is_dead())


func start() -> bool:
	cooldown = 420.0
	weight = 0.9
	time_left = 150.0
	var p := player()
	var ahead: Vector3 = -p.global_basis.z
	var horse: Node3D = p.get("mount")
	if horse:
		ahead = horse.global_basis.z  # where the horse is going
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	var count := 2 + rng.randi() % 2 + mini(Players.all().size() - 1, 2)  # a bigger posse draws a bigger gang
	for i in count:
		var dir := ahead.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var npc := spawn_npc("criminal", tr("Road agent"), p.global_position + dir * rng.randf_range(20.0, 28.0))
		npc.add_to_group("outlaws")
		npc.lines = PackedStringArray([tr("Should've stayed in town.")])
		gang.append(npc)
		npc.engage(p)
	gang[0].say(tr(pick(SHOUTS)), Color(1, 0.5, 0.4), true)
	title = tr("Ambush!")
	description = tr("Road agents on the trail! Fight them off - or ride for it.")
	Notify.push(title, description, Notify.BAD)
	return true


func standing() -> Array:
	return gang.filter(func(g: Node3D) -> bool: return is_instance_valid(g) and not g.is_dead())


func tick(_dt: float) -> void:
	var left := standing()
	if left.is_empty():
		for g in gang:
			loot += rng.randi_range(POCKETS[0], POCKETS[1])
		Economy.earn(loot, "Road agents' pockets", "event_ambush")
		Factions.change(Factions.LAW, 1)
		Progression.add_reputation(5, tr("Fought off road agents"))
		finish("survived", tr("The road agents are down. Their pockets held %s.") % money(loot), Notify.GOOD)
		return
	var near := false
	for g: Node3D in left:
		if Players.distance_to_nearest(g.global_position) < ESCAPE:
			near = true
	if not near:
		finish("escaped", tr("You left the road agents in the dust."))


func timeout() -> void:
	finish("ended", tr("The road agents slink back into the rocks."))


func _cleanup() -> void:
	free_later(gang)


func status() -> String:
	return tr("Road agents: %d left") % standing().size()
