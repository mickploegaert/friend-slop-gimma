class_name TownTalk
extends RefCounted
## What Red Creek has to say to you right now (GDD §3 "story via gameplay, NPCs
## and short dialogues"; §17 story system "dialogues, choices, triggers").
## Press E on someone in town and, before their own couple of lines, they talk
## about where the story stands (the act), what you chose (Pike, Ward, Crow's
## letter, the train job), who you've become (your fame, hero or outlaw) and
## the poster you're riding after (its temper and this hunt's modifier).
## NpcVoice.dialogue_line() asks lines_for(npc); Palm Bay folk get nothing here.

## The story's people and the townsfolk, act by act (Story.act(): 1..5).
const BY_ACT := {
	"marshal_elias_ward": {
		1: ["Small fish first. A man learns the river before he hunts the pike.", "Keep the ones you bring in breathing. Dead men don't testify."],
		2: ["You've been asking questions at the hotel. Questions cost more than bullets around here.", "The board's getting heavier. Somebody's busy out there."],
		3: ["Crow's gang owns the canyon. I want it back.", "Folk say I'm in the railroad's pocket. Folk say a lot of things."],
		4: ["Friday's train carries more than mail. I'd like it to arrive.", "If you've a side, hunter, now's the week to show it."],
		5: ["Whatever you did, the whole territory heard it.", "There's a poster on that board I didn't sign. Your face is on it."],
	},
	"mara_bell": {
		1: ["New faces drink slow. They're still counting their money.", "Cash a poster, then come see me. I hear things."],
		2: ["A man in my back room said 'the Broker' and then said nothing at all.", "The railroad clerk drinks on Thursdays. He talks on Fridays."],
		3: ["Ward and Crow both swear they're the honest one. In my experience that's two liars.", "Choose who you believe carefully. I'm still paying for my last choice."],
		4: ["Every gun in the territory is in my saloon this week, and none of them are drinking.", "When the train job happens, I'd rather you weren't standing next to my windows."],
		5: ["You're bad for business, hunter. Also the best thing that's happened to it.", "Half my customers want to buy you a drink. The other half want you dead."],
	},
	"evelyn_ward": {
		1: ["The rails reached Red Creek last spring. The rest of the world follows them.", "Mind the platform edge. The 4:15 doesn't wait."],
		2: ["My accounts are in perfect order. Whoever told you otherwise is mistaken.", "The railroad funds the Marshal's office. Order is an investment."],
		3: ["My brother keeps the peace. I simply pay for it.", "Silas Crow robbed three of my trains. I'd like a fourth to arrive."],
		4: ["Friday. The payroll car. I've told no one but you and the engineer.", "I've doubled the guard on Friday's train. Someone's been talking."],
		5: ["The board says you're wanted. The railroad never forgets a debt, or a favour.", "Whatever happened on Friday, the timetable still runs."],
	},
	"the_broker": {
		1: ["A new gun in town. Everyone's price is low at first.", "I sell names. Sometimes yours."],
		2: ["You want the page from the ledger. Everyone does, eventually.", "Crows on posters. Funny bird to choose."],
		3: ["Ward or Crow? I sell to both. That's how I know they both lie.", "Information is a gun that never runs out of bullets."],
		4: ["A schedule for Friday's train would be worth a great deal to the right man.", "This week I'm the most popular man in Red Creek. Next week I'll be somewhere else."],
		5: ["Your name's worth more now than any poster on that board.", "Someone paid me for where you sleep. I said I'd think about it."],
	},
	"jonah_pike": {
		1: ["Small posters, small pay. Don't get used to it.", "First rule of the job: they always say they didn't do it."],
		2: ["Every man you bring in knows the next one. Funny, that.", "Posters are thinning out. Somebody's picking 'em."],
		3: ["Ward's paying double for Crow's boys. Should tell you something.", "I don't care who's right. I care who pays."],
		4: ["Big job coming. Every hunter in the territory can smell it.", "If that train goes, so does half the money in Red Creek."],
		5: ["Never thought I'd see your face on a poster. Looks good. Worth a lot.", "Don't worry. I'd bring you in alive. Probably."],
	},
	"sheriff_hollis": {
		1: ["Cash a poster, then come back for another. That's the whole job.", "The cell's empty. I'd like it full."],
		2: ["Marshal's busy. Railroad business, he says.", "Posters with crows on 'em pay a little extra. Don't ask me why."],
		3: ["Crow's men have been seen in the canyon. More every week.", "Choose your friends careful this month."],
		4: ["Every deputy I've got is on the platform come Friday.", "Train job or no train job, the posters still pay."],
		5: ["I'm not saying you're wanted. I'm saying the board's got a new face.", "Whatever you are now, keep it off Main Street."],
	},
	"deputy_ruth": {
		1: ["First week? Keep your head down and your hat on.", "Drunks I can handle. Hunters who shoot lamps, less so."],
		2: ["A captured man said 'Broker' in his sleep. Then he hanged himself. Or someone helped.", "The Marshal reads every poster twice before he signs it now."],
		3: ["Ward wants Crow. Crow wants Ward. I want a quiet night.", "There's a crow painted on the back of the jail. Wasn't there yesterday."],
		4: ["We're short of hands for Friday. The pay's bad and the odds are worse.", "If you hear the word 'payroll' in the saloon, tell me who said it."],
		5: ["I've got orders about you. I haven't read them yet.", "You picked a side. Now everyone knows which."],
	},
	"miss_kitty": {
		1: ["Welcome to Red Creek. The whiskey's honest, the dice aren't.", "First drink's on the house if you're buying the second."],
		2: ["Strangers in the back room every night this week. Big tippers. Bad tempers.", "The railroad clerk tips in silver. Railroad clerks shouldn't have silver."],
		3: ["Crow's men drink here too. Different nights from Ward's men, mostly.", "If the lamps start flying, hit the floor and keep your money in your boot."],
		4: ["Every table's talking about Friday. Nobody's betting on it, though.", "Mara's moved the good bottles to the cellar. That's never a good sign."],
		5: ["Folk come in just to see if you're drinking here.", "I've had three offers for your table this week."],
	},
	"doc_whitlow": {
		1: ["Patch you up for nothing the first time. Second time costs.", "Most hunters I see are lying down."],
		2: ["Dug a bullet out of a man last night. Railroad issue. Funny thing to find in an outlaw.", "The bigger the poster, the more I earn. I'm not complaining."],
		3: ["Two of Crow's boys and one of Ward's deputies in my chair this week. Same kind of wound.", "Whoever wins this, I get paid."],
		4: ["I've laid in extra bandages for Friday. Call it a hunch.", "If the train job goes wrong, I'll be the busiest man in the territory."],
		5: ["You'll want a doctor who doesn't ask questions. Lucky for you, I've stopped asking.", "Whatever you did, you're still bleeding the same as everyone."],
	},
	"old_pete": {
		1: ["In my day you shot a man fair, in the street, at noon.", "Seen a lot of hunters come through. Most of 'em leave in a box."],
		2: ["Saw a man in a fine coat paying the printer. Late at night. Crow pin on his collar.", "Them railroad men are buying up the claims round the mine."],
		3: ["Crow used to drink here, you know. Before. Polite fella. Paid his tab.", "Ward and Crow rode together once. Nobody remembers that but me."],
		4: ["Train's carrying gold Friday. Everyone knows. That's the trouble.", "Last time a payroll came through, half the town got rich and the other half got buried."],
		5: ["Never thought I'd see a hunter on the wrong side of the board.", "They'll be telling stories about you when I'm gone. Some of 'em true."],
	},
	"stable_boy_eli": {
		1: ["Treat your horse right and she'll outrun any bullet.", "Whistle and she'll come. Mostly."],
		2: ["Railroad men bought six horses yesterday. Paid double. Didn't haggle.", "Somebody's been riding hard to the canyon at night. Their horses come back lathered."],
		3: ["Crow's men buy feed here too. Pay in gold dust.", "If you're heading for the canyon, take the bay. She don't spook."],
		4: ["Every horse in town's been hired for Friday. I don't know who for.", "If the train job goes bad, everybody'll need a fast horse. I'm raising prices."],
		5: ["Your horse is the famousest horse in the territory now.", "Folk keep asking which stall's yours. I tell 'em nothing."],
	},
	"wilma": {
		1: ["Breakfast's at six. Gunfights are at noon, apparently.", "The fine gentleman upstairs pays for a month at a time. In cash."],
		2: ["The Broker had visitors all night. I don't ask. I change the sheets.", "Railroad men book the good rooms and never sleep in them."],
		3: ["A man with a crow pin left without paying. The Marshal didn't seem to mind.", "Choose a side, honey, and pay in advance."],
		4: ["Every room's booked for Friday. Not one of them by a tourist.", "If there's shooting, the back stairs go to the stable."],
		5: ["Folk are asking which room is yours. I've started charging them to look.", "You can stay. But you're paying double, for the windows."],
	},
	"mabel": {
		1: ["Is it always this dusty? Mother said the West was romantic.", "I came to see a real gunfight. Not too close, mind."],
		3: ["Cyrus says the canyon is full of outlaws. I want to see one. From the train."],
		5: ["You're the one from the stories! Cyrus, the one from the stories!"],
	},
	"cyrus": {
		1: ["Bought a genuine outlaw's hat. Two dollars. Bargain.", "Mabel wants to see a duel. I want to see the train home."],
		4: ["We were going to take Friday's train. Mabel's decided we're staying for the excitement."],
		5: ["Could you sign this? It's for Mabel. Well. For me."],
	},
}

