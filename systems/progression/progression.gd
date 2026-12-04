extends Node
## Progression autoload: career level, reputation, contacts, milestones and
## unlocks. Levels only go up and need ALL of: net worth (cash + businesses),
## reputation, missions done, businesses owned and milestones reached.
## Other systems ask `meets(requirements)` before offering something.

signal level_changed(level: int, title: String)
signal reputation_changed(reputation: int, delta: int)
signal contact_added(id: String)
signal milestone_reached(id: String, title: String)
signal changed

const LEVELS := [
	{"title": "Nobody", "net_worth": 0, "reputation": 0, "missions": 0, "businesses": 0, "milestones": 0,
		"perk": "Nobody knows you. Perfect for a fresh start."},
	{"title": "Hustler", "net_worth": 1500, "reputation": 15, "missions": 2, "businesses": 0, "milestones": 1,
		"perk": "People call you for odd jobs. The beach bar and the smuggling route open up."},
	{"title": "Established", "net_worth": 8000, "reputation": 40, "missions": 5, "businesses": 1, "milestones": 3,
		"perk": "Your name opens doors: the souvenir shop and bigger jobs."},
	{"title": "Big Player", "net_worth": 40000, "reputation": 80, "missions": 9, "businesses": 3, "milestones": 5,
		"perk": "The casino wants a piece of you. You want a piece of the casino."},
	{"title": "Island Legend", "net_worth": 200000, "reputation": 150, "missions": 14, "businesses": 5, "milestones": 8,
		"perk": "They build a statue of you. Out of coconuts."},
]
const CONTACTS := {
	"tito": "Tito — bartender at Tiki Loco",
	"ramon": "Don Ramón — grumpy shopkeeper",
	"el_topo": "El Topo — 'trader'",
	"esteban": "Esteban — crooked croupier",
	"pepe": "Profeta Pepe — sees things",
	"lupe": "Señora Lupe — knows everyone",
	"ruiz": "Agente Ruiz — police",
}
const MILESTONES := [
	{"id": "first_k", "title": "First $1,000 earned", "stat": "earned_total", "target": 1000},
	{"id": "ten_k", "title": "$10,000 earned", "stat": "earned_total", "target": 10000},
	{"id": "hundred_k", "title": "$100,000 earned", "stat": "earned_total", "target": 100000},
	{"id": "first_business", "title": "Your own business", "stat": "businesses_bought", "target": 1},
	{"id": "tycoon", "title": "Five businesses", "stat": "businesses_bought", "target": 5},
	{"id": "upgrader", "title": "Three upgrades", "stat": "upgrades", "target": 3},
	{"id": "errand", "title": "5 missions completed", "stat": "missions_done", "target": 5},
	{"id": "fixer", "title": "15 missions completed", "stat": "missions_done", "target": 15},
	{"id": "networker", "title": "4 contacts", "stat": "contacts", "target": 4},
	{"id": "gambler", "title": "Won 10 times at the tables", "stat": "casino_wins", "target": 10},
	{"id": "smuggler", "title": "3 illegal jobs", "stat": "illegal_jobs", "target": 3},
	{"id": "eventful", "title": "5 events handled", "stat": "events_done", "target": 5},
]
const MIN_REPUTATION := -50

var level := 0
var reputation := 0
var contacts := {}  # id -> true
var stats := {}  # name -> int
var milestones := {}  # id -> true
var unlocks := {}  # id -> true


func _ready() -> void:
	Economy.transaction_recorded.connect(_on_transaction)
	NpcDirector.npc_knocked_out.connect(_on_knockout)


func title(l := -1) -> String:
	return LEVELS[level if l < 0 else l].title


func stat(key: String) -> int:
	return stats.get(key, 0)


func add_stat(key: String, amount := 1) -> void:
	stats[key] = stat(key) + amount
	_check()


func add_reputation(amount: int, reason := "") -> void:
	if amount == 0:
		return
	var before := reputation
	reputation = maxi(MIN_REPUTATION, reputation + amount)
	reputation_changed.emit(reputation, reputation - before)
	if reason != "":
		Notify.push(tr("Reputation %+d") % (reputation - before), tr(reason), Notify.GOOD if amount > 0 else Notify.BAD)
	_check()


