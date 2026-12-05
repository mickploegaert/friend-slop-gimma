extends WorldEvent
## High stakes (GDD "Gambling & risk": stakes can be money, a weapon, health,
## inventory or a future mission - "win and get rich, lose and start again").
## "Lucky" Lou Prescott sits down across from you in the saloon with a deck: one
## card each, high card wins. He puts up cash (or a name off the books); you put
## up something that isn't money:
##   gun      - the gun on your hip
##   blood    - a knife across the palm: 40 health
##   goods    - something from your saddlebags
##   mission  - a quarter of your next bounty
## Red Creek only, in the saloon. Gambling is optional: "No deal" is always there.

const BLOOD := 40
const MISSION_CUT := 25  ## percent of the next bounty
const KINDS := ["gun", "blood", "goods", "mission"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "Jack", "Queen", "King", "Ace"]
const SUITS := ["Hearts", "Diamonds", "Clubs", "Spades"]

var lou: Node3D
var kind := ""
var what := ""  ## your side, in words
var item: ItemData  ## gun / goods
var prize := 0  ## his side, in dollars (0: a secret poster instead)
var secret: BountyData
var my_card := -1
var his_card := -1
var _asked := false


func can_start(_d: Node) -> bool:
	if not western():
		return false
	var p := player()
	var saloon := _saloon()
	return p != null and saloon != null and p.global_position.distance_to(saloon.global_position) < 14.0 and not _options().is_empty()


func _saloon() -> Node3D:
	var region := director.get_tree().get_first_node_in_group("world_region")
	return region.get_node_or_null("Saloon") as Node3D if region else null


## The stakes you could put up right now.
func _options() -> Array:
	var list := []
	var me := player()
	if me and me.weapons and me.weapons.owned().any(func(w: WeaponData) -> bool: return not w.is_melee()):
		list.append("gun")
	if me and me.health.health > BLOOD + 10:
		list.append("blood")
	if not _goods().is_empty():
		list.append("goods")
	if Progression.stat("debt_bounty_cut") == 0 and Bounties.posters.size() > Bounties.completed.size():
		list.append("mission")
	return list


func _goods() -> Array:
	return PlayerInventory.totals().filter(func(t: Dictionary) -> bool:
		var it: ItemData = t.item
		return it.value >= 5 and it.category in [ItemData.Category.GENERAL, ItemData.Category.VALUABLE, ItemData.Category.GEAR, ItemData.Category.FOOD])


func start() -> bool:
	cooldown = 600.0
	weight = 0.8
	time_left = 60.0
	kind = pick(_options())
	var me := player()
	match kind:
		"gun":
			var guns: Array = me.weapons.owned().filter(func(w: WeaponData) -> bool: return not w.is_melee())
			var gun: WeaponData = me.weapons.current if me.weapons.current in guns else guns[0]
			item = gun.item
			what = tr("your %s") % tr(gun.display_name())
			prize = maxi(60, item.value * 2)
		"blood":
			what = tr("%d of your blood (a knife across the palm)") % BLOOD
			prize = 90
		"goods":
			item = (pick(_goods()) as Dictionary).item
			what = tr("your %s") % tr(item.display_name)
			prize = maxi(20, item.value * 2)
		"mission":
			what = tr("a quarter of your next bounty")
			var secrets := Bounties.secrets_left()
			if secrets.is_empty():
				prize = 150
			else:
				secret = secrets[0]
	var at: Vector3 = me.global_position + me.global_basis.z * 3.0
	lou = spawn_npc("criminal", tr("\"Lucky\" Lou Prescott"), at, false)
	lou.lines = PackedStringArray([tr("Cards don't lie, friend. People do.")])
	claim(lou)
	title = tr("High Stakes")
	description = tr("\"Lucky\" Lou wants a game of high card - and he doesn't want your money.")
	return true


func his_side() -> String:
	return tr("a name nobody's posted (%s)") % money(secret.reward) if secret else money(prize)


func tick(_dt: float) -> void:
	if not is_instance_valid(lou) or lou.is_dead():
		finish("ended", tr("Lou's gone."))
		return
	if not _asked and approach(lou):
		_asked = true
		lou.say(tr("Money's dull. Let's play for something that matters."), Color(1, 0.85, 0.55), true)
		ask(tr("\"One card each, high card wins. I put up %s. You put up %s.\"") % [his_side(), what],
			[tr("Deal the cards"), tr("No deal")], _on_answer)


## 0 = play, 1 = no (tests call this directly). `rigged`: >= 0 forces the result (0 = you lose, 1 = you win).
func _on_answer(choice: int, rigged := -1) -> void:
	if outcome != "":
		return
	if choice != 0:
		lou.say(tr("Shame. I had a feeling about you."), Color(1, 0.85, 0.55), true)
		finish("declined", tr("You keep your stake - and your nerve."))
		return
	while my_card == his_card:  # a tie: deal again
		my_card = rng.randi() % 52
		his_card = rng.randi() % 52
		if my_card / 4 == his_card / 4:
			my_card = his_card
	if rigged >= 0 and (my_card / 4 > his_card / 4) != (rigged == 1):
		var t := my_card
		my_card = his_card
		his_card = t
	var won := my_card / 4 > his_card / 4
	var line := tr("You draw the %s, Lou the %s.") % [card_name(my_card), card_name(his_card)]
	Sfx.play("card")
	if won:
		_pay_out()
		lou.say(tr("Well, I'll be..."), Color(1, 0.6, 0.5), true)
		finish("won", "%s %s" % [line, tr("You win %s.") % his_side()], Notify.GOOD)
	else:
		_pay_up()
		lou.say(tr("Lady Luck's my sweetheart."), Color(0.6, 1, 0.6), true)
		finish("lost", "%s %s" % [line, tr("You lose %s.") % what], Notify.BAD)


func _pay_out() -> void:
	if secret:
		Story.set_flag("secret_" + secret.id, 1)
		Bounties.changed.emit()
	else:
		Economy.earn(prize, "High card with Lucky Lou", "event_high_stakes")


func _pay_up() -> void:
	var me := player()
	match kind:
		"gun", "goods":
			if me.weapons.current and me.weapons.current.item == item:
				me.weapons.equip(null)
			PlayerInventory.remove_item(item, 1)
		"blood":
			me.health.take_damage(mini(BLOOD, me.health.health - 1), {"cause": "wager"})
		"mission":
			Progression.add_stat("debt_bounty_cut", MISSION_CUT)


static func card_name(c: int) -> String:
	return TranslationServer.translate("%s of %s") % [TranslationServer.translate(RANKS[c / 4]), TranslationServer.translate(SUITS[c % 4])]


func timeout() -> void:
	finish("ended", tr("Lou finds another mark."))


func _cleanup() -> void:
	free_later([lou], 10.0)
