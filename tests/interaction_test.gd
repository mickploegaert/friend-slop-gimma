extends Node
## Interaction test in Palm Bay: aims at objects and presses E via the input system.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- interaction_test

var player: CharacterBody3D
var interactor: Interactor
var hud: CanvasLayer
var messages: Array[String] = []
var failures := 0


func _ready() -> void:
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	player.third_person = false  # these checks aim along the head line (first person)
	hud = main.get_node("HUD")
	interactor = player.get_node("Head/Camera3D/Interactor")
	interactor.message.connect(func(t: String) -> void: messages.append(t))
	await frames(10)

	# Door opens and closes; prompt text follows the state.
	await aim(Vector3(-30, 0.1, -6.6), Vector3(-30, 1.2, -8.4))
	check("shop door recognised", interactor.target is DoorInteractable, prompt())
	check("HUD shows prompt", hud.get_node("Prompt").visible and hud.get_node("Prompt/Row/Text").text == "Deur openen")
	var door := interactor.target as DoorInteractable
	var pivot := door.get_parent().get_parent() as Node3D
	await press_e()
	await get_tree().create_timer(0.7).timeout  # door tween takes 0.45 s
	check("door opened", door.is_open and absf(pivot.rotation_degrees.y) > 80.0, "rot=%.0f" % pivot.rotation_degrees.y)
	await aim(Vector3(-28.8, 0.1, -6.4), Vector3(-30.6, 1.2, -7.8))  # look at the swung-open door
	check("open door targeted, prompt says close", interactor.target == door and prompt() == "Deur sluiten", prompt())
	await press_e()
	await get_tree().create_timer(0.7).timeout  # door tween takes 0.45 s
	check("door closed", not door.is_open and absf(pivot.rotation_degrees.y) < 1.0)

	# Locked door gives feedback and does not open.
	await aim(Vector3(25, 0.1, -6.8), Vector3(25, 1.25, -8.8))
	await press_e()
	check("locked door message", last_message().contains("sleutel"), last_message())
	check("locked door stays shut", not (interactor.target as DoorInteractable).is_open)

	await aim(Vector3(-25.4, 0.1, -5.6), Vector3(-25.4, 0.9, -7.5))
	check("shop counter recognised", interactor.target is ShopCounter, prompt())
	await press_e()
	var shop_ui: Control = get_tree().root.get_node("Main/Menus/ShopUI")
	check("shop UI opens", shop_ui.visible and shop_ui.shop.id == "general_store")
	shop_ui.close()

	await aim(Vector3(3.2, 0.1, -6.6), Vector3(3.2, 1.4, -8.6))
	check("NPC recognised", interactor.target is NpcTalk and prompt() == "Praten met Gerrit uit Zwolle (toerist)", prompt())
	await press_e()
	var first := last_message()
	await press_e()
	check("NPC talks, next line", first.begins_with("Gerrit uit Zwolle:") and last_message() != first, last_message())

	await aim(Vector3(5.5, 0.1, -7.9), Vector3(5.5, 0.9, -9.8))
	check("casino table recognised", interactor.target is CasinoTable, prompt())
	await press_e()
	var seat: CasinoSeat = interactor.target.seat()
	check("casino table seats you at the 3D game", seat.active)
	seat.stand_up()
	await frames(40)

	await aim(Vector3(-5, 0.1, -10.2), Vector3(-5, 1.1, -12.2))
	check("slot machine recognised", interactor.target is CasinoTable, prompt())

	await aim(Vector3(-18.3, 0.1, 10.7), Vector3(-18.3, 0.55, 12.55))
	check("pickup recognised", interactor.target is Pickup, prompt())
	var pickup_body := interactor.target.get_parent()
	await press_e()
	await frames(2)
	check("pickup removed", not is_instance_valid(pickup_body) and last_message().begins_with("Opgepakt"), last_message())
	check("pickup lands in inventory", PlayerInventory.count(load("res://data/items/wallet.tres")) == 1)

	await aim(Vector3(10, 0.1, 9.7), Vector3(10, 1.05, 11.5))
	check("button recognised", interactor.target is ToggleSwitch, prompt())
	var light: Node3D = (interactor.target as ToggleSwitch).target
	await press_e()
	check("button activates light", light.visible, last_message())
	await press_e()
	check("button deactivates light", not light.visible)

	var house: Node3D = get_tree().root.find_child("HouseBlue", true, false)
	await aim(house.to_global(Vector3(3, 0.1, 5.4)), house.to_global(Vector3(3, 2.4, 3.5)))  # plain front wall
	check("wall is not interactable", interactor.target == null and not hud.get_node("Prompt").visible)
	await press_e()
	check("feedback on non-interactable", last_message() == "Hier valt niets te doen.", last_message())

	await aim(Vector3(0, 0.1, 10), Vector3(0, 30, 30))
	await press_e()
	check("feedback on nothing", last_message().begins_with("Er is hier niets"), last_message())

	player.controls_enabled = false
	var count := messages.size()
	await press_e()
	check("E ignored when controls disabled", messages.size() == count)
	player.controls_enabled = true

	print("INTERACTION TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


func aim(from: Vector3, at: Vector3) -> void:
	player.global_position = from
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var eye := from + Vector3(0, 1.62, 0)
	var d := at - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await frames(6)


func press_e() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await frames(1)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func prompt() -> String:
	return interactor.target.get_prompt() if interactor.target else "<none>"


func last_message() -> String:
	return messages.back() if not messages.is_empty() else "<none>"


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
