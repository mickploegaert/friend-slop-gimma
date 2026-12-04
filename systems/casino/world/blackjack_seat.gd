class_name BlackjackSeat
extends CasinoSeat
## Blackjack on the table itself, up to three boxes at once. Betting: click a
## box (main bet) or its side circles (PP = Perfect Pairs, 21+3) to put chips
## down, right click takes them back, Space deals. BlackjackGame decides every
## step the moment you act and logs it; this script replays that log: the
## dealer slides each card out of the shoe to its place, splits hands, turns
## the hole card, draws, pays or takes the chips.
## Table-local: dealer behind the flat edge (-Z), player around the curve (+Z).

const BJ := preload("res://systems/casino/blackjack_game.gd")
const Kit := preload("res://systems/render/mesh_kit.gd")
const FELT_Y := 0.92
const C := Vector3(0, FELT_Y, -0.48)  ## centre of the D (middle of the flat edge)
const R_FELT := 1.12
const R_SPOT := 0.8
const R_CARDS := 0.58
const SPOT_ANGLES := [0.5, 0.0, -0.5]  ## box 0 = first base, on the dealer's left (+X)
const SHOE := Vector3(0.66, FELT_Y + 0.09, -0.34)
const DISCARD := Vector3(-0.66, FELT_Y + 0.03, -0.36)
const RACK := Vector3(0.0, FELT_Y, -0.5)
const DEALER_CARDS := Vector3(-0.05, FELT_Y, -0.3)
const PLAYER_CHIPS := Vector3(0.0, FELT_Y, 0.62)
const CHIP_VALUES := [10, 50, 100, 250]
const FELT := Color(0.06, 0.34, 0.24)
const PRINT := Color(0.95, 0.88, 0.62)
const TEXT := {
	BJ.Outcome.PLAYER_BLACKJACK: "BLACKJACK!",
	BJ.Outcome.PLAYER_WIN: "Win",
	BJ.Outcome.DEALER_BUST: "Dealer bust",
	BJ.Outcome.PUSH: "Push",
	BJ.Outcome.DEALER_WIN: "Lose",
	BJ.Outcome.PLAYER_BUST: "Bust",
	BJ.Outcome.DEALER_BLACKJACK: "Dealer blackjack",
}

var game := BlackjackGame.new()
var chip := 10
var bets := {}  ## "0:bet" / "0:pairs" / "0:trips" -> amount (placed, not yet dealt)
var last_bets := {}
var dealer: Node  ## the NPC behind the table (gestures + remarks), optional
var _cards: Node3D
var _hands := {}  ## "spot:hand" -> Array of PlayingCard
var _dealer_cards: Array[PlayingCard] = []
var _stacks := {}  ## "spot:hand" or "spot:pairs" ... -> chip stack (dealt round)
var _bet_stacks := {}  ## betting phase stacks, key as in `bets`
var _labels := {}  ## "spot:hand" -> Label3D (value / result)
var _dealer_label: Label3D
var _ring: MeshInstance3D
var _hovers := {}  ## bet key -> glow disc
var _hover_key := ""
var _ev := 0  ## events of game.events already shown
var _hole_hidden := false


func _init() -> void:
	game_name = "Blackjack"
	view_position = Vector3(0.0, 1.5, 0.98)
	view_target = Vector3(0.0, 0.86, -0.22)
	view_fov = 56.0


# ---------------------------------------------------------------- layout (tests use these)

static func spot_dir(spot: int) -> Vector3:
	var a: float = SPOT_ANGLES[spot]
	return Vector3(sin(a), 0, cos(a))


static func spot_pos(spot: int) -> Vector3:
	return C + spot_dir(spot) * R_SPOT


static func side_pos(spot: int, kind: String) -> Vector3:
	var a: float = SPOT_ANGLES[spot] + (0.115 if kind == "pairs" else -0.115)
	return C + Vector3(sin(a), 0, cos(a)) * (R_SPOT + 0.13)


## Where the first card of a hand lies; split hands sit side by side.
static func hand_anchor(spot: int, hand_i: int, hands: int) -> Vector3:
	var d := spot_dir(spot)
	var tangent := Vector3(d.z, 0, -d.x)
	var spread := (hand_i - (hands - 1) / 2.0) * 0.105
	return C + d * R_CARDS - tangent * spread


static func card_target(spot: int, hand_i: int, hands: int, k: int) -> Vector3:
	var d := spot_dir(spot)
	var tangent := Vector3(d.z, 0, -d.x)
	return hand_anchor(spot, hand_i, hands) - tangent * (k * 0.017) - d * (k * 0.02) + Vector3(0, 0.0012 + k * 0.0019, 0)


# ---------------------------------------------------------------- build

func _setup() -> void:
	_build_table()
	_cards = Node3D.new()
	_cards.name = "Cards"
	add_child(_cards)
	var ring_mat := CasinoProps.glow(Color(1, 0.85, 0.4), 1.6)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var t := []
	_ring_tris(t, Vector3.ZERO, 0.085, 0.097, Color.WHITE)
	_ring = mesh_node(self, Kit.build(t, ring_mat), ring_mat, Vector3.ZERO, "ActiveRing")
	_ring.visible = false
	var hover_mat := CasinoProps.glow(Color(1, 0.9, 0.5), 0.8)
	hover_mat.albedo_color.a = 0.35
	hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for s in BJ.SPOTS:
		for kind in ["bet", "pairs", "trips"]:
			var disc := CylinderMesh.new()
			var r := 0.07 if kind == "bet" else 0.042
			disc.top_radius = r
			disc.bottom_radius = r
			disc.height = 0.001
			disc.radial_segments = 24
			var h := mesh_node(self, disc, hover_mat, (spot_pos(s) if kind == "bet" else side_pos(s, kind)) + Vector3(0, 0.0025, 0), "Hover")
			h.visible = false
			_hovers["%d:%s" % [s, kind]] = h
	_dealer_label = _value_label(DEALER_CARDS + Vector3(-0.11, -0.045, 0.02))


