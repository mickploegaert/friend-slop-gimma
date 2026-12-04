class_name PokerTable
extends StaticBody3D
## Five-card draw in the saloon. E sits down and antes; tick the cards to swap,
## Draw, then Bet or Fold. Rules in PokerGame.

const KIT := "res://assets/models/wild_west/"

var game: PokerGame
var ui: Control
var _cards: Array[CheckBox] = []
var _info: Label
var _draw_button: Button
var _bet_button: Button
var _fold_button: Button
var _stage := ""  ## draw / bet / done


func _ready() -> void:
	var table := (load(KIT + "clutter/table_a.fbx") as PackedScene).instantiate() as Node3D
	table.position.y = 0.26
	add_child(table)
	var felt := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.6
	cyl.height = 0.02
	cyl.material = NpcModel.mat(Color(0.12, 0.35, 0.2), 0.9)
	felt.mesh = cyl
	felt.position.y = 0.93
	add_child(felt)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.35, 0.95, 1.35)
	col.shape = box
	col.position.y = 0.48
	add_child(col)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Play five-card draw ($10 ante)")
	it.action = func(i: Interactor) -> void: sit_down(i)
	add_child(it)


func sit_down(interactor: Interactor = null) -> bool:
	if ui:
		return false
	game = PokerGame.new(PackedStringArray([tr("You"), "Hank", "Molly"]))
	if not Economy.can_afford(game.ante + game.bet_size):
		if interactor:
			interactor.notify(tr("You need $%d to sit in.") % (game.ante + game.bet_size))
		return false
	_open_ui()
	new_hand()
	return true


func new_hand() -> void:
	Economy.spend(game.ante, "Poker ante", "poker")
	game.deal()
	_stage = "draw"
	_refresh(tr("Tick the cards to swap (max 3), then Draw."))


func player_draw(indices: Array) -> void:
	if _stage != "draw":
		return
	game.draw(0, indices)
	for s in range(1, game.names.size()):
		game.draw(s, game.ai_draw(s))
	_stage = "bet"
	_refresh(tr("Bet $%d or fold?") % game.bet_size)


## Returns the winning seat.
func player_bet(bet: bool) -> int:
	if _stage != "bet":
		return -1
	if bet:
		Economy.spend(game.bet_size, "Poker bet", "poker")
	var winner := game.showdown(bet)
	_stage = "done"
	var lines := PackedStringArray()
	for s in game.names.size():
		var score := PokerGame.evaluate(game.hands[s])
		lines.append("%s: %s  %s%s" % [game.names[s], " ".join(game.hands[s].map(func(c: int) -> String: return PokerGame.card_name(c))),
			tr(PokerGame.HAND_NAMES[score[0]]), tr("  (folded)") if game.folded[s] else ""])
	if winner == 0:
		Economy.earn(game.pot, "Poker pot", "poker")
		lines.append(tr("You take the pot: $%d!") % game.pot)
	else:
		lines.append(tr("%s takes the pot ($%d).") % [game.names[winner], game.pot])
	_refresh("\n".join(lines))
	return winner


func leave() -> void:
	if ui:
		GameManager.close_menu(ui)
		ui.get_parent().queue_free()
		ui = null
	game = null


func _refresh(text: String) -> void:
	if ui == null:
		return
	_info.text = text
	for i in 5:
		_cards[i].text = PokerGame.card_name(game.hands[0][i])
		_cards[i].button_pressed = false
		_cards[i].disabled = _stage != "draw"
	_draw_button.disabled = _stage != "draw"
	_bet_button.disabled = _stage != "bet"
	_fold_button.disabled = _stage != "bet"
	_draw_button.text = tr("Draw") if _stage != "done" else tr("Next hand")
	_draw_button.disabled = _stage == "bet"


func _open_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	ui = PanelContainer.new()
	ui.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui.custom_minimum_size = Vector2(640, 280)
	ui.position = Vector2(-320, -310)
	layer.add_child(ui)
	var box := VBoxContainer.new()
	ui.add_child(box)
	var title := Label.new()
	title.text = tr("FIVE-CARD DRAW - ante $10, bet $20")
	box.add_child(title)
	var row := HBoxContainer.new()
	box.add_child(row)
	for i in 5:
		var cb := CheckBox.new()
		cb.add_theme_font_size_override("font_size", 24)
		row.add_child(cb)
		_cards.append(cb)
	_info = Label.new()
	_info.custom_minimum_size.y = 110
	box.add_child(_info)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	_draw_button = Button.new()
	_draw_button.pressed.connect(func() -> void:
		if _stage == "done":
			if Economy.can_afford(game.ante + game.bet_size):
				new_hand()
			return
		var swap := []
		for i in 5:
			if _cards[i].button_pressed:
				swap.append(i)
		player_draw(swap))
	buttons.add_child(_draw_button)
	_bet_button = Button.new()
	_bet_button.text = tr("Bet $20")
	_bet_button.pressed.connect(func() -> void: player_bet(true))
	buttons.add_child(_bet_button)
	_fold_button = Button.new()
	_fold_button.text = tr("Fold")
	_fold_button.pressed.connect(func() -> void: player_bet(false))
	buttons.add_child(_fold_button)
	var leave_button := Button.new()
	leave_button.text = tr("Leave table")
	leave_button.pressed.connect(leave)
	buttons.add_child(leave_button)
	GameManager.open_menu(ui)
