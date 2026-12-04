extends WorldEvent
## The Lucky Flamingo runs a promotion: a bonus on casino winnings for a while.
## Name, bonus, games and duration differ each time.

const NAMES := ["Flamingo Fiesta", "Noche de Suerte", "Esteban's Happy Hour", "Jackpot-uur", "Roze Maandag (ook op andere dagen)"]
const GAMES := {"casino_slots": "gokkasten", "casino_roulette": "roulette", "casino_blackjack": "blackjack"}

var bonus_percent := 50
var games: Array = []
var paid := 0


func can_start(_d: Node) -> bool:
	return true


func start() -> bool:
	weight = 0.8
	cooldown = 420.0
	bonus_percent = pick([25, 50, 50, 75, 100])
	games = GAMES.keys() if rng.randf() < 0.4 else [pick(GAMES.keys())]
	time_left = float(rng.randi_range(4, 8) * 30)
	title = pick(NAMES)
	description = "Lucky Flamingo: +%d%% op winst bij %s, %d minuten lang!" % [bonus_percent, _game_names(), int(time_left / 60.0)]
	Economy.transaction_recorded.connect(_on_transaction)
	return true


func _on_transaction(tx: Dictionary) -> void:
	if tx.type != "earn" or not tx.source in games:
		return
	var bonus := int(tx.amount * bonus_percent / 100.0)
	if bonus > 0:
		paid += bonus
		Economy.earn(bonus, "%s-bonus" % title, "event_casino")


func timeout() -> void:
	finish("ended", "Afgelopen. Bonus uitbetaald: %s." % money(paid), Notify.GOLD if paid > 0 else Notify.INFO)


func _cleanup() -> void:
	Economy.transaction_recorded.disconnect(_on_transaction)


func status() -> String:
	return "+%d%% bij %s" % [bonus_percent, _game_names()]


func _game_names() -> String:
	return ", ".join(games.map(func(g: String) -> String: return GAMES[g]))
