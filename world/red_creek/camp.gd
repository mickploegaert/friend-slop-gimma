class_name HunterCamp
extends Node3D
## Your camp west of Red Creek (GDD: a home base you upgrade with bounty money;
## replaces Palm Bay's businesses). The ledger by the fire sells upgrades,
## each stored as a Progression unlock so it is saved with the game:
##   camp_bedroll  sleep till morning (full health) and wake up here after a fall
##   camp_ammo     an ammo crate that restocks once every few minutes
##   camp_trophy   a trophy wall: +15% on every bounty
##   camp_hitch    a hitching post: your own horse waits at camp

const UPGRADES := [
	{"id": "camp_bedroll", "name": "Bedroll & tent", "price": 150, "text": "Sleep till morning; wake here after a beating."},
	{"id": "camp_ammo", "name": "Ammo crate", "price": 250, "text": "Restocks speedloaders and cartridges every 5 minutes."},
	{"id": "camp_trophy", "name": "Trophy wall", "price": 400, "text": "Word gets around: +15% on every bounty."},
	{"id": "camp_hitch", "name": "Hitching post & horse", "price": 300, "text": "A horse of your own, waiting at camp."},
]
const AMMO_COOLDOWN := 300.0

var ui: Control
var _ammo_ready_at := 0.0
var _built := {}


func _ready() -> void:
	add_to_group("camp")
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.6, 0.25)
	fire.light_energy = 2.2
	fire.omni_range = 8.0
	fire.position = Vector3(0, 0.5, 0)
	add_child(fire)
	for a in 6:  # stones round the fire, logs in the middle
		var stone := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.22
		sm.material = NpcModel.mat(Color(0.45, 0.42, 0.4))
		stone.mesh = sm
		stone.position = Vector3(cos(a * TAU / 6) * 0.55, 0.06, sin(a * TAU / 6) * 0.55)
		add_child(stone)
	var logs := NpcModel.Parts.new()
	logs.box(NpcModel.mat(Color(0.3, 0.18, 0.1)), Vector3(0, 0.1, 0), Vector3(0.7, 0.12, 0.12), Basis(Vector3.UP, 0.5))
	logs.box(NpcModel.mat(Color(0.3, 0.18, 0.1)), Vector3(0, 0.14, 0), Vector3(0.7, 0.12, 0.12), Basis(Vector3.UP, -0.6))
	logs.box(NpcModel.mat(Color(1.0, 0.5, 0.1)), Vector3(0, 0.25, 0), Vector3(0.18, 0.25, 0.18))
	var lm := MeshInstance3D.new()
	lm.mesh = logs.commit()
	add_child(lm)
	_dressing()
	_ledger()
	Progression.changed.connect(_refresh)  # loading a save builds the bought upgrades
	_refresh()


func owns(id: String) -> bool:
	return Progression.has_unlock(id)


func buy(id: String) -> bool:
	for u in UPGRADES:
		if u.id == id and not owns(id):
			if Economy.spend(u.price, tr("Camp: %s") % u.name, "camp") != Economy.Result.OK:
				return false
			Progression.unlock(id)
			Notify.push(tr("Camp upgraded"), tr(u.name), Notify.GOLD)
			_refresh()
			return true
	return false


## Bounty payout multiplier from camp upgrades (Bounties asks for it).
static func reward_bonus() -> float:
	return 0.15 if Progression.has_unlock("camp_trophy") else 0.0


func sleep() -> bool:
	if not owns("camp_bedroll"):
		return false
	var cycle := get_tree().get_first_node_in_group("day_night")
	if cycle:
		cycle.hour = 7.0
	var p := Players.local()
	if p:
		p.health.revive()
		p.drunk = 0.0
	Notify.push(tr("You sleep by the fire"), tr("Morning. Every bone aches, nothing is broken."), Notify.INFO)
	SaveGame.autosave_now(true)
	return true


func take_ammo() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if not owns("camp_ammo") or now < _ammo_ready_at:
		return false
	_ammo_ready_at = now + AMMO_COOLDOWN
	PlayerInventory.add_item(load("res://data/items/speedloader.tres"), 2)
	PlayerInventory.add_item(load("res://data/items/rifle_cartridges.tres"), 1)
	PlayerInventory.add_item(load("res://data/items/bandage.tres"), 1)
	Notify.push(tr("Supply crate"), tr("2 speedloaders, a box of .44 cartridges and a bandage."), Notify.GOOD)
	return true


