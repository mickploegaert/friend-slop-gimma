extends Node
## Weapons + combat, every weapon separately, through real input actions:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- weapon_test

const R := preload("res://systems/economy/economy.gd").Result
const SPOT := Vector3(34.0, 0.05, 0.0)  # open main street, facing -x
const TARGET := Vector3(28.0, 0.05, 0.0)

var failures := 0
var main: Node
var player: CharacterBody3D
var holder: WeaponHolder
var inv: Inventory
var eco: Node
var shop: ShopData
var dummy: Node3D


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	player = main.get_node("Player")
	player.third_person = false  # these checks aim along the head line (first person)
	holder = player.weapons
	inv = get_tree().root.get_node("PlayerInventory")
	eco = get_tree().root.get_node("Economy")
	shop = load("res://data/shops/weapon_shop.tres")
	eco.earn(20000, "test bankroll")
	dummy = load("res://npcs/npc.tscn").instantiate()
	dummy.npc_name = "Dummy"
	main.add_child(dummy)
	dummy.global_position = TARGET
	dummy.rotation.y = -PI / 2
	await frames(10)
	for npc in get_tree().get_nodes_in_group("npcs"):
		npc.set_process(false)  # weapons only here; police reacting is npc_test's job
		npc.set_physics_process(false)
	dummy.set_process(false)  # a target dummy: no brain, no legs (it would flee)
	dummy.set_physics_process(false)
	dummy.health.max_health = 1000
	dummy.health.revive()

	check("all weapons registered", WeaponData.all().size() == 9)
	await test_pistol()
	await test_revolver()
	await test_smg()
	await test_shotgun()
	await test_melee("machete", 40)
	await test_melee("bat", 28)
	await test_npc_death()
	await test_switching_and_selling()
	test_ammo_save()
	await test_player_health()
	print("WEAPON TEST: %s" % ("ALL OK" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(failures)


# ---------------------------------------------------------------- per weapon

func buy(id: String, ammo_id := "", ammo := 0) -> WeaponData:
	for e in shop.entries:
		if e.item.id == id:
			check("buy %s in weapon shop" % id, shop.purchase(e, 1, inv) == R.OK)
		if ammo_id != "" and e.item.id == ammo_id:
			shop.purchase(e, ammo, inv)
	return WeaponData.for_item(load("res://data/items/%s.tres" % id))


func test_pistol() -> void:
	var w := buy("pistol", "mag_pistol", 5)
	await aim_at_dummy()
	await press("weapon_2")
	await secs(0.4)  # raise animation blocks firing
	check("pistol: key 2 equips it", holder.current == w)
	check("pistol: bought unloaded", holder.magazine() == 0 and holder.reserve() == 60)
	await press("primary_action")
	check("pistol: dry fire starts auto reload", holder.reloading)
	await secs(w.reload_time + 0.2)
	check("pistol: reload loads a full magazine", holder.magazine() == 12 and inv.count(w.ammo) == 4 and holder.reserve() == 48)
	check("pistol: full gun cannot reload", not holder.can_reload())
	var hp: int = dummy.health.health
	var pitch: float = player.pitch
	var flashes: int = holder._muzzle.get_meta("flashes", 0)
	await press("primary_action")
	check("pistol: one shot = one round", holder.magazine() == 11)
	check("pistol: hit for %d damage" % w.damage, hp - dummy.health.health == w.damage, str(hp - dummy.health.health))
	check("pistol: muzzle flash shown", holder._muzzle.get_meta("flashes", 0) == flashes + 1)
	check("pistol: recoil kicks the aim up", player.pitch > pitch)
	await secs(0.6)
	check("pistol: recoil mostly recovers", player.pitch - pitch < deg_to_rad(w.recoil_pitch_degrees) * 0.4)
	await hold("primary_action", 0.8)
	check("pistol: semi-auto, holding fires once", holder.magazine() == 10)
	await press("reload")
	await secs(w.reload_time + 0.2)
	check("pistol: R swaps magazines, the 10-round one goes back", holder.magazine() == 12 and inv.rounds_in(w.ammo) == [12, 12, 12, 10], str(inv.rounds_in(w.ammo)))
	holder.magazines["pistol"] = 0
	check("pistol: start_reload with an empty gun", holder.start_reload())
	await secs(w.reload_time + 0.2)
	check("pistol: empty magazine is thrown away", holder.magazine() == 12 and inv.rounds_in(w.ammo) == [12, 12, 10])
	holder.magazines["pistol"] = 11
	inv.take_unit(w.ammo)
	inv.take_unit(w.ammo)
	check("pistol: no swap for a worse magazine (11 loaded, spare 10)", not holder.can_reload())
	inv.add_unit(w.ammo, 12)
	inv.add_unit(w.ammo, 12)
	holder.magazines["pistol"] = 12
	# shoot a wall -> bullet hole decal
	player.rotation.y = 0.0  # face -z: casino plaza/buildings
	player.pitch = -0.3
	await frames(3)
	var before := count_decals()
	await press("primary_action")
	check("pistol: impact leaves a bullet hole", count_decals() == before + 1)


func test_revolver() -> void:
	var w := buy("revolver", "speedloader", 2)
	await aim_at_dummy()
	await press("weapon_2")  # pistol is current -> cycles to revolver
	await secs(0.4)
	check("revolver: key 2 again cycles to it", holder.current == w)
	await press("reload")
	await secs(w.reload_time + 0.2)
	check("revolver: 6 in the cylinder", holder.magazine() == 6)
	var hp: int = dummy.health.health
	await press("primary_action")
	check("revolver: hit for %d" % w.damage, hp - dummy.health.health == w.damage)
	await press("primary_action")
	check("revolver: fire rate limits clicks", holder.magazine() == 5)
	await secs(0.6)
	await press("primary_action")
	check("revolver: fires again after cooldown", holder.magazine() == 4)


func test_smg() -> void:
	var w := buy("smg", "mag_smg", 2)
	await aim_at_dummy()
	await press("weapon_3")
	await secs(0.4)
	check("smg: key 3 equips it", holder.current == w)
	await press("reload")
	await secs(w.reload_time + 0.2)
	check("smg: 30 round magazine", holder.magazine() == 30)
	var hp: int = dummy.health.health
	await hold("primary_action", 1.0)
	var shots := 30 - holder.magazine()
	check("smg: automatic ~12 rounds/s (fired %d)" % shots, shots >= 10 and shots <= 14)
	var dealt: int = hp - dummy.health.health
	check("smg: most bullets hit (%d dmg)" % dealt, dealt % w.damage == 0 and dealt >= w.damage * shots / 2)
	await hold("primary_action", 3.0)
	check("smg: stops at empty magazine", holder.magazine() == 0 or holder.reloading)


func test_shotgun() -> void:
	var w := buy("shotgun", "shell_box", 2)
	holder._rng.seed = 12345  # fixed pellet pattern: the check is about pellets, not luck
	await aim_at_dummy()
	await press("weapon_4")
	await secs(0.4)
	check("shotgun: key 4 equips it", holder.current == w)
	await press("reload")
	await secs(w.reload_time + 0.15)
	check("shotgun: loads shell by shell", holder.magazine() == 1 and holder.reloading)
	await secs(w.reload_time * 6)
	check("shotgun: full after 6 shells, taken from one box", holder.magazine() == 6 and not holder.reloading and inv.rounds_in(w.ammo) == [8, 2], str(inv.rounds_in(w.ammo)))
	var hp: int = dummy.health.health
	await press("primary_action")
	var dealt: int = hp - dummy.health.health
	check("shotgun: 8 pellets, several hit (%d dmg)" % dealt, dealt % w.damage == 0 and dealt >= w.damage * 4 and dealt <= w.damage * 16)  # pellets in the head count double
	check("shotgun: one shell per shot", holder.magazine() == 5)
	await secs(1.0)
	await press("reload")
	await secs(0.2)
	check("shotgun: reloading", holder.reloading)
	await press("primary_action")
	check("shotgun: firing interrupts shell loading", not holder.reloading and holder.magazine() == 4)


func test_melee(id: String, damage: int) -> void:
	var w := buy(id)
	await aim_at_dummy(TARGET + Vector3(1.6, 0, 0))
	await press("weapon_1")
	await secs(0.4)
	if holder.current != w:
		await press("weapon_1")  # machete and bat share slot 1
		await secs(0.4)
	check("%s: key 1 equips it" % id, holder.current == w)
	var hp: int = dummy.health.health
	var ammo_before := inv.total_rounds(load("res://data/items/mag_pistol.tres"))
	await press("primary_action")
	await secs(w.melee_hit_delay + 0.1)
	check("%s: hits for %d at 1.6 m" % [id, damage], hp - dummy.health.health == damage,
		"dealt %d swing %.2f cd %.2f switch %.2f usable %s cur %s" % [hp - dummy.health.health, holder._swing, holder._cooldown, holder._switch, holder.can_use(), holder.current.item.id if holder.current else "-"])
	check("%s: uses no ammo" % id, inv.total_rounds(load("res://data/items/mag_pistol.tres")) == ammo_before)
	await secs(1.0)
	await aim_at_dummy(TARGET + Vector3(4.0, 0, 0))
	hp = dummy.health.health
	await press("primary_action")
	await secs(w.melee_hit_delay + 0.1)
	check("%s: misses at 4 m" % id, dummy.health.health == hp)
	await secs(0.8)


func test_npc_death() -> void:
	var lupe: Node = main.get_node("World/Npcs/SenoraLupe")
	var talk: Interactable = Interactable.find_on(lupe)
	var layer: int = lupe.collision_layer
	lupe.health.take_damage(1000, {"direction": Vector3.FORWARD})
	await secs(0.6)
	check("NPC dies at 0 HP", lupe.health.is_dead())
	check("dead NPC falls over", absf(lupe.body.rotation.x) > 1.0 or absf(lupe.body.rotation.z) > 1.0)
	check("dead NPC: no collision, can't talk", lupe.collision_layer == 0 and not talk.enabled)
	check("no damage to the dead", lupe.health.take_damage(10) == 0)
	lupe.respawn()
	await secs(0.5)
	check("NPC respawns", not lupe.health.is_dead() and lupe.collision_layer == layer and talk.enabled and absf(lupe.body.rotation.x) < 0.01)
	var topo: Node = main.get_node("World/Npcs/ElTopo")
	topo.health.take_damage(1000)
	check("shopkeeper down = shop closed", not Interactable.find_on(topo).enabled)
	topo.respawn()


func test_switching_and_selling() -> void:
	await press("holster")
	await frames(3)
	check("X holsters", holder.current == null)
	await press("weapon_next")
	await frames(3)
	check("wheel selects first weapon (slot 1)", holder.current != null and holder.current.slot == 1)
	await press("weapon_prev")
	await frames(3)
	check("wheel back = holstered", holder.current == null)
	check("empty slot does nothing", not holder.select_slot(4) or holder.current != null)
	var pistol := WeaponData.for_item(load("res://data/items/pistol.tres"))
	holder.equip(pistol)
	var loaded := holder.magazine()
	var reserve := inv.count(pistol.ammo)
	var rounds_before := inv.total_rounds(pistol.ammo)
	var cash: int = eco.cash
	check("sell loaded pistol", shop.sell(pistol.item, 1, inv) == R.OK and eco.cash == cash + shop.sell_price(pistol.item))
	await frames(2)
	check("sold weapon unequipped", holder.current == null)
	check("its loaded magazine (%d rounds) goes back to the inventory" % loaded, inv.count(pistol.ammo) == reserve + 1 and inv.total_rounds(pistol.ammo) == rounds_before + loaded)
	check("re-bought weapon comes unloaded (no free ammo)", buy("pistol") != null and holder.magazines.get("pistol", 0) == 0)


## Magazines keep their fill through save/load; old saves with loose rounds convert.
func test_ammo_save() -> void:
	var mag: ItemData = load("res://data/items/mag_pistol.tres")
	var inv2 := Inventory.new()
	inv2.add_item(mag, 3)
	inv2.take_rounds(mag, 5)
	check("partial magazine tracked", inv2.rounds_in(mag) == [12, 12, 7])
	var data := inv2.save_data()
	var inv3 := Inventory.new()
	inv3.load_data(JSON.parse_string(JSON.stringify(data)))
	check("fills survive save/load", inv3.rounds_in(mag) == [12, 12, 7] and inv3.count(mag) == 3)
	inv3.load_data([{"id": "ammo_9mm", "amount": 30}, {"id": "shells", "amount": 10}])
	check("old loose rounds load as magazines", inv3.rounds_in(mag) == [12, 12, 6] and inv3.rounds_in(load("res://data/items/shell_box.tres")) == [8, 2])
	inv3.remove_item(mag, 1)
	check("selling takes the emptiest magazine", inv3.rounds_in(mag) == [12, 12])
	inv2.free()
	inv3.free()
	var pistol := WeaponData.for_item(load("res://data/items/pistol.tres"))
	holder.equip(pistol)
	holder.magazines["pistol"] = 9
	var saved := SaveGame.collect()
	holder.magazines["pistol"] = 0
	SaveGame.apply(JSON.parse_string(JSON.stringify(saved)))
	check("rounds in the gun are saved", holder.magazines.get("pistol", 0) == 9)


func test_player_health() -> void:
	var hp: Health = player.health
	var hud: Control = main.get_node("HUD/CombatHUD")
	hp.take_damage(30)
	check("player takes damage", hp.health == 70 and hud._hp_bar.value == 70)
	check("damage vignette flashes", hud._vignette.modulate.a > 0.2)
	player.global_position = Vector3(0, 8, 10)
	player.velocity = Vector3.ZERO
	await secs(1.6)
	check("fall from 8 m hurts but doesn't kill", hp.health < 70 and not hp.is_dead(), str(hp.health))
	var cash: int = eco.cash
	holder.equip(WeaponData.for_item(load("res://data/items/smg.tres")))
	hp.take_damage(500)
	await frames(2)
	check("player dies", player.dead and hp.is_dead() and not player.controls_enabled and hud._death.visible)
	holder.equip(WeaponData.for_item(load("res://data/items/smg.tres")))
	check("dead player can't shoot or equip", holder.current == null and not holder.can_use())
	get_tree().root.get_node("GameManager").open_menu(main.get_node("Menus/InventoryUI"))
	get_tree().root.get_node("GameManager").close_menu(main.get_node("Menus/InventoryUI"))
	check("closing a menu doesn't revive controls", not player.controls_enabled)
	await secs(player.respawn_delay + 0.5)
	var fee := mini(500, cash / 10)
	check("respawn after %ss" % player.respawn_delay, not player.dead and hp.health == hp.max_health and player.controls_enabled and not hud._death.visible)
	check("hospital bill %d" % fee, eco.cash == cash - fee, str(cash - eco.cash))
	check("back at spawn", player.global_position.distance_to(Vector3(0, 0.2, 10)) < 0.5)


# ---------------------------------------------------------------- helpers

func aim_at_dummy(from := SPOT) -> void:
	if dummy.health.is_dead():
		dummy.respawn()
	dummy.health.revive()  # fresh 1000 HP so damage is never capped
	player.global_position = from
	player.velocity = Vector3.ZERO
	var d := (TARGET + Vector3(0, 1.15, 0)) - (from + Vector3(0, 1.62, 0))
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	player._recoil = Vector2.ZERO
	player.reset_physics_interpolation()
	for i in 3:
		await get_tree().physics_frame
	await frames(2)


func count_decals() -> int:
	return main.get_tree().root.find_children("*", "Decal", true, false).size()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func press(action: String) -> void:
	await frames(1)  # press at frame start, so _process sees just_pressed
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(2)


func hold(action: String, seconds: float) -> void:
	await frames(1)
	Input.action_press(action)
	await secs(seconds)
	Input.action_release(action)
	await frames(2)


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