func _build_table() -> void:
	var t := []
	var wood := Color(0.3, 0.14, 0.06)
	var leather := Color(0.13, 0.06, 0.05)
	var segs := 28
	# felt half-disc + padded rail + wooden edge, all following the D
	for i in segs:
		var a0 := -PI / 2 + PI * i / segs
		var a1 := -PI / 2 + PI * (i + 1) / segs
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		var c := Vector3(C.x, 0, C.z)
		var y := FELT_Y
		Kit.tri(t, c + Vector3(0, y, 0), c + d0 * R_FELT + Vector3(0, y, 0), c + d1 * R_FELT + Vector3(0, y, 0), FELT, Vector3.UP)
		# rail: rounded leather bolster (3 facets) from R_FELT to R_FELT + 0.14
		var prof := [[R_FELT, y], [R_FELT + 0.02, y + 0.045], [R_FELT + 0.09, y + 0.06], [R_FELT + 0.14, y + 0.03], [R_FELT + 0.15, y - 0.03]]
		for k in prof.size() - 1:
			var p0: Array = prof[k]
			var p1: Array = prof[k + 1]
			var col := leather.lightened(0.06 * (2 - absi(k - 2))) if k < 3 else wood
			Kit.quad(t, c + d0 * p0[0] + Vector3(0, p0[1], 0), c + d1 * p0[0] + Vector3(0, p0[1], 0), c + d1 * p1[0] + Vector3(0, p1[1], 0), c + d0 * p1[0] + Vector3(0, p1[1], 0), col,
				(d0 + d1) * 0.5 * (p1[1] - p0[1] if k < 2 else 1.0) + Vector3.UP * (1.0 if k < 3 else -0.2))
		# wooden apron under the rail
		Kit.quad(t, c + d0 * (R_FELT + 0.15) + Vector3(0, y - 0.03, 0), c + d1 * (R_FELT + 0.15) + Vector3(0, y - 0.03, 0),
			c + d1 * (R_FELT + 0.1) + Vector3(0, y - 0.14, 0), c + d0 * (R_FELT + 0.1) + Vector3(0, y - 0.14, 0), wood.darkened(0.1), (d0 + d1) * 0.5)
		Kit.quad(t, c + d0 * (R_FELT + 0.1) + Vector3(0, y - 0.14, 0), c + d1 * (R_FELT + 0.1) + Vector3(0, y - 0.14, 0), c + Vector3(0, y - 0.14, 0), c + Vector3(0, y - 0.14, 0), wood.darkened(0.3), Vector3.DOWN)
	# dealer's straight edge: wooden lip with a chip rack sunk into it
	Kit.bevel_box(t, Vector3(0, FELT_Y - 0.02, C.z - 0.07), Vector3((R_FELT + 0.15) * 2, 0.08, 0.14), 0.02, wood)
	Kit.bevel_box(t, Vector3(0, FELT_Y - 0.08, C.z - 0.01), Vector3((R_FELT + 0.1) * 2, 0.12, 0.04), 0.01, wood.darkened(0.2))
	Kit.bevel_box(t, RACK + Vector3(0, 0.0, 0.0), Vector3(0.62, 0.03, 0.16), 0.008, Color(0.15, 0.08, 0.05))
	var rack_cols: Array = CasinoProps.CHIPS.keys()
	for i in 8:  # rows of chips in the rack
		var v: int = rack_cols[i % rack_cols.size()]
		var col: Color = CasinoProps.CHIPS[v][0]
		var x := -0.27 + i * 0.077
		Kit.box(t, RACK + Vector3(x, 0.022, 0), Vector3(0.052, 0.04, 0.12), col.darkened(0.05))
		for k in 6:
			Kit.box(t, RACK + Vector3(x, 0.022, -0.054 + k * 0.0215), Vector3(0.053, 0.041, 0.003), col.lightened(0.3))
	# shoe (dealer's left) and discard holder (dealer's right)
	var shoe_b := Basis(Vector3.UP, -0.35)
	Kit.bevel_box(t, SHOE + Vector3(0, -0.035, -0.02), Vector3(0.12, 0.1, 0.2), 0.012, Color(0.12, 0.06, 0.05), shoe_b)
	Kit.bevel_box(t, SHOE + shoe_b * Vector3(0, -0.02, 0.085), Vector3(0.1, 0.055, 0.03), 0.006, Color(0.85, 0.66, 0.3), shoe_b)
	Kit.box(t, SHOE + shoe_b * Vector3(0, 0.012, -0.03), Vector3(0.09, 0.03, 0.12), Color(0.66, 0.08, 0.13), shoe_b * Basis(Vector3.RIGHT, -0.25))  # cards inside
	Kit.bevel_box(t, DISCARD + Vector3(0, -0.005, 0), Vector3(0.11, 0.07, 0.15), 0.01, Color(0.55, 0.7, 0.78, 1.0), Basis(Vector3.UP, 0.35))
	Kit.box(t, DISCARD + Vector3(0, 0.005, 0), Vector3(0.088, 0.05, 0.12), Color(0.66, 0.08, 0.13), Basis(Vector3.UP, 0.35))
	# pedestal + foot
	Kit.bevel_box(t, Vector3(0, 0.42, C.z + 0.35), Vector3(1.2, 0.74, 0.5), 0.03, wood.darkened(0.25))
	Kit.bevel_box(t, Vector3(0, 0.03, C.z + 0.35), Vector3(1.5, 0.06, 0.8), 0.02, Color(0.75, 0.58, 0.28))
	# printed felt: spot circles, side bet circles, insurance band, texts
	var p := []
	for s in BJ.SPOTS:
		_ring_tris(p, spot_pos(s), 0.07, 0.078, PRINT)
		for kind in ["pairs", "trips"]:
			_ring_tris(p, side_pos(s, kind), 0.042, 0.047, Color(0.98, 0.72, 0.3))
	for i in 40:  # insurance band: a thin double arc
		var a0 := -0.95 + 1.9 * i / 40
		var a1 := -0.95 + 1.9 * (i + 1) / 40
		for r in [0.38, 0.44]:
			Kit.quad(p, C + Vector3(sin(a0), 0, cos(a0)) * r + Vector3(0, 0.0005, 0), C + Vector3(sin(a1), 0, cos(a1)) * r + Vector3(0, 0.0005, 0),
				C + Vector3(sin(a1), 0, cos(a1)) * (r + 0.004) + Vector3(0, 0.0005, 0), C + Vector3(sin(a0), 0, cos(a0)) * (r + 0.004) + Vector3(0, 0.0005, 0), PRINT, Vector3.UP)
	var printed := mesh_node(self, Kit.build(p, CasinoProps.vc(0.9)), null, Vector3.ZERO, "Print")
	printed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_node(self, Kit.build(t, CasinoProps.vc(0.6)), null, Vector3.ZERO, "TableBody")
	_arc_text("VERZEKERING BETAALT 2 TOT 1", 0.41, 52, PRINT)
	_arc_text("BLACKJACK BETAALT 3 TOT 2", 0.3, 56, Color(1, 0.82, 0.4))
	flat_text(self, tr("Dealer draws to 16 and stands on all 17s"), C + Vector3(0, 0.0012, R_FELT - 0.07), 40, Color(0.82, 0.92, 0.85)).pixel_size = 0.00045
	for s in BJ.SPOTS:
		for kind in ["pairs", "trips"]:
			var l := flat_text(self, "PP" if kind == "pairs" else "21+3", side_pos(s, kind) + Vector3(0, 0.0012, 0), 40, Color(0.98, 0.78, 0.4))
			l.pixel_size = 0.00045
			l.rotation.y = SPOT_ANGLES[s]
	# stools
	var st := []
	for s in BJ.SPOTS:
		RouletteSeat.stool_tris(st, C + spot_dir(s) * 1.6 - Vector3(0, FELT_Y, 0))
	mesh_node(self, Kit.build(st, CasinoProps.vc(0.5, 0.2)), null, Vector3.ZERO, "Stools")


