class_name Fame
extends RefCounted
## Fame tiers (GDD §8 / the overview sheet): 0 Nobody, 50 Bounty Hunter,
## 200 Gunslinger, 500 Hero *or* Outlaw (your honour decides), 1000+ Legend.
## Fame is Progression.reputation. Each tier unlocks something:
##   Bounty Hunter - Eli at the stables trusts you with Thunder (fast, long-winded)... at Gunslinger
##   Gunslinger    - reloads 20% quicker; Thunder for hire
##   Hero          - the town's grateful: 10% off in every shop
##   Outlaw        - fences respect you: shops pay 25% more for what you sell
##   Legend        - reloads 30% quicker; the legendary posters go up

const TIERS := [0, 50, 200, 500, 1000]
const NOBODY := 0
const BOUNTY_HUNTER := 1
const GUNSLINGER := 2
const NOTORIOUS := 3  ## Hero or Outlaw
const LEGEND := 4


static func tier(fame := -1) -> int:
	if fame < 0:
		fame = Progression.reputation
	var t := 0
	for i in TIERS.size():
		if fame >= TIERS[i]:
			t = i
	return t


static func hero() -> bool:
	return Bounties.honor >= 0


static func title(fame := -1) -> String:
	match tier(fame):
		BOUNTY_HUNTER: return TranslationServer.translate("Bounty Hunter")
		GUNSLINGER: return TranslationServer.translate("Gunslinger")
		NOTORIOUS: return TranslationServer.translate("Hero of Red Creek") if hero() else TranslationServer.translate("Notorious Outlaw")
		LEGEND: return TranslationServer.translate("Legend of the West")
	return TranslationServer.translate("Nobody")


## What reaching tier `t` gives you, in a line.
static func perk(t: int) -> String:
	match t:
		BOUNTY_HUNTER: return TranslationServer.translate("Folks talk to you: the saloon's rumours come cheaper.")
		GUNSLINGER: return TranslationServer.translate("Reloads 20% quicker. Eli hires you Thunder, the fastest horse in the stables.")
		NOTORIOUS: return TranslationServer.translate("Hero: 10% off in every shop. Outlaw: shops pay 25% more for what you sell.")
		LEGEND: return TranslationServer.translate("Reloads 30% quicker. Legendary posters go up on the board.")
	return TranslationServer.translate("Nobody knows you yet.")


static func reload_mult() -> float:
	var t := tier()
	return 0.7 if t >= LEGEND else (0.8 if t >= GUNSLINGER else 1.0)


static func buy_mult() -> float:
	return 0.9 if tier() >= NOTORIOUS and hero() else 1.0


static func sell_mult() -> float:
	return 1.25 if tier() >= NOTORIOUS and not hero() else 1.0
