extends Node
## Story autoload (GDD §3): five acts told through the town's named people.
## Each beat is a conversation: talk to the right person once the act and your
## bounty record allow it, and a choice dialog asks what you do. Choices set
## story flags and faction standing; the last one - what you do with Silas
## Crow - picks the ending (LAW, OUTLAW, FREE AGENTS or DOUBLE-CROSS).
##
## State lives in Progression stats ("story_*"), so it is saved with the game.
## In co-op each player follows the story on their own machine; the host's act
## decides when Silas Crow's poster goes up.

signal act_changed(act: int)
signal beat_done(id: String)
signal ending_chosen(ending: String)
signal demo_ended  ## the Steam demo stops before Act III (Demo.LAST_ACT)

const ACTS := ["", "Nobody", "The Trail", "No Clean Hands", "The Red Creek Job", "Wanted"]
const ENDINGS := ["", "law", "outlaw", "free", "double_cross"]
const JOB_PAY := 300  ## the railroad's fee for guarding the payroll train
const CUT := 400  ## Crow's men pay this for the schedule
const BROKER_FEE := 40
const CROW_GOLD := 800

## The named cast (GDD §3.2): npc_id -> [name, profile, building ("" = street), local position, idle lines]
const CAST := {
	"marshal_elias_ward": ["Marshal Elias Ward", "police", "Sheriff", Vector3(-1.5, 0.2, 2.2),
		["The county pays for order. I see that it gets some.", "Every poster on that board, I've signed."]],
	"mara_bell": ["Mara Bell", "casino_staff", "Saloon", Vector3(3.5, 0.2, -2.6),
		["I own the saloon, the piano and most of the debts in this town.", "Everybody lies to me eventually. I just wait."]],
	"evelyn_ward": ["Evelyn Ward", "resident", "", Vector3(4.0, 0.1, -41.5),
		["The railroad is the future, and the future runs on time.", "My brother keeps the peace. I pay for it."]],
	"the_broker": ["The Broker", "merchant_shady", "Hotel", Vector3(2.5, 0.2, 1.2),
		["Everything has a price. Information has two.", "I never forget a face. I just sell it."]],
	"jonah_pike": ["Jonah Pike", "resident", "", Vector3(8.5, 0.1, 6.5),
		["Fastest gun on the board, and I don't mean you.", "Dead's easier to carry than alive. Lighter, too."]],
}


func _ready() -> void:
	Bounties.claimed.connect(_on_claimed)


## Partners split: Jonah Pike takes a fifth of every bounty you bring in.
func _on_claimed(b: BountyData, _alive: bool, paid: int) -> void:
	if flag("pike") == 1 and paid > 0:
		var cut := paid / 5
		Economy.spend(cut, "Jonah Pike's share", "story")
		Notify.push(tr("Jonah Pike"), tr("Pike takes his share of %s: $%d.") % [b.target_name, cut], Notify.INFO)
	if act() == 1 and bounties_done() >= 1 and not done("posters"):
		Notify.push(tr("Mara Bell"), tr("Mara Bell at the saloon wants a word."), Notify.INFO)
	_maybe_act3()


func act() -> int:
	return maxi(1, flag("act"))


func act_name(n := -1) -> String:
	return tr(ACTS[act() if n < 0 else n])


func flag(f: String) -> int:
	return Progression.stat("story_" + f)


func set_flag(f: String, v: int) -> void:
	Progression.add_stat("story_" + f, v - flag(f))


func done(beat: String) -> bool:
	return flag("beat_" + beat) > 0


func ending() -> String:
	return ENDINGS[clampi(flag("ending"), 0, ENDINGS.size() - 1)]


func bounties_done() -> int:
	return Bounties.completed.size()


# ------------------------------------------------------------------ beats

## The beat `npc_id` has for you right now, or "".
func beat_for(npc_id: String) -> String:
	var n := bounties_done()
	match npc_id:
		"mara_bell":
			if act() == 1 and n >= 1 and not done("posters"):
				return "posters"
			if act() == 3 and done("ward") and not done("crow_letter"):
				return "crow_letter"
		"the_broker":
			if act() == 2 and not done("ledger"):
				return "ledger"
		"jonah_pike":
			if act() == 2 and n >= 2 and not done("pike"):
				return "pike"
		"marshal_elias_ward":
			if act() == 3 and not done("ward"):
				return "ward"
		"evelyn_ward":
			if act() == 4 and not done("job"):
				return "job"
	return ""


func talk_prompt(npc: Node) -> String:
	var id: String = npc.get("npc_id") if npc.get("npc_id") else ""
	return tr("Talk to %s (!)") % npc.npc_name if beat_for(id) != "" else ""


