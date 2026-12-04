class_name NpcTalk
extends Interactable
## Talk to an NPC: shows the next line each time.

@export var npc_name := "Inwoner"
@export var lines: PackedStringArray = ["Hola!"]

var _next := 0


func get_prompt() -> String:
	var npc := get_parent()
	var mission := Missions.talk_prompt(npc)
	if mission != "":
		return mission
	var story: String = Story.talk_prompt(npc)
	if story != "":
		return story
	if npc.has_meta("event"):
		return tr("Talk to %s (!)") % npc_name
	return tr("Talk to %s") % npc_name


func _interact(interactor: Interactor) -> void:
	var npc := get_parent()
	var reply := Missions.on_talk(npc)  # mission hand-ins come first
	if reply != "":
		interactor.notify("%s: \"%s\"" % [npc.get("npc_name") if npc.get("npc_name") else npc_name, reply])
		return
	if Story.on_talk(npc):  # a story beat: the named cast
		return
	if npc.has_meta("event"):
		npc.get_meta("event").on_talk(npc)
		return
	if npc.has_method("dialogue_line"):  # personality-driven NPCs answer by mood
		interactor.notify("%s: \"%s\"" % [npc.npc_name, npc.dialogue_line()])
		return
	if lines.is_empty():
		return
	interactor.notify("%s: \"%s\"" % [npc_name, lines[_next]])
	_next = (_next + 1) % lines.size()
