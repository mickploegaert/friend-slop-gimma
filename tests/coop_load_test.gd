extends Node
## Co-op traffic with a full posse (docs/LAUNCH_PLAN.md §5): one host and three
## clients on this machine. Everyone rides in circles round Main Street; the host
## measures what it sends in a quiet town and during a bank robbery, each client
## what it receives. Start the host first, then the three clients:
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- coop_load_test host
##   Godot_console.exe --headless --path . --script res://tests/run.gd -- coop_load_test client 1   (2, 3)

const PORT := 25010
const CLIENTS := 3
const PHASE_SECS := 10.0
## A host on a home connection: what it may send per partner, in kilobytes a second
## (3 partners at 40 KB/s ≈ 1 Mbit/s up).
const PER_CLIENT_BUDGET_KB := 40.0

var failures := 0
var _me: CharacterBody3D
var _t := 0.0
var _lane := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var role: String = args[1] if args.size() > 1 else "host"
	_lane = int(args[2]) if args.size() > 2 else 0
	OS.low_processor_usage_mode_sleep_usec = 0  # headless naps otherwise; keep 4 processes honest
	WorldEvents.enabled = false
	await get_tree().process_frame
	var main: Node = load("res://scenes/red_creek_main.tscn").instantiate()
	get_tree().root.add_child(main)
	_me = main.get_node("Player")
	await get_tree().create_timer(0.5).timeout
	if role == "host":
		await _host()
	else:
		await _client()
	print("TEST coop_load_test %s: %s" % [role if role == "host" else "client %d" % _lane, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(1 if failures else 0)


## Everyone keeps moving, so every player state is fresh.
func _physics_process(delta: float) -> void:
	if _me == null:
		return
	_t += delta
	var r := 6.0 + _lane * 3.0
	_me.global_position = Vector3(cos(_t * 0.6 + _lane) * r, 0.1, sin(_t * 0.6 + _lane) * r * 0.5)
	_me.rotation.y = -_t * 0.6


func _host() -> void:
	check("hosting works", Coop.host(PORT) == OK)
	var t := 0.0
	while Coop.peer_count() < CLIENTS and t < 90.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	check("a full posse joined", Coop.peer_count() == CLIENTS, "%d of %d" % [Coop.peer_count(), CLIENTS])
	if Coop.peer_count() == 0:
		return
	await get_tree().create_timer(2.0).timeout  # let joins settle (spawns, the bounty board)
	var npcs := get_tree().get_nodes_in_group("npcs").size()
	var quiet := await _measure()
	print("quiet town: %d NPCs, host sends %.1f KB/s (%.1f per partner), %d packets/s" % [npcs, quiet.kb, quiet.kb / CLIENTS, quiet.packets])
	var rb: WorldEvent = WorldEvents.start("robbery", 22)
	check("bank robbery starts", rb != null)
	await get_tree().create_timer(1.0).timeout
	var busy := await _measure()
	npcs = get_tree().get_nodes_in_group("npcs").size()
	print("bank robbery: %d NPCs, host sends %.1f KB/s (%.1f per partner), %d packets/s" % [npcs, busy.kb, busy.kb / CLIENTS, busy.packets])
	check("quiet town within budget", quiet.kb / CLIENTS <= PER_CLIENT_BUDGET_KB, "%.1f KB/s per partner" % (quiet.kb / CLIENTS))
	check("bank robbery within budget", busy.kb / CLIENTS <= PER_CLIENT_BUDGET_KB, "%.1f KB/s per partner" % (busy.kb / CLIENTS))
	Coop.leave()  # the clients see the host go and finish


func _measure() -> Dictionary:
	var host := (Coop.multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)  # reset the counters
	host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS)
	var start := Time.get_ticks_msec()
	await get_tree().create_timer(PHASE_SECS).timeout
	var secs := (Time.get_ticks_msec() - start) / 1000.0
	return {"kb": host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) / 1024.0 / secs,
		"packets": host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS) / secs}


func _client() -> void:
	await get_tree().create_timer(0.5 * _lane).timeout  # don't all knock at once
	check("joining works", Coop.join("127.0.0.1", PORT) == OK)
	var t := 0.0
	while not Coop.is_online() and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	check("connected", Coop.is_online())
	var host := (Coop.multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	var start := Time.get_ticks_msec()
	var received := 0.0
	var seen_event_npcs := false
	var most_riders := 0
	t = 0.0
	while Coop.is_online() and t < 120.0:  # until the host is done and leaves
		received += host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		for id in Coop._spawned:
			seen_event_npcs = seen_event_npcs or String(id).begins_with("event_")
		most_riders = maxi(most_riders, get_tree().root.find_children("Player_*", "", true, false).size())
	var secs := (Time.get_ticks_msec() - start) / 1000.0
	print("client %d received %.1f KB/s on average over %.0f s" % [_lane, received / 1024.0 / secs, secs])
	check("saw the whole posse", most_riders >= CLIENTS + 1, str(most_riders))
	check("the host's robbers showed up here", seen_event_npcs, str(Coop._spawned.keys()))


func check(label: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", label, info])
	if not ok:
		failures += 1
