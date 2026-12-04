class_name Wagers
extends RefCounted
## One way for every saloon game to take and pay bets (dice, poker, blackjack,
## roulette), so stakes, winnings and per-game totals are handled in
## one place. In co-op this is what the host runs. Totals are Progression stats
## ("wager_net_<game>"), so they are saved and missions/achievements can read them.


## Takes `amount` for `game`. False if the player can't cover it.
static func place(game: String, amount: int, reason := "") -> bool:
	if amount <= 0 or not Economy.can_afford(amount):
		return false
	Economy.spend(amount, reason if reason != "" else "%s stake" % game, game)
	Progression.add_stat("wager_net_" + game, -amount)
	return true


## Like place(), but returns Economy's Result (blackjack and roulette branch on it).
static func take(game: String, amount: int, reason: String) -> Economy.Result:
	var r: Economy.Result = Economy.spend(amount, reason, game)
	if r == Economy.Result.OK:
		Progression.add_stat("wager_net_" + game, -amount)
	return r


## Pays out `amount` (stake included) to the player.
static func pay(game: String, amount: int, reason := "") -> void:
	if amount <= 0:
		return
	Economy.earn(amount, reason if reason != "" else "%s winnings" % game, game)
	Progression.add_stat("wager_net_" + game, amount)


## Net result for a game so far (negative = the house is winning).
static func net(game: String) -> int:
	return Progression.stat("wager_net_" + game)
