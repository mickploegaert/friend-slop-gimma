class_name PokerTable
extends StaticBody3D
## Five-card draw in the saloon. E sits down and antes; tick the cards to swap,
## Draw, then Bet or Fold. Rules in PokerGame.
##
## Co-op: partners standing at the table when the host sits down are dealt in
## (each antes and bets from their own wallet). The host's game deals, waits
## for every human to draw and then to bet or fold, and settles the hand; each
## partner sees only their own cards until the showdown text.

const KIT := "res://assets/models/wild_west/"
const SEAT_RANGE := 6.0  ## partners this close to the table are dealt in

var game: PokerGame
var ui: Control
var remote_seats := {}  ## co-op host: seat -> peer id of a partner in that seat
var _remote := false  ## co-op partner: the host runs the hand, we play our seat
var _drawn := {}  ## host: seats that have drawn this hand
var _decisions := {}  ## host: seat -> bet (true) / fold (false) this hand
var _cards: Array[CheckBox] = []
var _info: Label
var _draw_button: Button
var _bet_button: Button
var _fold_button: Button
var _stage := ""  ## draw / bet / wait / done
var last_text := ""  ## what the table last showed (the showdown, for partners and tests)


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
	if Coop.is_client():  # the host deals; stand here when they sit down
		if interactor:
			interactor.notify(tr("In co-op the host deals: stand by the table when they sit down."))
		return false
	var partners := _partners_nearby()
	remote_seats.clear()
	var seat_names := PackedStringArray([tr("You") if partners.is_empty() else tr("Host")])
	for id in partners:
		remote_seats[seat_names.size()] = id
		seat_names.append(tr("Partner %d") % seat_names.size())
	for o in ["Hank", "Molly"]:
		if seat_names.size() < 3:
			seat_names.append(o)
	game = PokerGame.new(seat_names)
	if not Economy.can_afford(game.ante + game.bet_size):
		if interactor:
			interactor.notify(tr("You need $%d to sit in.") % (game.ante + game.bet_size))
		remote_seats.clear()
		return false
	_open_ui()
	new_hand()
	return true


func new_hand() -> void:
	Wagers.place("poker", game.ante, "Poker ante")
	game.deal()
	_drawn.clear()
	_decisions.clear()
	_stage = "draw"
	for seat in remote_seats:
		_client_hand.rpc_id(remote_seats[seat], _names_for(seat), _hand_of(seat))
	_refresh(tr("Tick the cards to swap (max 3), then Draw."))


func player_draw(indices: Array) -> void:
	if _remote:
		if _stage == "draw":
			_stage = "wait"
			_remote_draw.rpc_id(1, indices)
			_refresh(tr("Waiting for the others to draw..."))
		return
	if _stage != "draw":
		return
	game.draw(0, indices)
	_drawn[0] = true
	if remote_seats.is_empty():
		for s in range(1, game.names.size()):
			game.draw(s, game.ai_draw(s))
		_stage = "bet"
		_refresh(tr("Bet $%d or fold?") % game.bet_size)
		return
	_stage = "wait"
	_refresh(tr("Waiting for the others to draw..."))
	_after_draw()


## Returns the winning seat (-1 if it's not time to bet, or co-op is still waiting).
func player_bet(bet: bool) -> int:
	if _remote:
		if _stage == "bet":
			if bet:
				Wagers.place("poker", game.bet_size, "Poker bet")
			_stage = "wait"
			_remote_bet.rpc_id(1, bet)
			_refresh(tr("Waiting for the others..."))
		return -1
	if _stage != "bet":
		return -1
	if bet:
		Wagers.place("poker", game.bet_size, "Poker bet")
	if remote_seats.is_empty():
		var winner := game.showdown(bet)
		_settle(winner)
		return winner
	_decisions[0] = bet
	_stage = "wait"
	_refresh(tr("Waiting for the others to bet or fold..."))
	return _after_bet()


func leave() -> void:
	if _remote and _stage != "done":
		_remote_leave.rpc_id(1)
	for seat in remote_seats:
		_client_end.rpc_id(remote_seats[seat])
	remote_seats.clear()
	_remote = false
	if ui:
		GameManager.close_menu(ui)
		ui.get_parent().queue_free()
		ui = null
	game = null


## The showdown text and payout. Partners get the same text; a partner who
## wins is paid on their own machine.
func _settle(winner: int) -> void:
	_stage = "done"
	var lines := PackedStringArray()
	for s in game.names.size():
		var score := PokerGame.evaluate(game.hands[s])
		lines.append("%s: %s  %s%s" % [game.names[s], " ".join(game.hands[s].map(func(c: int) -> String: return PokerGame.card_name(c))),
			tr(PokerGame.HAND_NAMES[score[0]]), tr("  (folded)") if game.folded[s] else ""])
	if winner == 0:
		Wagers.pay("poker", game.pot, "Poker pot")
		lines.append(tr("You take the pot: $%d!") % game.pot if remote_seats.is_empty() else tr("%s takes the pot ($%d).") % [game.names[0], game.pot])
	else:
		lines.append(tr("%s takes the pot ($%d).") % [game.names[winner], game.pot])
	var text := "\n".join(lines)
	for seat in remote_seats:
		_client_result.rpc_id(remote_seats[seat], text, game.pot if seat == winner else 0)
	_refresh(text)