## E on a named character: plays their beat if one is due. True if it did.
func on_talk(npc: Node) -> bool:
	var id: String = npc.get("npc_id") if npc.get("npc_id") else ""
	var beat := beat_for(id)
	if beat == "":
		return false
	play(beat, npc)
	return true


## Opens the beat's conversation (tests answer with answer()). Once you've
## chosen, the other side answers back (REPLIES).
func play(beat: String, npc: Node = null) -> void:
	var b := _script(beat)
	if npc and npc.has_method("say"):
		npc.say(tr(b.greet), Color(1, 0.9, 0.7), true)
	WorldEvents.ask(tr(b.who), tr(b.text), b.options.map(func(o: String) -> String: return tr(o)), func(i: int) -> void:
		if answer(beat, i):
			_reply.call_deferred(beat, i))


## What they say back to each choice: beat -> per option [who ("" = whoever
## you were talking to), line]. An empty entry: no reply (walking away).
const REPLIES := {
	"posters": [
		["", "Somebody with a printing press and a reason. The Broker at the hotel sells what people would rather keep. Start there - and you didn't hear it from me."],
		["", "Then count it twice, hunter. The day your own face turns up on that board with a crow in the corner, it'll be somebody else's money."],
	],
	"ledger": [
		["", "A pleasure. Read the dates; the dates are the interesting part. And you didn't get it from me - I've a reputation for discretion to keep."],
		["", "All right, all right! Take it. That's a heavy hand for someone who works for the law. People in this town remember a heavy hand."],
		[],
	],
	"pike": [
		["", "Smart. I find 'em, you bring 'em in, the county pays us both. Cross me and I'll find you just as easy."],
		["", "Suit yourself. I was tracking men through these hills before you could sit a horse. See you at the board - I'll be the one getting paid."],
	],
	"ward": [
		["", "Good. Crow's gang holds the canyon and half the posters in this county. Bring me his men. When the time comes, bring me him."],
		["", "My books are the county's business. ...Fine. Ask my sister about the railroad's money. She keeps better accounts than I do."],
		["", "Then I'll pay. For now. Anyone who works for whoever pays had best hope the other side never pays more."],
	],
	"crow_letter": [
		["", "Into the stove it goes. Whoever wrote that knows where you sleep, hunter. Keep your gun close tonight."],
		["", "The canyon. Alone. ...Then go before sundown, and be back before the Marshal notices you're gone."],
		["", "Playing both sides in Red Creek. I've watched folks try it. I've poured most of them their last drink."],
	],
	"job": [
		["", "Then it's settled. Friday's train, the bend past the canyon. The railroad pays on delivery - don't be late."],
		["A rider in a black duster", "Crow says thank you. Friday, at the bend. Be somewhere else when it happens."],
		["", "Friday, then. My brother trusts you. I'd hate to find out he was wrong."],
	],
}


## The reply to `choice` at `beat`: [who, line], or [] for none.
func reply_for(beat: String, choice: int) -> Array:
	var r: Array = REPLIES.get(beat, [])
	return r[choice] if choice >= 0 and choice < r.size() else []


func _reply(beat: String, choice: int) -> void:
	var r := reply_for(beat, choice)
	if r.is_empty():
		return
	var who: String = r[0] if r[0] != "" else _script(beat).who
	WorldEvents.ask(tr(who), tr(r[1]), [tr("Ride on")], func(_i: int) -> void: pass)


