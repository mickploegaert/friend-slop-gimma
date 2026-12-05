class_name BountyBoard
extends StaticBody3D
## The wanted-poster board (bounty office / sheriff). E opens the posters:
## take a bounty, or collect the reward for one you finished.

var ui: Control


func _ready() -> void:
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 1.2, 0.08)
	bm.material = RedCreekTown.ground_material(Color(0.42, 0.28, 0.16))
	board.mesh = bm
	board.position.y = 1.5
	add_child(board)
	for i in 3:  # paper posters
		var p := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.42, 0.55, 0.01)
		pm.material = RedCreekTown.ground_material(Color(0.93, 0.86, 0.66))
		p.mesh = pm
		p.position = Vector3(-0.55 + i * 0.55, 1.5, 0.05)
		p.rotation.z = (i - 1) * 0.05
		add_child(p)
	for x in [-0.8, 0.8]:
		var post := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.1, 2.2, 0.1)
		pb.material = bm.material
		post.mesh = pb
		post.position = Vector3(x, 1.1, -0.02)
		add_child(post)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 2.2, 0.2)
	col.shape = shape
	col.position.y = 1.1
	add_child(col)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Wanted posters")
	it.action = func(_i: Interactor) -> void: open()
	add_child(it)


func open() -> void:
	if ui:
		return
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	ui = PanelContainer.new()
	ui.set_anchors_preset(Control.PRESET_CENTER)
	ui.custom_minimum_size = Vector2(620, 420)
	ui.position = Vector2(-310, -210)
	layer.add_child(ui)
	var box := VBoxContainer.new()
	ui.add_child(box)
	var title := Label.new()
	title.text = tr("WANTED - Red Creek Territory      You: %s (fame %d, honour %+d)") % [Bounties.title(), Progression.reputation, Bounties.honor]
	if Demo.on():
		title.text += "   " + tr("[DEMO]")
	box.add_child(title)
	if Bounties.active:
		var b := Bounties.active
		var cur := Label.new()
		var state := {"hunting": tr("still at large"), "captured": tr("hogtied - ready to collect"), "killed": tr("dead - ready to collect"), "dead": tr("dead - bring his hat as proof")}
		cur.text = tr("Current: %s - %s") % [b.target_name, state.get(Bounties.status, "")]
		box.add_child(cur)
		if Bounties.status in ["captured", "killed"]:
			_button(box, tr("Collect $%d") % (b.alive_reward() if Bounties.status == "captured" else b.dead_reward()), func() -> void:
				Coop.bounty_action("claim")
				close())
		else:
			_button(box, tr("Drop this bounty"), func() -> void:
				Coop.bounty_action("abandon")
				close())
	else:
		for b in Bounties.available():
			var row := VBoxContainer.new()
			box.add_child(row)
			var l := Label.new()
			var pay := tr("$%d - ALIVE ONLY") % b.alive_reward() if b.dead_reward() == 0 else tr("$%d alive / $%d dead") % [b.alive_reward(), b.dead_reward()]
			l.text = "%s  %s   %s\n   %s" % ["★".repeat(b.danger), b.target_name, pay, b.crime]
			row.add_child(l)
			_button(row, tr("Take this bounty"), func() -> void:
				Coop.bounty_action("accept", b.id)
				close())
		if Bounties.all_done():
			var end := Label.new()
			var e: Array = Factions.ENDINGS[Factions.ending()]
			end.text = tr("Every outlaw on the board is accounted for.") + "\n\n%s\n%s" % [tr(e[0]), tr(e[1])]
			end.autowrap_mode = TextServer.AUTOWRAP_WORD
			box.add_child(end)
			_button(box, tr("Ride into the sunset"), func() -> void:
				Bounties.finale()
				close())
		elif Bounties.available().is_empty():
			var none := Label.new()
			none.text = tr("That's every poster in the demo. The rest of the territory opens up in the full game.") if Demo.posters_done() 				else tr("No posters left. The territory is quiet - for now.")
			box.add_child(none)
	_button(box, tr("Close"), close)
	GameManager.open_menu(ui)


func close() -> void:
	if ui:
		GameManager.close_menu(ui)
		ui.get_parent().queue_free()
		ui = null


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