## Text along an arc around C, read from the player's side, left to right.
## Words are spaced by an estimated width (0.6 em per character).
func _arc_text(text: String, r: float, size: int, col: Color) -> void:
	var words := text.split(" ")
	var em := size * 0.00045
	var widths: Array[float] = []
	var total := 0.0
	for w in words:
		widths.append(w.length() * em * 0.6)
		total += widths[-1]
	total += em * 0.6 * (words.size() - 1)
	var along := -total / 2
	for i in words.size():
		var a := (along + widths[i] / 2) / r
		var l := flat_text(self, words[i], C + Vector3(sin(a), 0, cos(a)) * r + Vector3(0, 0.0012, 0), size, col)
		l.pixel_size = 0.00045
		l.rotation.y = a
		along += widths[i] + em * 0.6


static func _ring_tris(t: Array, c: Vector3, r0: float, r1: float, col: Color) -> void:
	var n := 32
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		Kit.quad(t, c + Vector3(cos(a0) * r0, 0.0006, sin(a0) * r0), c + Vector3(cos(a1) * r0, 0.0006, sin(a1) * r0),
			c + Vector3(cos(a1) * r1, 0.0006, sin(a1) * r1), c + Vector3(cos(a0) * r1, 0.0006, sin(a0) * r1), col, Vector3.UP)


