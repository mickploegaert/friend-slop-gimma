class_name DiceTable
extends StaticBody3D
## The Liar's Dice table in the saloon: three locals and you, a buy-in, winner
## takes the pot. Press E to sit down. The rules live in LiarsDiceGame; this
## node builds the table, the cups, and a small UI while you play.

const KIT := "res://assets/models/wild_west/"

@export var buy_in := 25
@export var opponents: PackedStringArray = ["Hank", "Molly", "Silas"]

var game: LiarsDiceGame
var ui: Control
var _log: Label
var _hand: Label
var _status: Label
var _qty: SpinBox
var _face: SpinBox
var _bid_button: Button
var _call_button: Button
var _busy := false


func _ready() -> void:
	var table := (load(KIT + "clutter/table_b.fbx") as PackedScene).instantiate() as Node3D
	table.position.y = 0.1
	add_child(table)
	for a in 4:
		var chair := (load(KIT + "clutter/chair.fbx") as PackedScene).instantiate() as Node3D
		chair.position = Vector3(cos(a * PI / 2) * 1.05, 0.61, sin(a * PI / 2) * 1.05)
		chair.rotation.y = -a * PI / 2 + PI / 2
		add_child(chair)
	for a in 4:  # leather dice cups
		var cup := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.05
		cyl.bottom_radius = 0.065
		cyl.height = 0.12
		cyl.material = RedCreekTown.ground_material(Color(0.3, 0.18, 0.1))
		cup.mesh = cyl
		cup.position = Vector3(cos(a * PI / 2) * 0.45, 0.96, sin(a * PI / 2) * 0.45)
		add_child(cup)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.35, 0.95, 1.35)
	col.shape = box
	col.position.y = 0.48
	add_child(col)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Play Liar's Dice ($%d buy-in)") % buy_in
	it.action = func(i: Interactor) -> void: sit_down(i)
	add_child(it)


func sit_down(interactor: Interactor = null) -> bool:
	if game and game.winner < 0:
		return false
	if not Economy.can_afford(buy_in):
		if interactor:
			interactor.notify(tr("You need $%d to sit in.") % buy_in)
		return false
	Economy.spend(buy_in, "Liar's Dice buy-in", "dice")
	var seat_names := PackedStringArray([tr("You")])
	seat_names.append_array(opponents)
	game = LiarsDiceGame.new(seat_names)
	game.bid_made.connect(func(s: int, q: int, f: int) -> void: _say("%s: %d × %s" % [game.names[s], q, _face_name(f)]))
	game.challenged.connect(_on_challenged)
	game.finished.connect(_on_finished)
	_open_ui()
	_say(tr("New game. Ones are wild. Pot: $%d.") % pot())
	_refresh()
	return true


func pot() -> int:
	return buy_in * (opponents.size() + 1)


func player_bid(quantity: int, face: int) -> bool:
	if _busy or game == null or not game.bid(0, quantity, face):
		return false
	_run_ai()
	return true


func player_call() -> bool:
	if _busy or game == null or game.call_liar(0) < 0:
		return false
	if game.winner < 0:
		_run_ai()
	return true


func leave() -> void:
	if game and game.winner < 0:
		_say(tr("You walk away and forfeit the buy-in."))
	game = null
	if ui:
		GameManager.close_menu(ui)
		ui.get_parent().queue_free()
		ui = null


## AI seats play until it's the player's turn again (or the game ends).
func _run_ai() -> void:
	_busy = true
	_refresh()
	while game and game.winner < 0 and game.turn != 0:
		if is_inside_tree() and not get_tree().root.has_meta("instant_ai"):
			await get_tree().create_timer(0.7).timeout
		if game == null:
			break
		var seat := game.turn
		var move := game.ai_move(seat)
		if move.has("call"):
			_say(tr("%s calls you a liar!") % game.names[seat] if game.bidder == 0 else tr("%s calls %s a liar!") % [game.names[seat], game.names[game.bidder]])
			game.call_liar(seat)
		else:
			game.bid(seat, move.quantity, move.face)
	_busy = false
	_refresh()


