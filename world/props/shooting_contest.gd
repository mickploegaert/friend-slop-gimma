class_name ShootingContest
extends Node3D
## The shooting contest (GDD §7) at the west end of town: six bottles on a
## fence. $10 to enter; Sharp-Eye Sally shoots first and sets the score, then you
## get 12 seconds to break more bottles than she did. Win: $25. Tie: your
## money back. The bottles are just Health on small bodies, so any gun works.

signal finished(result: String)

const ENTRY := 10
const PRIZE := 25
const TIME := 12.0
const BOTTLES := 6
const GAME := "shooting"

var playing := false
var hits := 0
var to_beat := 0
var time_left := 0.0
var bottles: Array[StaticBody3D] = []
var host: Node3D  ## Sharp-Eye Sally, who runs it
var _player: Node3D
var _layer: CanvasLayer
var _label: Label
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	var dark := NpcModel.mat(Color(0.35, 0.24, 0.14), 0.9)
	var p := NpcModel.Parts.new()
	for i in 4:  # the fence the bottles stand on, 10 m out
		p.box(dark, Vector3(-4.5 + i * 3.0, 0.55, 10.0), Vector3(0.15, 1.1, 0.15))
	p.box(dark, Vector3(0, 1.05, 10.0), Vector3(9.5, 0.1, 0.25))
	p.box(dark, Vector3(0, 0.6, 10.0), Vector3(9.5, 0.08, 0.08))
	p.box(dark, Vector3(0, 1.0, 0.0), Vector3(0.12, 2.0, 0.12))  # the sign post where you stand
	p.box(NpcModel.mat(Color(0.8, 0.7, 0.5), 0.9), Vector3(0, 1.85, 0.0), Vector3(1.4, 0.5, 0.06))
	var mi := MeshInstance3D.new()
	mi.mesh = p.commit()
	add_child(mi)
	var post := StaticBody3D.new()
	post.name = "Sign"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 2.1, 0.3)
	cs.shape = box
	cs.position = Vector3(0, 1.05, 0)
	post.add_child(cs)
	add_child(post)
	var it := CallbackInteractable.new()
	it.name = "Interactable"
	it.prompt = tr("Shooting contest ($%d entry, win $%d)") % [ENTRY, PRIZE]
	it.action = func(i: Interactor) -> void: start(i.get_player())
	post.add_child(it)
	for i in BOTTLES:
		bottles.append(_bottle(Vector3(-3.75 + i * 1.5, 1.1, 10.0)))
	_reset_bottles()


func start(player: Node3D) -> bool:
	if playing or player == null:
		return false
	if not Wagers.place(GAME, ENTRY, "Shooting contest entry"):
		Notify.push(tr("Not enough money"), tr("Entry is $%d.") % ENTRY, Notify.BAD)
		return false
	_reset_bottles()
	playing = true
	_player = player
	hits = 0
	to_beat = rng.randi_range(2, BOTTLES - 1)
	time_left = TIME
	if host:
		host.say(tr("I got %d. Your turn, and the clock's running.") % to_beat, Color(1, 0.85, 0.6), true)
	_show()
	return true


func _process(delta: float) -> void:
	if not playing:
		return
	time_left -= delta
	_label.text = tr("Bottles: %d   Sally: %d   Time: %.1f") % [hits, to_beat, maxf(time_left, 0.0)]
	if time_left <= 0.0 or hits >= BOTTLES:
		_end()


func _end() -> void:
	playing = false
	_layer.visible = false
	var result := "lost"
	if hits > to_beat:
		result = "won"
		Wagers.pay(GAME, PRIZE, "Won the shooting contest")
		Progression.add_reputation(2, tr("Outshot Sharp-Eye Sally"))
		Notify.push(tr("Shooting contest"), tr("%d bottles to her %d. You win $%d.") % [hits, to_beat, PRIZE], Notify.GOOD)
	elif hits == to_beat:
		result = "tie"
		Wagers.pay(GAME, ENTRY, "Shooting contest tie")
		Notify.push(tr("Shooting contest"), tr("A tie at %d. Sally gives you your money back.") % hits, Notify.INFO)
	else:
		Notify.push(tr("Shooting contest"), tr("%d bottles to her %d. Sally keeps the $%d.") % [hits, to_beat, ENTRY], Notify.BAD)
	if host:
		host.say(tr("Not bad, for a bounty man.") if result != "lost" else tr("Practice some. Come back."), Color(1, 0.85, 0.6), true)
	get_tree().create_timer(3.0).timeout.connect(_reset_bottles)
	finished.emit(result)


func _bottle(at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = at
	add_child(b)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.1
	cyl.height = 0.4
	cs.shape = cyl
	cs.position.y = 0.2
	b.add_child(cs)
	var mesh := MeshInstance3D.new()
	mesh.name = "Glass"
	var p := NpcModel.Parts.new()
	p.loft(NpcModel.mat(Color(0.25, 0.45, 0.2), 0.2), [[0.0, 0.08, 0.08], [0.25, 0.08, 0.08], [0.32, 0.03, 0.03], [0.4, 0.03, 0.03]], 8, true, true)
	mesh.mesh = p.commit()
	b.add_child(mesh)
	var h := Health.new()
	h.name = "Health"
	h.max_health = 1
	b.add_child(h)
	h.died.connect(func(info: Dictionary) -> void: _shattered(b, info))
	return b


func _shattered(b: StaticBody3D, info: Dictionary) -> void:
	b.get_node("Glass").visible = false
	b.collision_layer = 0
	Sfx.play("glass", 0.1)
	if playing and Players.is_player(info.get("source")):
		hits += 1


func _reset_bottles() -> void:
	for b in bottles:
		(b.get_node("Health") as Health).revive()
		b.get_node("Glass").visible = true
		b.collision_layer = 1


func _show() -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 4
		add_child(_layer)
		_label = Label.new()
		_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_label.position = Vector2(-220, 120)
		_label.custom_minimum_size = Vector2(440, 0)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.add_theme_font_size_override("font_size", 26)
		_layer.add_child(_label)
	_layer.visible = true
