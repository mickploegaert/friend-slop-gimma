class_name Factions
extends RefCounted
## Who in the Territory thinks what of you (GDD: factions and endings).
## Standing lives in Progression stats, so it is saved with the game:
##   law       the sheriff and the county: up for outlaws brought in alive
##   outlaws   the gangs: up when you kill instead of capture, or bring dead
##   railroad  the Union line: up for stopping train robberies
## ending() is the GDD's four endings: the one Story's last choice picked, or
## (if Silas Crow died before anyone could choose) the one your record earned.

const LAW := "faction_law"
const OUTLAWS := "faction_outlaws"
const RAILROAD := "faction_railroad"

const ENDINGS := {
	"law": ["LAW - Marshal of Red Creek", "The county pins a star on you. Red Creek gets courts, a bank inspector and paved boardwalks - and you become part of the order you were hired to protect."],
	"outlaw": ["OUTLAW - Kings of the Badlands", "The gangs stop running from you and start working for you. Red Creek locks its doors when your horses come into view. You are the new power on the frontier."],
	"free": ["FREE AGENTS - Legends of the Territory", "You played the Marshal, the railroad and Crow against each other until the whole game broke open. Then you rode off, owing nobody. They still tell stories."],
	"double_cross": ["DOUBLE-CROSS - The Ones Who Took It All", "You betrayed the people who paid you and kept the gold. Rich, hunted, and never again trusted by law or outlaw."],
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
	var chosen: String = Story.ending()
	if chosen != "":
		return chosen
	if Bounties.honor < 0 or standing(OUTLAWS) > standing(LAW):
		return "outlaw"
	if Story.flag("side") == 3 or Story.flag("job") == 3:
		return "free"
	return "law"