func add_contact(id: String) -> bool:
	if id == "" or contacts.has(id):
		return false
	contacts[id] = true
	stats["contacts"] = contacts.size()
	contact_added.emit(id)
	Notify.push(tr("New contact"), tr(CONTACTS.get(id, id)), Notify.INFO)
	_check()
	return true


func has_contact(id: String) -> bool:
	return contacts.has(id)


func unlock(id: String) -> void:
	if id != "" and not unlocks.has(id):
		unlocks[id] = true
		changed.emit()


func has_unlock(id: String) -> bool:
	return unlocks.has(id)


## Cash plus what your businesses are worth.
func net_worth() -> int:
	return Economy.cash + Businesses.total_value()


## Empty string when allowed, otherwise why not (shown in the UI).
func meets(min_level: int, contact := "", unlock_id := "") -> String:
	if level < min_level:
		return tr("Requires level %s") % title(min_level)
	if contact != "" and not has_contact(contact):
		return tr("Requires contact: %s") % CONTACTS.get(contact, contact).get_slice(" —", 0)
	if unlock_id != "" and not has_unlock(unlock_id):
		return tr("Not unlocked yet")
	return ""


## For the UI: what the next level needs, [{label, have, need}].
func next_requirements() -> Array:
	if level >= LEVELS.size() - 1:
		return []
	return _requirements(LEVELS[level + 1])


func _requirements(l: Dictionary) -> Array:
	return [
		{"label": tr("Net worth"), "have": net_worth(), "need": l.net_worth, "money": true},
		{"label": tr("Reputation"), "have": reputation, "need": l.reputation},
		{"label": tr("Missions"), "have": stat("missions_done"), "need": l.missions},
		{"label": tr("Businesses owned"), "have": Businesses.owned_count(), "need": l.businesses},
		{"label": tr("Milestones"), "have": milestones.size(), "need": l.milestones},
	]


func _check() -> void:
	stats["peak_net_worth"] = maxi(stat("peak_net_worth"), net_worth())
	for m in MILESTONES:
		if not milestones.has(m.id) and stat(m.stat) >= m.target:
			milestones[m.id] = true
			milestone_reached.emit(m.id, m.title)
			Notify.push(tr("Milestone: %s") % tr(m.title), "", Notify.GOLD)
	while level < LEVELS.size() - 1 and _requirements(LEVELS[level + 1]).all(
			func(r: Dictionary) -> bool: return r.have >= r.need):
		level += 1
		level_changed.emit(level, title())
		Notify.push(tr("LEVEL UP: %s") % title(), tr(LEVELS[level].perk), Notify.GOLD)
		Sfx.play("jackpot")
	changed.emit()


func _on_transaction(tx: Dictionary) -> void:
	if tx.type in ["earn", "sell"]:
		stats["earned_total"] = stat("earned_total") + tx.amount
		if tx.source.begins_with("casino_") and tx.type == "earn":
			stats["casino_wins"] = stat("casino_wins") + 1
	_check()


func _on_knockout(npc: Node3D, by: Node3D) -> void:
	if not Players.is_player(by):
		return
	var p: NpcProfile = npc.get("profile")
	if p and p.role in [NpcProfile.Role.CRIMINAL]:
		add_reputation(2, "One less crook on the street")
	elif p and p.role in [NpcProfile.Role.POLICE, NpcProfile.Role.GUARD]:
		add_reputation(-8, "Knocking out lawmen goes down badly")
	else:
		add_reputation(-4, "You're knocking out innocent folk")


# ---------------------------------------------------------------- save

func save_data() -> Dictionary:
	return {"level": level, "reputation": reputation, "contacts": contacts.keys(), "stats": stats.duplicate(),
		"milestones": milestones.keys(), "unlocks": unlocks.keys()}


func load_data(d: Dictionary) -> void:
	level = clampi(int(d.get("level", 0)), 0, LEVELS.size() - 1)
	reputation = maxi(MIN_REPUTATION, int(d.get("reputation", 0)))
	contacts = _to_set(d.get("contacts", []))
	milestones = _to_set(d.get("milestones", []))
	unlocks = _to_set(d.get("unlocks", []))
	stats = {}
	for k in d.get("stats", {}):
		stats[k] = int(d.stats[k])  # JSON gives floats
	changed.emit()


func reset() -> void:
	load_data({})


static func _to_set(list: Array) -> Dictionary:
	var out := {}
	for x in list:
		out[str(x)] = true
	return out