func _value_label(pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.font_size = 40
	l.pixel_size = 0.0009
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(0, 0.07, 0)
	l.visible = false
	add_child(l)
	return l


# ---------------------------------------------------------------- status + input

func status() -> Array:
	var info := tr("Click a box to bet (right click = take back)  ·  PP and 21+3 are side bets  ·  Bets $%d - $%d per box") % [BJ.MIN_BET, BJ.MAX_BET]
	if game.state == BJ.State.INSURANCE:
		info = tr("The dealer shows an ace. Insurance costs half your bet and pays 2:1 if the dealer has blackjack.")
	elif game.state == BJ.State.PLAYER_TURN and game.hand():
		var h: BJ.Hand = game.hand()
		info = tr("Box %d%s: %s  ·  Dealer shows %s") % [game.spots[game.active_spot].index + 1,
			(" hand %d" % (game.active_hand + 1)) if game.spots[game.active_spot].hands.size() > 1 else "", value_text(h.cards), value_text(game.dealer.slice(0, 1))]
	elif _hover_key != "":
		var kind := _hover_key.get_slice(":", 1)
		info = {"bet": tr("Box %d: main bet, pays 1:1 (blackjack 3:2)"),
			"pairs": tr("Box %d Perfect Pairs: mixed pair 6:1, coloured pair 12:1, perfect pair 25:1"),
			"trips": tr("Box %d 21+3 (your 2 cards + the dealer's card): flush 5:1, straight 10:1, three of a kind 30:1, straight flush 40:1, suited trips 100:1")}[kind] % (_hover_key.to_int() + 1)
	if game.state == BJ.State.FINISHED and not busy and bets.is_empty():
		var net := game.total_paid() - game.total_staked()
		return ["BLACKJACK", info, tr("Last round %s%s") % ["+" if net >= 0 else "-", Economy.format_money(absi(net))]]
	var staked := game.total_staked() if game.state != BJ.State.BETTING or busy else _bet_total()
	return ["BLACKJACK", info, tr("On the table %s") % Economy.format_money(staked)]


func _actions() -> Array:
	match game.state:
		BJ.State.INSURANCE:
			var cost := 0
			for s: BJ.Spot in game.spots:
				cost += s.bet / 2
			return [action("insure", KEY_1, "1", tr("Insure (%s)") % Economy.format_money(cost), Economy.can_afford(cost)),
				action("no_insure", KEY_2, "2", tr("No insurance"))]
		BJ.State.PLAYER_TURN:
			return [action("hit", KEY_1, "1", tr("Hit")), action("stand", KEY_2, "2", tr("Stand")),
				action("double", KEY_3, "3", tr("Double"), game.can_double()), action("split", KEY_4, "4", tr("Split"), game.can_split())]
	var a: Array = []
	for i in CHIP_VALUES.size():
		a.append(action("chip%d" % i, [KEY_1, KEY_2, KEY_3, KEY_4][i], str(i + 1), ("● " if chip == CHIP_VALUES[i] else "") + Economy.format_money(CHIP_VALUES[i])))
	a.append(action("clear", KEY_BACKSPACE, "⌫", tr("Clear"), not bets.is_empty()))
	a.append(action("repeat", KEY_R, "R", tr("Repeat"), bets.is_empty() and not last_bets.is_empty()))
	a.append(action("deal", KEY_SPACE, tr("Space"), tr("Deal"), _bet_total() > 0))
	return a


func _wheel(dir: int) -> void:
	if game.state in [BJ.State.BETTING, BJ.State.FINISHED]:
		do_action("chip%d" % clampi(CHIP_VALUES.find(chip) + dir, 0, CHIP_VALUES.size() - 1))


func _do(id: String) -> void:
	if id.begins_with("chip"):
		chip = CHIP_VALUES[id.substr(4).to_int()]
		Sfx.play("chip", 0.1)
		return
	match id:
		"clear":
			bets.clear()
			Sfx.play("chips", 0.1)
			_sync_bet_stacks()
		"repeat":
			for k in last_bets:
				place(k, last_bets[k])
		"deal":
			deal()
		"insure", "no_insure":
			take_insurance(id == "insure")
		"hit":
			hit()
		"stand":
			stand()
		"double":
			double_down()
		"split":
			split()


func _mouse(event: InputEventMouse) -> void:
	if game.state in [BJ.State.PLAYER_TURN, BJ.State.INSURANCE]:
		return
	var p: Variant = mouse_on_plane(event.position, FELT_Y)
	var key := key_at(p) if p != null else ""
	if key != _hover_key:
		for k in _hovers:
			_hovers[k].visible = k == key
		_hover_key = key
		refresh_ui()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and key != "":
		if mb.button_index == MOUSE_BUTTON_LEFT:
			place(key, chip)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and bets.has(key):
			bets.erase(key)
			Sfx.play("chips", 0.1)
			_sync_bet_stacks()
		refresh_ui()


static func key_at(p: Vector3) -> String:
	for s in BJ.SPOTS:
		if Vector2(p.x - spot_pos(s).x, p.z - spot_pos(s).z).length() < 0.08:
			return "%d:bet" % s
		for kind in ["pairs", "trips"]:
			if Vector2(p.x - side_pos(s, kind).x, p.z - side_pos(s, kind).z).length() < 0.05:
				return "%d:%s" % [s, kind]
	return ""


# ---------------------------------------------------------------- betting

func _bet_total() -> int:
	var t := 0
	for k in bets:
		t += bets[k]
	return t


## Puts chips on a box or side circle (betting phase). Limits are checked here
## so the table never shows a bet the game would refuse.
func place(key: String, amount: int) -> Result:
	if busy or game.state in [BJ.State.PLAYER_TURN, BJ.State.INSURANCE]:
		return Result.INVALID_AMOUNT
	if game.state == BJ.State.FINISHED:
		_clear_round()
		game.state = BJ.State.BETTING
	var kind := key.get_slice(":", 1)
	var limit := BJ.MAX_BET if kind == "bet" else BJ.SIDE_MAX
	var now: int = bets.get(key, 0)
	if now + amount > limit:
		message(tr("At most %s on %s.") % [Economy.format_money(limit), tr("a box") if kind == "bet" else tr("a side bet")], LOSE)
		Sfx.play("error")
		return Result.INVALID_AMOUNT
	if kind != "bet" and not bets.has("%s:bet" % key.get_slice(":", 0)) and now == 0 and amount > 0:
		message(tr("Bet on the box first; side bets go with a hand."), LOSE)
		Sfx.play("error")
		return Result.INVALID_AMOUNT
	if not Economy.can_afford(_bet_total() + amount):
		message(Economy.message(Result.INSUFFICIENT_FUNDS), LOSE)
		Sfx.play("error")
		return Result.INSUFFICIENT_FUNDS
	bets[key] = now + amount
	Sfx.play("chip", 0.15)
	_sync_bet_stacks()
	refresh_ui()
	return Result.OK


func _sync_bet_stacks() -> void:
	for k in _bet_stacks.keys():
		_bet_stacks[k].queue_free()
	_bet_stacks.clear()
	for k in bets:
		var s: int = str(k).to_int()
		var kind: String = k.get_slice(":", 1)
		_bet_stacks[k] = CasinoProps.chip_stack(_cards, bets[k], (spot_pos(s) if kind == "bet" else side_pos(s, kind)) + Vector3(0, 0.0008, 0), hash(k))


## The round's bets as BlackjackGame wants them.
func bet_list() -> Array:
	var list: Array = []
	for s in BJ.SPOTS:
		if bets.has("%d:bet" % s):
			list.append({"spot": s, "bet": bets["%d:bet" % s], "pairs": bets.get("%d:pairs" % s, 0), "trips": bets.get("%d:trips" % s, 0)})
	return list


# ---------------------------------------------------------------- game flow (also used by tests)

func deal() -> Result:
	if busy:
		return Result.INVALID_AMOUNT
	var list := bet_list()
	for b: Dictionary in list:
		if b.bet % BJ.BET_STEP != 0 or b.bet < BJ.MIN_BET:
			message("Hoofdinzet per box: minimaal %s, in tientallen." % Economy.format_money(BJ.MIN_BET), LOSE)
			Sfx.play("error")
			return Result.INVALID_AMOUNT
	var r: Result = game.deal(list)
	if r != Result.OK:
		message(Economy.message(r) if r != Result.INVALID_AMOUNT else tr("Put chips on at least one box first."), LOSE)
		Sfx.play("error")
		return r
	last_bets = bets.duplicate()
	_ev = 0  # game.deal() started a fresh event log
	_play()
	return r


func take_insurance(yes: bool) -> Result:
	if busy:
		return Result.INVALID_AMOUNT
	var r: Result = game.insurance(yes)
	if r != Result.OK:
		message(Economy.message(r), LOSE)
		Sfx.play("error")
		return r
	_play()
	return r


func hit() -> void:
	if not busy and game.hit():
		_play()


func stand() -> void:
	if not busy and game.stand():
		_play()


func double_down() -> Result:
	return _money_action(game.double_down)


func split() -> Result:
	return _money_action(game.split)


func _money_action(f: Callable) -> Result:
	if busy:
		return Result.INVALID_AMOUNT
	var r: Result = f.call()
	if r != Result.OK:
		message(Economy.message(r) if r == Result.INSUFFICIENT_FUNDS else tr("You can't do that now."), LOSE)
		Sfx.play("error")
		return r
	_play()
	return r


## Replays every new event of the log, one animation after the other.
func _play() -> void:
	busy = true
	_ring.visible = false
	refresh_ui()
	var g := _gen
	while _ev < game.events.size():
		var e: Dictionary = game.events[_ev]
		_ev += 1
		await _show(e)
		if g != _gen:
			return
	busy = false
	_update_ring()
	refresh_ui()


func _show(e: Dictionary) -> void:
	match e.type:
		"bets":
			await _clear_round_animated()
			for k in _bet_stacks.keys():  # the betting stacks become the round's stacks
				var kind: String = k.get_slice(":", 1)
				_stacks["%s:%s" % [k.get_slice(":", 0), "0" if kind == "bet" else kind]] = _bet_stacks[k]
			_bet_stacks.clear()
			bets.clear()
			for k in _hovers:
				_hovers[k].visible = false
			if dealer and dealer.has_method("say"):
				dealer.say(["Kaarten komen eraan.", "Veel succes.", "Daar gaan we."][randi() % 3], Color.WHITE, true)
			await wait(0.2)
		"card":
			var key := "%d:%d" % [e.spot, e.hand]
			var row: Array = _hands.get(key, [])
			_hands[key] = row
			var count := _hand_count(e.spot)
			await _deal_card(e.card, card_target(e.spot, e.hand, count, row.size()), SPOT_ANGLES[e.spot], true, row)
			_update_value(e.spot, e.hand)
		"dealer_card":
			var target := DEALER_CARDS + Vector3(_dealer_cards.size() * 0.07, 0.0012 + _dealer_cards.size() * 0.0019, 0)
			await _deal_card(e.card, target, 0.0, not e.hidden, _dealer_cards)
			_hole_hidden = _hole_hidden or e.hidden
			_update_dealer_value()
		"side":
			await _show_side(e)
		"insurance_offer":
			message("Verzekering?", GOLD)
			if dealer and dealer.has_method("say"):
				dealer.say("Aas. Verzekering, iemand?", Color.WHITE, true)
		"insured":
			for s: BJ.Spot in game.spots:
				var d := spot_dir(s.index)
				_stacks["%d:ins" % s.index] = _push_chips(s.insurance, C + d * 0.41 + Vector3(0, 0.0008, 0), PLAYER_CHIPS)
			await wait(0.4)
		"peek":
			await _peek(e.blackjack)
		"turn":
			_update_ring()
			refresh_ui()
		"stand":
			Sfx.play("button", 0.1)
		"double":
			var key := "%d:%d" % [e.spot, e.hand]
			var base: Node3D = _stacks.get(key)
			if base:
				_stacks[key + ":x2"] = _push_chips(e.amount, base.position + Vector3(0.045, 0, 0), PLAYER_CHIPS)
			await wait(0.35)
		"split":
			await _show_split(e)
		"reveal":
			_ring.visible = false
			if _hole_hidden and _dealer_cards.size() > 1:
				await wait(0.3)
				await _flip(_dealer_cards[1])
				_hole_hidden = false
				_update_dealer_value()
				await wait(0.35)
		"settle":
			await _settle()


func _hand_count(spot: int) -> int:
	for s: BJ.Spot in game.spots:
		if s.index == spot:
			return s.hands.size()
	return 1


func _spot(spot: int) -> BJ.Spot:
	for s: BJ.Spot in game.spots:
		if s.index == spot:
			return s
	return null


# ---------------------------------------------------------------- visuals

## The dealer slides a card out of the shoe along the felt and turns it over on the way.
func _deal_card(card_id: int, target: Vector3, yaw: float, face_up: bool, row: Array) -> void:
	var c := PlayingCard.make(card_id)
	_cards.add_child(c)
	row.append(c)
	var start := SHOE + Basis(Vector3.UP, -0.35) * Vector3(0, -0.005, 0.07)
	c.position = start
	var y0 := -0.35 + PI
	var y1 := yaw + randf_range(-0.04, 0.04)
	c.basis = Basis(Vector3.UP, y0) * Basis(Vector3.BACK, PI)
	if dealer and dealer.has_method("gesture"):
		dealer.gesture(-1.0, 0.4 / speed)
	Sfx.play("card", 0.12)
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		var flat := start.lerp(target, k)
		c.position = flat + Vector3(0, sin(k * PI) * 0.025, 0)
		var flip := PI if not face_up else lerpf(PI, 0.0, smoothstep(0.45, 0.95, k))
		var lift := sin(clampf((k - 0.45) / 0.5, 0.0, 1.0) * PI) * 0.03 if face_up else 0.0
		c.position.y += lift
		c.basis = Basis(Vector3.UP, lerp_angle(y0, y1, smoothstep(0.0, 0.7, k))) * Basis(Vector3.BACK, flip), 0.0, 1.0, 0.45 / speed) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await t.finished
	await wait(0.1)


