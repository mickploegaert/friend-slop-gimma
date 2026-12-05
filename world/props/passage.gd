class_name Passage
extends StaticBody3D
## A fare-paying ride out of Red Creek (GDD §4: "travel by horse, wagon or
## train"): the stage line's post by the stagecoach and the ticket window on
## the station platform. Pick a stop, pay the fare, and a fade later you're
## there an hour on, without your horse (whistle for it). Only you go: in co-op
## each rider buys their own ticket.

@export var line_name := "Stage line"
@export var vehicle := "stage"  ## "stage" / "train": just words for the messages
## [label, where, fare]: where the ride ends (a little short of trouble).
var stops: Array = []

var _sign: Label3D


func _ready() -> void:
	var wood := NpcModel.mat(Color(0.36, 0.23, 0.13), 0.9)
	var board := NpcModel.mat(Color(0.55, 0.42, 0.26), 0.9)
	var width := maxf(1.1, tr(line_name).length() * 0.1 + 0.15)  # the board fits the line's name
	var parts := NpcModel.Parts.new()
	parts.box(wood, Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12))
	parts.box(board, Vector3(0, 1.75, 0.08), Vector3(width, 0.55, 0.05))
	var mi := MeshInstance3D.new()
	mi.mesh = parts.commit()
	add_child(mi)
	_sign = Label3D.new()
	_sign.text = tr(line_name).to_upper() + "\n" + tr("tickets")
	_sign.font_size = 40
	_sign.pixel_size = 0.004
	_sign.modulate = Color(0.15, 0.08, 0.04)
	_sign.outline_size = 0
	_sign.position = Vector3(0, 1.75, 0.115)
	add_child(_sign)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 1.9, 0.3)
	cs.shape = box
	cs.position.y = 0.95
	add_child(cs)
	var talk := CallbackInteractable.new()
	talk.name = "Interactable"
	talk.prompt = tr("%s: buy a ticket") % tr(line_name)
	talk.action = func(_i: Interactor) -> void: offer()
	add_child(talk)


## The timetable: one button per stop, with its fare.
func offer() -> void:
	var dialogs := get_tree().get_nodes_in_group("choice_dialog")
	if dialogs.is_empty():
		return
	var options: Array = stops.map(func(s: Array) -> String: return tr("%s ($%d)") % [tr(s[0]), s[2]])
	options.append(tr("Not today"))
	dialogs[0].ask(tr(line_name), tr("Where to? Leaves now, an hour on the road. Your horse stays here: whistle for it when you get down."),
		options, func(choice: int) -> void:
			if choice >= 0 and choice < stops.size():
				travel(choice))


## Pay and go. False if you can't afford it.
func travel(index: int, who: Node3D = null) -> bool:
	if who == null:
		who = Players.local()
	if who == null or index < 0 or index >= stops.size() or who.get("dead"):
		return false
	var stop: Array = stops[index]
	if Economy.spend(int(stop[2]), tr("Fare to %s") % tr(stop[0]), "travel") != Economy.Result.OK:
		Notify.push(tr(line_name), tr("The fare's $%d. Come back with it.") % int(stop[2]), Notify.BAD)
		return false
	if who.get("mount") and is_instance_valid(who.mount):
		who.mount.dismount()
	who.global_position = _ground(stop[1])
	who.reset_physics_interpolation()
	if "velocity" in who:
		who.velocity = Vector3.ZERO
	var cycle := get_tree().get_first_node_in_group("day_night")
	if cycle:
		cycle.hour = fmod(cycle.hour + 1.0, 24.0)
	_fade()
	Sfx.play("land", 0.1)
	var words := tr("The stage drops you at %s.") if vehicle == "stage" else tr("The train lets you down at %s.")
	Notify.push(tr(line_name), words % tr(stop[0]), Notify.INFO)
	return true


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 60, 0), p - Vector3(0, 20, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position if hit else p) + Vector3(0, 0.3, 0)


## A moment of black: the ride itself.
func _fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	get_tree().root.add_child(layer)
	var t := layer.create_tween()
	t.tween_interval(0.35)
	t.tween_property(black, "color:a", 0.0, 0.9)
	t.tween_callback(layer.queue_free)