func _on_challenged(_caller: int, bidder: int, actual: int, loser: int) -> void:
	_say(tr("Cups up: %d × %s on the table (bid was %d). %s loses a die.") % [actual, _face_name(game.bid_face), game.bid_quantity, game.names[loser]])
	if bidder >= 0:
		pass


func _on_finished(winner: int) -> void:
	if winner == 0:
		Economy.earn(pot(), "Liar's Dice pot", "dice")
		_say(tr("You win the pot: $%d!") % pot())
	else:
		_say(tr("%s takes the pot.") % game.names[winner])
	_refresh()


static func _face_name(f: int) -> String:
	return ["", "⚀", "⚁", "⚂", "⚃", "⚄", "⚅"][f] + " (%d)" % f


func _say(text: String) -> void:
	if _log:
		var lines := (_log.text + "\n" + text).split("\n")
		_log.text = "\n".join(lines.slice(maxi(0, lines.size() - 9)))


func _refresh() -> void:
	if ui == null or game == null:
		return
	var mine := PackedStringArray()
	for v in game.dice[0]:
		mine.append(str(v))
	_hand.text = tr("Your dice: ") + (" ".join(mine) if not mine.is_empty() else tr("none - you're out"))
	var counts := PackedStringArray()
	for s in game.dice.size():
		counts.append("%s %d" % [game.names[s], game.dice[s].size()])
	var bid := tr("No bid yet") if game.bidder < 0 else tr("Bid: %s says %d × %s") % [game.names[game.bidder], game.bid_quantity, _face_name(game.bid_face)]
	_status.text = "%s   |   %s" % [bid, ", ".join(counts)]
	var my_turn := game.turn == 0 and game.winner < 0 and not _busy
	_bid_button.disabled = not my_turn
	_call_button.disabled = not my_turn or game.bidder < 0
	if my_turn:
		_qty.value = maxf(_qty.value, game.bid_quantity if game.bid_face < 6 else game.bid_quantity + 1)


func _open_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	ui = PanelContainer.new()
	ui.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui.custom_minimum_size = Vector2(640, 300)
	ui.position = Vector2(-320, -330)
	layer.add_child(ui)
	var box := VBoxContainer.new()
	ui.add_child(box)
	var title := Label.new()
	title.text = tr("LIAR'S DICE - pot $%d") % pot()
	box.add_child(title)
	_status = Label.new()
	box.add_child(_status)
	_hand = Label.new()
	_hand.add_theme_font_size_override("font_size", 22)
	box.add_child(_hand)
	_log = Label.new()
	_log.custom_minimum_size.y = 150
	box.add_child(_log)
	var row := HBoxContainer.new()
	box.add_child(row)
	_qty = SpinBox.new()
	_qty.min_value = 1
	_qty.max_value = 20
	_qty.prefix = "×"
	row.add_child(_qty)
	_face = SpinBox.new()
	_face.min_value = 1
	_face.max_value = 6
	_face.value = 6
	_face.prefix = tr("face")
	row.add_child(_face)
	_bid_button = Button.new()
	_bid_button.text = tr("Raise bid")
	_bid_button.pressed.connect(func() -> void:
		if not player_bid(int(_qty.value), int(_face.value)):
			_say(tr("Bid must go higher than %d × %d.") % [game.bid_quantity, game.bid_face]))
	row.add_child(_bid_button)
	_call_button = Button.new()
	_call_button.text = tr("Liar!")
	_call_button.pressed.connect(func() -> void: player_call())
	row.add_child(_call_button)
	var leave_button := Button.new()
	leave_button.text = tr("Leave table")
	leave_button.pressed.connect(leave)
	row.add_child(leave_button)
	GameManager.open_menu(ui)