func _flip(c: PlayingCard) -> void:
	var b0 := c.basis
	var p0 := c.position
	Sfx.play("card_flip", 0.1)
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		c.position = p0 + Vector3(0, sin(k * PI) * 0.04, 0)
		c.basis = b0 * Basis(Vector3.BACK, -PI * k), 0.0, 1.0, 0.38 / speed).set_trans(Tween.TRANS_SINE)
	await t.finished


## Dealer checks the hole card: lifts its corner a little.
func _peek(blackjack: bool) -> void:
	if _dealer_cards.size() < 2:
		return
	var c := _dealer_cards[1]
	var b0 := c.basis
	var t := create_tween()
	t.tween_method(func(k: float) -> void: c.basis = b0 * Basis(Vector3.RIGHT, -sin(k * PI) * 0.35), 0.0, 1.0, 0.6 / speed)
	await t.finished
	if blackjack:
		message(tr("The dealer has blackjack."), LOSE)
	elif dealer and dealer.has_method("say"):
		dealer.say(tr("No blackjack. We play on."), Color.WHITE, true)


func _show_split(e: Dictionary) -> void:
	var spot: int = e.spot
	var h: int = e.hand
	var s := _spot(spot)
	# re-key the hands after the split one (a new hand is inserted at h + 1)
	var count := s.hands.size()
	for i in range(count - 2, h, -1):
		_hands["%d:%d" % [spot, i + 1]] = _hands.get("%d:%d" % [spot, i], [])
		if _stacks.has("%d:%d" % [spot, i]):
			_stacks["%d:%d" % [spot, i + 1]] = _stacks["%d:%d" % [spot, i]]
		if _labels.has("%d:%d" % [spot, i]):
			_labels["%d:%d" % [spot, i + 1]] = _labels["%d:%d" % [spot, i]]
			_labels.erase("%d:%d" % [spot, i])
	var row: Array = _hands["%d:%d" % [spot, h]]
	var moved: PlayingCard = row.pop_back()
	_hands["%d:%d" % [spot, h + 1]] = [moved]
	Sfx.play("card", 0.1)
	for i in count:  # slide every hand of this box to its new place
		var r: Array = _hands.get("%d:%d" % [spot, i], [])
		for k in r.size():
			create_tween().tween_property(r[k], "position", card_target(spot, i, count, k), 0.3 / speed).set_trans(Tween.TRANS_QUAD)
	for i in count:
		var st: Node3D = _stacks.get("%d:%d" % [spot, i])
		if st and i != h + 1:
			create_tween().tween_property(st, "position", _stack_pos(spot, i, count), 0.3 / speed)
	_stacks["%d:%d" % [spot, h + 1]] = _push_chips(e.amount, _stack_pos(spot, h + 1, count), PLAYER_CHIPS)
	await wait(0.4)
	_update_value(spot, h)
	_update_value(spot, h + 1)


