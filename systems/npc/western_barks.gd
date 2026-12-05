class_name WesternBarks
extends RefCounted
## Red Creek's chatter. The NPC profiles in data/npcs were written for the old
## island (Dutch, tropical); Red Creek uses the same AI and routines but gives
## every archetype frontier lines and names. Palm Bay keeps the originals.

const LINES := {
	"police": {
		"names": ["Deputy Cole", "Deputy Hart"],
		"talk": ["Keep it civil on Main Street.", "The county pays for live ones. Remember that.", "Seen any strangers ride through? Tell the sheriff."],
		"greet": ["Afternoon.", "Mind yourself, stranger.", "*tips hat*"],
		"idle": ["*polishes badge*", "*watches the street*"],
		"scared": ["Get behind something!"],
		"help": ["Deputy coming!", "Hold on, I'm coming!"],
		"angry": ["Hands where I can see 'em!", "You're under arrest!"],
		"weapon": ["Holster that iron, friend.", "Last warning - put it away."],
		"calm": ["That'll do.", "Move along now."],
	},
	"criminal": {
		"names": ["Dirty Dan", "Snake-Eye Jim", "One-Ear Wade"],
		"talk": ["What're you lookin' at?", "This here's my corner. You pay to stand on it.", "Ain't no law past the creek."],
		"greet": ["Nice boots. Shame if they walked off.", "Wrong side of town, stranger.", "Whaddya want?"],
		"idle": ["*spits*", "*spins a revolver*"],
		"scared": ["I ain't goin' back to the territorial prison!"],
		"help": ["Boys! Trouble!"],
		"angry": ["You picked the wrong town!", "Draw, then!", "Now you done it."],
		"weapon": ["You wanna dance, bounty man?"],
		"calm": ["Figured as much.", "Next time you pay the toll."],
	},
	"resident": {
		"names": ["Martha", "Jeb", "Clara", "Amos", "Hettie", "Wyatt"],
		"talk": ["Water's low again. Creek's near dry.", "My cousin works the rails. Says the bosses don't care who gets hurt.", "Used to be a quiet town."],
		"greet": ["Howdy.", "Mornin'.", "Hot one today."],
		"idle": ["*hums*", "Where'd I leave that bucket..."],
		"scared": ["Lord have mercy!", "Don't shoot! I got young'uns!", "HELP!"],
		"help": ["Sheriff! Somebody's gone loco!", "Get the sheriff!"],
		"angry": ["Hey!"],
		"weapon": ["Easy with that thing.", "Put that away, mister."],
		"calm": [],
	},
	"tourist": {
		"names": ["Mr. Pemberton", "Mrs. Ashby", "Professor Lund"],
		"talk": ["I came west for my lungs. The dust is not helping.", "Is it true they hang horse thieves here? How dreadfully quaint.", "I'm writing a dime novel. Do you shoot people often?"],
		"greet": ["Good day, sir!", "Oh! A real frontiersman!", "Splendid hat."],
		"idle": ["*sketches the saloon*", "*fans themselves*"],
		"scared": ["This was NOT in the pamphlet!", "I want a ticket back East!"],
		"help": ["Constable! Constable!"],
		"angry": ["I shall write to the newspaper!"],
		"weapon": ["Is that loaded? Goodness."],
		"calm": [],
	},
	"merchant_friendly": {
		"names": ["Abe"],
		"talk": ["Flour, beans, coffee, lamp oil. What'll it be?", "Fool's gold sells better than the real thing. A thief can't leave a sack of it lie: set it down where he'll see it and wait."],
		"greet": ["Come on in, friend!", "Fresh coffee came in on the train."],
		"idle": ["*stacks tins*"],
		"scared": ["Not the shelves!"],
		"help": ["Sheriff!"],
		"angry": ["Now see here!"],
		"weapon": ["No guns in the store, please."],
		"calm": [],
	},
	"merchant_grumpy": {
		"names": ["Gus"],
		"talk": ["Buy or move along.", "No credit. Not for you. Specially not for you.", "Thirty years fixin' guns. Thirty years of regret.", "Poster says alive? Ax handle. Lays a man out cold and the undertaker don't get a cut."],
		"greet": ["What.", "Don't touch what you ain't buyin'.", "Hmph."],
		"idle": ["*oils a rifle*", "Greenhorns..."],
		"scared": ["MY SHOP!"],
		"help": ["Sheriff! Some fool's waving a gun in here!"],
		"angry": ["Get out!"],
		"weapon": ["Point that elsewhere or I'll charge you for the hole."],
		"calm": [],
	},
	"merchant_shady": {
		"names": ["The Mole"],
		"talk": ["Psst."],
		"greet": ["Psst. You. Yeah, you.", "I don't sell nothin'. What d'you want to buy?"],
		"idle": ["*glances around*"],
		"scared": ["I was never here."],
		"help": [],
		"angry": ["Wrong man, friend."],
		"weapon": ["Nice piece. Where'd you... never mind."],
		"calm": ["Amateurs."],
	},
	"casino_staff": {
		"names": ["Clint", "Dolores", "Kitty"],
		"talk": ["Place your bets."],
		"greet": ["Welcome to the Red Creek saloon.", "Luck be with you. You'll need it."],
		"idle": ["*shuffles cards*"],
		"scared": ["The house... loses?!", "Not near the chips!"],
		"help": ["Sheriff!"],
		"angry": ["Hey!"],
		"weapon": ["Guns stay holstered at the tables, mister."],
		"calm": [],
	},
}

static var _cache := {}


## A copy of data/npcs/<kind>.tres with Red Creek's lines. Unknown kinds fall
## back to the original profile.
static func profile(kind: String) -> NpcProfile:
	if _cache.has(kind):
		return _cache[kind]
	var base: NpcProfile = load("res://data/npcs/%s.tres" % kind)
	if not LINES.has(kind):
		return base
	var p: NpcProfile = base.duplicate()
	p.set_meta("kind", kind)  # co-op sends this so a client can build the same NPC
	var d: Dictionary = LINES[kind]
	p.names = _tr(d.names)
	p.lines_talk = _tr(d.talk)
	p.lines_greet = _tr(d.greet)
	p.lines_idle = _tr(d.idle)
	p.lines_scared = _tr(d.scared)
	p.lines_help = _tr(d.help)
	p.lines_angry = _tr(d.angry)
	p.lines_weapon = _tr(d.weapon)
	p.lines_calm = _tr(d.calm)
	_cache[kind] = p
	return p


static func _tr(lines: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for l in lines:
		out.append(TranslationServer.translate(l))
	return out
