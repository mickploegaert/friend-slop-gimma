class_name Strongbox
extends StaticBody3D
## An iron-banded box somebody hid (behind a barricade, as a rule). Opens once
## per player (Progression stat "stash_<id>", so it stays empty after a save):
## cash and a few items. In co-op each rider empties their own.

@export var id := ""
@export var cash := 150
@export var items := {"res://data/items/dynamite.tres": 2, "res://data/items/bandage.tres": 1}
@export var note := ""  ## what's written on the paper inside, if anything

var _lid: Node3D


func _ready() -> void:
	var wood := NpcModel.mat(Color(0.36, 0.22, 0.12), 0.85)
	var iron := NpcModel.mat(Color(0.16, 0.16, 0.17), 0.5, 0.6)
	var base := NpcModel.Parts.new()
	base.box(wood, Vector3(0, 0.22, 0), Vector3(0.9, 0.44, 0.55))
	for x in [-0.3, 0.3]:
		base.box(iron, Vector3(x, 0.22, 0), Vector3(0.07, 0.46, 0.57))
	base.box(iron, Vector3(0, 0.3, 0.285), Vector3(0.12, 0.14, 0.03))  # the lock
	var mi := MeshInstance3D.new()
	mi.mesh = base.commit()
	add_child(mi)
	_lid = Node3D.new()  # hinged at the back
	_lid.name = "Lid"
	_lid.position = Vector3(0, 0.44, -0.275)
	add_child(_lid)
	var lid := NpcModel.Parts.new()
	lid.box(wood, Vector3(0, 0.07, 0.275), Vector3(0.92, 0.14, 0.57))
	for x in [-0.3, 0.3]:
		lid.box(iron, Vector3(x, 0.07, 0.275), Vector3(0.07, 0.16, 0.59))
	var lm := MeshInstance3D.new()
	lm.mesh = lid.commit()
	_lid.add_child(lm)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.92, 0.58, 0.57)
	cs.shape = box
	cs.position.y = 0.29
	add_child(cs)
	var talk := CallbackInteractable.new()
	talk.name = "Interactable"
	talk.prompt = tr("Open the strongbox")
	talk.action = func(_i: Interactor) -> void: open()
	add_child(talk)
	if emptied():
		_lid.rotation.x = -1.9


func emptied() -> bool:
	return id != "" and Progression.stat("stash_" + id) > 0


## Takes what's inside. Returns the cash found (0 if it was already empty).
func open() -> int:
	if emptied():
		Notify.push(tr("Empty"), tr("You cleaned this one out already."), Notify.INFO)
		return 0
	Progression.add_stat("stash_" + id, 1)
	create_tween().tween_property(_lid, "rotation:x", -1.9, 0.5).set_trans(Tween.TRANS_BACK)
	Sfx.play("coin")
	var got: PackedStringArray = []
	if cash > 0:
		Economy.earn(cash, tr("Strongbox"), "loot")
		got.append("$%d" % cash)
	for path in items:
		var item := load(path) as ItemData
		var n := PlayerInventory.add_item(item, int(items[path])) if item else 0
		if n > 0:
			got.append("%d× %s" % [n, tr(item.display_name)])
	Notify.push(tr("Strongbox"), ", ".join(got), Notify.GOLD)
	if note != "":
		Notify.push(tr("A note inside"), tr(note), Notify.INFO)
	return cash
