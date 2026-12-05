extends Node
## BOUNTY: Red Creek town, the bounty loop (alive + dead), Liar's Dice rules and
## the saloon tables, in the real main scene.
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- red_creek_test

var failures := 0


func _ready() -> void:
	get_tree().root.set_meta("instant_ai", true)
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	Bounties.travel_chance = 0.0  # posters below expect the outlaw at the hideout; travel has its own check
	await secs(1.5)

	# Town
	var town: Node = main.get_node("World")
	check("ten town buildings + mine shack, ranch house, barn, trapper's cabin, station depot", get_tree().get_nodes_in_group("buildings").size() == 15)
	check("five hideouts (camp, mine, ranch, canyon, Pine Ridge cabin)", get_tree().get_nodes_in_group("bounty_camps").size() == 5)
	check("hills, canyon walls and Pine Ridge pines", town.has_node("Terrain") and town.get_node("BlackstoneCanyon").get_child_count() > 10
		and town.get_node("PineRidge").get_child_count() > 40)
	check("player stands on the street", player.is_on_floor() and absf(player.global_position.y) < 0.5, str(player.global_position))
	check("townsfolk", town.get_node("Townsfolk").get_child_count() >= 10)
	check("sheriff by id", NpcDirector.find_npc("sheriff_hollis") != null)
	check("saloon has blackjack + roulette + dice", town.get_node("Saloon/Interior/Tables").get_child_count() >= 5)
	check("NPCs dress western", NpcModel.western)
	check("saloon is a music zone", AudioDirector.in_casino((town.get_node("Saloon") as Node3D).global_position + Vector3(0, 1, 0)))
	var audio_at: Vector3 = player.global_position
	player.global_position = Vector3(0, 0.3, 10)  # out on Main Street
	player.reset_physics_interpolation()
	await frames(2)
	AudioDirector._update_targets()  # GDD §15: out here it's the frontier, not the island
	check("outside: frontier guitar and wind, no sea or island music", AudioDirector._music.frontier.stream != null
		and AudioDirector._targets[AudioDirector._music.frontier] > 0.0 and AudioDirector._targets[AudioDirector._music.island] == 0.0
		and AudioDirector._targets[AudioDirector._amb.waves] == 0.0 and AudioDirector._targets[AudioDirector._amb.wind] > 0.0,
		"cam %s, casino %s, music %s, frontier %.2f island %.2f waves %.2f wind %.2f" % [get_viewport().get_camera_3d() != null,
		AudioDirector.in_casino(player.global_position), AudioDirector.music_enabled, AudioDirector._targets[AudioDirector._music.frontier],
		AudioDirector._targets[AudioDirector._music.island], AudioDirector._targets[AudioDirector._amb.waves], AudioDirector._targets[AudioDirector._amb.wind]])
	check("birds sing out here", Sfx._sounds.has("bird"))
	player.global_position = audio_at
	player.reset_physics_interpolation()
	await frames(2)
	await secs(2.0)
	var nav: NavigationRegion3D = town.get_node("Navigation")
	check("navmesh baked", nav.navigation_mesh.get_polygon_count() > 20, str(nav.navigation_mesh.get_polygon_count()))

	# Backyards: a privy on every Main Street lot, and the townsfolk's spots behind
	# the buildings stay clear and walkable
	var yards := town.get_node("Backyards")
	var privy := Backyard.mesh("outhouse")
	var with_privy := yards.get_children().filter(func(y: Node) -> bool:
		return y.get_children().any(func(p: Node) -> bool: return p is StaticBody3D and (p.get_child(0) as MeshInstance3D).mesh == privy))
	check("every Main Street lot has a yard and a privy", yards.get_child_count() == 10 and with_privy.size() == 10, "%d/%d" % [with_privy.size(), yards.get_child_count()])
	var pieces: Array = []
	for y in yards.get_children():
		pieces.append_array(y.get_children())
	var crowded := []
	var stranded := []
	var map := nav.get_navigation_map()
	for spot: Node3D in town.get_node("NpcPlaces").get_children():
		var near := pieces.filter(func(p: Node3D) -> bool:
			return Vector2(p.global_position.x - spot.global_position.x, p.global_position.z - spot.global_position.z).length() < 8.0)
		var roof := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			spot.global_position + Vector3.UP * 0.5, spot.global_position + Vector3.UP * 12.0))
		if near.is_empty() or not roof.is_empty():  # (indoor spots aren't behind anything)
			continue
		for p: Node3D in near:
			if Vector2(p.global_position.x - spot.global_position.x, p.global_position.z - spot.global_position.z).length() < 1.5:
				crowded.append("%s by %s" % [p.name, spot.name])
		var route := NavigationServer3D.map_get_path(map, Vector3(spot.global_position.x, 0.2, 0.0), spot.global_position, true)
		if route.is_empty() or route[-1].distance_to(spot.global_position) > 0.8:
			stranded.append(String(spot.name))
	check("nothing in the yards stands on a townsfolk spot", crowded.is_empty(), str(crowded))
	check("townsfolk can still walk from the street to the spots behind the buildings", stranded.is_empty(), str(stranded))

	# Frontier gunsmith with the MVP kit
	var gus: Node3D = NpcDirector.find_npc("gus_the_gunsmith")
	check("Gus sells frontier guns", gus != null and gus.shop and gus.shop.id == "frontier_gunsmith")
	check("rifle and knife exist", WeaponData.for_item(load("res://data/items/rifle.tres")) != null and WeaponData.for_item(load("res://data/items/knife.tres")).is_melee())

	# Story missions: only Red Creek's are offered here
	check("red creek region", Missions.current_region() == "red_creek")
	check("first story mission offered", "rc_stranger" in Missions.available() and not "lupe_message" in Missions.available())
	check("accept story mission", Missions.accept("rc_stranger") == "" and Missions.is_active("rc_stranger"))
	var sheriff: Node3D = NpcDirector.find_npc("sheriff_hollis")
	Interactable.find_on(sheriff).interact(player.get_node("Head/Camera3D/Interactor"))
	await frames(3)
	check("talking to the sheriff completes it", "rc_stranger" in Missions.completed_ids())
	check("next chapter unlocks", "rc_whistle" in Missions.available())

	# Liar's Dice rules
	var g := LiarsDiceGame.new(["A", "B"], 7)
	g.dice = [[1, 3, 3, 5, 6], [2, 3, 4, 4, 1]]
	check("ones are wild", g.count_face(3) == 5 and g.count_face(4) == 4 and g.count_face(1) == 2)
	check("first bid", g.bid(0, 4, 3))
	check("must raise", not g.is_valid_bid(4, 2) and g.is_valid_bid(4, 5) and g.is_valid_bid(5, 2))
	check("liar called on a true bid: caller loses", g.call_liar(1) == 1 and g.dice[1].size() == 4)
	var played := 0
	var full := LiarsDiceGame.new(["P", "Q", "R"], 3)
	while full.winner < 0 and played < 400:
		var m := full.ai_move(full.turn)
		if m.has("call"):
			full.call_liar(full.turn)
		else:
			full.bid(full.turn, m.quantity, m.face)
		played += 1
	check("AI-only game finishes", full.winner >= 0, "%d moves" % played)

	# Random events speak frontier English here
	var deal: WorldEvent = WorldEvents.KINDS["deal"].new()
	deal.director = WorldEvents
	check("events know they're in the West", deal.western())
	var wager: WorldEvent = WorldEvents.KINDS["bet"].new()
	wager.place_tag = "pier"
	check("race places have Western names", wager.place_name() == "the creek ford" and wager.places().has("casino_entrance"))
	# Bandages: C patches you up
	var roll: ItemData = load("res://data/items/bandage.tres")
	PlayerInventory.add_item(roll, 1)
	player.health.health = 30
	check("bandage heals 40", player.use_bandage() and player.health.health == 70 and PlayerInventory.count(roll) == 0)
	check("no bandage, no healing", not player.use_bandage() and player.health.health == 70)
	player.health.health = player.health.max_health
	# Abe sells frontier goods, not the island's
	var store_ids := []
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get("shop"):
			store_ids.append(n.shop.id)
	check("Abe's general store stocks the frontier", "frontier_store" in store_ids and not "general_store" in store_ids, str(store_ids))
	var abe: ShopData = load("res://data/shops/frontier_store.tres")
	check("frontier goods: beans, jerky, coffee, whiskey, bandages", abe.entries.size() == 13 and abe.entries.any(func(e: ShopEntry) -> bool: return e.item.id == "bandage") and abe.entries.any(func(e: ShopEntry) -> bool: return e.item.id == "whiskey"))
	# Saloon games (GDD §7): arm wrestling and the shooting contest
	var earl: ArmWrestle = town.get_node("Saloon/Interior/Tables/ArmWrestle")
	Economy.earn(100, "test")
	var aw0: int = Economy.cash
	check("arm wrestle Big Earl", earl.start(player) and earl.playing and Economy.cash == aw0 - ArmWrestle.STAKE and earl.opponent != null)
	for i in 40:
		earl.push()
		await frames(1)
		if not earl.playing:
			break
	check("hammering LMB puts his arm down", not earl.playing and Economy.cash == aw0 + ArmWrestle.STAKE and player.controls_enabled)
	check("arm wrestle again", earl.start(player))
	var tw := Time.get_ticks_msec()
	while earl.playing and Time.get_ticks_msec() - tw < 10000:
		await frames(5)
	check("sit there and Earl wins", not earl.playing and Economy.cash == aw0 and player.controls_enabled)
	var range_: ShootingContest = town.contest
	var sc_0: int = Economy.cash
	check("enter the shooting contest", range_.start(player) and Economy.cash == sc_0 - ShootingContest.ENTRY and range_.host != null)
	for b in range_.bottles:
		Combat.hit(b, 10, {"source": player})
	await frames(3)
	check("six bottles beats Sally", not range_.playing and range_.hits == 6 and Economy.cash == sc_0 - ShootingContest.ENTRY + ShootingContest.PRIZE)

	# Gear: carried, the best piece per slot counts (hat, body, bag)
	var plate: ItemData = ItemData.find("plate_vest")
	var duster: ItemData = ItemData.find("leather_duster")
	var hat: ItemData = ItemData.find("stetson")
	var bags: ItemData = ItemData.find("saddlebags")
	check("gear items exist and are sold", plate and duster and hat and bags and abe.entries.any(func(e: ShopEntry) -> bool: return e.item == bags)
		and (load("res://data/shops/frontier_gunsmith.tres") as ShopData).entries.any(func(e: ShopEntry) -> bool: return e.item == plate))
	var cap0: int = PlayerInventory.capacity
	PlayerInventory.add_item(duster)
	PlayerInventory.add_item(plate)
	PlayerInventory.add_item(hat)
	PlayerInventory.add_item(bags)
	await frames(1)
	check("the best body armour counts", player.gear.get("body") == plate and is_equal_approx(player.health.armor, 0.3))
	check("saddlebags add room", PlayerInventory.capacity == Gear.BASE_CAPACITY + 8 and PlayerInventory.capacity >= cap0, str(PlayerInventory.capacity))
	check("the avatar wears it", player.avatar.get_node("Body/Bedroll") != null)
	var hp_g: int = player.health.health
	player.health.take_damage(40, {})
	check("plate soaks 30%", hp_g - player.health.health == 28, str(hp_g - player.health.health))
	player.health.health = player.health.max_health
	var head: float = player.health.head_height
	player.health.head_height = 1.5
	player.health.take_damage(20, {"position": player.global_position + Vector3(0, 1.8, 0)})
	check("the hat takes the sting out of a headshot", player.health.max_health - player.health.health == roundi(roundi(20 * 1.4) * 0.7),
		str(player.health.max_health - player.health.health))
	player.health.head_height = head
	player.health.health = player.health.max_health
	for piece in [duster, plate, hat, bags]:
		PlayerInventory.remove_item(piece)
	await frames(1)
	check("no gear, no armour", player.health.armor == 0.0 and player.health.head_armor == 0.0 and PlayerInventory.capacity == maxi(Gear.BASE_CAPACITY, PlayerInventory.slots.size()))
	check("a six-gun shows its cylinder", CombatHud.is_cylinder(load("res://data/weapons/revolver.tres")) and not CombatHud.is_cylinder(load("res://data/weapons/rifle.tres")))

	# Poker rules + table
	var cat := func(cards: Array) -> int: return PokerGame.evaluate(cards)[0]
	check("poker hands", cat.call([12, 25, 38, 0, 1]) == 3 and cat.call([0, 1, 2, 3, 4]) == 8 and cat.call([12, 0, 1, 2, 16]) == 4
		and cat.call([5, 18, 31, 7, 20]) == 6 and cat.call([0, 13, 5, 18, 30]) == 2)
	check("higher pair wins", PokerGame.beats(PokerGame.evaluate([12, 25, 1, 2, 3]), PokerGame.evaluate([11, 24, 1, 2, 3])) == 1)
	var poker: PokerTable = town.get_node("Saloon/Interior/Tables/PokerTable")
	Economy.earn(200, "test")
	var pc: int = Economy.cash
	check("poker: sit and ante", poker.sit_down() and Economy.cash == pc - 10 and poker.game.hands[0].size() == 5)
	poker.player_draw([0, 1])
	var w: int = poker.player_bet(true)
	check("poker: hand resolves", w >= 0 and (Economy.cash == pc - 30 + (poker.game.pot if w == 0 else 0)))
	poker.leave()
	check("poker: sit down again after leaving", poker.sit_down() and poker._cards.size() == 5 and is_instance_valid(poker._cards[0]))
	poker.leave()
	check("wagers track poker", Wagers.net("poker") == Economy.cash - pc)

	# Dice table in the saloon
	var table: DiceTable = town.get_node("Saloon/Interior/Tables/LiarsDiceTable")
	var cash: int = Economy.cash
	Economy.earn(1000, "test")
	check("sit down pays buy-in", table.sit_down() and Economy.cash == cash + 1000 - table.buy_in)
	check("dice menu open", GameManager.current_menu == table.ui)
	var guard := 0
	while table.game and table.game.winner < 0 and guard < 200:
		if table.game.turn == 0:
			if table.game.bidder >= 0:
				table.player_call()
			else:
				table.player_bid(1, 6)
		await get_tree().process_frame
		guard += 1
	check("dice game ends", table.game != null and table.game.winner >= 0)
	table.leave()
	check("menu closed", GameManager.current_menu == null)

	# Bounty: alive
	check("posters loaded", Bounties.posters.size() == 16)
	check("accept card shark", Bounties.accept("card_shark") and Bounties.target != null)
	await secs(0.3)
	var t: Node3D = Bounties.target
	check("target at the outlaw camp", t.global_position.distance_to(Vector3(95, 0, -85)) < 8.0)
	var look: Vector3 = t.global_position + Vector3(0, 1.2, 0) - player.camera.global_position
	player.rotation.y = atan2(-look.x, -look.z)
	player.pitch = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(3)
	check("binoculars spot the outlaw", player.spot_target() == t)
	check("gang-free for one star", Bounties.gang.is_empty())
	Combat.hit(t, t.health.max_health - 20, {"source": player})
	await frames(2)
	check("outlaw surrenders when worn down", t.get_meta("surrendered", false) and t.state == "scripted")
	var cap := Interactable.find_on(t)
	check("hogtie prompt", cap is CallbackInteractable and cap.enabled)
	cap.interact(player.get_node("Head/Camera3D/Interactor"))
	check("hogtied", Bounties.status == "captured")
	check("hogtied outlaw is led on the rope", t.lead == player)
	var mule: Horse = town.get_node("Horses/Dusty")
	mule.global_position = player.global_position + Vector3(2, 0, 0)
	mule.reset_physics_interpolation()
	await frames(2)
	check("mount with a captive", mule.mount(player))
	await frames(3)
	check("captive slung over the saddle", t.global_position.distance_to(mule.global_position) < 2.0 and absf(t.global_basis.y.y) < 0.2,
		"%.2f up %.2f" % [t.global_position.distance_to(mule.global_position), t.global_basis.y.y])
	mule.dismount()
	await frames(3)
	check("lifted down on their feet", t.global_basis.y.y > 0.95 and t.lead == player)
	mule.owner_player = null
	var before: int = Economy.cash
	var fame: int = Progression.reputation
	check("claim pays full", Bounties.claim() == 150 and Economy.cash == before + 150 and Progression.reputation > fame)
	check("honour up", Bounties.honor == 1 and Bounties.completed.get("card_shark") == "alive")
	var cell := town.get_node_or_null("Sheriff/Jail/Prisoner")
	check("the card shark sits in the sheriff's cell", cell != null and cell.get_meta("who") == Bounties.find("card_shark").target_name)
	if cell:  # and talks through the bars, from the office side
		var ix: Interactor = player.get_node("Head/Camera3D/Interactor")
		var said := [""]
		var on_msg := func(t: String) -> void: said[0] = t
		ix.message.connect(on_msg)
		var hold: Vector3 = player.global_position
		player.global_position = (cell.get_node("Bars") as Node3D).to_global(Vector3(3.0, 0.25, -0.75))
		player.rotation.y = 0.0
		player.pitch = -0.35
		player.reset_physics_interpolation()
		await frames(4)
		ix.force_raycast_update()
		var hit := Interactable.find_on(ix.get_collider()) if ix.is_colliding() else null
		if hit:
			hit.interact(ix)
		check("the prisoner talks through the bars", said[0].begins_with(cell.get_meta("who")), "%s / %s" % [ix.get_collider(), said[0]])
		ix.message.disconnect(on_msg)
		player.global_position = hold
		player.reset_physics_interpolation()

	# Lasso: catch a hurt bounty target alive
	check("accept snake oil", Bounties.accept("snake_oil"))
	await secs(0.3)
	var doc: Node3D = Bounties.target
	check("snake oil doc at the ranch too", doc.global_position.distance_to((town.get_node("DryGulchRanch") as Node3D).global_position) < 8.0)
	Combat.hit(doc, int(doc.health.max_health * 0.5), {"source": player})
	player.global_position = doc.global_position + Vector3(0, 0, 8)
	player.rotation.y = 0.0  # facing -z, towards him
	player.reset_physics_interpolation()
	await frames(3)
	player.pitch = atan2(doc.global_position.y + 1.1 - player.aim_origin().y, 8.0)
	await frames(2)
	var lasso: Lasso = player.get_node("Lasso")
	check("lasso catches the outlaw", lasso.throw() == doc and Bounties.status == "captured")
	check("lassoed bounty pays", Bounties.claim() == 90)

	# Bounty: dead, with a gang
	check("accept horse thief", Bounties.accept("horse_thief") and Bounties.gang.size() == 1)
	var ranch := town.get_node("DryGulchRanch") as Node3D
	check("horse thief hides at Dry Gulch ranch", Bounties.target.global_position.distance_to(ranch.global_position) < 8.0)
	await secs(0.3)
	Combat.hit(Bounties.target, 9999, {"source": player, "headshot": true})
	await frames(2)
	check("dead: his hat lies by the body", Bounties.status == "dead" and is_instance_valid(Bounties.proof)
		and Bounties.proof.global_position.distance_to(Bounties.target.global_position) < 1.5)
	check("no proof, no pay", Bounties.claim() == 0 and Bounties.status == "dead")
	Interactable.find_on(Bounties.proof).interact(player.get_node("Head/Camera3D/Interactor"))
	await frames(1)
	check("the hat is proof", Bounties.status == "killed" and not is_instance_valid(Bounties.proof))
	check("dead pays half", Bounties.claim() == 110 and Bounties.honor == 1)  # +1 +1 alive, -1 dead
	check("finished posters are gone", not Bounties.available().is_empty()
		and not Bounties.available().any(func(b: BountyData) -> bool: return Bounties.completed.has(b.id)))
	check("title", Bounties.title() != "")

	# Bribe: the bank robber surrenders and pays you to let him ride
	check("accept bank robber", Bounties.accept("bank_robber"))
	await secs(0.3)
	var robber: Node3D = Bounties.target
	check("bank robber in the silver mine", robber.global_position.distance_to((town.get_node("SilverMine") as Node3D).global_position) < 8.0)
	check("his gang stands guard", Bounties.gang.size() > 0 and Bounties.gang[0].state == "guard")
	Combat.hit(robber, robber.health.max_health - 20, {"source": player})
	await frames(2)
	var cash_b: int = Economy.cash
	var honor_b: int = Bounties.honor
	check("bribe taken", Bounties.take_bribe() == 300 and Economy.cash == cash_b + 300)
	check("bribe costs honour, poster done", Bounties.honor == honor_b - 2 and Bounties.completed.get("bank_robber") == "bribed" and Bounties.active == null)

	# Horses
	var horse: Horse = town.get_node("Horses/Ghost")
	horse.global_position = Vector3(-60, 0.05, 32)  # open desert south-west of town
	horse.rotation.y = PI / 2
	horse.reset_physics_interpolation()
	player.global_position = horse.global_position + Vector3(0, 0.1, -2.5)
	player.reset_physics_interpolation()
	await frames(3)
	check("mount", horse.mount(player) and player.mount == horse)
	var start := horse.global_position
	player.rotation.y = horse.rotation.y + PI  # look where the horse faces
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await secs(2.0)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var ridden := horse.global_position.distance_to(start)
	check("gallops forward", ridden > 8.0, "%.1f m" % ridden)
	check("galloping costs wind", horse.stamina < 1.0)
	horse.stamina = 0.05  # nearly blown: keep galloping
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await secs(1.5)
	check("a blown horse only trots", horse.blown and horse.speed() <= horse.trot_speed + 0.1, "%.1f" % horse.speed())
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await secs(1.0)
	check("catches its breath standing", horse.stamina > 0.1)
	horse.stamina = 1.0
	horse.blown = false
	check("rider stays in the saddle", player.global_position.distance_to(horse.global_position + Vector3(0, 0.8, 0)) < 0.6)
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	horse._unhandled_input(ev)
	check("dismount", player.mount == null and horse.rider == null)
	await secs(0.5)
	player.global_position = horse.global_position + Vector3(20, 0.2, 0)
	player.reset_physics_interpolation()
	await frames(2)
	var d0 := horse.global_position.distance_to(player.global_position)
	check("whistle calls your horse", player.whistle() == horse)
	await secs(4.0)
	check("horse comes over", horse.global_position.distance_to(player.global_position) < d0 - 5.0,
		"%.1f -> %.1f (horse %s, player %s, path %d)" % [d0, horse.global_position.distance_to(player.global_position), horse.global_position, player.global_position, horse._path.size()])
	horse._called_to = null
	await secs(0.3)
	var hp0 := horse.global_position
	NpcDirector.report("gunshot", hp0 + Vector3(4, 0, 0), player, 35.0)
	await secs(1.2)
	check("a riderless horse shies away from a shot", horse.global_position.distance_to(hp0 + Vector3(4, 0, 0)) > 4.0 + 2.0,
		"%.1f" % horse.global_position.distance_to(hp0 + Vector3(4, 0, 0)))
	# GDD §23: a blast right under its nose throws you, and the horse bolts flat out
	horse.halt()
	player.global_position = horse.global_position + Vector3(0, 0.3, 2)
	player.reset_physics_interpolation()
	await frames(2)
	horse.mount(player)
	await frames(3)
	var thrown_hp: int = player.health.health
	var bang := horse.global_position + Vector3(3, 0, 0)
	horse.spook(bang, true)
	await frames(2)
	check("a close blast throws the rider", player.mount == null and horse.rider == null and player.health.health < thrown_hp,
		"%d -> %d" % [thrown_hp, player.health.health])
	await secs(3.0)  # (it rears first)
	check("and the horse bolts at a gallop", horse.global_position.distance_to(bang) > 3.0 + 12.0, "%.1f m" % horse.global_position.distance_to(bang))
	horse.halt()
	player.health.heal(100)
	check("Dustfall Desert is on the map (GDD §6)", MapUi.LANDMARKS.any(func(lm: Array) -> bool: return lm[0] == "Dustfall Desert"))
	check("horses clop, snort and whinny (GDD §15)", Sfx.has_sound("hoof") and Sfx.has_sound("horse_snort") and Sfx.has_sound("horse_whinny"))

	# Hire a stable horse; steal Clint's from the saloon rail
	var biscuit: Horse = town.get_node("Horses/Biscuit")
	var c_hire: int = Economy.cash
	check("stable horse is for hire", biscuit.would_steal(player) and (biscuit.get_node("Interactable") as CallbackInteractable).prompt.begins_with("Hire"))
	check("hire Biscuit for $5", biscuit.take(player) and Economy.cash == c_hire - 5 and not biscuit.would_steal(player))
	biscuit.dismount()
	var honour0: int = Bounties.honor
	var law0: int = Progression.stat(Factions.LAW)
	horse.dismount()
	horse.owner_player = null
	var wit: Node3D = town.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.is_in_group("npcs") and n.npc_name == "Wilma")[0]
	wit.global_position = horse.global_position + Vector3(0, 0, 6)
	wit.reset_physics_interpolation()
	player.global_position = horse.global_position + Vector3(-1.5, 0.1, 0)
	player.reset_physics_interpolation()
	await frames(3)
	check("Clint's horse says steal", (horse.get_node("Interactable") as CallbackInteractable).prompt.begins_with("Steal"))
	check("steal Ghost in plain sight", horse.take(player) and Bounties.honor == honour0 - 1 and Progression.stat(Factions.LAW) < law0,
		"%d %d" % [Bounties.honor - honour0, Progression.stat(Factions.LAW) - law0])
	horse.dismount()
	Bounties.honor = honour0
	Factions.change(Factions.LAW, law0 - Progression.stat(Factions.LAW))
	for n in get_tree().get_nodes_in_group("npcs"):  # let it go this once
		if not n.is_dead() and n.state in ["attack", "respond", "flee", "cower", "call_help"]:
			n.threat = null
			n.set_behavior("routine")

	# Saloon whiskey
	var sober: float = player.drunk
	check("whiskey", town.buy_whiskey() and player.drunk > sober)
	var before_tip: int = Economy.cash
	check("Kitty sells a rumour", town.buy_rumour() != "" and Economy.cash == before_tip - RedCreekTown.tip_price())
	check("compass directions", RedCreekTown.compass(Vector3(0, 0, -10)) == "north" and RedCreekTown.compass(Vector3(10, 0, 10)) == "south-east")

	# Duel: foul, then a clean win
	await secs(0.2)
	var slim: Node3D = NpcDirector.find_npc("slim_calloway")
	check("Slim is in town", slim != null and Interactable.find_on(slim) is CallbackInteractable)
	Economy.earn(500, "test")
	var c0: int = Economy.cash
	check("duel starts", town.start_duel(player, slim) and town.duel.phase == Duel.Phase.STEADY)
	town.duel.player_shoots()
	check("drawing early is a foul", town.duel.phase == Duel.Phase.DONE and Economy.cash == c0 - 50)
	var spilled: WorldEvent = null
	for duel_ev: WorldEvent in WorldEvents.active:
		if duel_ev.id == "brawl":
			spilled = duel_ev
	check("a fouled duel turns into a brawl: the saloon empties into the street (GDD §11)", spilled != null and spilled.spill
		and spilled.brawlers.size() == 4 and spilled.brawlers.all(func(b: Node3D) -> bool: return b.global_position.distance_to(player.global_position) < 25.0),
		"none" if spilled == null else str(spilled.brawlers.map(func(b: Node3D) -> int: return roundi(b.global_position.distance_to(player.global_position)))))
	WorldEvents.reset()
	player.health.heal(100)
	await secs(0.3)
	var c1: int = Economy.cash
	town.duel.start(slim, 50, 5.0)  # a slow opponent
	while town.duel.phase == Duel.Phase.STEADY:
		await get_tree().process_frame
	town.duel.player_shoots()
	check("faster draw wins double", town.duel.phase == Duel.Phase.DONE and Economy.cash == c1 + 50, str(Economy.cash - c1))

	# Camp upgrades
	var camp: HunterCamp = town.camp
	Economy.earn(2000, "test")
	check("buy bedroll", camp.buy("camp_bedroll") and camp.has_node("Tent"))
	check("can't buy twice", not camp.buy("camp_bedroll"))
	player.health.take_damage(50)
	check("sleep heals", camp.sleep() and player.health.health == player.health.max_health)
	check("buy ammo crate", camp.buy("camp_ammo") and camp.take_ammo() and not camp.take_ammo())
	check("trophy wall bonus", camp.buy("camp_trophy") and is_equal_approx(HunterCamp.reward_bonus(), 0.15))
	check("own horse at camp", camp.buy("camp_hitch") and camp.has_node("CampHorse"))

	# Dynamite
	PlayerInventory.add_item(load(Dynamite.ITEM), 1)
	var stick := Dynamite.throw_from(player)
	check("dynamite thrown from the inventory", stick != null and PlayerInventory.count(load(Dynamite.ITEM)) == 0)
	var victim: Node3D = NpcDirector.find_npc("old_pete")
	stick.global_position = victim.global_position + Vector3(1.0, 0.3, 0)
	var vhp: int = victim.health.health
	check("dynamite blows up nearby folk", stick.explode() >= 1 and victim.health.health < vhp)

	# The boarded-up silver mine: bullets don't open it, dynamite does, and a strongbox waits inside
	var boards: Barricade = town.get_node("SilverMine/Barricade")
	var box: Strongbox = town.get_node("SilverMine/Strongbox")
	check("the mine is boarded up", not boards.is_blown and boards.get_node("Interactable").enabled)
	Combat.hit(boards, 500, {"source": player})
	check("bullets don't open it", not boards.is_blown)
	var far := Dynamite.new()
	town.add_child(far)
	far.global_position = boards.to_global(Vector3(0, 0.3, 9.0))  # 9 m out: too far
	far.explode()
	check("dynamite too far away leaves it", not boards.is_blown)
	var near := Dynamite.new()
	town.add_child(near)
	near.global_position = boards.to_global(Vector3(0.8, 0.2, 3.0))
	near.explode()
	await frames(2)
	check("dynamite blows it open", boards.is_blown and Progression.stat("blown_silver_mine") == 1
		and boards.get_node("Planks").visible == false)
	var cash_before: int = Economy.cash
	var sticks: int = PlayerInventory.count(load(Dynamite.ITEM))
	check("the strongbox pays out", box.open() == 150 and Economy.cash == cash_before + 150
		and PlayerInventory.count(load(Dynamite.ITEM)) == sticks + 2)
	check("and only once", box.open() == 0 and Economy.cash == cash_before + 150)
	# The hotel's upper floor: stairs you can walk up, a room for two bits
	var hotel := town.get_node("Hotel") as Node3D
	var space := player.get_world_3d().direct_space_state
	var down := func(local: Vector3) -> float:
		var q := PhysicsRayQueryParameters3D.create(hotel.to_global(local + Vector3(0, 1.5, 0)), hotel.to_global(local + Vector3(0, -1.5, 0)))
		var hit := space.intersect_ray(q)
		return hit.position.y if hit else -99.0
	check("upstairs is a floor now", absf(down.call(Vector3(2.0, town.UP, 0.0)) - town.UP) < 0.05, "%.2f" % down.call(Vector3(2.0, town.UP, 0.0)))
	var mid: float = down.call(Vector3(-4.0, 1.2, -1.9))
	check("the stairs climb halfway at their middle", mid > 1.0 and mid < 1.5, "%.2f" % mid)
	check("and the stairwell is open above them", down.call(Vector3(-4.0, town.UP + 0.5, -2.0)) < 2.0)
	# walk it: up the stairs (they rise toward the back wall), then right onto the landing
	player.global_position = hotel.to_global(Vector3(-4.0, 0.3, 1.0))
	player.rotation.y = hotel.global_rotation.y
	player.pitch = 0.0
	player.reset_physics_interpolation()
	await frames(4)
	Input.action_press("move_forward")
	for i in 300:
		await get_tree().physics_frame
		if hotel.to_local(player.global_position).z < -3.9:
			break
	var top_of_stairs: Vector3 = hotel.to_local(player.global_position)
	player.rotation.y = hotel.global_rotation.y - PI / 2  # face the room
	for i in 60:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await frames(10)
	var landing: Vector3 = hotel.to_local(player.global_position)
	check("walk up the hotel stairs", top_of_stairs.y > town.UP - 0.3, str(top_of_stairs))
	check("and step off onto the upper floor", landing.x > -3.2 and absf(landing.y - town.UP) < 0.15 and player.is_on_floor(), str(landing))
	# the kit's 1.5 m wall pieces don't leave holes beside them any more
	var through := func(a: Vector3, b: Vector3, node: Node3D) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(node.to_global(a), node.to_global(b))).is_empty()
	check("no gap beside the small upstairs window", through.call(Vector3(-4.1, town.UP + 1.0, -3.0), Vector3(-4.1, town.UP + 1.0, -6.0), hotel))
	check("no gap beside the house door", through.call(Vector3(0.3, 1.2, 1.5), Vector3(0.3, 1.2, 5.0), town.get_node("House")))
	player.health.take_damage(30, {})
	var night_cash: int = Economy.cash
	check("a night at the hotel: $2, morning, mended", town.rent_room() and Economy.cash == night_cash - town.ROOM_PRICE
		and player.health.health == player.health.max_health and is_equal_approx(get_tree().get_first_node_in_group("day_night").hour, 7.0))
	# GDD §4 "travel by horse, wagon or train": the stage line and the train tickets
	var stage_line: Passage = town.get_node("StageLine")
	var rail_tickets: Passage = town.get_node("Station/Tickets")
	check("a stage line by the stagecoach, tickets at the station", stage_line.stops.size() == 4 and rail_tickets.stops.size() == 2
		and Interactable.find_on(stage_line) != null)
	var fare_cash: int = Economy.cash
	var hour0: float = get_tree().get_first_node_in_group("day_night").hour
	check("the stage to Dry Gulch: pay the fare and get down short of the ranch", stage_line.travel(0, player)
		and Economy.cash == fare_cash - 4 and player.global_position.distance_to(town.TRAIL_ENDS[1]) < 33.0
		and player.global_position.distance_to(town.TRAIL_ENDS[1]) > 25.0, str(player.global_position))
	check("an hour on the road", absf(fposmod(get_tree().get_first_node_in_group("day_night").hour - hour0, 24.0) - 1.0) < 0.05)
	await secs(0.6)  # (set down 0.3 m up: let the drop finish, however many physics steps a frame takes)
	check("standing on the ground there", player.is_on_floor() or absf(player.velocity.y) < 2.0, str(player.global_position))
	check("the train to the east halt", rail_tickets.travel(1, player) and player.global_position.distance_to(Vector3(104, 0, -41)) < 2.0)
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()
	await frames(3)

	# Blackstone Canyon, vertical combat: riflemen on the ledges, a lookout for you
	var canyon := town.get_node("BlackstoneCanyon") as Node3D
	var perch_m := canyon.get_node("Spawn2") as Node3D
	var rifleman: Node3D = Bounties._spawn_outlaw(canyon, load("res://data/bounties/ghost_rider.tres"), "Ledge rifleman", 2, false)
	await secs(0.6)
	var perch_at: Vector3 = rifleman.global_position
	check("a rifleman stands on the canyon ledge", rifleman.has_meta("perch") and canyon.to_local(perch_at).y > 2.5
		and absf(canyon.to_local(perch_at).x) > 4.6, str(canyon.to_local(perch_at)))
	var below := canyon.to_global(Vector3(1.0, 0.3, canyon.to_local(perch_m.global_position).z - 14.2))  # in the open (the old cart is cover)
	player.global_position = below
	player.reset_physics_interpolation()
	var waited := 0.0
	while rifleman.state != "attack" and waited < 9.0:  # a sentry looks about (Guard.SCAN): he fires once he looks your way
		await secs(0.25)
		waited += 0.25
	await secs(0.5)
	check("he opens up from 15 m and stays on his ledge", rifleman.state == "attack" and rifleman.global_position.distance_to(perch_at) < 0.6,
		"%s %.2f m, player dead %s at %s" % [rifleman.state, rifleman.global_position.distance_to(perch_at), player.dead, canyon.to_local(player.global_position)])
	check("a gunman's reach is a gunfight's, not a fistfight's", rifleman.attack_reach() >= 14.0)
	rifleman.queue_free()
	# up the lookout stairs (they rise toward the camp, local +z)
	player.global_position = canyon.to_global(Vector3(-3.9, 0.4, -38.0))
	player.rotation.y = canyon.global_rotation.y + PI
	player.pitch = 0.0
	player.reset_physics_interpolation()
	await frames(4)
	Input.action_press("move_forward")
	for i in 360:
		await get_tree().physics_frame
		if canyon.to_local(player.global_position).z > -28.5:
			break
	Input.action_release("move_forward")
	await frames(10)
	var on_deck: Vector3 = canyon.to_local(player.global_position)
	check("walk up to the canyon lookout", absf(on_deck.y - town.LOOKOUT_H) < 0.2 and on_deck.z > -29.5 and player.is_on_floor(), str(on_deck))
	var cache: Barricade = town.get_node("BlackstoneCanyon/Cache/Barricade")
	check("the note's canyon cache is boarded up too", not cache.is_blown and get_tree().get_nodes_in_group("barricades").size() == 2)

	# The train
	var train: Train = town.train
	train.x = -60.0
	train.direction = 1.0
	train.state = "running"
	train._stopped_here = false
	var tx: float = train.x
	await secs(0.5)
	check("train runs", train.state == "running" and absf(train.x - tx) > 1.0)
	train.x = train.station_x - 2.0
	train.direction = 1.0
	await secs(1.5)
	check("train stops at the station", train.state == "stopped" and absf(train.x - train.station_x) < 1.0, "%s %.1f" % [train.state, train.x])

	# Factions & endings
	check("law likes live captures", Factions.standing(Factions.LAW) >= 3)
	var ending_before := Factions.ending()
	check("an ending is chosen", ending_before in Factions.ENDINGS)

	# Train robbery
	check("robbers jump the train", town.start_robbery() == 3 and town.robbers.size() == 3)
	await frames(2)
	check("robbers come for you", town.robbers.all(func(r: Node3D) -> bool: return r.state == "attack" or r.state == "routine" or r.threat == player))
	var cash_r: int = Economy.cash
	for r in town.robbers.duplicate():
		Combat.hit(r, 9999, {"source": player})
	await frames(2)
	check("railroad pays for stopping them", Economy.cash == cash_r + town.ROBBERY_REWARD)
	check("railroad standing", Factions.standing(Factions.RAILROAD) >= 4)
	Bounties.honor = -3
	check("dishonour leads to the outlaw ending", Factions.ending() == "outlaw")
	Bounties.honor = 2
	Story.set_flag("side", 3)
	check("playing both sides leads to free agents", Factions.ending() == "free")
	Story.set_flag("side", 0)

	# Story (GDD §3): the named cast, five acts, four endings
	Story.reset()
	if Bounties.active:
		Bounties.abandon()
	var done_before: Dictionary = Bounties.completed.duplicate()
	Bounties.completed.clear()
	var cast_ids := ["marshal_elias_ward", "mara_bell", "evelyn_ward", "the_broker", "jonah_pike"]
	check("the named cast is in town", cast_ids.all(func(id: String) -> bool: return town.get_node_or_null("Townsfolk/" + id) != null))
	check("act I: Nobody - no Crow poster yet", Story.act() == 1 and not Bounties.available().any(func(b: BountyData) -> bool: return b.id == "silas_crow")
		and not Bounties.accept("silas_crow"))
	var mara: Node3D = town.get_node("Townsfolk/mara_bell")
	check("Mara has nothing until you've brought one in", Story.beat_for("mara_bell") == "")
	Bounties.completed["story_test_a"] = "alive"
	check("then she wants a word", Story.beat_for("mara_bell") == "posters" and Story.talk_prompt(mara).ends_with("(!)"))
	var sdlg: Node = get_tree().get_first_node_in_group("choice_dialog")
	check("talking to her opens the scene", Story.on_talk(mara) and sdlg.visible)
	sdlg.choose(0)
	check("act II: The Trail", Story.act() == 2 and Story.flag("clue_posters") == 1)
	await get_tree().process_frame
	check("and she answers what you said", sdlg.visible and sdlg._text.text == tr(Story.reply_for("posters", 0)[1]), sdlg._text.text.left(40))
	sdlg.choose(0)
	var all_replied := true
	for beat: String in Story.REPLIES:
		var opts: Array = Story._script(beat).options
		for i in opts.size():
			if Story.reply_for(beat, i).is_empty() != (beat == "ledger" and i == 2):
				all_replied = false
	check("every story choice gets a reply (but walking away)", all_replied and not sdlg.visible)
	Economy.earn(100, "test")
	var sc0: int = Economy.cash
	check("walking away from the Broker changes nothing", not Story.answer("ledger", 2) and not Story.done("ledger"))
	check("pay the Broker for the ledger", Story.answer("ledger", 0) and Economy.cash == sc0 - Story.BROKER_FEE)
	check("act II isn't over without Pike", Story.act() == 2 and Story.beat_for("jonah_pike") == "")
	Bounties.completed["story_test_b"] = "alive"
	check("Jonah Pike's offer: partners", Story.beat_for("jonah_pike") == "pike" and Story.answer("pike", 0))
	check("act III: No Clean Hands", Story.act() == 3 and Story.beat_for("marshal_elias_ward") == "ward" and Story.beat_for("mara_bell") == "")
	check("side with Ward", Story.answer("ward", 0))
	check("then Crow's letter, kept", Story.beat_for("mara_bell") == "crow_letter" and Story.answer("crow_letter", 2) and Story.flag("side") == 3)
	check("act IV: The Red Creek Job", Story.act() == 4 and Story.beat_for("evelyn_ward") == "job")
	check("the journal says where to go", "station" in Story.objective())
	var sc1: int = Economy.cash
	check("guard the train and sell the schedule", Story.answer("job", 2) and Economy.cash == sc1 + Story.JOB_PAY + Story.CUT / 2)
	check("act V: Wanted - Crow's poster is up", Story.act() == 5 and Bounties.available().any(func(b: BountyData) -> bool: return b.id == "silas_crow"))
	check("no last choice yet: both sides played reads as free agents", Factions.ending() == "free")
	Bounties.travel_chance = 0.0
	check("partner Pike gives the lead", Bounties.accept("silas_crow") and Bounties.lead != Vector3.INF)
	var crow: Node3D = Bounties.target
	Bounties.surrender()
	check("Crow gives up", crow.get_meta("surrendered", false))
	Bounties._capture_pressed()
	check("the last choice", sdlg.visible)
	var sc2: int = Economy.cash
	sdlg.choose(3)
	check("DOUBLE-CROSS: take the gold", Factions.ending() == "double_cross" and Bounties.completed.get("silas_crow") == "double_crossed"
		and Bounties.active == null and Economy.cash == sc2 + Story.CROW_GOLD)
	check("all four endings exist", ["law", "outlaw", "free", "double_cross"].all(func(k: String) -> bool: return Factions.ENDINGS.has(k)))
	Story.reset()
	Bounties.completed = done_before

	# Last Train (GDD §16): the target rides the walkable passenger coach
	if Bounties.active:
		Bounties.abandon()
	Progression.add_reputation(maxi(0, 500 - Progression.reputation))  # the high-risk posters need a name (GDD §8)
	check("accept Last Train", Bounties.accept("last_train"))
	var vance: Node3D = Bounties.target
	var coach: AnimatableBody3D = town.train.coach()
	check("Vance rides the coach with two guns", vance.get_parent() == coach and Bounties.gang.size() == 2 and vance.state == "scripted")
	town.train.state = "running"
	town.train._wait = 0.0
	var vpos: Vector3 = vance.global_position
	await secs(1.0)
	check("he moves with the train, the compass follows", vance.global_position.distance_to(vpos) > 1.5 and Bounties.lead.distance_to(vance.global_position) < 2.0,
		"%.1f" % vance.global_position.distance_to(vpos))
	player.global_position = coach.global_transform * Vector3(0, 0.8, -3.4)
	player.reset_physics_interpolation()
	await secs(0.8)
	var inside: Vector3 = coach.global_transform.affine_inverse() * player.global_position
	check("you can stand in the coach as it rolls", inside.y > 0.5 and inside.y < 1.6 and absf(inside.x) < 1.2 and absf(inside.z) < 4.3, str(inside))
	var train_dlg: Node = get_tree().get_first_node_in_group("choice_dialog")
	check("he calls you out: a duel on the train (GDD §5)", Bounties._train_called and train_dlg.visible)
	train_dlg.choose(1)  # no: shoot it out with the lot of them
	await secs(0.6)
	check("turn him down: the passengers go for their guns", vance.state == "attack", vance.state)
	Bounties.abandon()
	await frames(2)
	Bounties.completed.erase("last_train")
	if Bounties.accept("last_train"):
		var vance2: Node3D = Bounties.target
		var coach2: AnimatableBody3D = town.train.coach()
		player.global_position = coach2.global_transform * Vector3(0, 0.8, -3.4)
		player.reset_physics_interpolation()
		await secs(0.8)
		var dlg2: Node = get_tree().get_first_node_in_group("choice_dialog")
		if dlg2.visible:
			dlg2.choose(0)  # face him
		var dt0 := Time.get_ticks_msec()
		while Bounties.duel.phase != Duel.Phase.DRAW and Time.get_ticks_msec() - dt0 < 6000:
			await get_tree().process_frame
		Bounties.duel.player_shoots()
		await frames(2)
		check("face him on the train and outdraw him: winged, alive, yours", vance2.get_meta("surrendered", false) and not vance2.is_dead(),
			"phase %d, state %s" % [Bounties.duel.phase, vance2.state])
		Bounties.abandon()
	player.health.health = player.health.max_health
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()

	# Red Creek talks back (GDD §3, §17): the act, your choices, your fame, your poster
	if Bounties.active:
		Bounties.abandon()
	var talk_mara: Node = NpcDirector.find_npc("mara_bell")
	var talk_pete: Node = NpcDirector.find_npc("old_pete", true)  # (lines only: an earlier test may have left him lying down)
	var act_was: int = Story.flag("act")
	var rep_was: int = Progression.reputation
	Story.set_flag("act", 4)
	talk_mara.set_behavior("routine")  # (calm: not still ducking from an earlier test's gunfire)
	var mara_said: String = talk_mara.dialogue_line()
	check("Mara talks about where the story is (act IV: the train job)", mara_said in TownTalk.BY_ACT["mara_bell"][4], mara_said)
	Story.set_flag("act", 1)
	check("...and it changes with the act", TownTalk.lines_for(talk_mara).has(TownTalk.BY_ACT["mara_bell"][1][0]) and not TownTalk.lines_for(talk_mara).has(TownTalk.BY_ACT["mara_bell"][4][0]))
	var pike_was: int = Story.flag("pike")
	Story.set_flag("pike", 2)
	check("Pike remembers you turned him down", TownTalk.lines_for(NpcDirector.find_npc("jonah_pike")).has(TownTalk.BY_FLAG["jonah_pike"][1][2]))
	Story.set_flag("pike", pike_was)
	Progression.add_reputation(1000 - Progression.reputation)
	check("a Legend gets asked for an autograph", TownTalk.lines_for(talk_pete).has(TownTalk.FAME[4][0]),
		"rep %d tier %d id %s: %s" % [Progression.reputation, Fame.tier(), str(talk_pete.get("npc_id")), str(TownTalk.lines_for(talk_pete))])
	Progression.add_reputation(rep_was - Progression.reputation)
	check("the story's people don't fuss about your fame", not TownTalk.lines_for(talk_mara).has(TownTalk.FAME[0][0]))
	Bounties.modifier_chance = 0.0
	Bounties.completed.erase("horse_thief")
	var gossip_on := Bounties.accept("horse_thief")
	check("(a poster for the gossip)", gossip_on, "%s %s" % [Bounties.active.id if Bounties.active else "none", Bounties.status])
	if gossip_on:
		Bounties.apply_modifier("wounded")
		var gossip := TownTalk.lines_for(talk_pete)
		check("Old Pete has gossip about your man and his wound", gossip.size() >= 2 and gossip[0].contains(Bounties.active.target_name)
			and gossip[0] == TownTalk.BY_MODIFIER["wounded"] % Bounties.active.target_name, str(gossip))
		Bounties.abandon()
	Bounties.completed.erase("horse_thief")
	Story.set_flag("act", act_was)

	# The Wrong Man (GDD §16): bring him in, or believe him
	if Bounties.active:
		Bounties.abandon()
	Bounties.travel_chance = 0.0
	check("accept The Wrong Man", Bounties.accept("wrong_man") and Bounties.gang.is_empty())
	Bounties.surrender()
	Bounties._capture_pressed()
	var wdlg: Node = get_tree().get_first_node_in_group("choice_dialog")
	check("he swears he was framed", wdlg.visible)
	var honour_w: int = Bounties.honor
	wdlg.choose(1)
	check("let him go: honour, a clue, no pay", Bounties.completed.get("wrong_man") == "cleared" and Bounties.honor == honour_w + 2 and Story.flag("clue_ring") == 1)
	Story.set_flag("clue_ring", 0)
	Bounties.honor = honour_w

	# Gang Leader (GDD §5): hostage miners at the silver mine
	check("accept the Gang Leader", Bounties.accept("gang_leader") and Bounties.hostages.size() == 2 and Bounties.hostages_tied().size() == 2 and Bounties.gang.size() == 3)
	var miner0: Node3D = Bounties.hostages[0]
	check("miners kneel by the mine, tied", miner0.pose == "cower" and miner0.global_position.distance_to((town.get_node("SilverMine") as Node3D).global_position) < 8.0
		and (miner0.get_node("CutLoose") as CallbackInteractable).enabled)
	check("cut one loose", Bounties.free_hostage(miner0) and Bounties.hostages_tied().size() == 1)
	Bounties.gang[0].engage(player)  # spotted
	var th := Time.get_ticks_msec()
	while not Bounties.hostages_tied().is_empty() and Time.get_ticks_msec() - th < 9000:
		await frames(5)
	check("spotted: the gang shoots a tied miner", Bounties.hostages_tied().is_empty() and Bounties.hostages[1].is_dead())
	var ike: Node3D = Bounties.target
	Combat.hit(ike, 9999, {"source": player, "headshot": true})
	await frames(2)
	Bounties.take_proof()
	var base_pay: int = roundi(Bounties.active.dead_reward() * (1.0 + HunterCamp.reward_bonus()))
	check("one saved, one lost: the pay reflects it", Bounties.claim() == base_pay + Bounties.HOSTAGE_BONUS - Bounties.HOSTAGE_LOSS, str(base_pay))
	Bounties.completed.erase("gang_leader")

	# High Noon (GDD §16): a gunslinger waits on Main Street and calls you out
	check("accept High Noon", Bounties.accept("high_noon") and Bounties.gang.is_empty())
	var deacon: Node3D = Bounties.target
	check("he waits on Main Street", deacon.global_position.distance_to(Vector3(22, 0, 0)) < 2.0, str(deacon.global_position))
	player.global_position = Vector3(10, 0.3, 0)
	player.reset_physics_interpolation()
	var tn := Time.get_ticks_msec()
	while deacon.state != "scripted" and Time.get_ticks_msec() - tn < 3000:
		await frames(3)
	check("High Noon: he calls you out", deacon.state == "scripted" and wdlg.visible)
	wdlg.choose(0)
	check("high noon duel", Bounties.duel.phase == Duel.Phase.STEADY and Bounties.duel.reaction < 0.45)
	tn = Time.get_ticks_msec()
	while Bounties.duel.phase == Duel.Phase.STEADY and Time.get_ticks_msec() - tn < 5000:
		await frames(1)
	Bounties.duel.player_shoots()
	await frames(2)
	check("beat him to the draw", deacon.get_meta("surrendered", false) and not deacon.is_dead())
	Bounties.abandon()
	player.health.health = player.health.max_health

	# The Golden Caravan (GDD §16): escort the gold coach, then a second run robbing it
	WorldEvents.reset()
	var gc: WorldEvent = WorldEvents.start("caravan", 3)
	check("the gold coach sets out", gc != null and is_instance_valid(gc.coach) and gc.coach.driver != null)
	if gc:
		var c0p: Vector3 = gc.coach.global_position
		await secs(1.0)
		check("it rolls toward town", gc.coach.global_position.distance_to(c0p) > 2.5 and gc.coach.driver.get_parent() == gc.coach and gc.coach.driver.position.y > 1.5, str(gc.coach.driver.position))
		gc.coach.global_position = gc.coach.route[0].lerp(c0p, 0.45)  # skip ahead to the ambush stretch
		player.global_position = gc.coach.global_position + Vector3(0, 0.5, 6)
		player.reset_physics_interpolation()
		await secs(0.5)
		check("road agents stop the coach", gc.bandits.size() == 3 and gc.coach.held)
		for b in gc.bandits:
			Combat.hit(b, 9999, {"source": player})
		await secs(0.5)
		check("bandits down: the coach drives on", not gc.coach.held and gc.outcome == "")
		var ce: int = Economy.cash
		gc.coach.global_position = gc.coach.route[1] + Vector3(0, 0, 3)
		gc.coach.route_index = 1
		await secs(1.5)
		check("escorted to the bank: the bank pays", gc.outcome == "escorted" and Economy.cash == ce + gc.ESCORT_PAY, gc.outcome)
	WorldEvents.reset()
	var gc2: WorldEvent = WorldEvents.start("caravan", 4)
	if gc2:
		var cr: int = Economy.cash
		var law_r: int = Factions.standing(Factions.LAW)
		check("rob the strongbox", gc2.coach.rob(player) and gc2.outcome == "robbed" and Economy.cash == cr + gc2.coach.loot and Factions.standing(Factions.LAW) < law_r)
		Factions.change(Factions.LAW, law_r - Factions.standing(Factions.LAW))
		Bounties.honor += 2
	WorldEvents.reset()
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()

	# Horse race (GDD §7 live bets): back a runner, the race is run for real
	WorldEvents.reset()
	player.global_position = Vector3(50, 0.3, 4)
	player.reset_physics_interpolation()
	var hr: WorldEvent = WorldEvents.start("race", 11)
	check("horses line up for a race", hr != null and hr.horses.size() == 3 and hr.horses.all(func(h: Horse) -> bool: return h.puppet))
	if hr:
		await secs(0.5)
		var rdlg: Node = get_tree().get_first_node_in_group("choice_dialog")
		check("the bookie takes bets on the race", rdlg.visible)
		var hr0: int = Economy.cash
		rdlg.choose(0)  # $10 on Lightning
		check("bet on Lightning", hr.backed == 0 and Economy.cash == hr0 - 10)
		var trc := Time.get_ticks_msec()
		while hr.outcome == "" and Time.get_ticks_msec() - trc < 30000:
			await frames(5)
		check("the race is run and settled", hr.outcome in ["won", "lost"] and hr.winner >= 0 and hr.dist[hr.winner] >= hr.START.distance_to(hr.FINISH) - 0.01,
			"%s %s" % [hr.outcome, hr.dist])
		check("paid at the odds (or lost)", Economy.cash == (hr0 - 10 + roundi(10 * hr.pays[0]) if hr.outcome == "won" else hr0 - 10))
	WorldEvents.reset()
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()

	# Betting on a street duel (GDD §7 live bets)
	WorldEvents.reset()
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()
	for n in get_tree().get_nodes_in_group("npcs"):  # the earlier gunfights are over: town calms down
		if not n.is_dead() and not n.has_meta("bounty"):
			n.threat = null
			n.set_behavior("routine")
	await frames(2)
	var sd: WorldEvent = WorldEvents.start("duel", 7)
	var npc_dbg := ""
	for n in get_tree().get_nodes_in_group("npcs"):
		npc_dbg += "%s/%d/%s/%d " % [n.npc_name, n.profile.role, n.state, roundi(n.global_position.distance_to(player.global_position))]
	check("a street duel starts in Red Creek", sd != null and sd.a != null and sd.b != null, npc_dbg if sd == null else "")
	if sd:
		sd.a.global_position = player.global_position + Vector3(-3, 0, 4)
		sd.b.global_position = player.global_position + Vector3(3, 0, 4)
		await secs(0.5)
		var bet_dialog: Node = get_tree().get_first_node_in_group("choice_dialog")
		check("the bookie offers odds when you're close", bet_dialog.visible and sd.pays_a < sd.pays_b)
		var cash0: int = Economy.cash
		bet_dialog.choose(4)  # $25 on the underdog
		check("bet placed", sd.backed == sd.b and Economy.cash == cash0 - 25)
		var td := Time.get_ticks_msec()
		while sd.outcome == "" and Time.get_ticks_msec() - td < 25000:
			await frames(5)
		var paid: int = roundi(25 * sd.pays_b)
		check("the duel is drawn and settled", sd.outcome in ["won", "lost"] and sd.winner != null, sd.outcome)
		check("bet paid at the odds (or lost)", Economy.cash == (cash0 - 25 + paid if sd.outcome == "won" else cash0 - 25), "%s %d %s" % [sd.outcome, Economy.cash - cash0,
			Economy.history.slice(-4).map(func(t: Dictionary) -> String: return "%s:%s" % [t.get("amount"), t.get("reason")])])
		check("nobody dies in a street duel", is_instance_valid(sd.a) and is_instance_valid(sd.b) and not sd.a.is_dead() and not sd.b.is_dead(),
			"%s %s" % [sd.a.health.health if is_instance_valid(sd.a) else -1, sd.b.health.health if is_instance_valid(sd.b) else -1])
	WorldEvents.reset()

	# GDD §12 events: ambush on the trail, bank robbery, rival hunters, a secret offer
	WorldEvents.reset()
	player.health.health = player.health.max_health
	player.global_position = Vector3(20, 0.3, 95)  # out on the south trail
	player.reset_physics_interpolation()
	await frames(2)
	var am: WorldEvent = WorldEvents.start("ambush", 21)
	check("road agents ambush you on the trail", am != null and am.gang.size() >= 2 and am.gang.all(func(ag: Node3D) -> bool: return ag.state == "attack"))
	if am:
		var am0: int = Economy.cash
		for agent_ in am.gang:
			Combat.hit(agent_, 9999, {"source": player})
		await secs(0.4)
		check("ambush beaten: their pockets are yours", am.outcome == "survived" and Economy.cash == am0 + am.loot and am.loot > 0, am.outcome)
	WorldEvents.reset()
	player.global_position = Vector3(-10, 0.3, 6)
	player.reset_physics_interpolation()
	await frames(2)
	var rb: WorldEvent = WorldEvents.start("robbery", 22)
	check("robbers run from the bank", rb != null and rb.robbers.size() >= 3 and rb.robbers.all(func(r: Node3D) -> bool: return r.state == "travel"), str(rb.robbers.map(func(r: Node3D) -> String: return r.state)) if rb else "")
	if rb:
		var rb0: Vector3 = rb.robbers[0].global_position
		await secs(1.0)
		check("they head for the west trail", rb.robbers[0].global_position.x < rb0.x - 2.0, str(rb.robbers[0].global_position))
		var rb_cash: int = Economy.cash
		for r in rb.robbers.slice(0, rb.robbers.size() - 1):
			Combat.hit(r, 9999, {"source": player})
		var last_r: Node3D = rb.robbers[-1]
		last_r.global_position = rb.BANK + Vector3(-rb.GONE - 5.0, 0, 0)  # the last one makes it out of town
		await secs(0.5)
		var stopped_n: int = rb.robbers.size() - 1
		check("stopped all but one: the bank pays per robber", rb.outcome == "stopped" and Economy.cash == rb_cash + stopped_n * rb.SHARE, "%s %d" % [rb.outcome, Economy.cash - rb_cash])
	WorldEvents.reset()

	# Horse thief (GDD §12): one of Eli's horses gallops off; lasso him out of the saddle
	player.global_position = Vector3(26, 0.2, 12)
	player.reset_physics_interpolation()
	await frames(2)
	var ht: WorldEvent = WorldEvents.start("theft", 24)
	check("a thief rides off on a stable horse", ht != null and is_instance_valid(ht.thief) and ht.thief.has_node("Mount"))
	if ht:
		var stolen: Horse = ht.horse
		var stall: Vector3 = ht._stall.origin  # (he is already in the saddle: the horse moved under him)
		var t0: Vector3 = ht.thief.global_position
		var ride_t := 0.0
		while ride_t < 6.0 and ht.thief.global_position.distance_to(t0) < 8.0:  # (from behind the stables he has to go round)
			await secs(0.2)
			ride_t += 0.2
		check("he gets clear at a gallop", ht.thief.global_position.distance_to(t0) >= 8.0, "%.1f m in %.1f s from %s" % [ht.thief.global_position.distance_to(t0), ride_t, t0])
		var ht_cash: int = Economy.cash
		ht.thief.set_behavior("scripted")  # what the lasso does to a rider
		await secs(0.3)
		check("yanked off: Eli pays", ht.outcome == "stopped" and Economy.cash == ht_cash + ht.REWARD, "%s %d" % [ht.outcome, Economy.cash - ht_cash])
		check("and the horse is back in its stall", stolen.global_position.distance_to(stall) < 0.5 and stolen.get_parent().name == "Horses" and not stolen.puppet
			and stolen.name == stolen.horse_name, "%s %s %.1f m" % [stolen.get_parent().name, stolen.name, stolen.global_position.distance_to(stall)])
	WorldEvents.reset()

	# Saloon lamps (GDD §11: shoot a lamp and a fight breaks out) and the brawl
	var saloon := town.get_node("Saloon") as Node3D
	player.global_position = saloon.to_global(Vector3(0, 0.3, 3.5))
	player.reset_physics_interpolation()
	await frames(3)
	var lamp: SaloonLamp = town.get_node("Saloon/Interior/Lamp0")
	var brawl_cash: int = Economy.cash
	Combat.hit(lamp, 30, {"source": player})
	await frames(2)
	check("a shot lamp comes down", lamp.broken and lamp.collision_layer == 0)
	var br: WorldEvent = null
	for e in WorldEvents.active:
		if e.id == "brawl":
			br = e
	check("and the saloon starts swinging", br != null and br.brawlers.size() == 4 and br.cause == player, str(WorldEvents.active.map(func(e: WorldEvent) -> String: return e.id)))
	if br:
		await secs(1.0)
		var styles: Array = br.brawlers.map(func(b: Node3D) -> String: return "%s:%s" % [b.state, b.combat_override])
		check("fists, not guns", br.brawlers.all(func(b: Node3D) -> bool: return b.combat_override == NpcProfile.Combat.MELEE)
			and br.brawlers.filter(func(b: Node3D) -> bool: return b.state == "attack").size() >= 3, str(styles))
		check("the first one comes for whoever shot the lamp", br.brawlers[0].threat == player)
		var law_before := get_tree().get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return n.profile.responder and n.threat == player).size()
		for b in br.brawlers:
			Combat.hit(b, 999, {"source": player})
		await frames(3)
		check("floor all four: Kitty pays $40, less $5 for the lamp", br.outcome == "won" and Economy.cash == brawl_cash + 4 * br.PER_KO - br.LAMP_BILL,
			"%s %d" % [br.outcome, Economy.cash - brawl_cash])
		var law_after := get_tree().get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return n.profile.responder and n.threat == player).size()
		check("and the law doesn't mind a fistfight", law_after <= law_before, "%d -> %d" % [law_before, law_after])
	await secs(1.5)
	check("the light over that table is out", lamp.light.light_energy < 0.05, "%.2f" % lamp.light.light_energy)
	lamp.fix()
	check("Kitty hangs a new lamp", not lamp.broken and lamp.collision_layer == SaloonLamp.LAYER and lamp.light.light_energy > 1.0)
	WorldEvents.reset()
	Bounties.travel_chance = 0.0
	if Bounties.active:
		Bounties.abandon()
	Bounties.completed.erase("card_shark")
	check("rivals: take a poster", Bounties.accept("card_shark"))
	var rv: WorldEvent = WorldEvents.start("rivals", 23)
	check("the Cobb brothers go after your target", rv != null and rv.rivals.size() == 2 and rv.poster.id == "card_shark")
	if rv:
		await secs(0.3)
		check("they saddle up first", not rv._riding and rv.rivals[0].state == "scripted")
		rv._t = rv.SADDLE_UP
		await secs(0.5)
		check("then ride for the hideout", rv._riding and rv.rivals[0].state == "travel" and rv.rivals[0].pose == "ride")
		rv.rivals[0].global_position = Bounties.target.global_position + Vector3(3, 0.3, 0)
		await secs(0.5)
		check("they get there first: the poster's gone", rv.outcome == "lost" and Bounties.active == null and Bounties.completed.get("card_shark", "") == "rivals", rv.outcome)
	Bounties.completed.erase("card_shark")
	WorldEvents.reset()
	player.global_position = Vector3(-40, 0.3, 40)
	player.reset_physics_interpolation()
	check("patience: take a poster and leave it", Bounties.accept("card_shark"))
	var first_hideout: String = Bounties.hideout
	Bounties.waited = Bounties.PATIENCE
	await secs(0.6)
	check("left waiting too long, the target moves on", Bounties.hideout != first_hideout and Bounties.target.state == "travel", "%s -> %s" % [first_hideout, Bounties.hideout])
	Bounties.abandon()
	Bounties.completed.erase("card_shark")
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()
	await frames(2)
	check("secret posters stay off the board", not Bounties.available().any(func(b: BountyData) -> bool: return b.secret) and not Bounties.accept("undertaker"))
	var so: WorldEvent = WorldEvents.start("secret", 24)
	check("a stranger has a secret offer", so != null and so.poster.secret and is_instance_valid(so.stranger))
	if so:
		var tso := Time.get_ticks_msec()
		while not so._asked and Time.get_ticks_msec() - tso < 12000:
			await frames(5)
		var offer_dlg: Node = get_tree().get_first_node_in_group("choice_dialog")
		check("he walks up and names his price", so._asked and offer_dlg.visible)
		var secret_cash: int = Economy.cash
		offer_dlg.choose(0)
		check("pay: a new poster only you know about", so.outcome == "bought" and Economy.cash == secret_cash - so.PRICE and so.poster in Bounties.available())
		Story.set_flag("secret_" + so.poster.id, 0)
	WorldEvents.reset()

	check("music stings: bounty in, and a cue per kind of target", Sfx.has_sound("bounty_sting") and Sfx.get_stream("bounty_sting").get_length() > 2.0
		and ["steady", "scared", "smart", "aggressive"].all(func(t: String) -> bool: return Sfx.has_sound("cue_" + t)))
	# High stakes (GDD gambling & risk: weapon, health, inventory, a future mission)
	WorldEvents.reset()
	player.global_position = (town.get_node("Saloon") as Node3D).global_position + Vector3(0, 0.3, 6)
	player.reset_physics_interpolation()
	player.health.health = player.health.max_health
	await frames(2)
	var stake_gun := load("res://data/items/revolver.tres") as ItemData
	PlayerInventory.add_item(stake_gun, 1)
	var stake_kinds := {}
	for seed_ in range(30, 70):
		WorldEvents.reset()
		var hs_try: WorldEvent = WorldEvents.start("stakes", seed_)
		if hs_try:
			stake_kinds[hs_try.kind] = seed_
	WorldEvents.reset()
	check("Lou plays for guns, blood, goods or your next bounty", stake_kinds.size() >= 3, str(stake_kinds.keys()))
	if stake_kinds.has("blood"):
		var hs: WorldEvent = WorldEvents.start("stakes", stake_kinds.blood)
		var blood_hp: int = player.health.health
		hs._on_answer(0, 0)  # deal - and lose
		check("lose a blood bet: it costs health, not money", hs.outcome == "lost" and player.health.health == blood_hp - hs.BLOOD)
		WorldEvents.reset()
		player.health.health = player.health.max_health
	if stake_kinds.has("mission"):
		var hm: WorldEvent = WorldEvents.start("stakes", stake_kinds.mission)
		hm._on_answer(0, 0)
		check("lose a future mission: Lou is owed a quarter of the next bounty", hm.outcome == "lost" and Progression.stat("debt_bounty_cut") == hm.MISSION_CUT)
		WorldEvents.reset()
		Bounties.completed.erase("card_shark")
		Bounties.travel_chance = 0.0
		if Bounties.accept("card_shark"):
			Combat.hit(Bounties.target, 9999, {"source": player, "headshot": true})
			await frames(2)
			Bounties.take_proof()
			var lou_full: int = roundi(Bounties.active.dead_reward() * (1.0 + HunterCamp.reward_bonus()))
			check("the next bounty pays Lou his cut", Bounties.claim() == lou_full - roundi(lou_full * 0.25) and Progression.stat("debt_bounty_cut") == 0)
		Bounties.completed.erase("card_shark")
	if stake_kinds.has("gun"):
		var hg: WorldEvent = WorldEvents.start("stakes", stake_kinds.gun)
		var cash_g: int = Economy.cash
		hg._on_answer(0, 1)  # deal - and win
		check("win against Lou: his prize is yours, your gun stays", hg.outcome == "won" and (Economy.cash == cash_g + hg.prize or hg.secret != null) and PlayerInventory.count(hg.item) > 0)
		if hg.secret:
			Story.set_flag("secret_" + hg.secret.id, 0)
	check("cards are named", WorldEvents.KINDS.stakes.card_name(51) == "Ace of Spades")
	PlayerInventory.remove_item(stake_gun, 1)
	WorldEvents.reset()

	# GDD §5 bounty types: Runaway (talk them round), Wanted Alive, High Value (phases)
	WorldEvents.reset()
	if Bounties.active:
		Bounties.abandon()
	Bounties.travel_chance = 0.0
	var pine_cabin: Node3D = town.get_node("PineRidgeCabin")
	check("runaway: Lily's at the Pine Ridge cabin, unarmed", Bounties.accept("runaway") and Bounties.target.global_position.distance_to(pine_cabin.global_position) < 8.0
		and Bounties.target.combat_kind() == NpcProfile.Combat.NONE and Bounties.gang.is_empty())
	var talk_prompt := Bounties.target.get_node_or_null("Capture") as CallbackInteractable
	check("walk up and talk her round", talk_prompt != null and talk_prompt.enabled and talk_prompt.prompt.contains("round"))
	check("the wrong words: she bolts", not Bounties.persuade_answer(Bounties.active, 1) and Bounties.target.get_meta("fleeing", false))
	Bounties.abandon()
	await frames(2)
	Bounties.accept("runaway")
	check("the right words: she comes quietly", Bounties.persuade_answer(Bounties.active, 0) and Bounties.target.get_meta("surrendered", false))
	Bounties.abandon()
	var alive_only: BountyData = Bounties.find("professor")
	check("wanted alive: dead pays nothing", alive_only.dead_reward() == 0 and alive_only.alive_reward() > 0)
	Bounties.abandon()
	# ...so lay him out with an ax handle (GDD §5 Wanted Alive: "lasso, stun, ambush")
	var handle := WeaponData.for_item(load("res://data/items/ax_handle.tres"))
	check("Gus sells an ax handle that stuns", handle != null and handle.stuns and handle.is_melee()
		and NpcDirector.find_npc("gus_the_gunsmith").shop.entries.any(func(e: Resource) -> bool: return e.item.id == "ax_handle"))
	Bounties.completed.erase("professor")
	if Bounties.accept("professor"):
		var prof: Node3D = Bounties.target
		await frames(2)
		Combat.hit(prof, prof.health.health + 50, {"source": player, "weapon": handle, "stun": true})
		await frames(2)
		check("the killing blow from an ax handle lays him out alive", not prof.is_dead() and prof.get_meta("stunned", false)
			and prof.get_meta("surrendered", false) and Bounties.status == "hunting", "%s hp %d" % [Bounties.status, prof.health.health])
		Bounties.hogtie()
		await frames(2)
		check("hogtied while he's seeing stars: alive pays full", Bounties.status == "captured", Bounties.status)
		Bounties.abandon()
	Bounties.completed.erase("professor")
	if Bounties.accept("professor"):
		Combat.hit(Bounties.target, Bounties.target.health.health + 50, {"source": player})
		await frames(2)
		check("a bullet still kills him (and pays nothing)", Bounties.status == "dead")
		Bounties.abandon()
	Bounties.completed.erase("professor")
	# GDD §16 The Card Shark: he deals at Mara's poker table; his gang waits at the camp
	var poker_table: Node3D = town.get_node("Saloon/Interior/Tables/PokerTable")
	Bounties.completed.erase("saloon_shark")
	check("The Card Shark poster ($350)", Bounties.find("saloon_shark") != null and Bounties.find("saloon_shark").reward == 350)
	if Bounties.accept("saloon_shark"):
		var lou: Node3D = Bounties.target
		var cs: CardShark = lou.get_node_or_null("CardShark")
		await frames(3)
		check("he deals at the poker table, his gang waits at the camp", cs != null and lou.global_position.distance_to(poker_table.global_position) < 2.5
			and Bounties.gang.size() == 2 and Bounties.gang.all(func(g: Node3D) -> bool: return g.global_position.distance_to(poker_table.global_position) > 60.0),
			"%.1f m, gang %d" % [lou.global_position.distance_to(poker_table.global_position), Bounties.gang.size()])
		var sit := Interactable.find_on(lou)
		check("E on him: sit down with him", sit is CallbackInteractable and sit.enabled and sit.prompt.contains("Sit down"))
		player.global_position = lou.global_position + Vector3(1.5, 0.3, 0)
		player.reset_physics_interpolation()
		await frames(2)
		cs.palm()
		check("you see him palm a card and call it: he folds", cs.accuse() and lou.get_meta("surrendered", false) and not lou.is_dead())
		Bounties.abandon()
	Bounties.completed.erase("saloon_shark")
	if Bounties.accept("saloon_shark"):
		var lou2: Node3D = Bounties.target
		var cs2: CardShark = lou2.get_node("CardShark")
		cs2.rng.seed = 7
		Economy.earn(200, "test")
		var hands := []
		var hands_ok := true
		for i in 6:
			if lou2.get_meta("surrendered", false):
				break
			var before_hand: int = Economy.cash
			var r := cs2.play_hand()
			hands.append(r)
			hands_ok = hands_ok and ((r == "won" and Economy.cash == before_hand + CardShark.STAKE and lou2.get_meta("surrendered", false))
				or (r == "lost" and Economy.cash == before_hand - CardShark.STAKE and not lou2.get_meta("surrendered", false)))
		check("a hand for $25: win and he folds, lose and you're $25 down", hands_ok and not hands.is_empty(), str(hands))
		Bounties.abandon()
	Bounties.completed.erase("saloon_shark")
	if Bounties.accept("saloon_shark"):
		var lou3: Node3D = Bounties.target
		var cs3: CardShark = lou3.get_node("CardShark")
		var across: Vector3 = poker_table.global_position - lou3.global_position  # sit across the table from him, out of his way
		across.y = 0.0
		player.global_position = poker_table.global_position + across.normalized() * 1.7 + Vector3(0, 0.3, 0)
		player.reset_physics_interpolation()
		await frames(2)
		check("call him a cheat with no proof: he walks out, to his gang", not cs3.accuse() and cs3.leaving and lou3.state == "travel"
			and Bounties.lead.distance_to(cs3.camp_home) < 31.0, "%s %s %s lead %s camp %s" % [cs3.caught_in_the_act(), cs3.leaving, lou3.state, Bounties.lead, cs3.camp_home])
		player.global_position = Vector3(0, 0.3, 10)  # step back out into the street to watch him go
		player.reset_physics_interpolation()
		var walk_t := Time.get_ticks_msec()
		while lou3.global_position.distance_to(poker_table.global_position) <= 4.0 and Time.get_ticks_msec() - walk_t < 8000:
			await frames(5)
		check("follow him: he's on his way out", lou3.global_position.distance_to(poker_table.global_position) > 4.0,
			"%.1f m, %s, wp %d/%d %s, at %s, v %s, pose %s" % [lou3.global_position.distance_to(poker_table.global_position), lou3.state, lou3.route_index, lou3.route.size(),
			str(lou3.route), str(lou3.global_position), str(lou3.velocity), str(lou3.get("pose"))]
			+ " threat %s" % (str(lou3.threat.get("npc_name")) + " " + str(lou3.threat.get("state")) + " " + str(lou3.threat.global_position) if is_instance_valid(lou3.threat) else "none")
			+ " hp %d/%d" % [lou3.health.health, lou3.health.max_health])
		Bounties.abandon()
	Bounties.completed.erase("saloon_shark")

	# GDD §5 Thief: "interrogate". A caught thief gives up where he buried the loot
	Bounties.completed.erase("horse_thief")
	if Bounties.accept("horse_thief"):
		Bounties.surrender()
		Bounties._capture_pressed()
		var idlg: Node = get_tree().get_first_node_in_group("choice_dialog")
		check("E on a caught thief: hogtie him, or ask where the loot is", idlg.visible)
		idlg.choose(1)
		var loot: Node3D = Bounties.stash
		check("he talks: the loot's buried near his camp, on the compass", is_instance_valid(loot) and loot.global_position.distance_to(Bounties.target.home) < 30.0
			and Bounties.lead.distance_to(loot.global_position) < 5.0)
		var loot_cash: int = Economy.cash
		Interactable.find_on(loot).interact(player.get_node("Head/Camera3D/Interactor"))
		await frames(2)
		check("dig it up: its owners pay a share", Economy.cash == loot_cash + roundi(Bounties.active.reward * Bounties.LOOT_SHARE) and not is_instance_valid(loot))
		Bounties._capture_pressed()
		await frames(1)
		check("then hogtie him as usual", Bounties.status == "captured", Bounties.status)
		Bounties.abandon()
	Bounties.completed.erase("horse_thief")

	# GDD §22 "personalities + modifiers + events", §5 "a possible twist"
	Bounties.modifier_chance = 1.0
	Bounties.twist_chance = 1.0
	if Bounties.accept("horse_thief"):
		check("a hunt rolls a modifier and a twist (GDD §22, §5)", Bounties.MODIFIERS.has(Bounties.modifier) and Bounties.twist in Bounties.TWISTS,
			"%s / %s" % [Bounties.modifier, Bounties.twist])
		Bounties.abandon()
	Bounties.modifier_chance = 0.0
	Bounties.twist_chance = 0.0
	if Bounties.accept("horse_thief"):
		check("no roll: a plain hunt", Bounties.modifier == "" and Bounties.twist == "" and Bounties.reward_bonus == 0)
		var thief: Node3D = Bounties.target
		var hp_full: int = thief.health.max_health
		var gang_n: int = Bounties.gang.size()
		Bounties.apply_modifier("wounded")
		check("wounded: less health, slower", thief.health.max_health < hp_full and thief.speed_mult < 1.0)
		Bounties.apply_modifier("hired_guns")
		check("hired guns: one more gun at his side", Bounties.gang.size() == gang_n + 1)
		var dmg0: int = WesternBarks.profile("criminal").damage
		Bounties.apply_modifier("armed")
		check("armed to the teeth: he hits harder, the poster pays more", thief.profile.damage > dmg0 and Bounties.reward_bonus == roundi(Bounties.active.reward * 0.2)
			and WesternBarks.profile("criminal").damage == dmg0, "%d vs %d" % [thief.profile.damage, dmg0])
		var bonus0: int = Bounties.reward_bonus
		Bounties.twist = "raise"
		Bounties.fire_twist()
		check("twist: the poster goes up mid-hunt", Bounties.reward_bonus == bonus0 + roundi(Bounties.active.reward * 0.25) and Bounties.twist == "")
		var expect := roundi((Bounties.active.reward + Bounties.reward_bonus) * (1.0 + HunterCamp.reward_bonus()))
		Bounties.surrender()
		Bounties.hogtie()
		var paid_mod := Bounties.claim()
		check("the bonus is paid at the sheriff's", paid_mod >= expect - 1 or Progression.stat("debt_bounty_cut") > 0, "%d vs %d" % [paid_mod, expect])
	Bounties.completed.erase("horse_thief")
	# GDD §7 drinking: the body sways and hiccups (third person; partners see it too, coop_test)
	player.third_person = true
	player.drink(0.9, 0)
	player._hic = 0.0
	var sway := 0.0
	var hiccuped := false
	var sway_t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - sway_t < 1200:
		await get_tree().process_frame
		sway = maxf(sway, absf(player.stagger))
		hiccuped = hiccuped or player.avatar.get_children().any(func(n: Node) -> bool: return n is Label3D and n.text == tr("*hic*"))
	check("drunk: he sways and hiccups (GDD §7)", sway > 0.03 and hiccuped, "%.2f, %s" % [sway, hiccuped])
	player.drunk = 0.0

	# GDD §5 Thief: "lure". Fool's gold within sight of the hideout draws a greedy target out
	check("Abe sells fool's gold; the horse thief is greedy", Bounties.find("horse_thief").greedy and not Bounties.find("card_shark").greedy
		and NpcDirector.find_npc("abe_the_storekeep").shop.entries.any(func(e: Resource) -> bool: return e.item.id == "bait"))
	Bounties.completed.erase("horse_thief")
	if Bounties.accept("horse_thief"):
		var greedy_one: Node3D = Bounties.target
		await frames(3)
		var lure_dir := Vector3(1, 0, 0)
		var bait := Bait.new()
		town.add_child(bait)
		bait.global_position = greedy_one.global_position + lure_dir * 14.0
		player.global_position = bait.global_position + lure_dir * 16.0 + Vector3(0, 0.3, 0)
		player.reset_physics_interpolation()
		var tb := Time.get_ticks_msec()
		while is_instance_valid(bait) and bait.state != "counting" and Time.get_ticks_msec() - tb < 20000:
			await frames(5)
		check("he walks out to the fool's gold and kneels over it", is_instance_valid(bait) and bait.state == "counting"
			and greedy_one.global_position.distance_to(bait.global_position) < 2.5, "%s %.1f m" % [bait.state if is_instance_valid(bait) else "gone",
			greedy_one.global_position.distance_to(bait.global_position) if is_instance_valid(bait) else -1.0])
		player.global_position = greedy_one.global_position + lure_dir * 2.5 + Vector3(0, 0.3, 0)
		player.reset_physics_interpolation()
		await frames(6)
		check("walk up while he counts it: caught red-handed", greedy_one.get_meta("surrendered", false) and not is_instance_valid(bait))
		Bounties.abandon()
	Bounties.completed.erase("horse_thief")
	var boss_poster: BountyData = Bounties.find("silas_crow")
	var boss_act: int = boss_poster.story_act
	boss_poster.story_act = 0
	check("high value: take Silas Crow's poster", Bounties.accept("silas_crow"))
	var boss_npc: Node3D = Bounties.target
	var boss_gang0: int = Bounties.gang.size()
	var boss_hp: Health = boss_npc.health
	Combat.hit(boss_npc, boss_hp.health - roundi(boss_hp.max_health * 0.45), {"source": player})
	await frames(2)
	check("half hurt: he falls back, patches up and whistles in more guns", Bounties.gang.size() == boss_gang0 + 2 and boss_hp.health > boss_hp.max_health * 0.6
		and not boss_npc.get_meta("surrendered", false), "%d hp, gang %d" % [boss_hp.health, Bounties.gang.size()])
	Combat.hit(boss_npc, boss_hp.health - roundi(boss_hp.max_health * 0.2), {"source": player})
	await frames(2)
	check("badly hurt: he calls you out", boss_npc.state == "scripted" and get_tree().get_first_node_in_group("choice_dialog").visible)
	get_tree().get_first_node_in_group("choice_dialog").close()
	Bounties.abandon()
	boss_poster.story_act = boss_act

	# Fame tiers (GDD §8): titles and unlocks
	var fame0: int = Progression.reputation
	var rel_rep := func(target_fame: int) -> void: Progression.add_reputation(target_fame - Progression.reputation)
	rel_rep.call(0)
	check("fame 0: Nobody, no legendary posters", Fame.title() == "Nobody" and not Bounties.available().any(func(b: BountyData) -> bool: return b.min_fame > 0)
		and not Bounties.accept("ghost_rider"))
	var thunder: Horse = town.get_node("Horses/Thunder")
	check("Thunder won't be hired to a greenhorn", not thunder.take(player) and thunder.rider == null)
	var gus_shop: ShopData = load("res://data/shops/frontier_gunsmith.tres")
	var rifle_entry: ShopEntry = gus_shop.entries.filter(func(e: ShopEntry) -> bool: return e.item.id == "rifle")[0]
	var revolver_entry: ShopEntry = gus_shop.entries.filter(func(e: ShopEntry) -> bool: return e.item.id == "revolver")[0]
	var on_board := func(id: String) -> bool: return Bounties.available().any(func(b: BountyData) -> bool: return b.id == id)
	Bounties.completed.erase("gang_leader")
	Bounties.completed.erase("high_noon")
	check("a Nobody: the revolver, simple posters; no rifle, no gang leader", not gus_shop.locked(revolver_entry) and gus_shop.locked(rifle_entry)
		and gus_shop.purchase(rifle_entry, 1, PlayerInventory) == Economy.Result.LOCKED and not Bounties.available().is_empty()
		and Bounties.available().all(func(b: BountyData) -> bool: return b.min_fame == 0) and not on_board.call("gang_leader"))
	rel_rep.call(50)
	check("fame 50: a Bounty Hunter - Gus sells rifles, bigger posters go up", Fame.title() == "Bounty Hunter" and not gus_shop.locked(rifle_entry)
		and on_board.call("gang_leader") and on_board.call("professor") and not on_board.call("high_noon"))
	var rifle_d := load("res://data/weapons/revolver.tres") as WeaponData
	check("normal reload speed", Fame.reload_mult() == 1.0)
	rel_rep.call(200)
	check("fame 200: Gunslinger - quicker reloads", Fame.title() == "Gunslinger" and Fame.reload_mult() < 1.0 and rifle_d != null)
	var cash_t: int = Economy.cash
	check("Eli hires Thunder to a Gunslinger", thunder.take(player) and thunder.rider == player and Economy.cash == cash_t - 25 and thunder.gallop_speed > 14.0)
	thunder.dismount()
	await frames(2)
	rel_rep.call(500)
	check("fame 500: the high-risk posters go up", on_board.call("high_noon"))
	var honor0: int = Bounties.honor
	Bounties.honor = 3
	var store: ShopData = load("res://data/shops/frontier_store.tres")
	var entry0: ShopEntry = store.entries[0]
	var list_price: int = entry0.price if entry0.price > 0 else entry0.item.value
	check("fame 500 with honour: a Hero, 10% off", Fame.title() == "Hero of Red Creek" and store.price_of(entry0) == maxi(1, roundi(list_price * 0.9)))
	Bounties.honor = -3
	check("fame 500 without: a Notorious Outlaw, fences pay more", Fame.title() == "Notorious Outlaw" and Fame.sell_mult() > 1.0 and store.price_of(entry0) == list_price)
	Bounties.honor = honor0
	var legend_entry: ShopEntry = store.entries.filter(func(e: ShopEntry) -> bool: return e.item.id == "legend_hat")[0]
	check("the Ivory Stetson is a Legend's only", store.locked(legend_entry))
	rel_rep.call(1000)
	check("fame 1000: a Legend - the legendary poster goes up", Fame.title() == "Legend of the West" and Bounties.available().any(func(b: BountyData) -> bool: return b.id == "ghost_rider"))
	Economy.earn(300, "test")
	check("and Abe sells you the Ivory Stetson", store.purchase(legend_entry, 1, PlayerInventory) == Economy.Result.OK)
	player._apply_gear()
	check("you wear it: ivory on your head", player.gear.get("hat") != null and player.gear.hat.id == "legend_hat")
	PlayerInventory.remove_item(legend_entry.item, 1)
	player._apply_gear()
	rel_rep.call(fame0)

	# Lasso tricks (GDD §9: "also traversal/chaos"): yank a rider, rope a loose horse
	WorldEvents.reset()
	player.global_position = Vector3(10, 0.3, 70)
	player.rotation.y = 0.0  # facing -z
	player.pitch = 0.0
	player.reset_physics_interpolation()
	await frames(2)
	var loose := Horse.new()
	loose.horse_name = "Stray"
	town.add_child(loose)
	loose.global_position = player.global_position + Vector3(0, 0, -7)
	loose.reset_physics_interpolation()
	await frames(3)
	player.pitch = atan2(loose.global_position.y + 1.2 - player.aim_origin().y, 7.0)
	await frames(1)
	var rope: Lasso = player.get_node("Lasso")
	rope._cool = 0.0
	check("rope a loose horse: she's yours and comes over", rope.throw() == loose and loose.owner_player == player)
	loose.queue_free()
	var horseman: Node3D = (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	horseman.profile = WesternBarks.profile("criminal")
	horseman.npc_name = "Horseman"
	horseman.npc_id = "test_horseman"
	horseman.stay_home = true
	horseman.respawn_time = 1.0e9
	town.add_child(horseman)
	horseman.global_position = player.global_position + Vector3(0, 0.3, -8)
	horseman.add_to_group("outlaws")
	horseman.set_meta("rides", true)
	horseman.route = PackedVector3Array([player.global_position + Vector3(0, 0, -60)])
	horseman.route_index = 0
	horseman.set_meta("fleeing", true)
	horseman.set_behavior("travel")
	await frames(2)
	check("a rider on the trail", horseman.has_node("Mount") and horseman.pose == "ride")
	horseman.global_position = player.global_position + Vector3(0, 0.3, -7)
	horseman.set_physics_process(false)
	await frames(1)
	player.pitch = atan2(horseman.global_position.y + 1.0 - player.aim_origin().y, 7.0)
	rope._cool = 0.0
	check("rope the rider: yanked out of the saddle", rope.throw() == horseman and not horseman.has_node("Mount") and horseman.pose != "ride"
		and horseman.get_meta("horse").get_parent() != horseman)
	var left_horse: Node3D = horseman.get_meta("horse")
	horseman.queue_free()
	left_horse.queue_free()
	player.pitch = 0.0

	# Weapon & tool wheel (GDD §13)
	var wheel_ui: ToolWheel = get_tree().get_first_node_in_group("tool_wheel")
	PlayerInventory.add_item(load(Dynamite.ITEM) as ItemData, 1)
	var lent_gun: bool = player.weapons.owned().is_empty()
	if lent_gun:
		PlayerInventory.add_item(load("res://data/items/revolver.tres") as ItemData, 1)
	wheel_ui.open()
	var kinds: Array = wheel_ui.slices.map(func(sl: Dictionary) -> String: return sl.kind)
	check("the wheel: holster, your guns and your tools", wheel_ui.visible and kinds[0] == "holster" and "weapon" in kinds and "lasso" in kinds and "dynamite" in kinds, str(kinds))
	var gun_at: int = kinds.find("weapon")
	var slice_angle := TAU / kinds.size() * (gun_at + 0.5)
	wheel_ui.steer(Vector2(sin(slice_angle), -cos(slice_angle)) * 100.0)
	check("push the mouse at a slice to pick it", wheel_ui.choice == gun_at, str(wheel_ui.choice))
	var picked_gun: WeaponData = wheel_ui.slices[gun_at].weapon
	wheel_ui.close(true)
	await frames(2)
	check("let go: that gun comes out", not wheel_ui.visible and player.weapons.current == picked_gun)
	wheel_ui.open()
	wheel_ui.steer(Vector2(0, -100))  # straight up: holster
	wheel_ui.close(true)
	await frames(2)
	check("straight up holsters", player.weapons.current == null)
	PlayerInventory.remove_item(load(Dynamite.ITEM) as ItemData, 1)
	if lent_gun:
		PlayerInventory.remove_item(load("res://data/items/revolver.tres") as ItemData, 1)

	# Map (GDD §13: landmarks, not everything revealed) and pings (§11)
	var far_corner := Vector3(245, 0, 245)
	check("the far desert starts blank on the map", not MapUi.is_seen(far_corner) and MapUi.is_seen(Vector3(5, 0, 5)))
	check("ride out there and it's drawn in", MapUi.reveal(far_corner, MapUi.REVEAL) and MapUi.is_seen(far_corner) and MapUi.explored() > 0.0)
	var map_ui: Node = get_tree().get_first_node_in_group("map_ui")
	check("M opens the territory map", map_ui != null and map_ui.open() and map_ui.visible)
	if map_ui:
		await frames(2)
		check("the map is drawn", map_ui.canvas.size.x > 300.0)
		map_ui.canvas.to_world(map_ui.canvas.to_map(Vector3(40, 0, -60)))
		check("map <-> world", map_ui.canvas.to_world(map_ui.canvas.to_map(Vector3(40, 0, -60))).distance_to(Vector3(40, 0, -60)) < 0.1)
		map_ui.close()
	Pings.ping(Vector3(12, 0, 30))
	await frames(2)
	var my_ping: Dictionary = Pings.pings.values()[0] if Pings.pings.size() == 1 else {}
	check("ping: a beacon for the posse", Pings.pings.size() == 1 and is_instance_valid(my_ping.get("beacon")) and (my_ping.beacon as Node3D).is_inside_tree())
	Pings.ping(Vector3(-20, 0, 30))
	check("one ping each: the new one replaces the old", Pings.pings.size() == 1 and (Pings.pings.values()[0].position as Vector3).x == -20.0)
	for pid in Pings.pings.keys():
		Pings.clear(pid)

	# Target tempers (GDD §5): scared bolts, smart slips away, aggressive calls you out
	if Bounties.active:
		Bounties.abandon()
	Bounties.completed.clear()
	Bounties.travel_chance = 0.0
	check("accept the scared snake-oil doctor", Bounties.accept("snake_oil"))
	var quack: Node3D = Bounties.target
	await frames(3)
	player.global_position = _sight_spot(quack, 14.0)
	player.reset_physics_interpolation()
	var tq := Time.get_ticks_msec()
	while not quack.get_meta("fleeing", false) and Time.get_ticks_msec() - tq < 3000:
		await frames(3)
	var d_run: float = quack.global_position.distance_to(player.global_position)
	check("scared: bolts when they see you", quack.get_meta("fleeing", false) and quack.state == "travel")
	await secs(1.5)
	check("scared: running away", quack.global_position.distance_to(player.global_position) > d_run + 1.5, "%.1f -> %.1f, %s, route %s idx %d, at %s" % [d_run,
		quack.global_position.distance_to(player.global_position), quack.state, quack.route, quack.route_index, quack.global_position])
	player.global_position = quack.global_position + Vector3(2.0, 0.3, 0)
	player.reset_physics_interpolation()
	await secs(0.8)
	check("scared: gives up when run down", quack.get_meta("surrendered", false) and not quack.has_meta("fleeing"))
	Bounties.abandon()

	check("accept the smart horse thief", Bounties.accept("horse_thief") and Bounties.hideout == "DryGulchRanch")
	await frames(3)
	player.global_position = Vector3(0, 0.3, 10)  # far off: only his gang's losses tip him off
	player.reset_physics_interpolation()
	Combat.hit(Bounties.gang[0], 9999, {"source": player})
	await secs(0.8)
	check("smart: slips off to another hideout once the gang falls", Bounties.target.state == "travel" and Bounties.hideout != "DryGulchRanch"
		and Bounties.on_the_move() and Bounties.destination() != tr("the Dry Gulch ranch"), "%s -> %s" % [Bounties.target.state, Bounties.hideout])
	Bounties.abandon()

	check("accept the aggressive card shark", Bounties.accept("card_shark"))
	var shark: Node3D = Bounties.target
	await frames(3)
	player.global_position = _sight_spot(shark, 15.0)
	player.reset_physics_interpolation()
	var dialog: Node = get_tree().get_first_node_in_group("choice_dialog")
	var tc := Time.get_ticks_msec()
	while shark.state != "scripted" and Time.get_ticks_msec() - tc < 3000:
		await frames(3)
	check("aggressive: calls you out", shark.state == "scripted" and dialog.visible)
	dialog.choose(0)  # face him
	check("the duel is on", Bounties.duel.phase == Duel.Phase.STEADY)
	tc = Time.get_ticks_msec()
	while Bounties.duel.phase == Duel.Phase.STEADY and Time.get_ticks_msec() - tc < 5000:
		await frames(1)
	Bounties.duel.player_shoots()
	await frames(2)
	check("win the draw: winged and surrenders", shark.get_meta("surrendered", false) and not shark.is_dead() and Bounties.status == "hunting")
	Bounties.abandon()
	player.health.health = player.health.max_health

	# Travel: the train robber is still riding out to Blackstone Canyon
	if Bounties.active:
		Bounties.abandon()
	player.global_position = Vector3(0, 0.3, 10)
	player.reset_physics_interpolation()
	Bounties.travel_chance = 1.0
	check("accept train robber (on the move)", Bounties.accept("train_robber") and Bounties.on_the_move() and Bounties.target.state == "travel",
		"%s %s" % [Bounties.target.state if Bounties.target else "-", Bounties.on_the_move()])
	# Tracking: a cold campfire, prints, a witness, and the compass
	var compass: CompassHud = main.get_node("HUD/Compass")
	check("no lead before any clue", Bounties.lead == Vector3.INF and compass != null)
	check("clues laid: campfire + tracks", Bounties.clues.size() == 2 and Bounties.clues[0] is TrackClue and Bounties.witness != null)
	await frames(3)
	var fire: TrackClue = Bounties.clues[0]
	var camp_text: String = fire.examine()
	check("the campfire points the way", camp_text.contains("camped here") and Bounties.lead != Vector3.INF and Bounties.lead_radius == 22.0, camp_text)
	check("lead near the canyon hideout", Bounties.lead.distance_to(Bounties.target.home) <= 22.0)
	var prints_text: String = (Bounties.clues[1] as TrackClue).examine()
	check("tracks sharpen the lead", prints_text.contains("heading") and Bounties.lead_radius == 12.0, prints_text)
	Bounties.witness.set_behavior("routine")  # calm again after the robbery's shooting
	var said: String = Bounties.witness.dialogue_line()
	check("the witness saw them ride out", said.contains("Rode out") and said.contains("Blackstone Canyon"), said)
	compass.heading = CompassHud.bearing(player.global_position, Bounties.lead)
	check("compass: lead dead ahead when you face it", absf(compass.x_of(compass.heading) - CompassHud.W / 2.0) < 0.5
		and is_nan(compass.x_of(compass.heading + 180.0)))
	var rider: Node3D = Bounties.target
	check("outlaws ride the trail on horseback", rider.pose == "ride" and rider.has_node("Mount"))
	var leg: Vector3 = rider.route[0]
	var leg_d: float = rider.global_position.distance_to(leg)
	check("rumour: still on the trail", town.rumour_text().contains("rode out") and town.rumour_text().contains("Blackstone Canyon"), town.rumour_text())
	await secs(3.0)
	check("travelling along the trail", rider.global_position.distance_to(leg) < leg_d - 1.5 and rider.state == "travel",
		"%.1f -> %.1f" % [leg_d, rider.global_position.distance_to(leg)])
	rider.speed_mult = 8.0  # ride the rest of the way fast: it must get there without the stuck-hop
	rider.steer_to(rider.route[rider.route_index], true)
	var t1 := Time.get_ticks_msec()
	var last: Vector3 = rider.global_position
	var hops := 0
	var wps: PackedVector3Array = rider.route.duplicate()
	while Bounties.on_the_move() and Time.get_ticks_msec() - t1 < 25000:
		await frames(2)
		# a stuck-hop lands exactly on a waypoint (a slow frame at 8x speed just covers ground)
		if rider.global_position.distance_to(last) > 4.0 and Array(wps).any(func(w: Vector3) -> bool:
				return Vector2(w.x - rider.global_position.x, w.z - rider.global_position.z).length() < 0.05):
			hops += 1
		last = rider.global_position
	check("rides the whole trail into the canyon (no stuck-hops)", not Bounties.on_the_move() and hops == 0, "hops=%d at %s" % [hops, rider.global_position])
	var left: Horse = rider.get_meta("horse") if rider.has_meta("horse") else null
	check("at the hideout he gets down; his horse stands there for the taking", rider.pose != "ride" and left != null and left.get_parent() != rider
		and not left.puppet and (left.get_node("Interactable") as Interactable).enabled)
	await secs(0.5)
	check("arrived: holds up at the hideout", not Bounties.on_the_move() and rider.state != "travel" and rider.global_position.distance_to(rider.home) < 2.0, rider.state)
	Bounties.abandon()
	Bounties.travel_chance = 0.0
	check("dropping the poster clears the clues and the lead", Bounties.lead == Vector3.INF and Bounties.clues.is_empty() and Bounties.witness == null)

	# Cover: a hurt gunfighter ducks behind a crate (test deck far above the map)
	var deck := StaticBody3D.new()
	for part in [[Vector3(30, 1, 30), Vector3(0, 300, 0)], [Vector3(2.4, 1.2, 0.6), Vector3(0, 301.1, 0)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = part[0]
		cs.shape = bs
		cs.position = part[1]
		deck.add_child(cs)
	main.add_child(deck)
	var gunman: Node3D = (load("res://npcs/npc.tscn") as PackedScene).instantiate()
	gunman.profile = WesternBarks.profile("criminal")
	gunman.npc_id = "CoverTest"
	gunman.combat_override = NpcProfile.Combat.RANGED
	gunman.stay_home = true
	town.add_child(gunman)
	gunman.global_position = Vector3(0.6, 300.6, 3.0)
	gunman.home = gunman.global_position
	player.global_position = Vector3(0, 300.6, -12)
	player.reset_physics_interpolation()
	await frames(4)
	var spot := NpcCover.find(gunman, player)
	check("cover: the spot is behind the crate", spot != Vector3.INF and spot.z > 0.3 and spot.z < 4.0 and absf(spot.x) < 1.6, str(spot))
	gunman.health.health = gunman.health.max_health / 2
	gunman.engage(player)
	var t0 := Time.get_ticks_msec()
	while gunman.pose != "cower" and Time.get_ticks_msec() - t0 < 6000:
		await frames(5)
	check("cover: hurt outlaw ducks behind the crate", gunman.pose == "cower" and gunman.global_position.z > 0.3
		and NpcCover.covered(gunman, player, gunman.global_position), "%s pose=%s" % [gunman.global_position, gunman.pose])
	player.global_position = Vector3(0, 300.6, 2.5)  # walk round the crate: flushed out
	player.reset_physics_interpolation()
	t0 = Time.get_ticks_msec()
	while gunman.pose == "cower" and Time.get_ticks_msec() - t0 < 3000:
		await frames(5)
	check("cover: flushed out when you walk round", gunman.pose != "cower")
	gunman.queue_free()
	deck.queue_free()

	# Hunting on Pine Ridge (GDD §6 "forest / hunting"): deer graze, bolt, drop, get skinned and sold
	var herd := Deer.herd(get_tree())
	check("deer graze on Pine Ridge", herd.size() >= 8 and herd.all(func(d: Deer) -> bool:
		return Vector2(d.global_position.x - RedCreekTown.PINE_RIDGE.x, d.global_position.z - RedCreekTown.PINE_RIDGE.z).length() < 75.0), str(herd.size()))
	var buck: Deer = herd[0]
	check("the first of each herd is a buck", buck.buck and not herd[1].buck)
	if player.get("mount") != null and player.has_method("dismount"):
		player.dismount()
	player.global_position = buck.global_position + Vector3(12, 2, 0)
	player.reset_physics_interpolation()
	await secs(0.5)
	check("walk up on a deer and it bolts", buck.state == Deer.FLEE, "state %d" % buck.state)
	var gap := buck.global_position.distance_to(player.global_position)
	await secs(1.2)
	check("off at a run, away from you", buck.global_position.distance_to(player.global_position) > gap + 5.0,
		"%.1f -> %.1f" % [gap, buck.global_position.distance_to(player.global_position)])
	Combat.hit(buck, 999, {"source": player})
	await frames(2)
	check("shot: it drops, ready to skin", buck.is_dead() and buck.skin.enabled and Interactable.find_on(buck) == buck.skin)
	var hide_item: ItemData = load(Deer.HIDE)
	var meat_item: ItemData = load(Deer.VENISON)
	var hides: int = PlayerInventory.count(hide_item)
	var meat: int = PlayerInventory.count(meat_item)
	check("skin it: a hide and venison", buck.skin_it() and PlayerInventory.count(hide_item) == hides + 1 and PlayerInventory.count(meat_item) == meat + 2)
	check("one hide per deer", not buck.skin_it() and not buck.skin.enabled)
	var store_shop: ShopData = load("res://data/shops/frontier_store.tres")
	var cash_hunt: int = Economy.cash
	check("Abe buys the hide and the meat", store_shop.sell(hide_item, 1, PlayerInventory) == Economy.Result.OK
		and store_shop.sell(meat_item, 2, PlayerInventory) == Economy.Result.OK and Economy.cash > cash_hunt + 10, str(Economy.cash - cash_hunt))
	var doe: Deer = herd[herd.size() - 1]
	player.global_position = doe.global_position + Vector3(0, 2, 80)
	player.reset_physics_interpolation()
	await frames(3)
	var calm := doe.state == Deer.GRAZE
	NpcDirector.report("gunshot", doe.global_position + Vector3(0, 0, 45), player, 35.0)
	check("a shot 45 m off sends the herd running", calm and doe.state == Deer.FLEE, "calm %s, state %d" % [calm, doe.state])
	buck._dead_for = Deer.RESPAWN
	await frames(3)
	check("in time the herd fills up again", not buck.is_dead() and not buck.skinned and buck.model.visible)
	check("buzzards over Dustfall and the canyon", town.get_node_or_null("Wildlife/VulturesDustfall") is Vultures and town.get_node_or_null("Wildlife/VulturesCanyon") is Vultures)

	# The hens behind the house: walk up and they're off
	var hens := town.get_node("Backyards/HouseYard/Hens") as Chickens
	var hen: Node3D = hens._hens[0]
	var hen_was := hen.global_position
	player.global_position = hen_was + Vector3(0.8, 0.3, 0.0)
	player.reset_physics_interpolation()
	await secs(0.6)
	var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	check("the hens behind the house scatter when you walk up", hens._hens.size() == 4 and hen_was.distance_to(hen.global_position) > 0.6
		and flat.call(hen.global_position).distance_to(flat.call(player.global_position)) > 1.2,
		"moved %.2f m" % hen_was.distance_to(hen.global_position))

	# Main Street's porch lanterns: lit after dark, out by day
	var lanterns := town.get_node("PorchLanterns") as PorchLanterns
	var clock := get_tree().get_first_node_in_group("day_night")
	clock.hour = 13.0
	await frames(3)
	var out_by_day := not lanterns.visible
	clock.hour = 23.0
	await frames(3)
	check("the porch lanterns are lit after dark and out by day", out_by_day and lanterns.visible and lanterns._lights.size() == 14,
		"day %s, night %s, %d lamps" % [not out_by_day, lanterns.visible, lanterns._lights.size()])

	print("RED CREEK TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


## A spot `dist` m from `npc` with a clear line of sight to them.
func _sight_spot(npc: Node3D, dist: float) -> Vector3:
	var space := npc.get_world_3d().direct_space_state
	for i in 16:
		var a := TAU * i / 16.0
		var p: Vector3 = npc.global_position + Vector3(cos(a), 0, sin(a)) * dist
		var q := PhysicsRayQueryParameters3D.create(npc.global_position + Vector3(0, 1.5, 0), p + Vector3(0, 1.5, 0))
		q.exclude = [npc.get_rid()]
		if space.intersect_ray(q).is_empty():
			var g := PhysicsRayQueryParameters3D.create(p + Vector3(0, 10, 0), p + Vector3(0, -10, 0))
			var gh := space.intersect_ray(g)
			return (gh.position as Vector3) + Vector3(0, 0.3, 0) if gh else p
	return npc.global_position + Vector3(dist, 0.3, 0)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
