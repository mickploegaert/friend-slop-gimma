class_name DemoEndCard
extends CanvasLayer
## The Steam demo's last page (Story._demo_end): fades in over the game once
## Act II is done. "Keep riding" closes it - the town stays open to roam.

var panel: Control


func _ready() -> void:
	layer = 20
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.02, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	panel = VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(640, 300)
	panel.position = Vector2(-320, -150)
	panel.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.modulate.a = 0.0
	shade.add_child(panel)
	var head := Label.new()
	head.text = tr("TO BE CONTINUED")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 54)
	head.add_theme_color_override("font_color", Color(0.95, 0.78, 0.4))
	panel.add_child(head)
	for line in [tr("The ledger is read. Pike has made his offer. Somebody in Red Creek knows your name now."),
			tr("Marshal Ward, the Red Creek Job and Silas Crow are waiting in the full game of BOUNTY."),
			tr("Thanks for riding with us.")]:
		var l := Label.new()
		l.text = line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(l)
	var ride := Button.new()
	ride.text = tr("Keep riding")
	ride.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ride.pressed.connect(close)
	panel.add_child(ride)
	visible = false
	while GameManager.current_menu != null:  # let the story dialog close first
		await GameManager.menu_changed
	visible = true
	Sfx.play("bounty_sting")
	GameManager.open_menu(panel)
	var tw := create_tween()
	tw.tween_property(shade, "color:a", 0.82, 1.5)
	tw.tween_property(panel, "modulate:a", 1.0, 1.0)


func close() -> void:
	GameManager.close_menu(panel)
	queue_free()
