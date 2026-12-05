class_name ArmWrestle
extends Area3D
## Arm wrestling at a saloon table (GDD §7). $10 a go against Big Earl: hammer
## the fire button (LMB) to push his arm down; he pushes back the whole time,
## with the odd heave. Whiskey gives you courage (a little more push) - and
## sloppy timing (some presses slip). Win doubles the stake. E gives up.

signal finished(won: bool)

const STAKE := 10
const PUSH := 0.075  ## per press
const GAME := "arm_wrestle"

var playing := false
var balance := 0.0  ## -1 = your knuckles on the table, +1 = his
var strength := 1.0  ## Earl's push per second (x0.3)
var opponent: Node3D
var _surge := 0.0
var _player: Node3D
var _layer: CanvasLayer
var _bar: ProgressBar
var _label: Label
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.2, 1.4)
	shape.shape = box
	shape.position = Vector3(0, 0.6, 0)
	add_child(shape)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Arm-wrestle Big Earl ($%d)") % STAKE
	it.action = func(i: Interactor) -> void: start(i.get_player())
	add_child(it)


func start(player: Node3D) -> bool:
	if playing or player == null or not Wagers.place(GAME, STAKE, "Arm wrestling"):
		if not playing and not Economy.can_afford(STAKE):
			Notify.push(tr("Not enough money"), tr("Earl wrestles for $%d.") % STAKE, Notify.BAD)
		return false
	playing = true
	_player = player
	balance = 0.0
	strength = rng.randf_range(0.85, 1.3)
	_surge = rng.randf_range(1.0, 2.5)
	if "controls_enabled" in player:
		player.controls_enabled = false
	if opponent:
		opponent.say(tr("Elbow on the table. On three."), Color(1, 0.85, 0.6), true)
	_show()
	return true


## One press of the fire button.
func push() -> void:
	if not playing:
		return
	var drunk: float = _player.get("drunk") if _player and _player.get("drunk") != null else 0.0
	if drunk > 0.3 and rng.randf() < drunk * 0.4:
		return  # whiskey fingers: slipped
	balance += PUSH * (1.0 + drunk * 0.25)
	_check()


func give_up() -> void:
	if playing:
		_end(false)


func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return
	if event.is_action_pressed("primary_action"):
		push()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		give_up()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not playing:
		return
	_surge -= delta
	var heave := 0.0
	if _surge <= 0.0:  # Earl puts his shoulder into it
		heave = rng.randf_range(0.08, 0.18) * strength
		_surge = rng.randf_range(1.2, 2.8)
	balance -= strength * 0.3 * delta + heave
	_check()
	if _bar:
		_bar.value = balance


func _check() -> void:
	if balance >= 1.0:
		_end(true)
	elif balance <= -1.0:
		_end(false)


func _end(won: bool) -> void:
	playing = false
	if _player and "controls_enabled" in _player:
		_player.controls_enabled = true
	if won:
		Wagers.pay(GAME, STAKE * 2, "Beat Big Earl")
		Progression.add_reputation(1, tr("Beat Big Earl at arm wrestling"))
		Notify.push(tr("Arm wrestling"), tr("Earl's knuckles hit the table. You win $%d.") % (STAKE * 2), Notify.GOOD)
		if opponent:
			opponent.say(tr("Well I'll be. Again sometime."), Color(1, 0.85, 0.6), true)
	else:
		Notify.push(tr("Arm wrestling"), tr("Your arm hits the table. Earl keeps the $%d.") % STAKE, Notify.BAD)
		if opponent:
			opponent.say(tr("Ha! Next!"), Color(1, 0.85, 0.6), true)
	if _layer:
		_layer.visible = false
	finished.emit(won)


func _show() -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 4
		add_child(_layer)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		box.position = Vector2(-220, -220)
		box.custom_minimum_size = Vector2(440, 0)
		_layer.add_child(box)
		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.add_theme_font_size_override("font_size", 22)
		_label.text = tr("Hammer LMB to push!  (E to give up)")
		box.add_child(_label)
		_bar = ProgressBar.new()
		_bar.min_value = -1.0
		_bar.max_value = 1.0
		_bar.step = 0.001
		_bar.show_percentage = false
		_bar.custom_minimum_size = Vector2(440, 26)
		box.add_child(_bar)
	_bar.value = 0.0
	_layer.visible = true