func _script(beat: String) -> Dictionary:
	match beat:
		"posters":
			return {"who": "Mara Bell", "greet": "A word, hunter.", "options": ["Who'd do that?", "Money's money. Not my business."],
				"text": "That poster you cashed - look at the corner. A little crow, stamped in red. Half the board has it. Somebody pays the printer to decide who's wanted in Red Creek."}
		"ledger":
			return {"who": "The Broker", "greet": "Ah. The new gun.", "options": ["Pay $%d" % BROKER_FEE, "Lean on him", "Walk away"],
				"text": "You've been asking about crows. I have a page from a ledger nobody is supposed to keep. Forty dollars, and you can read it."}
		"pike":
			return {"who": "Jonah Pike", "greet": "So you're the one.", "options": ["Partners, then. Split it.", "Stay out of my way, Pike."],
				"text": "Two hunters, one territory, and the posters are drying up. Ride with me: I find 'em, you bring 'em in, we split. Or don't - and see who gets there first."}
		"ward":
			return {"who": "Marshal Elias Ward", "greet": "Close the door.", "options": ["I'm with you, Marshal.", "Show me your books first.", "I work for whoever pays."],
				"text": "I know what the Broker's selling. Railroad money keeps this office's lamps lit - that's no crime. Silas Crow is. His gang owns the canyon. Help me end him and you'll wear a star."
					+ ("

(On his hand: a silver ring, a crow pressed into it. Caleb Shaw wasn't lying.)" if flag("clue_ring") == 1 else "")}
		"crow_letter":
			return {"who": "Mara Bell", "greet": "A rider left something for you.", "options": ["Burn it.", "Ride out and hear Crow out.", "Keep it. Play both sides."],
				"text": "No name on it. Just a crow feather and this: \"Ward signs the posters, his sister's railroad pays for them, and I'm the bogeyman that keeps them both in business. Hear me out - or bring Ward's rope. Your call.\""}
		"job":
			var opts := ["Guard the train ($%d)" % JOB_PAY, "Sell Crow the schedule ($%d cut)" % CUT, "Guard it - and sell the schedule too"]
			return {"who": "Evelyn Ward", "greet": "You're the one my brother trusts.", "options": opts,
				"text": "Friday's train carries the county payroll, and Crow knows it. Keep it on the rails and the railroad pays $%d. Fail, and Red Creek belongs to whoever has the gold." % JOB_PAY}
	return {"who": "", "greet": "", "options": ["..."], "text": ""}


## Resolves a beat choice. Returns false if the choice didn't take (can't pay...).
func answer(beat: String, choice: int) -> bool:
	if choice < 0 or done(beat):
		return false
	match beat:
		"posters":
			set_flag("clue_posters", 1)
			_note(tr("Someone is stamping crows on the wanted posters. Mara says: ask the Broker at the hotel."))
			_finish(beat)
			_advance(2)
		"ledger":
			if choice == 2:
				return false  # walked away: he'll still be there
			if choice == 0 and not Economy.can_afford(BROKER_FEE):
				Notify.push(tr("The Broker"), tr("\"Come back with forty dollars.\""), Notify.BAD)
				return false
			if choice == 0:
				Economy.spend(BROKER_FEE, "The Broker's ledger", "story")
			else:
				Bounties.honor -= 1
				Factions.change(Factions.OUTLAWS, 1)
			set_flag("ledger", 1)
			_note(tr("The ledger: every month the railroad - Evelyn Ward's railroad - pays the Marshal's office. A bonus for every poster with a crow on it."))
			_finish(beat)
			_maybe_act3()
		"pike":
			set_flag("pike", 1 if choice == 0 else 2)  # 1 partner, 2 rival
			_note(tr("Jonah Pike rides with you now: he finds them, you split the pay.") if choice == 0 else tr("Jonah Pike is your rival now. Watch your back."))
			_finish(beat)
			_maybe_act3()
		"ward":
			set_flag("ward", choice + 1)  # 1 loyal, 2 suspicious, 3 mercenary
			Factions.change(Factions.LAW, 2 if choice == 0 else 0)
			_note(tr("Marshal Ward wants Silas Crow's gang ended. He says the railroad money is no crime."))
			_finish(beat)
		"crow_letter":
			set_flag("side", choice + 1)  # 1 law, 2 outlaw, 3 both
			match choice:
				0:
					Factions.change(Factions.LAW, 2)
				1:
					Factions.change(Factions.OUTLAWS, 3)
				2:
					Factions.change(Factions.LAW, 1)
					Factions.change(Factions.OUTLAWS, 1)
			_note([tr("You burned Crow's letter. You're the Marshal's gun."), tr("You rode to the canyon. Crow told his side - and some of it was true."),
				tr("You kept the letter and your mouth shut. Both sides think you're theirs.")][choice])
			_finish(beat)
			_advance(4)
		"job":
			set_flag("job", choice + 1)  # 1 guard, 2 tip off, 3 both
			match choice:
				0:
					Economy.earn(JOB_PAY, "The railroad's fee", "story")
					Factions.change(Factions.RAILROAD, 4)
					Factions.change(Factions.LAW, 2)
					_note(tr("You rode shotgun on the payroll train. Crow's men hit it at the bend and found you waiting."))
				1:
					Economy.earn(CUT, "Crow's cut", "story")
					Factions.change(Factions.OUTLAWS, 4)
					Factions.change(Factions.RAILROAD, -4)
					Factions.change(Factions.LAW, -3)
					Bounties.honor -= 2
					_note(tr("The payroll train was hit at the bend. Nobody knows who sold the schedule. Nobody but Crow."))
				2:
					Economy.earn(JOB_PAY + CUT / 2, "Paid by both sides", "story")
					Factions.change(Factions.RAILROAD, 1)
					Factions.change(Factions.OUTLAWS, 1)
					_note(tr("You guarded the train AND sold the schedule. Both sides paid. Both sides are starting to wonder."))
			_finish(beat)
			_advance(5)
			Notify.push(tr("Silas Crow is wanted"), tr("A new poster is up: Silas Crow, $1,500. Whatever you did, it ends with him."), Notify.GOLD)
	return true


## Act II needs the ledger and a rival's offer behind you (or plenty of posters).
func _maybe_act3() -> void:
	if act() == 2 and done("ledger") and (done("pike") or bounties_done() >= 4):
		_advance(3)


func _finish(beat: String) -> void:
	set_flag("beat_" + beat, 1)
	beat_done.emit(beat)


func _advance(to: int) -> void:
	if act() >= to:
		return
	if Demo.on() and to > Demo.LAST_ACT:
		_demo_end()
		return
	set_flag("act", to)
	Notify.push(tr("ACT %s - %s") % [["", "I", "II", "III", "IV", "V"][to], act_name(to)], _act_hint(to), Notify.GOLD)
	act_changed.emit(to)


func _act_hint(to: int) -> String:
	match to:
		2:
			return tr("The Broker at the hotel sells what folk don't want sold.")
		3:
			return tr("Marshal Ward wants to see you at the sheriff's office.")
		4:
			return tr("Evelyn Ward is waiting at the station.")
		5:
			return tr("Silas Crow's poster is on the board.")
	return ""


## The demo's last page: Act II is done, the rest waits in the full game.
func _demo_end() -> void:
	if flag("demo_end") > 0:
		return
	set_flag("demo_end", 1)
	Notify.push(tr("TO BE CONTINUED"), tr("Marshal Ward, the Red Creek Job and Silas Crow are waiting in the full game."), Notify.GOLD)
	demo_ended.emit()
	if get_tree().root.has_node("Main"):  # not in bare tests
		get_tree().root.add_child(DemoEndCard.new())


## What to do next, for the journal.
func objective() -> String:
	if flag("demo_end") > 0:
		return tr("That's the end of the demo - thanks for riding with us. Red Creek is still yours to roam.")
	if ending() != "":
		return tr("It's over. %s") % tr(Factions.ENDINGS[ending()][0])
	match act():
		1:
			return tr("Bring in a bounty. Mara Bell at the saloon will want a word.") if bounties_done() < 1 or not done("posters") else ""
		2:
			if not done("ledger"):
				return tr("Find the Broker at the hotel. He sells what folk don't want sold.")
			return tr("Bring in another bounty - Jonah Pike has been watching you.") if bounties_done() < 2 else tr("Jonah Pike is waiting on Main Street, by the bounty office.")
		3:
			return tr("Marshal Ward wants to see you at the sheriff's office.") if not done("ward") else tr("Mara Bell has something for you at the saloon.")
		4:
			return tr("Evelyn Ward is waiting at the station.")
		5:
			return tr("Take Silas Crow's poster. Blackstone Canyon. Decide what he's worth.")
	return ""


## The story so far, this session (newest last).
var story_log: PackedStringArray = []


func _note(text: String) -> void:
	story_log.append(text)
	Notify.push(tr("Story"), text, Notify.INFO)


# ------------------------------------------------------------------ the finale

## Silas Crow has surrendered: the last choice of the story.
func crow_choice() -> void:
	var opts := [tr("Bring him in to Ward"), tr("Ride with Crow"), tr("Let him go. Not our fight."), tr("Take Crow's gold, leave Ward empty-handed")]
	WorldEvents.ask(tr("Silas Crow"), tr("\"So. The Marshal's dog, or a free man? There's a strongbox in this canyon nobody's counted. Choose.\""), opts, final_choice)


## 0 LAW (hogtie, claim as usual), 1 OUTLAW, 2 FREE AGENTS, 3 DOUBLE-CROSS.
func final_choice(choice: int) -> void:
	var b := Bounties.active
	if b == null or b.id != "silas_crow" or choice < 0:
		return
	set_flag("ending", choice + 1)
	match choice:
		0:
			Bounties.hogtie()
		1:
			Factions.change(Factions.OUTLAWS, 6)
			Factions.change(Factions.LAW, -6)
			Bounties.release_target("joined", tr("Crow grins and hands you a gang of your own."))
		2:
			Bounties.honor += 1
			Bounties.release_target("let_go", tr("Crow tips his hat and rides into the canyon. Ward will never forgive it. The Territory might."))
		3:
			Economy.earn(CROW_GOLD, "Crow's strongbox", "story")
			Bounties.honor -= 3
			Factions.change(Factions.LAW, -5)
			Factions.change(Factions.OUTLAWS, -5)
			Factions.change(Factions.RAILROAD, -5)
			Bounties.release_target("double_crossed", tr("You take the gold, leave Crow tied for the buzzards and Ward with nothing to show the county."))
	ending_chosen.emit(ending())
	var e: Array = Factions.ENDINGS[Factions.ending()]
	Notify.push(tr(e[0]), tr(e[1]), Notify.GOLD)


func reset() -> void:
	for k in Progression.stats.keys():
		if String(k).begins_with("story_"):
			Progression.stats.erase(k)
	story_log.clear()
