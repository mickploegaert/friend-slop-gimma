class_name Duel
extends Node
## A quick-draw duel on Main Street (GDD: duels for money and fame).
## Both stand back to back... then face off. "Steady..." for a random wait,
## then "DRAW!": fire (LMB) before the opponent's reaction time runs out.
## Shooting before the call is a foul and loses the wager.
##   start(opponent, wager)  -> runs by itself, emits finished(won, reason)

signal finished(won: bool, reason: String)
signal called_draw
signal shot_fired(reaction: float)  ## a duel with a partner: seconds after the call (-1 a foul, 99 never drew)

enum Phase { IDLE, STEADY, DRAW, DONE }

var phase := Phase.IDLE
var opponent: Node3D
var wager := 0
var reaction := 0.45  ## the opponent's draw time in seconds after the call
var fouled := false  ## the last duel ended with you drawing before the call
var remote := false  ## against a partner (GDD §7): the host says who was faster
var last_won := false
var _drawn_at := 0.0
var _timer := 0.0
var _label: Label
var _layer: CanvasLayer
var rng := RandomNumberGenerator.new()


func start(npc: Node3D, stake: int, opponent_reaction := -1.0) -> bool:
	if phase in [Phase.STEADY, Phase.DRAW] or (stake > 0 and not Economy.can_afford(stake)):
		return false
	opponent = npc
	wager = stake
	fouled = false
	reaction = opponent_reaction if opponent_reaction > 0.0 else rng.randf_range(0.35, 0.6)
	phase = Phase.STEADY
	_timer = rng.randf_range(1.5, 3.5)
	if stake > 0:  # a bounty call-out is for your life, not money
		Economy.spend(stake, "Duel wager", "duel")
	_show(tr("Steady..."))
	if opponent and opponent.has_method("say"):
		opponent.say(tr("This town ain't big enough, stranger."), Color(1, 0.8, 0.6), true)
	return true


## A duel with a partner: the same "Steady..." wait on both screens, then the
## call; how fast you fire goes to the host (Coop), which sends back the result.
func start_remote(wait: float) -> bool:
	if phase in [Phase.STEADY, Phase.DRAW]:
		return false
	opponent = null
	wager = 0
	fouled = false
	remote = true
	phase = Phase.STEADY
	_timer = wait
	_show(tr("Steady..."))
	return true


## The host's verdict on a partner duel.
func remote_result(won: bool, text: String, hurt: bool) -> void:
	remote = false
	last_won = won
	phase = Phase.DONE
	var player := Players.local()
	if won:
		Progression.add_reputation(5, tr("Won a duel"))
	elif hurt and player and player.get("health"):
		var hp: int = player.health.health
		if hp > 1:
			Combat.hit(player, mini(35, hp - 1), {"cause": "duel"})  # winged, never killed by a partner
	if player and player.has_method("shake"):
		player.shake(0.4)
	_show(text)
	get_tree().create_timer(2.0).timeout.connect(_hide)
	finished.emit(won, text)


## The player fired (Duel listens to primary_action itself; tests call it).
func player_shoots() -> void:
	if remote:
		if phase == Phase.STEADY:
			fouled = true
			phase = Phase.DONE
			_show(tr("Foul! You drew before the call."))
			Sfx.play("shot_revolver", 0.05)
			shot_fired.emit(-1.0)
		elif phase == Phase.DRAW:
			phase = Phase.DONE
			Sfx.play("shot_revolver", 0.05)
			shot_fired.emit(Time.get_ticks_msec() / 1000.0 - _drawn_at)
		return
	match phase:
		Phase.STEADY:
			fouled = true
			_end(false, tr("Foul! You drew before the call."))
		Phase.DRAW:
			_end(true, tr("You were faster. ($%d)") % (wager * 2) if wager > 0 else tr("You were faster."))


func _unhandled_input(event: InputEvent) -> void:
	if phase in [Phase.STEADY, Phase.DRAW] and event.is_action_pressed("primary_action"):
		player_shoots()


func _process(delta: float) -> void:
	if phase == Phase.STEADY:
		_timer -= delta
		if _timer <= 0.0:
			phase = Phase.DRAW
			_timer = reaction if not remote else 3.0
			_drawn_at = Time.get_ticks_msec() / 1000.0
			_show(tr("DRAW!"))
			Sfx.play("tick", 0.0)
			called_draw.emit()
	elif phase == Phase.DRAW:
		_timer -= delta
		if _timer <= 0.0:
			if remote:
				phase = Phase.DONE
				shot_fired.emit(99.0)
			else:
				_end(false, tr("Too slow, partner."))


func _end(won: bool, reason: String) -> void:
	phase = Phase.DONE
	var player := Players.local()
	if won:
		if wager > 0:
			Economy.earn(wager * 2, "Duel won", "duel")
		Progression.add_reputation(5 + wager / 20, tr("Won a duel"))
		if is_instance_valid(opponent) and opponent.get("health"):
			Combat.hit(opponent, 40, {"source": player, "cause": "duel"})  # winged, not killed
	else:
		if player and player.get("health") and reason != tr("Foul! You drew before the call."):
			Combat.hit(player, 35, {"source": opponent, "cause": "duel"})
	if player and player.has_method("shake"):
		player.shake(0.4)
	Sfx.play("shot_revolver", 0.05)
	_show(reason)
	get_tree().create_timer(2.0).timeout.connect(_hide)
	finished.emit(won, reason)


func _show(text: String) -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 4
		add_child(_layer)
		_label = Label.new()
		_label.set_anchors_preset(Control.PRESET_CENTER)
		_label.add_theme_font_size_override("font_size", 56)
		_label.add_theme_color_override("font_color", Color(1, 0.85, 0.55))
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.position = Vector2(-300, -140)
		_label.size = Vector2(600, 80)
		_layer.add_child(_label)
	_label.text = text
	_layer.visible = true


func _hide() -> void:
	if _layer and phase == Phase.DONE:
		_layer.visible = false
