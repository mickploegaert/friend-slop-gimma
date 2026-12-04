class_name Factions
extends RefCounted
## Who in the Territory thinks what of you (GDD: factions and endings).
## Standing lives in Progression stats, so it is saved with the game:
##   law       the sheriff and the county: up for outlaws brought in alive
##   outlaws   the gangs: up when you kill instead of capture, or bring dead
##   railroad  the Union line: up for stopping train robberies
## ending() picks one of the three endings from honour and standing.

const LAW := "faction_law"
const OUTLAWS := "faction_outlaws"
const RAILROAD := "faction_railroad"

const ENDINGS := {
	"marshal": ["Marshal of Red Creek", "The county pins a marshal's star on you. Red Creek sleeps easy, and every outlaw in the Territory knows your name."],
	"baron": ["The Railroad's Gun", "The Union line pays better than any county. You ride the rails as their private law - rich, feared and never quite free."],
	"badlands": ["King of the Badlands", "The gangs stop running from you and start working for you. Red Creek locks its doors when your horse comes into view."],
}


static func standing(faction: String) -> int:
	return Progression.stat(faction)


static func change(faction: String, amount: int) -> void:
	Progression.add_stat(faction, amount)


## Called by Bounties.claim and the train robbery.
static func on_bounty(alive: bool) -> void:
	change(LAW, 3 if alive else 1)
	if not alive:
		change(OUTLAWS, 2)


static func on_robbery_stopped() -> void:
	change(RAILROAD, 4)
	change(LAW, 1)


## The ending your choices lead to.
static func ending() -> String:
	if Bounties.honor < 0 or standing(OUTLAWS) > standing(LAW):
		return "badlands"
	if standing(RAILROAD) > standing(LAW):
		return "baron"
	return "marshal"
