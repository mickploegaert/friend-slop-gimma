class_name NpcInteraction
extends RefCounted
## NPC component (A1 split of npc.gd): what E does on us. A shopkeeper gets a
## shop counter instead of the talk prompt; everyone else keeps their NpcTalk.
## Also switches the prompt off (knocked out, away) with a reason, and hides
## the whole NPC when they're elsewhere for a while.

var npc: CharacterBody3D


func _init(owner_npc: CharacterBody3D) -> void:
	npc = owner_npc


func setup() -> void:
	var talk := npc.get_node_or_null("Talk")
	if npc.shop:
		var counter := ShopCounter.new()
		counter.shop = npc.shop
		if talk:
			npc.remove_child(talk)  # only one Interactable per collider
			talk.queue_free()
		npc.add_child(counter)
	elif talk:
		talk.npc_name = npc.display_name()


func set_enabled(on: bool, message := "") -> void:
	for c in npc.get_children():
		if c is Interactable:
			c.enabled = on
			if message != "":
				c.disabled_message = message


func set_hidden(on: bool) -> void:
	if on == npc._hidden:
		return
	npc._hidden = on
	npc.visible = not on
	npc.collision_layer = 0 if on else npc._layer
	set_enabled(not on, npc.tr("%s isn't here right now.") % npc.npc_name)