func _refresh() -> void:
	if owns("camp_bedroll") and not _built.has("bed"):
		_built.bed = true
		var tent := NpcModel.Parts.new()
		var canvas := NpcModel.mat(Color(0.85, 0.8, 0.66), 0.95)
		tent.box(canvas, Vector3(-0.6, 0.75, 0), Vector3(0.05, 1.75, 2.6), Basis(Vector3.BACK, -0.6))
		tent.box(canvas, Vector3(0.6, 0.75, 0), Vector3(0.05, 1.75, 2.6), Basis(Vector3.BACK, 0.6))
		tent.box(NpcModel.mat(Color(0.5, 0.2, 0.15)), Vector3(0, 0.06, 0), Vector3(0.8, 0.1, 1.9))
		_station("Tent", tent, Vector3(-3.5, 0, -1.5), Vector3(1.6, 1.4, 2.6), tr("Sleep till morning"), func(_i: Interactor) -> void: sleep())
		var p := Players.local()
		if p and "_spawn" in p:
			p._spawn = Transform3D(Basis.IDENTITY, global_position + Vector3(-2, 0.2, 1))
	if owns("camp_ammo") and not _built.has("ammo"):
		_built.ammo = true
		var crate := NpcModel.Parts.new()
		crate.box(NpcModel.mat(Color(0.45, 0.3, 0.16)), Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.6))
		crate.box(NpcModel.mat(Color(0.2, 0.35, 0.2)), Vector3(0, 0.61, 0), Vector3(0.92, 0.04, 0.62))
		_station("AmmoCrate", crate, Vector3(2.5, 0, -2.0), Vector3(0.9, 0.6, 0.6), tr("Take ammo"), func(i: Interactor) -> void:
			if not take_ammo():
				i.notify(tr("The crate is empty. Check back later.")))
	if owns("camp_trophy") and not _built.has("trophy"):
		_built.trophy = true
		var wall := NpcModel.Parts.new()
		wall.box(NpcModel.mat(Color(0.4, 0.27, 0.15)), Vector3(0, 1.1, 0), Vector3(2.2, 1.6, 0.1))
		for k in 3:
			wall.box(NpcModel.mat(Color(0.92, 0.86, 0.68)), Vector3(-0.65 + k * 0.65, 1.15, 0.06), Vector3(0.45, 0.6, 0.02))
		_station("TrophyWall", wall, Vector3(0, 0, -4.0), Vector3(2.2, 2.0, 0.2), tr("Trophy wall"), func(i: Interactor) -> void:
			i.notify(tr("%d outlaws brought in. %s.") % [Bounties.completed.size(), Bounties.title()]))
	if owns("camp_hitch") and not _built.has("hitch"):
		_built.hitch = true
		var horse := Horse.new()
		horse.name = "CampHorse"
		horse.horse_name = "Buck"
		horse.coat = 1
		add_child(horse)
		horse.position = Vector3(4.0, 0.05, 2.0)
		horse.owner_player = Players.local()


## What the camp has before any upgrade: a covered wagon, supplies, log seats.
func _dressing() -> void:
	var kit := "res://assets/models/wild_west/"
	for d in [["transportation/cart_c", Vector3(-6.0, 0.91, 3.5), 0.9, true],
			["clutter/crate", Vector3(-4.6, 0.0, 5.6), 0.3, true],
			["clutter/barrel_b", Vector3(-3.8, 0.5, 5.9), 0.0, true],
			["clutter/bucket", Vector3(-1.4, 0.0, -1.1), 0.0, false],
			["clutter/lantern", Vector3(-5.2, 0.0, 1.6), 0.0, false],
			["clutter/pickaxe", Vector3(-4.2, 0.05, 4.9), 1.2, false]]:
		var n := (load(kit + String(d[0]) + ".fbx") as PackedScene).instantiate() as Node3D
		n.position = d[1]
		n.rotation.y = d[2]
		add_child(n)
		if d[3]:
			for m in n.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).create_trimesh_collision()
	var seats := NpcModel.Parts.new()  # two logs to sit on by the fire
	var bark := NpcModel.mat(Color(0.36, 0.23, 0.13))
	seats.box(bark, Vector3(-1.5, 0.2, 0.3), Vector3(0.36, 0.36, 1.6), Basis(Vector3.UP, 0.2))
	seats.box(bark, Vector3(0.2, 0.2, -1.6), Vector3(1.6, 0.36, 0.36), Basis(Vector3.UP, -0.15))
	var sm := MeshInstance3D.new()
	sm.mesh = seats.commit()
	add_child(sm)


func _ledger() -> void:
	var p := NpcModel.Parts.new()
	p.box(NpcModel.mat(Color(0.42, 0.28, 0.16)), Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.5))
	p.box(NpcModel.mat(Color(0.9, 0.85, 0.7)), Vector3(0, 0.82, 0), Vector3(0.4, 0.03, 0.3))
	_station("Ledger", p, Vector3(1.6, 0, 1.4), Vector3(0.8, 0.85, 0.5), tr("Camp ledger (upgrades)"), func(_i: Interactor) -> void: open())


func _station(node_name: String, parts: NpcModel.Parts, pos: Vector3, size: Vector3, prompt: String, action: Callable) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = parts.commit()
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position.y = size.y / 2.0
	body.add_child(cs)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = prompt
	it.action = action
	body.add_child(it)


func open() -> void:
	if ui:
		return
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	ui = PanelContainer.new()
	ui.set_anchors_preset(Control.PRESET_CENTER)
	ui.custom_minimum_size = Vector2(560, 320)
	ui.position = Vector2(-280, -160)
	layer.add_child(ui)
	var box := VBoxContainer.new()
	ui.add_child(box)
	var title := Label.new()
	title.text = tr("CAMP LEDGER      Cash: $%d") % Economy.cash
	box.add_child(title)
	for u in UPGRADES:
		var b := Button.new()
		b.text = ("✔ %s - %s" % [tr(u.name), tr(u.text)]) if owns(u.id) else ("$%d  %s - %s" % [u.price, tr(u.name), tr(u.text)])
		b.disabled = owns(u.id) or not Economy.can_afford(u.price)
		b.pressed.connect(func() -> void:
			buy(u.id)
			close()
			open())
		box.add_child(b)
	var c := Button.new()
	c.text = tr("Close")
	c.pressed.connect(close)
	box.add_child(c)
	GameManager.open_menu(ui)


func close() -> void:
	if ui:
		GameManager.close_menu(ui)
		ui.get_parent().queue_free()
		ui = null