func _stack_pos(spot: int, hand_i: int, hands: int) -> Vector3:
	var d := spot_dir(spot)
	var tangent := Vector3(d.z, 0, -d.x)
	return spot_pos(spot) - tangent * (hand_i - (hands - 1) / 2.0) * 0.105 + Vector3(0, 0.0008, 0)


func _show_side(e: Dictionary) -> void:
	for kind in ["pairs", "trips"]:
		var key := "%d:%s" % [e.spot, kind]
		var st: Node3D = _stacks.get(key)
		if st == null:
			continue
		var res: String = e[kind]
		_stacks.erase(key)
		if res == "":
			var t := create_tween()
			t.tween_property(st, "position", RACK + Vector3(randf_range(-0.2, 0.2), 0.03, 0), 0.4 / speed).set_trans(Tween.TRANS_QUAD)
			t.tween_callback(st.queue_free)
			continue
		var table: Dictionary = BJ.PERFECT_PAIRS if kind == "pairs" else BJ.TWENTY_ONE_3
		var mult: int = table[res][1]
		var won: int = int(st.get_meta("amount")) * mult
		var w := _push_chips(won, st.position + Vector3(0.04, 0, 0), RACK)
		_float(st.position + Vector3(0, 0.06, 0), "%s %d:1  +%s" % [table[res][0], mult, Economy.format_money(won)], Color(0.5, 1, 0.6))
		Sfx.play("win")
		var t := create_tween()
		t.tween_interval(1.2 / speed)
		t.tween_property(st, "position", PLAYER_CHIPS, 0.4 / speed)
		t.parallel().tween_property(w, "position", PLAYER_CHIPS, 0.4 / speed)
		t.tween_callback(st.queue_free)
		t.tween_callback(w.queue_free)
	Sfx.play("chips", 0.1)
	await wait(0.4)