# ------------------------------------------------------------------ co-op (host)
func _partners_nearby() -> Array:
	var ids := []
	if not Coop.is_online() or not multiplayer.is_server():
		return ids
	for id in multiplayer.get_peers():
		var body: Node3D = Coop._body(id)
		if body and body.global_position.distance_to(global_position) < SEAT_RANGE and ids.size() < 3:
			ids.append(id)
	return ids


func _names_for(seat: int) -> PackedStringArray:
	var n := game.names.size()
	var out := PackedStringArray()
	for i in n:
		out.append(game.names[(seat + i) % n])
	return out


func _hand_of(seat: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in game.hands[seat]:
		out.append(int(c))
	return out


func _seat_of(peer: int) -> int:
	for seat in remote_seats:
		if remote_seats[seat] == peer:
			return seat
	return -1


## Once every human has drawn, the house draws and the betting starts.
func _after_draw() -> void:
	for seat in remote_seats:
		if not _drawn.has(seat):
			return
	if not _drawn.has(0):
		return
	for s in game.names.size():
		if not _drawn.has(s) and not remote_seats.has(s):
			game.draw(s, game.ai_draw(s))
	for seat in remote_seats:
		_client_stage.rpc_id(remote_seats[seat], "bet", _hand_of(seat))
	_stage = "bet"
	_refresh(tr("Bet $%d or fold?") % game.bet_size)


## Once every human has bet or folded, the house decides and the hand settles.
func _after_bet() -> int:
	for seat in remote_seats:
		if not _decisions.has(seat):
			return -1
	if not _decisions.has(0):
		return -1
	var anyone_in: bool = _decisions.values().has(true)
	for s in game.names.size():
		if _decisions.has(s):
			if _decisions[s]:
				game.pot += game.bet_size
			else:
				game.folded[s] = true
		elif game.ai_wants_in(s, anyone_in):
			game.pot += game.bet_size
		else:
			game.folded[s] = true
	var best := -1
	for s in game.names.size():
		if game.folded[s]:
			continue
		if best < 0 or PokerGame.beats(PokerGame.evaluate(game.hands[s]), PokerGame.evaluate(game.hands[best])) > 0:
			best = s
	if best < 0:  # everybody folded: the last seat takes it
		best = game.names.size() - 1
	_settle(best)
	return best


@rpc("any_peer", "reliable")
func _remote_draw(indices: Array) -> void:
	var seat := _seat_of(multiplayer.get_remote_sender_id())
	if seat < 0 or game == null or _drawn.has(seat):
		return
	var safe := []
	for i in indices:
		if int(i) >= 0 and int(i) < 5 and safe.size() < 3:
			safe.append(int(i))
	game.draw(seat, safe)
	_drawn[seat] = true
	_after_draw()


@rpc("any_peer", "reliable")
func _remote_bet(bet: bool) -> void:
	var seat := _seat_of(multiplayer.get_remote_sender_id())
	if seat < 0 or game == null or _decisions.has(seat) or _stage == "done":
		return
	_decisions[seat] = bet
	if _drawn.size() > 0 and _stage != "draw":
		_after_bet()


@rpc("any_peer", "reliable")
func _remote_leave() -> void:
	var seat := _seat_of(multiplayer.get_remote_sender_id())
	if seat < 0:
		return
	remote_seats.erase(seat)
	if game and _stage != "done":  # their seat folds; the house holds the cards
		_drawn[seat] = true
		_decisions[seat] = false
		game.folded[seat] = true
		if _stage == "wait" and _drawn.has(0) and not _decisions.has(0):
			_after_draw()
		elif _stage == "wait" and _decisions.has(0):
			_after_bet()


# ------------------------------------------------------------------ co-op (partner)
@rpc("authority", "reliable")
func _client_hand(names: PackedStringArray, hand: PackedInt32Array) -> void:
	if not Wagers.place("poker", 10, "Poker ante"):
		Notify.push(tr("Five-card draw"), tr("You need $%d to sit in.") % 10, Notify.BAD)
		_remote_leave.rpc_id(1)
		return
	_remote = true
	game = PokerGame.new(names)
	game.hands = [Array(hand)]
	for i in range(1, names.size()):
		game.hands.append([])
	game.folded = []
	for i in names.size():
		game.folded.append(false)
	_stage = "draw"
	if ui == null:
		_open_ui()
	_refresh(tr("Your partner dealt you in. Tick the cards to swap (max 3), then Draw."))


@rpc("authority", "reliable")
func _client_stage(stage: String, hand: PackedInt32Array) -> void:
	if not _remote or game == null:
		return
	game.hands[0] = Array(hand)
	_stage = stage
	_refresh(tr("Bet $%d or fold?") % game.bet_size)


@rpc("authority", "reliable")
func _client_result(text: String, won: int) -> void:
	if not _remote or game == null:
		return
	if won > 0:
		Wagers.pay("poker", won, "Poker pot")
	_stage = "done"
	_refresh(text + ("\n" + tr("You take the pot: $%d!") % won if won > 0 else ""))


@rpc("authority", "reliable")
func _client_end() -> void:
	if not _remote:
		return
	_stage = "done"
	_remote = false
	Notify.push(tr("Five-card draw"), tr("The host left the table."))
	leave()


func _refresh(text: String) -> void:
	last_text = text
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
	_draw_button.disabled = _stage == "bet" or _stage == "wait" or (_stage == "done" and _remote)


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
	_cards.clear()  # the last window's checkboxes were freed with it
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
			if not _remote and Economy.can_afford(game.ante + game.bet_size):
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