## Lines that answer what you chose: [flag, value, line].
const BY_FLAG := {
	"jonah_pike": [["pike", 1, "Partner. I'll find 'em, you bring 'em. Don't forget my half."],
		["pike", 2, "Still breathing? Shame. I'll beat you to the next one."]],
	"marshal_elias_ward": [["ward", 1, "You're a good hand. The star would suit you."],
		["ward", 2, "Still want to see my books? Keep waiting."],
		["ward", 3, "You work for whoever pays. Remember who pays most."]],
	"mara_bell": [["side", 1, "You burned Crow's letter. Brave or foolish - I haven't decided."],
		["side", 2, "Crow says you came to hear him out. Careful who sees you ride east."],
		["side", 3, "Both sides of the table. I admire that. I also count my silver when you leave."]],
	"evelyn_ward": [["job", 1, "The payroll car is yours to guard. Don't make me regret it."],
		["job", 3, "My clerk says you asked about Friday's schedule. Twice."]],
	"the_broker": [["ledger", 1, "You've read the page. Now you're in the ledger too."]],
	"old_pete": [["clue_ring", 1, "That Shaw boy you let go? Swore on his mother he was framed. I believed him."]],
}

## What a townsperson says about you: by fame tier (Fame.tier()).
const FAME := {
	0: ["New in town? Mind the board - some of those posters bite back."],
	1: ["You're the one bringing 'em in. Folk are starting to notice."],
	2: ["Heard you're quick. Quicker than Slim, they say."],
	4: ["Is it true? The one from the dime novels? Sign my hat!"],
}
const HERO := "Red Creek owes you, friend. Your money's no good at half the bars in town."
const OUTLAW := "I ain't looking for trouble, mister. Take what you want."