func _settle() -> void:
	var g := _gen
	if dealer and dealer.has_method("gesture"):
		dealer.gesture(-1.2, 0.5 / speed)
	# insurance stacks first
	for s: BJ.Spot in game.spots:
		var st: Node3D = _stacks.get("%d:ins" % s.index)
		if st:
			_stacks.erase("%d:ins" % s.index)
			_collect(st, PLAYER_CHIPS if game.insurance_payout > 0 else RACK)
	var net := game.total_paid() - game.total_staked()
	for s: BJ.Spot in game.spots:
		for i in s.hands.size():
			var h: BJ.Hand = s.hands[i]
			var key := "%d:%d" % [s.index, i]
			var stacks: Array[Node3D] = []
			for k in [key, key + ":x2"]:
				if _stacks.has(k):
					stacks.append(_stacks[k])
					_stacks.erase(k)
			var lbl: Label3D = _labels.get(key)
			var won := h.payout - h.bet
			if lbl:
				lbl.text = tr(TEXT[h.outcome]) + ("
+%s" % Economy.format_money(won) if won > 0 else "")
				lbl.pixel_size = 0.0007
				lbl.modulate = WIN if won > 0 else (GOLD if won == 0 else LOSE)
			if won > 0 and not stacks.is_empty():
				var w := _push_chips(won, stacks[0].position + Vector3(0, 0, 0.05), RACK)
				stacks.append(w)
			for st in stacks:
				var tw := create_tween()
				tw.tween_interval((0.7 if won > 0 else 0.0) / speed)
				tw.tween_property(st, "position", PLAYER_CHIPS if won >= 0 else RACK + Vector3(randf_range(-0.2, 0.2), 0.03, 0), 0.45 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(st.queue_free)
	Sfx.play("chips", 0.1)
	if g != _gen:
		return
	var best := BJ.Outcome.NONE
	for s: BJ.Spot in game.spots:
		for h: BJ.Hand in s.hands:
			if h.outcome == BJ.Outcome.PLAYER_BLACKJACK:
				best = h.outcome
	if Coop.is_online():  # the others at the table hear how it went
		_table_news.rpc(net, best == BJ.Outcome.PLAYER_BLACKJACK)
	if net > 0:
		message(tr("Round won: +%s") % Economy.format_money(net), WIN)
		Sfx.play("jackpot" if best == BJ.Outcome.PLAYER_BLACKJACK else "win")
	elif net == 0:
		message(tr("Push: you keep your stake."), GOLD)
		Sfx.play("push")
	else:
		message(tr("Round lost: -%s") % Economy.format_money(-net), LOSE)
		Sfx.play("lose")
	if dealer and dealer.has_method("say"):
		var d := BJ.hand_value(game.dealer)
		dealer.say(tr("Bust with %d. Congratulations.") % d if d > 21 else (tr("Blackjack! Nicely done.") if best == BJ.Outcome.PLAYER_BLACKJACK else (tr("The house takes this one.") if net < 0 else tr("There you go."))), Color.WHITE, true)
	await wait(0.9)


var last_news := ""  ## co-op: the last partner result shown (tests read it)


## Co-op: a partner at this table finished a round. Shown to anyone seated
## here or standing close by.
@rpc("any_peer", "reliable")
func _table_news(net: int, blackjack: bool) -> void:
	var me := Players.local()
	if not active and (me == null or me.global_position.distance_to(global_position) > 6.0):
		return
	var who := tr("The host") if multiplayer.get_remote_sender_id() == 1 else tr("Your partner")
	if net > 0:
		last_news = (tr("%s hits blackjack and wins %s!") if blackjack else tr("%s wins %s at blackjack.")) % [who, Economy.format_money(net)]
	elif net == 0:
		last_news = tr("%s pushes with the dealer.") % who
	else:
		last_news = tr("%s loses %s to the house.") % [who, Economy.format_money(-net)]
	Notify.push(tr("Blackjack"), last_news, Notify.GOOD if net > 0 else Notify.INFO)


func _push_chips(amount: int, to: Vector3, from: Vector3) -> Node3D:
	var s := CasinoProps.chip_stack(_cards, amount, from, amount)
	Sfx.play("chip", 0.1)
	create_tween().tween_property(s, "position", to, 0.35 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return s


func _collect(st: Node3D, to: Vector3) -> void:
	var t := create_tween()
	t.tween_property(st, "position", to, 0.45 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(st.queue_free)


func _float(pos: Vector3, text: String, col: Color) -> void:
	var l := _value_label(pos - Vector3(0, 0.07, 0))
	l.text = text
	l.modulate = col
	l.visible = true
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y + 0.1, 1.8 / speed)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.6 / speed).set_delay(1.2 / speed)
	t.tween_callback(l.queue_free)


func _update_value(spot: int, hand_i: int) -> void:
	var key := "%d:%d" % [spot, hand_i]
	var row: Array = _hands.get(key, [])
	if row.is_empty():
		return
	if not _labels.has(key):
		_labels[key] = _value_label(Vector3.ZERO)
	var l: Label3D = _labels[key]
	var ids: Array[int] = []
	for c: PlayingCard in row:
		ids.append(c.card)
	l.text = value_text(ids)
	var v := BJ.hand_value(ids)
	l.modulate = LOSE if v > 21 else (GOLD if v == 21 else Color.WHITE)
	l.position = card_target(spot, hand_i, _hand_count(spot), 0) + spot_dir(spot) * 0.1 + Vector3(0, 0.05, 0)
	l.visible = true
	# re-key labels after a split shifted hands
	for i in _hand_count(spot):
		var k2 := "%d:%d" % [spot, i]
		if _labels.has(k2) and _hands.has(k2) and not (_hands[k2] as Array).is_empty():
			_labels[k2].position = card_target(spot, i, _hand_count(spot), 0) + spot_dir(spot) * 0.1 + Vector3(0, 0.05, 0)


func _update_dealer_value() -> void:
	var ids: Array[int] = []
	for c in _dealer_cards:
		ids.append(c.card)
	if ids.is_empty():
		_dealer_label.visible = false
		return
	_dealer_label.text = value_text(ids.slice(0, 1)) if _hole_hidden else value_text(ids)
	_dealer_label.modulate = LOSE if BJ.hand_value(ids) > 21 and not _hole_hidden else Color.WHITE
	_dealer_label.visible = true


## Glowing ring under the hand you are playing.
func _update_ring() -> void:
	_ring.visible = false
	if game.state != BJ.State.PLAYER_TURN or game.hand() == null:
		return
	var s: BJ.Spot = game.spots[game.active_spot]
	_ring.position = hand_anchor(s.index, game.active_hand, s.hands.size()) - spot_dir(s.index) * 0.012 + Vector3(0, 0.0004, 0)
	_ring.scale = Vector3(0.75, 1, 0.75) if s.hands.size() > 1 else Vector3.ONE
	_ring.visible = active


func _clear_round_animated() -> void:
	var all: Array = _dealer_cards.duplicate()
	for k in _hands:
		all.append_array(_hands[k])
	if all.is_empty():
		_clear_labels()
		return
	if dealer and dealer.has_method("gesture"):
		dealer.gesture(-0.9, 0.3 / speed)
	for c: Node3D in all:  # the dealer sweeps the old cards into the discard holder
		var t := create_tween()
		t.tween_property(c, "position", DISCARD + Vector3(0, 0.03, 0), 0.32 / speed).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(c.queue_free)
	Sfx.play("card", 0.1)
	_hands.clear()
	_dealer_cards.clear()
	_clear_labels()
	_hole_hidden = false
	await wait(0.35)


func _clear_labels() -> void:
	for k in _labels:
		_labels[k].queue_free()
	_labels.clear()
	_dealer_label.visible = false


func _clear_round() -> void:
	for c in _hands.values():
		for card: Node in c:
			card.queue_free()
	for c in _dealer_cards:
		c.queue_free()
	for k in _stacks:
		if is_instance_valid(_stacks[k]):
			_stacks[k].queue_free()
	_stacks.clear()
	_hands.clear()
	_dealer_cards.clear()
	_clear_labels()
	_hole_hidden = false
	_ring.visible = false


func _on_sit() -> void:
	dealer = _find_staff("Dealer")
	if dealer and dealer.has_method("say"):
		dealer.say(tr("Welcome to the table. Chips on a box, please."), Color.WHITE, true)
	if game.state == BJ.State.FINISHED:
		_clear_round()
		game.state = BJ.State.BETTING


func _on_leave() -> void:
	if game.state in [BJ.State.PLAYER_TURN, BJ.State.INSURANCE]:  # no free exit: open hands are stood
		game.leave_table()
		var net := game.total_paid() - game.total_staked()
		Notify.push(tr("Blackjack"), tr("You walked away: your hands were stood. Result: %s%s") % ["+" if net >= 0 else "-", Economy.format_money(absi(net))], Notify.INFO)
	_ev = game.events.size()
	bets.clear()
	_sync_bet_stacks()
	_clear_round()
	for k in _hovers:
		_hovers[k].visible = false
	_hover_key = ""


static func value_text(cards: Array) -> String:
	var ids: Array[int] = []
	ids.assign(cards)
	var v := BJ.hand_value(ids)
	if BJ.is_blackjack(ids):
		return "BJ"
	return ("%d/%d" % [v - 10, v]) if BJ.is_soft(ids) and v < 21 else str(v)
