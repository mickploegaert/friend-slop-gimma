class_name NpcVoice
extends RefCounted
## NPC component (A1 split of npc.gd): what an NPC says. Throttled barks with a
## voice blip and floating text, and the line it gives when you press E
## (depends on its mood). npc.gd keeps say()/say_random()/dialogue_line() and
## forwards them here, so callers don't change.

var npc: Node  ## the NPC (npcs/npc.gd) this voice belongs to
var last_bark := ""
var _bark_at := -10.0
var _talk_i := 0


func _init(owner_npc: Node) -> void:
	npc = owner_npc


## Chatter (greetings, idle) is throttled; important reactions pass with force.
func say(text: String, color := Color.WHITE, force := false) -> void:
	if text == "" or npc._hidden:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not force and now - _bark_at < 2.0:
		return
	_bark_at = now
	last_bark = text
	var at: Vector3 = npc.global_position
	Sfx.play_at("voice", at + Vector3(0, 1.7, 0), 0.85 + float(hash(npc.npc_name) % 40) / 100.0)
	WeaponFx.float_text(npc.get_tree(), at + Vector3(0, 2.2, 0), text, color)


func say_random(pool: PackedStringArray, color := Color.WHITE, force := false) -> void:
	if not pool.is_empty():
		say(pool[randi() % pool.size()], color, force)


## What the NPC says when the player presses E: depends on its mood.
func dialogue_line() -> String:
	var profile: NpcProfile = npc.profile
	var state: String = npc.state
	match state:
		"flee", "cower", "call_help":
			if not profile.lines_scared.is_empty():
				return profile.lines_scared[randi() % profile.lines_scared.size()]
		"attack", "respond":
			if not profile.lines_angry.is_empty():
				return profile.lines_angry[randi() % profile.lines_angry.size()]
	if npc.has_meta("witness") and state in ["routine", "talk"]:  # saw the bounty target ride out
		var seen: String = Bounties.witness_line()
		if seen != "":
			if state == "routine":
				npc.set_behavior("talk")
			return seen
	var own: PackedStringArray = TownTalk.lines_for(npc) + npc.lines  # Red Creek: the story, your fame, your poster first
	var pool: PackedStringArray = own if not own.is_empty() else profile.lines_talk
	if pool.is_empty():
		return "..."
	var line: String = pool[_talk_i % pool.size()]
	_talk_i += 1
	if state == "routine":
		npc.set_behavior("talk")
	return line