## Gossip about the poster you're after (the townsfolk, not the story's people).
const GOSSIPS := ["sheriff_hollis", "deputy_ruth", "miss_kitty", "doc_whitlow", "old_pete", "stable_boy_eli", "wilma"]
const BY_TEMPER := {
	"scared": "%s? Jumpy sort. Spook that one and they'll run till the horse drops.",
	"smart": "%s is clever. Sit on your hands and the trail goes cold by sundown.",
	"aggressive": "%s won't run. Expect to get called out, sure as sunrise.",
	"steady": "%s? Hard case. Doesn't spook and doesn't hurry.",
}
const BY_MODIFIER := {
	"wounded": "They say %s took a bullet last week. That slows anybody down.",
	"hired_guns": "Two drifters left the saloon with %s's money. Hired guns, I'd wager.",
	"skittish": "%s never sleeps in the same place twice. Don't dawdle.",
	"armed": "%s bought every cartridge Gus had. Don't stand still out there.",
}


## The lines `npc` has for you right now, most pressing first (may be empty).
static func lines_for(npc: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if not NpcModel.western or npc == null:
		return out
	var id: String = str(npc.get("npc_id")) if npc.get("npc_id") != null else ""
	var b: BountyData = Bounties.active
	if b and id in GOSSIPS and Bounties.status == "hunting":
		if Bounties.modifier != "" and BY_MODIFIER.has(Bounties.modifier):
			out.append(_tr(BY_MODIFIER[Bounties.modifier]) % b.target_name)
		if b.bribe > 0:
			out.append(_tr("%s has money and isn't shy with it. Don't be surprised by an offer.") % b.target_name)
		elif BY_TEMPER.has(b.temper):
			out.append(_tr(BY_TEMPER[b.temper]) % b.target_name)
	for f: Array in BY_FLAG.get(id, []):
		if Story.flag(f[0]) == f[1]:
			out.append(_tr(f[2]))
	var acts: Dictionary = BY_ACT.get(id, {})
	for line: String in acts.get(Story.act(), []):
		out.append(_tr(line))
	if id != "" and not Story.CAST.has(id):  # the story's people don't fuss about your fame
		var t := Fame.tier()
		if t == Fame.NOTORIOUS:
			out.append(_tr(HERO) if Fame.hero() else _tr(OUTLAW))
		elif FAME.has(t):
			out.append(_tr(FAME[t][0]))
	return out


static func _tr(s: String) -> String:
	return TranslationServer.translate(s)
