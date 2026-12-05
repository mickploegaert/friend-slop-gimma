# PARADISE LOST → BOUNTY — Phase 1: Audit & Migration Plan

Status: **proposal for review, nothing has been implemented.**
Based on: the full project source (commit `c095501`), the BOUNTY GDD overview sheet (`gdd.png`) and the full GDD (`BOUNTY_Game_Design_Document.docx`). Both GDD files are kept local and gitignored. Where the two disagree, the `.docx` wins (it's the newer, more detailed document).
Engine: Godot 4.6 project, currently flagged 4.7 in the uncommitted `project.godot`. The baseline tests were run with Godot 4.7.2 (see §2.4).

---

## 0. What the GDD asks for (the parts that drive decisions)

| GDD panel | What it requires from the code |
|---|---|
| Spelbeschrijving | 1–4 players co-op, small open world, **optional PvP**, weapons & gear, gambling & a social hub, story with choices |
| Kernloop | bounty → find a trail → capture/eliminate → reward → back to town (saloon) → gamble/upgrade → new bounty |
| De Wereld | Red Creek Territory: **Town, Mine, Mountains, Outlaw Camp, Canyon, Desert, Train Route** and a river |
| De Saloon | **Poker, Blackjack / Dice, drinking & socialising, betting on duels** |
| Interactie met NPC's | NPCs give **rumours/leads** ("he's been sitting in the saloon all week…", "he's heading to the old mine") |
| Voorbeeld missies | *The Thief* $500 (in the saloon, arrest or shoot), *The Gang Leader* $1,200 (**6 friends, choose your approach**), *The Train Robber* $2,000 (**on the train, chase**), *The Outlaw* $1,500 (dangerous, **bonus if taken alive**) |
| Wapens & Gear | Revolver, Rifle, Shotgun, **Dynamite, Knife, Lasso**; Armour (harnas), Hat, Backpack, Horse, Medkit, **Binoculars** |
| Voertuigen & Paarden | **Horse**, wagon, stagecoach |
| Gokken & Risico | Stakes can be **money, weapon, health, inventory, a future mission**. "Win and get rich. Lose and start again." |
| Reputatie | Tiers **0 Nobody, 50 Bounty Hunter, 200 Gunslinger, 500 Outlaw, 1000 Legend**. Alive = trust · kills = outlaw respect · stealing a lot = higher prices · good deeds = extra missions |
| Story | The sheriff, local gangs and a secret society pull at you: **help the Sheriff / help the Outlaws / take power yourself** |

### 0.1 What the full GDD (`.docx`) adds or changes

| GDD section | Content | Impact on this plan |
|---|---|---|
| §1 At a glance | Third-person, low-poly, **PC first**, a compact frontier region with one central town; the target audience is friend groups and streamers | Confirms third person and a compact world |
| §2 Pillars | Instantly clear · play together · risk & reward · **targets travel, flee, negotiate, attack and react** · compact but deep · streamer moments | The NPC target brain (§3.3) is a pillar, not an extra |
| §3 Story | Characters: **Marshal Elias Ward** (marshal, withholds information), **Mara Bell** (saloon owner, knows who lies), **Silas Crow** (legendary outlaw, the biggest bounty), **Jonah Pike** (rival bounty hunter, dirty tricks), **Evelyn Ward** (railroad director, funds the local order), **The Broker** (sells information). Five acts (Nobody → The Trail → No Clean Hands → The Red Creek Job → Wanted). **Four endings: LAW, OUTLAW, FREE AGENTS, DOUBLE-CROSS** | The factions are: Law (Ward), Railroad (Evelyn Ward), Outlaws (Crow), the Broker, rival hunters (Pike). These replace "the secret society" below. Endings are decided by alive vs. dead counts plus choices, so the honour axis is required |
| §4 Core loop | Adds: **buy information**, travel by horse/**wagon/train**, track via **tracks, witnesses, campfires, footprints, rumours**, return with the target **or proof** | The lead system needs physical clues in the world (footprints, campfires) as well as rumours |
| §5 Bounty system | A bounty = target + context + clues + location + **a possible twist**. Types: **Thief, Gang Leader (hostages: miners), Train Robber, Runaway (convince, take alive), Wanted Alive (lasso, stun, ambush), High Value (multi-phase boss)**. Target profiles: **scared → flees, smart → relocates, aggressive → seeks a duel, corrupt → tries to bribe** | `BountyData` gains `twist`, `alive_only` and phases. The four profiles map directly onto the new behaviours (flee, travel, duel, negotiate). A "stun" non-lethal damage type is needed |
| §6 World | **Red Creek** (hub: sheriff, saloon, shop, gunsmith, stable, bank), **Dustfall Desert**, **Blackstone Canyon** (vertical combat, caves), **Old Mine**, **Pine Ridge** (forest, hunting, tracking), **Rail Line**, **Outlaw Camp**. **Not** a full open world | Region names are fixed. "Mountains" in the overview sheet = Pine Ridge. A compact world may not need full streaming (see A15) |
| §7 Saloon | Poker (own money), **Blackjack (quick risk, smaller amounts)**, **Dice (simple, chaotic, streamable)**, drinking (temporary effect, risk of bad decisions), **arm wrestling**, **shooting contest**, NPC rumours, **duels**, **live bets (duel, horse race)**. Rule: **gambling is optional** | Arm wrestling and the shooting contest are new mini-games. The existing `bet_challenge` event is a natural base for them |
| §8 Progression | Tiers 0 Nobody / 50 Bounty Hunter / 200 Gunslinger / **500 Outlaw *or* Hero** / 1000+ Legend, with unlocks (weapons, better posters, faster reloads, better horses, faction perks, legendary bounties). Spending: guns, ammo, horses & saddles, lasso & tracking gear, clothing/cosmetics, **camp upgrades**, gambling, **information about targets** | Tier names depend on the alignment axis. Reload speed and horse quality are unlock stats. "Camp upgrades" is a natural home for the parked `Businesses` upgrade code |
| §9 Weapons | Revolver, Rifle (long range, overwatch), Shotgun, Lasso (capture, **also traversal/chaos**), Knife, Dynamite (**buildings, barricades**, groups), Binoculars, Medkit | Dynamite needs destructible barricades |
| §10 Horses | **Every player has a horse**. Simple stats (speed, stamina, control), **spook at shots/explosions**, **steal a target's horse**. Wagon and train later. Deliberately not a Red Dead-style simulation | A simple horse controller is enough. Spooking reuses `NpcDirector.report` events |
| §11 Co-op | Split roles (tracker, overwatch, saloon informant, gambler); targets bribe the group ("who keeps the money?"); **no voice chat dependency** | Bribe money must go to one player's wallet → per-player wallets confirmed. Needs a ping/marker system |
| §12 Events | Outlaw ambush, sheriff asks for help with a robbery, train attacked, **rival hunters chase your target**, secret bounty offer, gold transport, saloon fight, horse thief, **target relocates if players wait too long** | Fits the `WorldEvents` scheduler. Bounties need a timer that moves the target |
| §13 UI | Minimal HUD, **wanted poster as the mission interface**, **compass** at the top while travelling, clear payout + reputation reward, **map with landmarks, not everything revealed**, **inventory wheel** for weapons/tools, physical saloon interaction | New: compass, a partly revealed map, a weapon/tool wheel (replaces or extends the 1–4 slot keys) |
| §14–15 Art & audio | Low-poly, warm sunsets, deep blue nights, stylised rock formations, exaggerated NPC silhouettes and **different hats**; saloon piano/glass/cards/murmur, horse sounds, **a bounty-complete sting**, **a cue per wanted target** | Matches the builder + `NpcModel` approach. `build_audio.gd` gets the stings |
| §16 Example missions | **The Card Shark** $350 (cheater in the saloon: catch him, beat him at cards or follow him to his gang), **Dead or Alive** $700 alive / $450 dead (canyon), **Last Train** $1,200, **The Wrong Man** $500 + story clue, **High Noon** $900 (duel with one player), **The Golden Caravan** $1,500+ (protect, rob or betray) | These replace the overview sheet's examples. *The Card Shark* ties bounties to the saloon card games, which is a strong first target |
| §17 Scope | **Two developers.** Must-have: player controller, gunplay (revolver first), bounty framework, NPC AI (patrol, flee, attack, talk), **online co-op 1–4 ("test as early as possible")**, saloon. High: horse (simple), story system. Medium: dynamic events, multiple endings. **No: full open world** | Co-op is must-have and should be tested early, which conflicts with the brief's "singleplayer first" (see §8) |
| §18 Roadmap | 1 Prototype → 2 Core loop → **3 Multiplayer** → 4 First town → 5 Saloon systems → 6 World → 7 Horses → 8 Story → 9 Content → 10 Demo & launch. About 8–14 months | §7 below is aligned to this |
| §19 MVP | 1 small town + 1 outdoor area, 1–4 players, **1 revolver, 1 horse**, 5 NPC types, 5 bounty targets, 1 saloon, **1 gambling game (poker or dice)**, 1 shop, 1 simple progression tree, a 3-mission story arc | Defines the first milestone |
| §22 Risks | Map too big; **multiplayer too late**; repetitive bounties (→ personalities, modifiers, events); **too many mini-games (→ 1–2 strong gambling games at launch)**; too much story; horses too complex | Important for keeping roulette and slots (see §8, question 6) |
| §23 Vision | "…we decide to put everything **on red** in the saloon. We lose." | Roulette is explicitly part of the vision |

---

## 1. Summary of the existing architecture

PARADISE LOST is a **first-person, data-driven, mostly procedurally built** Godot 4 project. It's around 18,100 lines of GDScript, and about 4,200 of those are tests and tools.

**1. Autoload services (10).** All registered in `project.godot`:
`GameManager` (pause/menus/mouse), `Economy` (the *only* place cash changes), `PlayerInventory`, `Sfx` (synthesised SFX), `NpcDirector` (event routing between NPCs), `Progression` (levels/rep/contacts/milestones), `Businesses`, `Missions`, `WorldEvents`, `AudioDirector`.
Systems talk through signals. For example, `Economy.transaction_recorded` drives mission and milestone progress, and `NpcDirector.npc_knocked_out` drives missions, reputation and events.

**2. Data as Resources.** One `.tres` per thing, in `data/`:
`ItemData` (27 items), `WeaponData` (6), `ShopData`/`ShopEntry` (4), `NpcProfile` + `RoutineStep` (11), `MissionData` (17), `BusinessData` (5).
Adding content mostly means adding a `.tres`.

**3. Procedural content pipeline.** `tools/build_palm_bay.gd` (2,674 lines) is a `SceneTree` script. It **generates** the materials (`materials/*.tres`), all props (`world/props/*.tscn`), buildings (`world/buildings/*.tscn`), weapon models (via `tools/build_weapons.gd` → `world/weapons/*.tscn`), the NPC scene (`npcs/npc.tscn`), the town (`world/palm_bay/palm_bay.tscn`, 1.8 MB) and its navmesh.
**Generated scenes are build output: hand edits are overwritten.**
Other assets are built at runtime from code:
- NPC bodies (`npcs/npc_model.gd`)
- cards (`playing_card.gd`)
- chips (`casino_props.gd`)
- table/wheel/slot geometry (the `*_seat.gd` scripts)
- all SFX (`systems/audio/sfx.gd`)
- music/ambience loops (`tools/build_audio.gd` → `assets/audio/*.res`)

**4. Component pattern on bodies.**
- `Health` and `Interactable` are child `Node`s of a `CollisionObject3D`, found with `X.find_on(collider)`.
- A casino table is a `StaticBody3D` with an `Interactable` (`CasinoTable`) plus a sibling `Game` node (a `CasinoSeat` subclass) that takes over the camera.

**5. The scene tree at runtime.** `scenes/main.tscn` = `World` (palm_bay) + `Player` + `HUD` (with `CombatHUD`, `Notifications`) + `Menus` (Inventory, Shop, CasinoOverlay, Journal, Business, ChoiceDialog).
UIs find each other through groups (`"shop_ui"`, `"casino_overlay"`, `"choice_dialog"`, `"notifications"`).

**6. Tests.** `tests/run.gd` is a headless runner with 13 test scripts covering every system.

---

## 2. Inventory of existing systems

### 2.1 Systems (code)

| # | System | Files | Lines | What it does today |
|---|---|---|---|---|
| 1 | Player controller | `player/player.gd`, `player/player.tscn` | 255 | FP `CharacterBody3D`: accel/decel, coyote time, jump buffer, jump cut, sprint FOV, head bob with footsteps per surface, landing dip, trauma camera shake, recoil with recovery, fall damage, death roll, respawn with a hospital fee |
| 2 | Interaction | `player/interactor.gd`, `systems/interaction/interactable.gd`, `interactables/{door,pickup,shop_counter,npc_talk,casino_table,business_desk,toggle_switch}.gd` | ~290 | Camera raycast (2.6 m) → `Interactable` child of the collider; prompts and messages to the HUD |
| 3 | Weapons | `player/weapon_holder.gd`, `systems/weapons/weapon_data.gd`, `systems/weapons/weapon_fx.gd`, `data/weapons/*.tres`, `world/weapons/*.tscn`, `tools/build_weapons.gd` | 647 + 76 + 228 + 433 | Hitscan and melee, pellets/spread, semi/auto, per-weapon ammo *units* with their own fill, mag swap vs per-round reload (shotgun), revolver cylinder/speedloader choreography, slide lock, dropped mags, ejected brass, inspect, wall pull-back, procedural viewmodel sway/bob/kick, tracers/impacts/muzzle flash/smoke, NPC "gunshot" reporting, hitmarkers |
| 4 | Health / damage | `systems/combat/health.gd` | 71 | HP, headshot zone (`head_height`) with a multiplier, damaged/died/healed/revived signals |
| 5 | NPC agent | `npcs/npc.gd`, `npcs/npc.tscn` | 573 | Brain (behaviour FSM, staggered think 0.25 s near / 1 s far), perception (`perceive()` events + "gun pointed at me"), motor (NavigationAgent3D, stuck detection), procedural walk/cower/phone/gesture animation, ranged/melee attacks, barks (`say`), dialogue by mood, knock-out and respawn after 45 s |
| 6 | NPC behaviours | `systems/npc/behaviors/{routine,talk,flee,cower,call_help,respond,attack,scripted}.gd` + `npc_behavior.gd` | ~230 | Small `RefCounted` states: `enter/exit/tick → next state name` |
| 7 | NPC data | `systems/npc/{npc_profile,routine_step,npc_place}.gd`, `data/npcs/*.tres` | ~85 | Role, looks, bravery, aggressive, responder, calls_help, combat style/accuracy, 8 bark pools, daily routine by hour (STAY/WANDER/PATROL/HIDE at tagged places) |
| 8 | NPC director | `systems/npc/npc_director.gd` | 62 | Pushes events to NPCs in a radius, routes help calls to the 2 nearest responders, place-tag lookup, game hour |
| 9 | NPC looks | `npcs/npc_model.gd` | 453 | Runtime low-poly body: skin, build, hair, beard, face, clothes per role, legs and arms named for animation; stable per NPC name |
| 10 | Casino rules | `systems/casino/{blackjack_game,roulette_game,slot_machine_game,casino_rng}.gd` | 489 + 159 + 92 + 46 | Blackjack: 6-deck shoe, S17, peek, insurance, 3 spots, split up to 4, double, Perfect Pairs & 21+3 side bets, event log. European roulette with all inside/outside bets. 3-reel weighted slots with an exact, tested RTP (96.7 %). Unbiased RNG. |
| 11 | Casino 3D play | `systems/casino/world/{casino_seat,blackjack_seat,roulette_seat,slot_seat,playing_card,casino_props}.gd`, `world/props/{blackjack_table,casino_table,roulette_table,slot_*}.tscn` | 261 + 889 + 799 + 653 + 184 + 110 | Sit down → camera glides to the table; the dealer NPC gestures; cards slide from the shoe and flip; the roulette ball follows a solved path into the decided pocket; slot reels stop on decided symbols; mouse-drag lever; chip stacks; jackpot coins |
| 12 | Casino UI | `ui/casino/casino_overlay.gd` | 156 | Bet bar, balance, clickable action keys, result banner |
| 13 | Economy | `systems/economy/economy.gd` | 135 | Validated int cash, Result codes, buy/sell atomically with the inventory, transaction history, money formatting |
| 14 | Items & inventory | `systems/items/item_data.gd`, `systems/inventory/inventory.gd`, `data/items/*.tres` | 57 + 237 | Slot inventory with stacking; ammo units with per-unit fill; loose-round take/add; save/load with legacy ammo migration |
| 15 | Shops | `systems/shops/{shop_data,shop_entry}.gd`, `data/shops/*.tres`, `ui/shop/shop_ui.gd` | 69 + 390 | Price/stock/buy-back rules, sell ratio, buy/sell UI with quantity confirm |
| 16 | Progression | `systems/progression/{progression,notify}.gd` | 222 | 5 levels with multi-requirement gates, reputation (min -50), contacts, 12 milestones, unlocks, `meets()` |
| 17 | Missions | `systems/missions/{missions,mission_data}.gd`, `data/missions/*.tres` | 394 + 56 | 7 kinds, 7 goal types (REACH, DELIVER, BRING, TALK, CASINO_WINS, **KNOCKOUT**, OWN_BUSINESSES), availability gates and chains, time limits, rewards, 3D beacon, talk hand-ins |
| 18 | Businesses | `systems/business/*.gd`, `data/businesses/*.tres`, `ui/business/business_ui.gd` | ~330 | Buy a business, stock, hourly customers, register, upgrades, raids |
| 19 | World events | `systems/events/{world_events,world_event}.gd`, `kinds/{bet_challenge,special_deal,npc_fight,casino_fiesta,scam,chase}.gd` | ~810 | Scheduler (max 1 active, 120 s gap, per-kind cooldowns) + 6 events that claim NPCs through the `scripted` behaviour |
| 20 | Day/night | `systems/day_night_cycle.gd` | 83 | Sun/moon, sky/ambient/fog tint, night lights group, glow materials, T to fast-forward |
| 21 | Audio | `systems/audio/{sfx,audio_director}.gd`, `tools/build_audio.gd`, `assets/audio/**` | 272 + 95 + 312 | Synthesised SFX with variants and 3D playback; zone music/ambience cross-fades |
| 22 | Save | `systems/save/save_game.gd` | 63 | Versioned JSON: economy, inventory, progression, businesses, missions, loaded rounds, hour |
| 23 | UI framework | `ui/hud.gd/.tscn`, `ui/combat_hud.gd`, `ui/notifications.gd`, `ui/common/menu_window.gd`, `ui/choice_dialog.gd`, `ui/journal/journal_ui.gd`, `ui/inventory/inventory_ui.gd`, `ui/theme/paradise_theme.tres` | ~1,400 | Prompt/crosshair/money, health/ammo/slots/hitmarker/death screen, toasts and tracker, reusable menu frame, choice dialog, journal, inventory |
| 24 | Game state | `systems/game_manager.gd` | 82 | Pause, one-menu-at-a-time, mouse capture, disables player controls, clears static caches on exit |
| 25 | Content builder | `tools/build_palm_bay.gd`, `tools/build_weapons.gd`, `tools/mesh_kit.gd` | 2,674 + 433 + 321 | Generates everything in `world/`, `materials/`, `npcs/npc.tscn` |
| 26 | Dev tools | `tools/screenshot*.gd`, `tools/npc_lineup.gd` | ~170 | Scripted screenshots and an NPC lineup |
| 27 | Tests | `tests/*.gd` | ~2,700 | 13 headless suites |

### 2.2 Content (assets / data)

| Content | Where | BOUNTY relevance |
|---|---|---|
| Town "Palm Bay" (coast road, plaza, fountain, terraces, stairs, alley, harbour, beach) + navmesh | `world/palm_bay/` (generated) | Tropical: replace |
| Buildings: casino (with interior + 2 blackjack, 1 roulette, 5 slots, 3 staff NPCs), 5 houses, apartment, shop, weapon shop, tiki bar, harbour shed | `world/buildings/` (generated) | Generators adapt to western false-fronts; casino interior → saloon interior |
| 48 props | `world/props/` (generated) | Keep: barrel, crate, fence, bench, rock_a/b, sign, pickups. Drop: palms, cars, taxi, containers, hydrant, bus stop, surfboard, parasols, loungers, boats, lifeguard tower |
| Weapon models: pistol, revolver, smg, shotgun, machete, bat | `world/weapons/` (generated) | Revolver and shotgun are the base for western guns. Pistol/SMG are cut. Machete → knife |
| 37 materials (palette) | `materials/` (generated) | Keep the pipeline, retune the palette (desert, weathered wood, adobe) |
| Water shader | `world/water/water.gdshader` | Reuse for the river / water troughs |
| Music/ambience (island, casino, waves, wind, night) + footsteps (sand, wood, carpet, stone) | `assets/audio/` (generated) | Wind, night, wood/stone/sand steps carry over. Replace music |
| Icons (items, slot symbols) | `assets/icons/` | Replace with western icons |
| 11 NPC profiles, 17 missions, 27 items, 4 shops, 5 businesses | `data/` | Content gets rewritten. The *schemas* are the asset |

### 2.3 Input map (project.godot)
WASD, Shift sprint, Space jump, E interact, R reload, F inspect, LMB/RMB, Esc pause, Tab inventory, J journal, T debug time, 1-4 slots, wheel next/prev, X holster.
BOUNTY adds: aim (RMB, which already exists as `secondary_action`), mount/dismount, whistle for your horse, throw (dynamite), lasso, binoculars, hands up/negotiate, a melee key, camera shoulder swap.

### 2.4 Baseline test run (Godot 4.7.2, headless)
**All 13 suites pass** (`smoke`, `player`, `interaction`, `economy`, `shop`, `casino`, `casino_world`, `weapon`, `npc`, `progression`, `mission`, `event`, `palm_bay_walk`). The project therefore works on 4.7.2, which is what the uncommitted `project.godot` change points at.
Noise that isn't a failure but should be tracked:
- Almost every suite ends with `ERROR: 3 resources still in use at exit`.
- Several suites print `WARNING: 6–17 ObjectDB instances were leaked at exit` (see A13).
- `economy_test` prints `ERROR: Economy.cash is read-only` on purpose: it tests that guard.
- `progression_test` prints `SaveGame: unsupported version 999` on purpose.

---

## 3. Migration table (REUSE / ADAPT / REBUILD / NEW)

> REUSE = keep as is (maybe new data). ADAPT = keep the foundation, change it for BOUNTY. REBUILD = this implementation doesn't fit. NEW = doesn't exist yet.

### 3.1 Core & player

| System | Files | Class | Why |
|---|---|---|---|
| Game state / menus | `systems/game_manager.gd` | **ADAPT** | The pause and one-menu logic is good. It toggles *the* player (`get_first_node_in_group("player")`), so it needs to address the *local* player. Pause can't freeze the tree in co-op, so split "menu open" from "world paused". |
| Movement physics | `player/player.gd` (`_handle_movement`, `_handle_jump`, gravity, coyote, fall damage, respawn) | **ADAPT** | The movement tuning is solid and is kept. Moving relative to the *camera yaw* instead of the body, and turning the body toward movement/aim, is a small change. The respawn "hospital fee" becomes a doctor's fee in town. |
| First-person camera | `player/player.gd` (`_update_camera`, head bob, strafe tilt, death roll), `player.tscn` `Head/Camera3D` | **REBUILD** | Third person needs a camera rig: a spring arm, an over-shoulder offset, aim zoom, shoulder swap and collision. Keep the top-level camera trick (no physics-tick lag), the shake (`trauma`), recoil recovery and the sprint FOV. Drop head bob; footsteps move to animation/foot timing. |
| Player avatar | none (the player is invisible, only the viewmodel is drawn) | **NEW**, built on `npcs/npc_model.gd` | Third person needs a visible character. **Reuse `NpcModel.build()`** so players and NPCs share one art style and rig naming (`ArmL/ArmR/LegL/LegR/Head/Hat`), and the same body works for remote co-op players. Add an upper-body aim pose and holding a gun in the hand. |
| Player input | `Input.*` calls inside `player.gd` and `weapon_holder.gd` | **ADAPT** | Route input through a small `PlayerInput` component that produces an "intent" (move, aim point, fire, reload…). It costs little now and makes the later multiplayer work (remote players, server simulation) possible. |
| Health | `systems/combat/health.gd` | **REUSE + extend** | Clean and generic. Add: a damage *type* (lethal / non-lethal / explosive), a *downed/incapacitated* state that is separate from dead (for capturing alive and for co-op revive), an `armour` reduction (Harnas), and heal-over-time (Medkit). Today's headshot zone stays. |
| Fall damage, recoil, shake | `player/player.gd` | **REUSE** | They move into the new controller and camera rig unchanged. |

### 3.2 Weapons & combat

| System | Files | Class | Why |
|---|---|---|---|
| Weapon definition | `systems/weapons/weapon_data.gd`, `data/weapons/*.tres` | **ADAPT** | The schema (damage, pellets, spread, range, fire rate, recoil, sounds) carries over fully. Replace `reload_per_round: bool` + `magazine_size` with a `ReloadStyle` enum and add `action_time` (hammer/lever cycle), `hip_spread` vs `aim_spread`, `damage_falloff`, `nonlethal` (for blunt and lasso). Replace the hand-maintained `PATHS` list with a directory scan (like `ItemData.find` and `Missions` already do). |
| Fire / hit / reload logic | `player/weapon_holder.gd` (`fire`, `_shoot_ray`, `_apply_hit`, `_melee`, `start_reload`, `_reload_step`, ammo bookkeeping, save/load of loaded rounds) | **ADAPT (extract)** | The logic is good but it's tangled with viewmodel animation and input in one 647-line node. Extract a `WeaponController` (state: equipped, chamber, cooldown, reload state machine, hit resolution) that both players and NPCs can use. Third-person aim: raycast from the camera to find the aim point, then trace from the muzzle to that point so you can't shoot around corners. |
| First-person viewmodel animation | `weapon_holder.gd` (`_animate`, `_reload_pose`, `_drop_magazine`, inspect, wall pull-back, sway) | **REBUILD** (mostly retired) | Third person doesn't show hands up close. Keep the **moving-part tweens** in `_fire_parts()` (cylinder turn, hammer, pump, ejected casings), because they work on a gun held by a character too. The hand/arm reload choreography gets replaced by character arm poses. Keep the code on a branch or tag in case a first-person aim mode is added later. |
| Weapon FX | `systems/weapons/weapon_fx.gd` | **REUSE** | Tracers, impacts, muzzle flash, smoke and floating text are style-neutral. Add more black-powder smoke for the period. |
| Weapon models | `tools/build_weapons.gd`, `world/weapons/*.tscn` | **ADAPT** | The builder already makes a revolver (Cylinder, Hammer) and a shotgun (Pump). Add a **lever-action rifle** (new moving part: `Lever`) and a **double-barrel shotgun** (new: `Breech` hinge), turn the machete into a knife, and cut the pistol and SMG. The viewmodel hands (`Hand`, `SupportHand`, `ArmL`) are dropped for world models. NPCs currently borrow `pistol.tscn` (`npc.gd` `GUN_PATH`), which becomes the revolver. |
| Ammo & reload model | `inventory.gd` (`fills`, `take_unit`, `add_unit`, `take_rounds`, `add_rounds`), `data/items/{speedloader,mag_pistol,mag_smg,shell_box}.tres` | **ADAPT** | Western guns load **loose cartridges**, not magazines. The `take_rounds`/`add_rounds` path (today used by the shotgun) is exactly that, so it's reused. The per-unit magazine fill (`fills`, `take_unit`, slide lock, mag drop) stops being used by any weapon. Leave it in until the tests are ported, then remove it. |
| Melee | `weapon_holder.gd` `_melee` (3-ray fan) | **REUSE** | Becomes the knife and a fist punch, with a short-range sphere/cone check in third person. |
| Combat HUD | `ui/combat_hud.gd` | **ADAPT** | The health bar, hitmarker, damage vignette and death screen stay. The ammo counter becomes a **chamber display** (6 cylinder chambers, the rifle's tube count, 2 barrels). The slot strip stays. |
| Dynamite | none | **NEW** | Thrown physics projectile with a fuse, area damage and knockback; reports `"explosion"` to `NpcDirector`. |
| Lasso | none | **NEW** | Key capture tool: a rope throw that binds or pulls a target (applies a "bound" state to a downed or fleeing NPC). Depends on the NPC captive state (§3.3). |
| Binoculars | none | **NEW** | Zoomed camera mode. Spotting a target marks them and reveals bounty info (a link to the clue system). |
| Cover | none | **NEW (later)** | The GDD shows shootouts. A light "lean/crouch behind cover" can come after the core loop. |

**Western reload logic (it doesn't copy magazine logic):**

| Weapon | Real mechanism | `ReloadStyle` | Behaviour |
|---|---|---|---|
| Single-action revolver (Colt-style) | Loading gate, eject and load one chamber at a time; hammer cocked per shot | `PER_ROUND` (as the shotgun does today) + `action_time` for the hammer | Reload is interruptible and partial reloads are allowed. Optional "fan the hammer" (fast, inaccurate). **No speedloader:** it's from the wrong period and the item gets removed. A *break-top* revolver variant (Schofield-style) could be a shop upgrade: `BREAK_OPEN` = dump all, then load faster per round. |
| Lever-action rifle | Tube magazine fed through a side gate; lever cycled per shot | `PER_ROUND` + `action_time` (lever) | Same code path as the shotgun today. The `Lever` part animates per shot. |
| Double-barrel shotgun | Break action, 2 shells | `BREAK_OPEN` (new) | Open the breech, extract the spent shells (keep any live ones), insert up to 2, close. |
| Pump shotgun (optional, period ~1897) | Tube + pump | `PER_ROUND` | This is exactly today's shotgun, so it can stay as a late-game unlock. |
| Ammo | Cartridge boxes by calibre | rounds pool in the inventory | Optional: the revolver and rifle share a calibre (historically accurate, and a nice economy choice). |

### 3.3 NPC & AI

| System | Files | Class | Why |
|---|---|---|---|
| Behaviour architecture | `systems/npc/behaviors/npc_behavior.gd` (+ `BEHAVIORS` in `npc.gd`) | **REUSE** | Small, testable states with `enter/exit/tick → next` are exactly the right base. Change: the registry moves out of `npc.gd` into a registry the profiles can extend. |
| Existing behaviours | `routine`, `talk`, `flee`, `cower`, `call_help`, `respond`, `attack`, `scripted` | **REUSE / ADAPT** | `routine` (time-of-day schedules) is ready for townsfolk. `flee` and `cower` work for targets and civilians. `call_help` + `respond` is a sheriff and posse in a few lines. `attack` needs cover/distance logic for gunfights. `scripted` stays for events and cutscenes. |
| NPC agent | `npcs/npc.gd` | **ADAPT (split)** | 573 lines doing brain, perception, motor, animation, combat, barks, dialogue, looks, interaction and respawn. Split it into components on the same body: `NpcBrain` (FSM), `NpcPerception`, `NpcMotor` (nav, speed, stuck handling, later mounting a horse), `NpcAnimator`, `NpcCombat` (uses the shared `WeaponController`), `NpcVoice` (barks). Behaviours keep calling the same API (`move_to`, `face`, `say_random`, `threat`…), so the behaviour scripts barely change. |
| NPC ranged combat | `npc.gd` `attack()` (dice-roll hit chance, `shot_pistol`) | **ADAPT** | Today the NPC rolls a chance and calls `take_damage` directly. Route it through the same weapon resolution as the player so revolvers, rifles and shotguns behave the same for everyone, then add accuracy and reaction-time profiles. |
| Perception | `npc.gd` `perceive()`, `_react_to_player()` | **ADAPT** | Keep the cheap event push (`NpcDirector.report`). Add a sight cone plus an awareness meter (for "choose how to approach" the gang camp and for tracking), recognising a *wanted* face, and reacting to *any* player rather than "the player". |
| NPC profile | `systems/npc/npc_profile.gd`, `data/npcs/*.tres` | **ADAPT** | Split into sub-resources: `Looks`, `Personality` (bravery, greed, loyalty, honesty, which drive negotiation and surrender), `CombatStyle`, `Barks`, `Routine`. Replace the `Role` enum (RESIDENT, TOURIST, CASINO_STAFF…) with **`Role` + `Faction`**: Townsfolk, Sheriff/Deputy, Outlaw, Gang member, Bounty target, Rival bounty hunter, Bartender, Dealer, Guard. The faction carries relations (law / town / gang X / hunters / the society) for the story and reputation. |
| NPC looks | `npcs/npc_model.gd` | **ADAPT** | The generator approach is perfect for low-poly variety. Swap the wardrobe for cowboy hats (brims), vests, dusters, bandanas, badges, gun belts, chaps and dresses, keyed by role and faction. The same builder dresses the player avatar. |
| NPC director | `systems/npc/npc_director.gd` | **ADAPT** | Keep event routing and help calls. Change `player()` to `players()` / `nearest_player(pos)`. Add an `npc_id` registry (replacing node-name lookups, see §4) and region-based simulation, so NPCs far from every player sleep or simplify. |
| Respawn | `npc.gd` `_on_died` → `respawn()` after `respawn_time` 45 s | **ADAPT** | Everyone respawning at home doesn't work with bounties. Make it per profile: townsfolk respawn and targets never do. Separate **downed** (can be captured), **bound** (captive), **dead** (body stays and can be carried as proof). |
| Routine & places | `routine_step.gd`, `npc_place.gd` | **REUSE** | Tags such as `saloon_bar`, `jail`, `mine_entrance` and `camp_fire` work as they are. Add a *travel* activity across regions (targets moving between locations, a train schedule). |
| Dialogue | `npc_talk.gd`, `npc.gd` `dialogue_line()`, `ui/choice_dialog.gd` | **ADAPT + NEW** | Today it's one line per E press. BOUNTY needs short **branching conversations**: asking about rumours (bounty leads), bribing, threatening, negotiating a surrender. `ChoiceDialog.ask(title, text, options, callback)` is already a working option UI. Add a small `DialogueData` resource (nodes + conditions + effects) on top of it. |
| New behaviours | none | **NEW** | `surrender` (hands up, kneel, can be bound), `negotiate` (offers a bribe or info), `take_cover`, `travel` (A→B across regions, later on horseback), `guard` (stationary watch with a sight cone), `follow/escort` (gang following its leader, a captive following the player), `captive` (bound, led, put on a horse), `search` (investigate the last known position), `duel` (stand-off, draw on a cue, which drives the "betting on duels" saloon feature). |
| Bounty target "brain" | none | **NEW** (`TargetPersonality` data + the behaviours above) | Decides flee vs fight vs negotiate vs surrender from personality, health, odds (allies alive vs players present), player reputation and whether the player has a gun drawn. |
| Rival bounty hunters | none | **NEW** | NPCs with the same goal as you: they compete for your target or try to steal your captive. The behaviours above combined with a faction. |

### 3.4 Interaction, inventory, economy, shops

| System | Files | Class | Why |
|---|---|---|---|
| `Interactable` base + subclasses | `systems/interaction/interactable.gd`, `interactables/*.gd` | **REUSE** | Generic and clean. `door` (swinging saloon doors), `pickup`, `shop_counter`, `npc_talk`, `casino_table`, `toggle_switch` all carry over. Add: `BountyBoard`, `JailCell`/`TurnIn`, `HitchingPost`, `Bed` (save/sleep), `BarCounter`. |
| `Interactor` (camera raycast) | `player/interactor.gd` | **ADAPT** | A camera ray 2.6 m from a first-person eye doesn't work in third person. Select the best interactable in an `Area3D` around the character, scored by distance and how well it lines up with the camera. Prompts and signals stay. |
| Inventory | `systems/inventory/inventory.gd` | **REUSE** (class) / **ADAPT** (autoload) | The `Inventory` class is generic. The **autoload** `PlayerInventory` *is* the one player's bag; that becomes an `Inventory` node per player. `Backpack` raises `capacity`. |
| Equipment | none | **NEW** | Slots for hat, armour (Harnas), backpack, holster(s), long-gun sling, horse. Equipment modifies stats (armour → `Health`, backpack → capacity, hat → cosmetic/reputation). |
| Items | `systems/items/item_data.gd`, `data/items/*.tres` | **ADAPT** | Keep the schema. Categories: replace CONTRABAND with `TOOL` (lasso, binoculars), `EQUIPMENT`, `MEDICAL`, `EVIDENCE` (wanted poster, proof). Rewrite the content (coffee, whiskey, jerky, cartridge boxes, medkit…). |
| Economy | `systems/economy/economy.gd` | **REUSE** | Strong: one chokepoint, validated ints, Result codes, history. For co-op: turn it into a `Wallet` per player (the autoload becomes a façade over the local player's wallet) and keep the rule that nothing else changes money. Money format `$ 1.200` matches the GDD. |
| Shops | `systems/shops/*.gd`, `data/shops/*.tres`, `ui/shop/shop_ui.gd` | **REUSE** | New data: general store, gunsmith, doctor, stable, saloon bar, fence (replaces `black_market`). Add a **price modifier from reputation** (GDD: stealing a lot means higher prices). Reskin the UI. |
| Businesses | `systems/business/*`, `data/businesses/*`, `ui/business/business_ui.gd` | **PARK** (keep the code, unregister the content) | Not in the GDD. `Progression` level gates use `businesses` and `Missions` listens to `Businesses.business_changed`. Remove those couplings first, then drop the autoload and content. The code stays in git for a possible "ranch/property" feature later. **Your call.** |

### 3.5 Saloon & gambling

| System | Files | Class | Why |
|---|---|---|---|
| RNG | `systems/casino/casino_rng.gd` | **REUSE** | Unbiased and seedable. Every new game uses it. |
| Blackjack rules | `systems/casino/blackjack_game.gd` | **REUSE** | "Twenty-one" was a real saloon game. Keep the rules **including the side bets** (Perfect Pairs, 21+3), which ship at launch (decided). |
| Roulette rules | `systems/casino/roulette_game.gd` | **REUSE** | Roulette wheels were common in Western gambling halls. |
| Slot rules | `systems/casino/slot_machine_game.gd` | **REUSE + reskin (post-launch)** | Not in the launch saloon (decided); the code and tests stay. The 3-reel "Liberty Bell" machine is 1890s, so it fits the period. New symbol names and icons (horseshoe, bell, star, card suits, gold nugget, Liberty Bell = jackpot) and new themes (`THEMES` in `slot_seat.gd`). The weights and RTP stay. |
| Seat framework | `systems/casino/world/casino_seat.gd` | **ADAPT** | The pattern (sit → camera glides to the table, the overlay takes input, `busy` lock, `_gen` guard) is exactly right for poker and dice too. Changes: find *the local* player and camera instead of `get_first_node_in_group("player")`, and show the player sitting in the chair in third person instead of hiding them. `_find_staff("Dealer")` (a node-name substring within 2.8 m) becomes an exported `NodePath`/`npc_id`. |
| Blackjack / roulette / slot tables | `blackjack_seat.gd`, `roulette_seat.gd`, `slot_seat.gd`, `world/props/{blackjack_table,roulette_table,slot_*}.tscn` | **ADAPT (reskin)** | Each table is a self-contained prop scene (`StaticBody3D` + `Interactable` + `Game`), so they can be **dropped into the saloon unchanged**. Restyle: wooden table rims, worn felt, clay/bone chips (`casino_props.gd` `CHIPS` colours), oil-lamp light instead of neon, a western slot cabinet. All animation code (card dealing, ball physics, reels, lever drag) stays. |
| Cards & chips | `playing_card.gd`, `casino_props.gd` | **REUSE** | The card backs and chip colours are constants. Poker reuses both. |
| Casino overlay | `ui/casino/casino_overlay.gd` | **REUSE + reskin** | Already game-agnostic (`status()`, `_actions()`). |
| Poker | none | **NEW (after the MVP, committed)** | Five-card draw (the period standard), at a table against 2–5 NPC players. Needs `PokerGame` (rules, pot, side pots, hand evaluator; unit-testable like blackjack), `PokerSeat` (reuses `CasinoSeat`, `PlayingCard`, chips, the dealer gestures) and `PokerAI` (hand strength + personality: tight/loose, bluff rate, tells, which feed the "rumours" system). Built so seats can later be taken by co-op players. |
| Dice | none | **NEW (launch)** | **Liar's Dice** (social, bluffing, works for co-op). `DiceGame` (rules, bids, challenges; unit-testable like blackjack) + bid AI with NPC personalities + `DiceSeat` on `CasinoSeat`. Dice results are decided in code first and the 3D dice show them, like the roulette ball. |
| Betting on duels | none | **NEW** | Depends on the NPC `duel` behaviour. A bookmaker NPC takes bets, then two NPCs (or a player) duel in the street. |
| Drinking | none | **NEW** | A bar counter (shop) plus a "drunk" status: camera sway, aim spread, braver dialogue options. |
| Stakes beyond money | all games call `Economy.spend/earn` directly | **NEW** (`Stake` abstraction) | GDD: weapon, health, inventory, a future mission. Keep house games (blackjack, roulette, slots) **cash only**. Add item and other stakes to **player-vs-NPC games** (poker pots, duel bets, side wagers) through a `Stake` resource (cash / item / health / bounty share) resolved by one `Wagers` service. That avoids touching tested payout code. |

### 3.6 Bounty, missions, progression, events

| System | Files | Class | Why |
|---|---|---|---|
| Missions framework | `systems/missions/*`, `data/missions/*` | **ADAPT** | Availability gates, chains (`after_mission`), rewards, the beacon, talk hand-ins and save/load all carry over. It becomes the system for **jobs and story missions**. `ruiz_manny.tres` (police asks you to take out Manny, `KNOCKOUT` goal) is already a proto-bounty. |
| Bounty framework | none | **NEW** (core of the game) | `BountyData` (target archetype, crimes, base reward, alive multiplier, dead penalty, difficulty, reputation needed, region, gang size, special setup: saloon / camp / train / mine) → `BountyInstance` with states `POSTED → ACCEPTED → LEAD_FOUND → LOCATED → ENGAGED → CAPTURED / KILLED / ESCAPED → TURNED_IN / FAILED`. Plus the clue/lead system (rumours from NPCs, tracks, binocular spotting), a target/gang spawner per location, turn-in at the sheriff (jail cell for captives, body for dead), handcrafted story bounties + templated repeatables. Reuses `Missions` patterns (signals, beacon, save) but lives in its own autoload `Bounties`. |
| Wanted posters | none | **NEW** | A board interactable plus a poster UI (paper card with portrait, name, crimes, reward, "Dead or Alive"). The portrait comes from the target's `NpcModel` look, rendered to a `SubViewport`. |
| Progression | `systems/progression/progression.gd` | **ADAPT** | Keep stats, milestones, contacts, unlocks, `meets()`. Replace `LEVELS` with the GDD tiers (Nobody 0 / Bounty Hunter 50 / Gunslinger 200 / Outlaw 500 / Legend 1000) driven by **fame**, plus a second axis **Honour (law ↔ outlaw)**: alive capture → +law trust, kills → +outlaw respect, theft → notoriety (price modifier), good deeds → extra jobs. The full GDD settles the 500 tier: it's **"Outlaw / Hero"**, so the tier title comes from the honour axis. Each tier also unlocks stats (faster reloads, better horses, faction perks). Remove the `businesses` requirement. |
| Faction standing | none | **NEW** | Law (Marshal Elias Ward), Railroad (Evelyn Ward), Outlaws (Silas Crow), The Broker, rival hunters (Jonah Pike). Drives the act structure, the four endings (LAW / OUTLAW / FREE AGENTS / DOUBLE-CROSS) and NPC hostility. |
| Notifications / tracker | `ui/notifications.gd`, `systems/progression/notify.gd` | **REUSE** | Toasts and a tracker, style-neutral (apart from the theme). |
| World events | `systems/events/*` | **ADAPT** | The scheduler is a strong base for a living frontier. Re-theme the kinds: `chase` → pickpocket/horse thief, `npc_fight` → saloon brawl, `scam` → card cheat, `bet_challenge` → arm wrestling / shooting contest, `special_deal` → travelling salesman, `casino_fiesta` → poker night. New: stagecoach hold-up, bank robbery, ambush on the trail. Make the "player" checks work for multiple players. |
| Journal | `ui/journal/journal_ui.gd` | **ADAPT** | Tabs become: Bounties (active / available / done), Jobs, Reputation & factions, Contacts. |

### 3.7 World, travel, audio, save, UI

| System | Files | Class | Why |
|---|---|---|---|
| World content (Palm Bay) | `world/palm_bay/palm_bay.tscn`, `world/buildings/*.tscn`, most of `world/props/*.tscn` | **REBUILD** | Tropical coastal town: none of the layout fits Red Creek. |
| World builder infrastructure | `tools/build_palm_bay.gd` helpers (`mat`, `box`, `cyl`, `collider`, `door`, `window`, `label`, `place`, `save_scene`, `spline`, `ribbon`, `walkway`, navmesh bake), `tools/mesh_kit.gd` | **ADAPT** | The pipeline is valuable and keeps the art style consistent. Split the 2,674-line file into a builder library (`tools/builder/*.gd`) and one builder per location (`build_red_creek_town.gd`, `build_saloon.gd`, `build_mine.gd`, …). Generators such as `house()`, `shop()` and `casino_interior()` adapt into false-front stores, the saloon, the sheriff's office and so on. |
| Terrain | none (Palm Bay is hand-shaped slabs) | **NEW** | Red Creek needs hills, canyons, mountains and a river. Recommended: **builder-generated low-poly heightmap chunks** (faceted, vertex-coloured, matching the current style) with collision and a navmesh per chunk. Alternative: the Terrain3D plugin (smoother, but a different look and an extra dependency). |
| World streaming / regions | none (one scene) | **NEW** | Red Creek, Dustfall Desert, Blackstone Canyon, Old Mine, Pine Ridge, Rail Line, Outlaw Camp as sub-scenes with an NPC simulation bubble (§4). The GDD says the world is deliberately compact, so start with **all regions loaded** and only NPC sleep. Add real streaming only if profiling demands it. Keep interiors **seamless** like the casino today, which helps co-op. |
| Horses | none | **NEW** | Mountable `CharacterBody3D` (gaits, stamina, whistle-to-call, saddlebags = extra inventory, carry a captive on the back). NPCs ride too (fleeing targets, posses). |
| Wagon / stagecoach | none | **NEW (later)** | Path-following vehicles; stagecoach hold-up events. |
| Train | none | **NEW** | Path-follow moving platform (`AnimatableBody3D` cars), walkable roofs, NPC guards, the *Last Train* bounty and Act IV *The Red Creek Job*. Technically the riskiest feature (§5), especially once synced in co-op. |
| Day/night | `systems/day_night_cycle.gd` | **REUSE** | Retune the colours for the desert (hotter noon, deeper orange sunset). Campfire and lanterns use the `night_lights` group. |
| Water shader | `world/water/water.gdshader` | **REUSE** | The river. |
| SFX engine | `systems/audio/sfx.gd` | **REUSE** | Synthesised sounds, variants, buses. Add revolver, rifle, lever, spurs, horse, dynamite and swinging doors. Real samples can be dropped into `overrides` later. |
| Music/ambience director | `systems/audio/audio_director.gd`, `tools/build_audio.gd` | **ADAPT** | Hard-coded casino bounds (`CASINO_MIN/MAX`) become `AudioZone` `Area3D`s. New loops: saloon piano, desert wind, crickets, train. |
| Footsteps | `player.gd` `surface_sound()` | **ADAPT** | Drop the coordinate check (`z > 13.5 and x < 34.0` = beach). Keep `surface` metadata on colliders. New surfaces: dirt, boardwalk wood, saloon floor. |
| Save | `systems/save/save_game.gd` | **ADAPT** | Version 2 with per-player sections (wallet, inventory, equipment, loaded rounds) + world sections (bounties, factions, story flags, horse). No v1 migration is needed (new game). |
| HUD / menus | `ui/hud.*`, `ui/common/menu_window.gd`, `ui/choice_dialog.gd`, `ui/inventory/inventory_ui.gd`, `ui/theme/paradise_theme.tres` | **REUSE + reskin** | A new western theme (parchment, wood, brass, slab-serif). Inventory UI gets equipment slots. |
| Tests | `tests/*` | **REUSE** | Keep the runner. Casino rule tests stay valid **unchanged**, which makes them the regression guard for the reskin. Port the player/weapon/NPC tests as those systems change. |
| Screenshot tools | `tools/screenshot*.gd`, `tools/npc_lineup.gd` | **REUSE** | Useful for reviewing the art direction during the conversion. |
| Multiplayer layer | none | **NEW (later phase)** | Not implemented now. §5.3 lists what has to be true before it starts. |

---

## 4. Architectural problems found (with fixes)

| # | Problem | Evidence | Recommendation |
|---|---|---|---|
| A1 | **God scripts** | `npc.gd` 573 lines (brain, motor, animation, combat, voice, looks, interaction, respawn); `weapon_holder.gd` 647 (input + logic + viewmodel); `build_palm_bay.gd` 2,674 | Split as described in §3. Do it *when* each system is converted, not as a separate big-bang refactor. |
| A2 | **Single-player assumptions** in 19 runtime files | `get_first_node_in_group("player")` / `NpcDirector.player()` in `npc.gd`, `weapon_holder.gd`, `audio_director.gd`, `casino_seat.gd`, `missions.gd` (3×), `progression.gd`, `save_game.gd`, `game_manager.gd`, `world_events.gd`, the event kinds, `hud.gd`, `combat_hud.gd`, `notifications.gd`, `talk.gd`. Plus `PlayerInventory` and `Economy` *are* the one player's bag and wallet, `weapon_holder.gd` hard-codes `/root/PlayerInventory`, and `GameManager` pauses the whole tree. | Introduce a `Players` registry autoload (`local()`, `all()`, `nearest(pos)`). Give each player its own `Inventory` / `Wallet` / `Equipment` nodes. Keep the autoload names as façades over the *local* player so existing call sites keep working during the transition. |
| A3 | **Input read inside gameplay code** | `Input.is_action_*` in `player.gd` (4×) and `weapon_holder.gd` (7×) | A `PlayerInput` component produces intents. Gameplay consumes intents. This is needed for remote players and server simulation. |
| A4 | **Direct state mutation from the attacker** | `weapon_holder._apply_hit` and `npc.attack()` call `Health.take_damage` directly; NPC hits are dice rolls | Route through one `Combat.resolve_hit(attacker, target, weapon, hit)` function. Single-player stays identical, and multiplayer later only needs that one function to run on the server. |
| A5 | **Lookups by node name** | `Missions._find_npc` matches `n.name == target` (e.g. "Manny"); `CasinoSeat._find_staff("Dealer")` matches a name substring within 2.8 m; events use `npc.set_meta("event")` | An `npc_id` on `NpcProfile` or the NPC instance, registered in `NpcDirector`. Dealers become an exported `NodePath`. |
| A6 | **Hard-coded world coordinates** | `AudioDirector.CASINO_MIN/MAX`; `player.surface_sound()` beach check `z > 13.5 and x < 34.0` | Area-based zones and collider metadata. These *will* silently break when the map changes, so fix them in phase 1. |
| A7 | **Runtime code depends on `tools/`** | `blackjack_seat.gd`, `roulette_seat.gd`, `slot_seat.gd`, `playing_card.gd`, `casino_props.gd` preload `res://tools/mesh_kit.gd` | Move `mesh_kit.gd` to `systems/render/` (or `scripts/`). `tools/` should be editor-only and safe to exclude from exports. |
| A8 | **Generated scenes look editable but aren't** | The builder overwrites `world/**`, `materials/**`, `npcs/npc.tscn`; a hand edit in the editor is lost on the next run | Write generated output to `generated/` (or mark it with a header/README), and keep hand-authored scenes (the player, UI, gameplay scenes) separate. Decide per asset: generated *or* hand-made. |
| A9 | **Every NPC respawns, including named and quest NPCs** | `npc.gd` `_on_died` → `respawn()` after `respawn_time` (45 s) | Per-profile respawn policy and persistent bodies (§3.3). |
| A10 | **Inconsistent registration of data** | `WeaponData.PATHS` is a hand-kept list; `ItemData.find` and `Missions._ready` scan directories | Scan the directory everywhere (one `DataRegistry` helper). |
| A11 | **Cross-system coupling that blocks removing businesses** | `Progression.LEVELS[*].businesses`, `Missions` → `Businesses.business_changed`, `MissionData.Goal.OWN_BUSINESSES` | Remove the coupling before parking `Businesses`. |
| A12 | **Profile is one big resource** | `NpcProfile` mixes looks, personality, combat, 8 line pools and routine | Sub-resources (§3.3), so a bounty target = an outlaw `CombatStyle` + unique `Looks` + a shared `Barks` set. |
| A13 | **Static caches and leaks at exit** | `GameManager._exit_tree` clears static caches (`WeaponFx`, `WeaponData`, `PlayingCard`, `CasinoProps`) to avoid crashes; most tests still end with `ERROR: 3 resources still in use at exit` | Low priority, but track it: find the 3 leaked resources (`--verbose`) before adding more static caches (poker, dice, wanted posters). |
| A14 | **NPCs never sleep** | `npc.gd` `_process` runs for every NPC every frame (only *thinking* is throttled; `_animate` returns early when `far`) | Fine for 23 NPCs in one town, not for an open world. Add a simulation bubble: NPCs outside every player's region are disabled or simplified and their bounty state lives in data. |
| A15 | **One monolithic world scene** | `palm_bay.tscn` is 1.8 MB with one navmesh | Region sub-scenes with their own navmesh. Use `visibility_range` / HLOD for distant buildings. |
| A16 | **Pause model** | `GameManager.set_paused` sets `get_tree().paused` | A real pause doesn't exist in co-op. Keep it for single-player but put it behind `if not multiplayer`, and make menus *not* depend on pausing. |
| A17 | **Strings and naming** | All UI and dialogue strings are inline Dutch (no `tr()`); content ids mix Spanish/Dutch (`topo`, `lupe`, `tiki_loco`); `README.md` test command points at `C:/vesper-the-world-beneath`; `project.godot` says 4.7 (uncommitted) while the README says 4.6.1 | The content is being rewritten anyway. Decide now whether BOUNTY ships Dutch-only (the GDD is Dutch) or also English. If English, wrap new strings in `tr()` from day one. Fix the README and commit the engine version deliberately. |
| A18 | **Hit detection uses `find_on` on direct children only** | `Health.find_on`, `Interactable.find_on` | Fine today. Third-person characters need hitboxes (head/body/limbs) as child `Area3D`s, so allow walking up to the owner, or use a `Hurtbox` component that points to its `Health`. |

Bugs or risks found while reading (no repros run beyond the test suite):
- `npc.gd` `_on_damaged`: `info.get("source")` can be a freed node (the shooter disconnected or died) → `src.global_position` errors. Guard with `is_instance_valid`. This matters in co-op.
- `npc.gd` `dialogue_line()` uses `randi() % pool.size()`. A profile with an empty `lines_scared`/`lines_angry` pool crashes on modulo by zero. Current data is fine (all profiles fill them), but new BOUNTY profiles could trip it.
- `weapon_holder.gd` `_melee` uses `await` on a timer. If the holder is freed mid-swing (death, disconnect, scene change) the coroutine resumes on a freed object. The rest of the code deliberately uses `connect` instead of `await` for this reason (`player.gd` comment, `npc.gd` comment).
- `weapon_holder.gd` `_on_inventory_changed`: `WeaponData.all().filter(...).front()` on an empty array errors if a weapon item's `.tres` is renamed or removed during the migration.

---

## 5. BOUNTY target architecture

### 5.1 Principles
1. **Data-driven stays.** Every bounty, NPC, weapon, item, shop, job and dialogue is a `.tres`.
2. **Components on bodies.** Health, Hurtbox, Interactable, Inventory, Wallet, Equipment, WeaponController, Perception… as nodes, so players, NPCs and horses share them.
3. **Services stay autoloads, state moves to entities.** Autoloads hold *rules and registries* (`Economy` rules, `Bounties`, `NpcDirector`, `Players`). Per-actor *state* (cash, items, ammo) lives on the actor's nodes.
4. **One mutation path per concern** (already true for money: extend it to damage, items, bounty state, reputation). That makes "server authority" later a matter of where those functions run.
5. **Intent in, events out.** Input → intent → controller. Systems announce results through signals; UI only listens.

### 5.2 Module map

```
Players (autoload)            local(), all(), nearest(pos), joined/left signals
 └─ Player (scene)            CharacterBody3D
     ├─ PlayerInput           device input → intent (later: network input)
     ├─ ThirdPersonCamera     spring arm, shoulder, aim zoom, shake, recoil (local only)
     ├─ CharacterBody/Avatar  NpcModel-built body + AvatarAnimator (shared with NPCs)
     ├─ Health + Hurtboxes    head/body; downed state; armour
     ├─ WeaponController      equip/fire/reload state machine, uses WeaponData + Combat
     ├─ Interactor            area + camera-facing scoring
     ├─ Inventory / Wallet / Equipment
     └─ MountController       mount/dismount horse, ride
Combat (static/autoload)      resolve_hit(), explosions, damage types, NpcDirector.report
NpcDirector (autoload)        events, help routing, npc_id registry, simulation bubble
 └─ Npc (scene)               CharacterBody3D
     ├─ NpcBrain              behaviour FSM (existing NpcBehavior scripts + new ones)
     ├─ NpcPerception         events + sight cone + awareness
     ├─ NpcMotor              navigation (+ riding)
     ├─ AvatarAnimator        shared with Player
     ├─ WeaponController      same class as the player's
     ├─ Health + Hurtboxes, Voice, Interactables (talk / bind / search body)
     └─ profile: NpcProfile → Looks, Personality, CombatStyle, Barks, Routine, Faction
Bounties (autoload)           BountyData → BountyInstance lifecycle, leads, spawns, turn-in
Missions (autoload)           jobs & story missions (existing system, re-themed)
Reputation (= Progression)    fame tiers, honour axis, faction standing, milestones
Wagers (service)              Stake resolution for poker/duels/side bets (cash/item/health/…)
Saloon games                  CasinoSeat base → Blackjack/Roulette/Slot (existing) + Poker/Dice (new)
World                         Region scenes, RegionStreamer, AudioZones, NpcPlaces, DayNight
Save (SaveGame v2)            per-player + world sections
UI                            HUD, CombatHUD (chambers), Journal, Inventory+Equipment, Shop,
                              WantedPoster, Dialogue (on ChoiceDialog), SaloonOverlay
```

### 5.3 Being ready for multiplayer (design rules now, no networking code)
- Every gameplay mutation goes through a single function (`Economy`/`Wallet`, `Combat.resolve_hit`, `Inventory`, `Bounties.set_state`, `Reputation.add`). Later these run on the host only.
- No `get_first_node_in_group("player")` in new code. Use `Players.local()` for UI/camera and `Players.nearest()` / `all()` for gameplay.
- Players and NPCs read input/decisions from intents, not `Input` directly.
- The camera, HUD, viewmodel effects and screen shake are **local-only** nodes and never hold game state.
- Saloon tables: the game state (`BlackjackGame`, `PokerGame`) is separate from the seat visuals (already true). Seats need a "which player sits here" field so that up to 4 players can share a poker table.
- Bounty rewards: decide the split rule (shared vs per-player) in the data now (`BountyData.reward_split`).
- PvP is optional (GDD): keep a `friendly_fire` / `pvp_enabled` setting in `Combat` from the start.

---

## 6. Proposed folder & scene structure

Keep the current "feature folder = scene + script" convention (README). Changes are marked.

```
res://
├─ scenes/
│  ├─ main.tscn                    # World root + Players + UI (Player instanced by Players)
│  └─ boot.tscn                    # (new, later) menu → singleplayer/host/join
├─ player/
│  ├─ player.tscn / player.gd      # ADAPT: TP controller (movement kept)
│  ├─ third_person_camera.gd       # NEW
│  ├─ player_input.gd              # NEW
│  └─ interactor.gd                # ADAPT
├─ characters/                     # NEW: shared by player + NPCs
│  ├─ avatar_model.gd              # ← npcs/npc_model.gd (moved, western wardrobe)
│  ├─ avatar_animator.gd           # ← animation part of npc.gd
│  └─ hurtbox.gd
├─ npcs/
│  ├─ npc.tscn / npc.gd            # ADAPT: thin root, components below
│  └─ components/ brain.gd perception.gd motor.gd voice.gd
├─ horses/                         # NEW: horse.tscn, horse.gd, horse_model.gd
├─ systems/
│  ├─ core/        game_manager.gd, players.gd (new), data_registry.gd (new)
│  ├─ combat/      health.gd, combat.gd (new), explosion.gd (new)
│  ├─ weapons/     weapon_data.gd, weapon_controller.gd (← weapon_holder logic), weapon_fx.gd, throwables/
│  ├─ npc/         npc_director.gd, npc_profile.gd (+ sub-resources), routine_step.gd, npc_place.gd,
│  │               behaviors/ (existing 8 + surrender, negotiate, take_cover, travel, guard,
│  │                           follow, captive, search, duel)
│  ├─ bounties/    bounties.gd, bounty_data.gd, bounty_instance.gd, lead_data.gd, target_spawner.gd   (NEW)
│  ├─ dialogue/    dialogue_data.gd, dialogue_runner.gd                                              (NEW)
│  ├─ missions/    (existing, re-themed as jobs/story)
│  ├─ reputation/  ← progression/ (fame tiers, honour, factions)
│  ├─ economy/  inventory/  items/  shops/  equipment/ (new)
│  ├─ saloon/      ← casino/ (rules unchanged: blackjack_game, roulette_game, slot_machine_game, casino_rng;
│  │               new poker_game, dice_game, wagers.gd)
│  │   └─ world/   casino_seat.gd → saloon_seat.gd (class rename optional), *_seat.gd, poker_seat.gd, dice_seat.gd,
│  │               playing_card.gd, casino_props.gd
│  ├─ events/      world_events.gd, world_event.gd, kinds/ (re-themed + new)
│  ├─ world/       day_night_cycle.gd, region_streamer.gd (new), audio_zone.gd (new)
│  ├─ audio/       sfx.gd, audio_director.gd
│  ├─ render/      mesh_kit.gd  (← tools/mesh_kit.gd)
│  ├─ save/        save_game.gd (v2)
│  └─ business/    (parked: kept in git, removed from autoloads)
├─ data/
│  ├─ items/ weapons/ shops/ npcs/ missions/
│  ├─ bounties/   (new) card_shark.tres, dead_or_alive.tres, last_train.tres, wrong_man.tres, high_noon.tres, golden_caravan.tres, templates/
│  ├─ dialogue/   (new)
│  └─ factions/   (new) law.tres, railroad.tres, outlaws.tres, broker.tres, hunters.tres, townsfolk.tres
├─ world/                          # GENERATED by tools/builder (do not hand-edit), or move to generated/
│  ├─ red_creek/  red_creek.tscn (root), regions/{red_creek_town,dustfall_desert,blackstone_canyon,old_mine,pine_ridge,rail_line,outlaw_camp}.tscn
│  ├─ buildings/  saloon.tscn, sheriff_office.tscn, general_store.tscn, gunsmith.tscn, bank.tscn, stable.tscn, …
│  ├─ props/      (western set + kept: barrel, crate, fence, bench, rocks, sign, saloon tables)
│  ├─ weapons/    revolver, rifle, shotgun_double, knife, dynamite, lasso
│  ├─ vehicles/   (later) wagon, stagecoach, train
│  └─ water/      water.gdshader
├─ ui/  hud, combat_hud, notifications, common/, journal/, inventory/ (+equipment), shop/,
│       saloon/ (← casino/), bounty_board/ (new), dialogue/ (new), theme/bounty_theme.tres
├─ tools/  builder/ (library), build_red_creek.gd, build_saloon.gd, build_weapons.gd, build_audio.gd, screenshot*.gd
├─ tests/  (existing + bounty_test, poker_test, dice_test, npc_target_test, tp_player_test)
└─ docs/   BOUNTY_MIGRATION_PLAN.md
```

**Renaming rule:** rename only what changes. Move files *with* the Godot editor (or `git mv` plus a UID check) so `uid://` references stay valid. The casino rule classes keep their names (`BlackjackGame`, `RouletteGame`) so their tests stay unchanged.

---

## 7. Phased roadmap

> **Status 2026-12-04** (branch `bounty-migration`; all 16 suites and the two-process `coop_test` pass):
> - Done: Phases 0, 1 and 2 (third-person camera, avatar, aiming, V toggles first person).
> - Phase 3 (part): revolver + lasso + knife MVP kit, plus the rifle. Dynamite (G) and binoculars (B) are in.
> - Phase 5 (bounty loop with dead/alive, honour and fame titles) is done.
> - Phase 6 (Red Creek, saloon, townsfolk, built from the Low Poly Wild West kit) is done.
> - Phase 7 (part): Liar's Dice, whiskey and the quick-draw duel. Five-card draw poker is in too (ante $10, bet $20, draw up to 3). All four saloon games (dice, poker, blackjack, roulette) take and pay bets through the shared `Wagers` service, which keeps per-game totals.
> - Phase 8 (part): horses and the camp. Two more places outside town: the silver mine and the Dry Gulch ranch, linked by wagon trails. Each bounty has a fixed hideout. Terrain: five rolling hills (low-poly mounds with two-sided collision), Blackstone Canyon (a rock pass and the train robber's hideout) and Pine Ridge (a wooded hill). These cover every region the plan names.
> - Phase 9 (part): station and a shuttle train. Train robberies are in: every third arrival, outlaws hit the station and the railroad pays $120 to stop them.
> - Phase 10 (part): a 6-mission Red Creek story arc. Factions (law, outlaws, railroad) and three endings (Marshal, Railroad's Gun, King of the Badlands) are in, shown at the bounty board once every poster is done.
> - Phase 5b (part): co-op is in, as the `Coop` autoload, started with `--host` or `--join=IP`. It is host-authoritative over ENet. It syncs player positions. Named NPCs are run by the host, and clients show them as puppets (position, facing, health). Clients' hits are applied by the host (friendly fire follows `Combat.pvp_enabled`). F8 opens a host/join window, and pausing doesn't freeze the tree while online. Tested with two processes (`coop_test host` + `coop_test client`). NPCs the host spawns (bounty gangs, robbers) are replicated, and a claimed bounty pays every rider. Riders are synced too (the horse is put under the partner's body). Clients take, claim and drop posters through the host, and every board mirrors the host's bounty state. A downed partner can be revived (E) before a longer co-op respawn timer runs out. Next: shared saloon tables and a per-player wallet façade.
> - Red Creek NPCs speak English Western lines (`WesternBarks`), not the island's Dutch ones. Shop signs face the street (checked on screenshots).
> - Phase 4 (part): a `guard` behaviour for outlaw gangs (sight cone + hearing, shoots on sight, returns to its post via `npc.rest_behavior`). Outlaws' home is now set after they're placed at the camp. Kitty's rumours at the saloon tip jar (bounty direction/distance or gossip, shared in co-op), the GDD's "saloon informant" role.
> - Negotiate, as bribes: corrupt targets (`BountyData.bribe`: bank robber, train robber) offer money on surrender. Taking it costs honour and law standing, gains outlaw standing, and marks the poster "bribed".
> - A1 split, first step: `NpcVoice` (barks, E-dialogue) and `NpcAnimator` (walk cycle, poses, gestures) in `systems/npc/components/`. `npc.gd` keeps its public functions and forwards them, so callers don't change.
> - Phase 4 split of `npc.gd` done (610 -> ~395 lines, brain + perception + the public API stay): `NpcMotor` (move_to/steer_to/stop, rope and saddle-sling, the physics step), `NpcCombat` (attacks, the gun, sight, hurt/knocked out/respawn), `NpcLooks` (body build, shirt flash), `NpcInteraction` (talk vs. shop prompt, enable/hide), next to `NpcVoice` and `NpcAnimator`. State stays on the NPC so behaviours, co-op and tests are unchanged; the hit/knock-out float texts are English via `tr()` now. travel is in: some targets (`Bounties.travel_chance`, 35%) are still riding out when you take the poster - they lope along the trail from town to the hideout (`travel` behaviour: waypoints from `RedCreekTown.trail_to`, straight-line steering, sentry eyes on the way, back on the route after a fight, settle at the end); the poster and Kitty's rumours say so; mesas keep off the trails. take_cover is in: hurt (or cagey) gunfighters find a spot with something solid between them and the threat (`NpcCover`, physics rays, no navmesh), dash there in a straight line (`npc.steer_to`), duck, pop up to shoot, and get flushed out if you come close or walk round; co-op partners see the ducking and drawn guns (pose + gun in the NPC sync). Captive/follow is in: a hogtied target walks after you on the rope (`npc.lead`, direct steering, no navmesh needed), and is dragged along if you gallop off. Co-op Liar's Dice: partners at the table are dealt in by the host, get state rotated to their seat, and bid through the host; a seat that leaves goes to the house. Co-op five-card draw: partners at the table are dealt in, each antes and bets from their own wallet; the host waits for every human to draw, then to bet or fold, and settles; partners see only their own cards until the showdown. Co-op roulette: one wheel per table - the host picks every number (`RouletteSeat._shared_spin`), everyone seated with bets down rides on it from their own wallet. Co-op blackjack: everyone plays their own hands against the dealer; round results are announced to the table (`BlackjackSeat._table_news`).
> - Tracking (GDD §4) and the compass (GDD §13): each hunt lays a cold campfire off the trail with prints leading on (`TrackClue`, an Area3D you can walk over) and picks a townsperson as witness. Clues, Kitty's rumour and a binoculars sighting set `Bounties.lead` with a radius of guesswork; `CompassHud` (top of the screen) shows headings and the lead marker. Co-op: the host sends the clues to every partner, and any lead found is shared with the posse.
> - Bandages (Phase 3's medkit): C heals 40; Abe stocks them, the camp supply crate adds one.
> - Target profiles (GDD §5 / Phase 5): `BountyData.temper` - scared (bolts in the clearest direction away, gives up at 60% health or when run down), smart (relocates to the nearest other hideout via `travel` once the gang starts falling or they're hurt; rumours follow), aggressive (calls you out: gang stands down, a wager-free `Duel`; win = winged and surrenders, lose = shot and the fight's on); corrupt = bribe. Melee NPCs get a 0.3 m lunge (fixed a flaky npc_test).
> - Horses (Phase 8): stamina (a ~12 s gallop, blown below zero until 35% is back; bar under the compass), spooking via `NpcDirector.report("gunshot")` (riderless horses shy away; a close blast makes a ridden horse rear).
> - Betting on duels (GDD §7 live bets): `street_duel` world event (Red Creek only) - two townsfolk walk ten paces apart, a bookie calls odds (favourite 55-72%, 5% house edge), anyone within 30 m can back either side through `Wagers` ("duel_bet"), then steady... draw; the loser is winged, never killed. Host-side like the other events.
> - Horse hire and theft: `Horse.owned_by` / `hire_price` - stable horses hire for $5, Clint's Ghost can only be stolen (honour -1; if anyone sees it, law trust -2 and a "theft" report sends the law after you). Captive on horseback: a rope-led captive whose captor mounts is slung over the horse (`npc._sling`), lifted down on dismount; co-op shows it via the "slung" NPC pose.
> - Equipment: `Gear` (carried = worn, best piece per slot; no equip screen): `ItemData.gear_slot` hat/body/bag with `head_armor`, `armor`, `extra_slots`; `Health.armor`/`head_armor` applied in `take_damage`; bags raise `PlayerInventory.capacity` (never below what's packed); the avatar is re-dressed (vest, black hat, bedroll). Items: stetson, leather_duster, saddlebags (Abe), plate_vest (Gus). Chamber HUD: `CombatHud._draw_cylinder` for six-round, not-per-round guns. Co-op: armour is applied where the local player's Health takes damage.
> - Phase 8 story: `Story` autoload (`systems/story/story.gd`), state in Progression stats (`story_*`, saved). The GDD cast (Marshal Elias Ward, Mara Bell, Evelyn Ward, the Broker, Jonah Pike) is spawned in Red Creek from `Story.CAST`; Silas Crow is the act-5 poster (`BountyData.story_act`, aggressive = duel). Beats are choice dialogs on talk (`Story.on_talk`, "(!)" prompt): posters (I) -> ledger + Pike (II) -> Ward + Crow's letter (III) -> the payroll job (IV, guard / tip off / both) -> Crow's poster (V). Crow surrendering opens the final choice: LAW / OUTLAW / FREE AGENTS / DOUBLE-CROSS (`Factions.ENDINGS`, now the GDD's four; `Factions.ending()` falls back to standing if Crow dies). Journal shows the act and next step. Co-op: the story runs per machine; the host's act gates Crow's poster.
> - Walkable train + Last Train (GDD §16): the Coach is hollow (`Train._coach_shell`: floor + end platforms, side walls, end walls with doors, roof, benches, a lamp) with a `LastTrain` camp (group `train_camps`, Spawn0..2). The `last_train` poster spawns Ezra Vance + 2 guns as children of the coach (they ride along, "scripted" until someone in the party sees you within 9 m); the compass lead tracks the train; a hogtied target is reparented off the car. Travel side-steps now go perpendicular, wider each time (5 tries before a hop); witnesses must be alive and not story cast.
> - Golden Caravan (GDD §16): `golden_caravan` world event + `Stagecoach` (kinematic, team of two horses, driver pinned on the box, strongbox interactable). Bandits ambush at half the trail leg (held until they're dead; 5 s at the coach or a dead driver = they take it). Escort pays $300 (only if you shot one), rob = $1,500 with law/railroad/honour costs, rescue-then-rob = "double_cross". World events now only start on the co-op host.
> - GDD §16 examples now all in: The Card Shark, Dead or Alive (the canyon train robber), Last Train, The Wrong Man (`BountyData.maybe_innocent`: surrender -> hogtie or `let_innocent_go`, honour +2, story flag `clue_ring` that Ward's act-III scene picks up), High Noon (Deacon Hale alone at a `street_camps` spot on Main Street, aggressive = fast duel; `BountyData.gang` overrides gang size), The Golden Caravan (event).
> - Saloon §7 complete: `ArmWrestle` (Area3D at the spare saloon table, Big Earl; button-mash vs. a pushing opponent, drunk = more push but slips), `ShootingContest` (east end, six Health-bottles on a fence, 12 s to beat Sharp-Eye Sally), `horse_race` world event (three puppet `Horse`s with jockeys down the canyon trail, odds from win chances, pace wobbles each second, bets via `Wagers`). Fixes: unique caravan/robber NPC ids per run, street duels skip outlaws and cancel if a duellist vanishes, npc_test police-warning flake.
> - Gang Leader with hostages (Phase 8, Old Mine): `BountyData.hostages`; tied miners (scripted, cower, brave so they stay put) with a "Cut the miner loose" prompt (`Bounties.free_hostage`, routed through `Coop.bounty_action` so partners can do it); once a gang member is in `attack`, a tied miner is shot every 6 s; hand-in pays +$75 per miner saved, -$100 per miner lost, honour and law follow. The snake-oil doctor is now Doc Elijah Pruitt (no clash with Silas Crow).
> - NPC riders (Phase 8): a target sent down the trail has meta `rides`; `travel` mounts a puppet `Horse` under them ("ride" pose: sat up, legs astride; double pace) and dismounts on any exit (a fight, the hideout), leaving the horse standing and rideable; after a fight they remount if it's still there. Co-op: "ride" NPC pose spawns a puppet horse under the partner's copy.
> - GDD §12 events: `outlaw_ambush` (out of town: 2-3 road agents, +1 per extra player, ahead of you; down them for pocket money, or get 90 m clear), `bank_robbery` (3+ robbers "travel" from the bank to the west trail with the `fleeing` meta; $90 each stopped before 115 m), `rival_hunters` (the Cobb brothers saddle up 20 s at the edge of town, then ride to your hunting target; reaching it first -> `Bounties.release_target("rivals")`), `secret_offer` (a Broker's runner sells a `BountyData.secret` poster for $60 -> Story flag `secret_<id>`; `Bounties.is_known`). Shared `WorldEvent.spawn_npc/ground_at/free_later`. NPCs no longer react to their own or fellow outlaws' noise (`perceive`). Target patience: `Bounties.PATIENCE` (480 s with no player within 120 m) -> `relocate()` once per hunt, with a "moved on" notice.
> - §13 map + §11 pings: `MapUi` (M, MenuWindow + `map_canvas.gd`): ±260 m parchment, hills/canyon/Pine Ridge/trails/rail/town, 26x26 fog cells of 20 m revealed within 55 m of you (bitmask per row in Progression stats `map_row_<n>`, so it saves), landmarks only once seen, lead circle, pings, the posse. `Pings` autoload (Z = camera ray, or click the map): one per player, 30 s, beacon + Label3D, compass diamonds, RPC to the posse.
> - §13 tool wheel: `ToolWheel` (HUD; action `tool_wheel` = MMB / Left Alt, held): slices holster / owned guns / lasso / dynamite / bandage, picked by accumulated mouse motion (eats motion so the camera holds). Stakes beyond money: `high_stakes` event (saloon, "Lucky" Lou, high card): gun / blood (40 HP) / goods / mission (Progression stat `debt_bounty_cut` = 25%, taken off the next `Bounties.claim()`); his side is cash or a secret poster. §15 audio: `Sfx._pluck` (Karplus-Strong) -> `bounty_sting` on claim, `cue_<temper>` on accept (co-op partners hear both via `_bounty_state`).
> - §5 bounty types complete: Runaway (`BountyData.persuade/persuade_answer/persuade_question/unarmed`: "Talk X round" prompt -> choice dialog; right = surrender, wrong = bolt; Lily Harlan), Wanted Alive (`dead_percent = 0`, board shows "ALIVE ONLY"; Professor Kettle), High Value (`boss`: at 50% HP +25% heal, falls back 12 m, 2 reinforcements; at 25% `challenge()` duel; Silas Crow). New hideout `PineRidgeCabin` (trapper's cabin, trail end (-163, 0, 26), map landmark).
> - §8 fame tiers: `Fame` (0 Nobody / 50 Bounty Hunter / 200 Gunslinger / 500 Hero or Outlaw by honour / 1000 Legend) replaces the old title(); unlocks: cheaper rumours (`RedCreekTown.tip_price`), `Fame.reload_mult` in `WeaponHolder` (0.8 / 0.7), Thunder at the stables (`Horse.min_fame`, `wind`, gallop 15.5), `Fame.buy_mult` (hero 0.9) in `ShopData.price_of`, `Fame.sell_mult` (outlaw 1.25) in `sell_price`, `BountyData.min_fame` (legendary Ghost Rider, 1000, boss). Journal shows tier, next perk and % explored.
> - §9 lasso chaos: roping an NPC with a `Mount` yanks them off (leaving "travel" dismounts; 8 damage); a miss on NPCs checks loose horses in the cone (`_horse_in_cone`) - unclaimed/yours: `call_to(player)`, someone else's balks. A roped NPC goes back to its `rest_behavior` afterwards.
> - Optional PvP: host-only toggle in the F8 co-op menu -> `Coop.set_pvp` sets `Combat.pvp_enabled` and RPCs it to the posse (also sent to anyone joining later).
> - Decided along the way: the MVP weapon scope is revolver + lasso + knife (+ rifle, since the model already existed). Missions carry a `region`. Red Creek is built at runtime from data tables instead of a generated .tscn.

Every phase ends with the game **playable** and the test suite green. Nothing is deleted before its replacement works.

### Phase 0 — Safety net (small)
- Commit the engine version decision (`project.godot` 4.6 → 4.7) and fix the README test command.
- Tag `paradise-lost-final` in git, so all first-person/viewmodel work stays recoverable.
- Get the full test suite green on the chosen engine version (record the baseline).
- Move `tools/mesh_kit.gd` → `systems/render/mesh_kit.gd` (A7). Mark the generated folders (A8).

### Phase 1 — Foundations that everything else needs (no visible theme change yet)
- `Players` registry; replace the 19 `get_first_node_in_group("player")` lookups (A2). `PlayerInventory`/`Economy` stay as façades.
- `PlayerInput` intents (A3). `Combat.resolve_hit` (A4). `npc_id` registry (A5). Remove hard-coded coordinates (A6).
- `Businesses` decoupling (A11) moves to Phase 5, where `Progression` levels are replaced by the reputation tiers anyway. Doing it now would rewrite tested level gates twice. The autoload is parked when Palm Bay (with its business desks) retires in Phase 6.
- Tests: the existing suites must still pass. Add a `players_test`.

### Phase 2 — Third-person player
- Third-person camera rig and camera-relative movement; avatar built with `NpcModel` (moved to `characters/`); aim mode (RMB) with an over-shoulder offset and crosshair.
- Split `WeaponHolder` → `WeaponController` (logic) + third-person weapon presentation (gun in hand, moving-part tweens kept).
- Interactor → area + facing selection.
- Port `player_test`, `weapon_test`, `interaction_test`.

### Phase 3 — Western weapons & gear
- `ReloadStyle` (per-round gate, break-open), `action_time`; revolver (per-round), lever-action rifle, double-barrel shotgun, knife; remove pistol/SMG/magazine items once their tests have been ported.
- Chamber HUD. Cartridge-box ammo. Medkit (uses `Health.heal`), armour, hat, backpack → Equipment.
- Dynamite (throwable + explosion). Binoculars (zoom + mark).

### Phase 4 — NPC framework for the frontier
- Split `npc.gd` into components (A1). `NpcProfile` sub-resources (A12), Role + Faction, western wardrobe in the avatar model.
- New behaviours: surrender, negotiate, take_cover, guard, search, follow, captive, travel, duel. Downed/bound/dead states, respawn policy (A9).
- Perception: sight cone + awareness. NPCs use `WeaponController`.
- Sheriff + deputies built on `respond`/`call_help`; townsfolk on `routine`.
- `npc_test` extended: targets flee/fight/surrender under scripted conditions.

### Phase 5 — The bounty loop (first vertical slice in the *current* town)
- `Bounties` autoload, `BountyData`/`BountyInstance`, wanted-poster board + UI, leads from NPC rumours (dialogue on `ChoiceDialog`) and bought information, lasso capture, turn-in at a sheriff desk/cell, alive/dead payout.
- Implement **The Card Shark** (cheater in the saloon: catch him, beat him at cards, or follow him) and **Dead or Alive** ($700 alive / $450 dead) first. Both work in a single town, and The Card Shark exercises the existing card tables.
- Target profiles from GDD §5: scared → flee, smart → relocate, aggressive → duel, corrupt → bribe.
- Reputation tiers + honour axis wired to bounty outcomes.
- At this point the full core loop (poster → lead → capture → reward → gamble) is playable, even though the art is still tropical. This matches GDD phases 1–2 (prototype + core loop).

### Phase 5b — Co-op prototype (agreed)
- The GDD lists online co-op as must-have, puts it in its roadmap phase 3, and names "multiplayer too late" as a top risk. The networking layer from §5.3 comes **here**, on top of the Phase 1–5 foundations.
- Scope: host/join (Godot high-level multiplayer, ENet first; Steam later), 2–4 players spawning with their own wallet/inventory/horse slot, synced players, NPCs, bounty state and hits through `Combat.resolve_hit`, the bounty reward split, reconnect basics.
- Every later phase is then built and tested in co-op from the start.

### Phase 6 — Red Creek town & the saloon
- Builder library split; western palette; town builder (main street, boardwalks, false fronts, sheriff office + jail, general store, gunsmith, bank, stable, doctor, **saloon**).
- Saloon interior: bar, stage/piano, second floor, swinging doors (`door.gd`). Move the existing **blackjack (with side bets) and roulette** prop scenes in, reskinned (wood rims, clay chips, oil lamps). AudioZones.
- Slot machines are **not** placed at launch. `slot_machine_game.gd`, `slot_seat.gd` and their tests stay in the project (and keep passing), ready to add later with a Liberty Bell reskin.
- Retire Palm Bay (still in git history under the tag).

### Phase 7 — Saloon games (launch set)
- **Dice first:** Liar's Dice against NPCs (`DiceGame` rules + bid AI, `DiceSeat` on the `CasinoSeat` base, 3D dice under cups), built so co-op players can take seats.
- Drinking (bar counter + drunk effect), **betting on duels**, the `Wagers` stake system for player-vs-NPC games.
- **Poker comes after the MVP** (Phase 11 at the latest): five-card draw, `PokerGame` + `PokerAI` + `PokerSeat`. It's a committed feature, not optional. The dice seat and the `Wagers` service are designed with poker in mind (pot, betting rounds, NPC bluff profiles), so poker reuses them.

**MVP milestone (GDD §19)** is reached after Phases 6 + 7 + the first outdoor region and horse from Phase 8: 1 town + 1 outdoor area, 1–4 players, 1 revolver, 1 horse, 5 NPC types, 5 bounty targets, 1 saloon with **blackjack (with side bets), roulette and Liar's Dice**, 1 shop, a simple progression tree, a 3-mission story arc.

### Phase 8 — Territory & horses
- Terrain chunks, compact regions, NPC simulation bubble (A14/A15).
- Horse: simple controller (speed, stamina, control), every player owns one, spooks at shots/explosions, can be stolen, carries a captive. NPC riders.
- Regions in order: Dustfall Desert (first outdoor area for the MVP), Blackstone Canyon (*Dead or Alive* moves here), Old Mine (**Gang Leader** with hostage miners: frontal / stealth / free the hostages), Pine Ridge (tracking, rare targets), Outlaw Camp.
- Tracking clues: footprints, campfires, witnesses. Compass and the partly revealed map.

### Phase 9 — Rail Line, train & vehicles
- Train on the Rail Line (moving platform, walkable cars), **Last Train**. Wagon/stagecoach, **The Golden Caravan**. Re-themed world events from GDD §12.

### Phase 10 — Story, factions & endings
- Characters (Ward, Mara Bell, Silas Crow, Jonah Pike, Evelyn Ward, The Broker), the five acts, faction standing, **The Wrong Man** and **High Noon**, the four endings (LAW / OUTLAW / FREE AGENTS / DOUBLE-CROSS).

### Phase 11 — Content, demo & launch prep
- More bounties, events, gear, cosmetics; optimisation; Steam demo. Optional PvP and the co-op features from §5.3 that weren't needed for the prototype (shared saloon tables, reconnect polish).
- **Status 2026-12-05 (early):** Steam demo switch (`Demo`, feature tag `demo`), settings + pause menu (`Settings`), GPU instancing for scenery (`SceneryInstancer`), vertex-coloured NPC parts, kit hats, baked stings, preloaded NPC pistol. New suites: `demo_test`, `settings_test`, `perf_test`. Details and measurements in `docs/LAUNCH_PLAN.md`.

---

## 8. Recommended order & decisions needed from you

**Order:** 0 → 1 → 2 → 3 → 4 → 5 → **5b (co-op)** → 6 → 7 → 8 → 9 → 10 → 11. This lines up with the GDD roadmap (prototype → core loop → multiplayer → town → saloon → world → horses → story → content → launch).
Why this order:
- Phases 1–2 change the *foundations* (players, input, camera) that every later system touches. Doing them first means NPC, bounty and saloon code is written once, in its final shape.
- The bounty loop (5) arrives **before** the new world (6/8). The core game can be played and tuned in the existing town, so the riskiest design question ("is hunting fun?") gets answered early and cheaply.
- The saloon reskin (6) is mostly a visual move, because the table scenes are self-contained.
- Horses, terrain and the train (8–9) are the largest technical risks and are isolated late, with a working game around them.

**Decisions (agreed 2026-12-04):**

| # | Topic | Decision |
|---|---|---|
| 1 | Businesses | **Park** the business simulation (customers, stock, raids, register). Reuse its upgrade code (`business_upgrade.gd`, buying upgrades at a desk) for **camp upgrades** (GDD §8). |
| 2 | Dice & poker | **Dice first:** Liar's Dice is the launch/MVP dice game. **Poker is committed** and comes after the MVP; dice and `Wagers` are built with poker in mind. |
| 3 | Language | English is required (Steam, streamers). New strings use `tr()` from day one; Dutch stays as a translation. |
| 4 | Reputation | Fame tiers (Nobody / Bounty Hunter / Gunslinger / **Outlaw or Hero** / Legend) + an alignment axis that names the 500 tier and drives the endings. |
| 5 | Terrain | Generated by our own builder (no plugin, consistent low-poly look). |
| 6 | Launch gambling set | **Blackjack with side bets** + **roulette** + Liar's Dice. Slot machines stay in the code (tests keep passing) but aren't placed at launch. |
| 7 | Co-op timing | **Phase 5b**, right after the single-player core loop. No networking code before that. |

**Still open:**
- **MVP weapon scope (decided):** revolver + lasso + knife, with the rifle added since its model existed; dynamite and binoculars after the MVP.

---

## 9. Existing features that must not be lost

**Gambling**
- Blackjack rules: 6-deck shoe, S17, dealer peek, insurance, 3 spots, split to 4 hands, double after split, side bets, all money taken up front (leaving the table can't dodge a loss) — `blackjack_game.gd`
- The 3D blackjack presentation: cards sliding from the shoe, flipping, splits, chip push/collect, dealer gestures — `blackjack_seat.gd`, `playing_card.gd`, `casino_props.gd`
- European roulette with every inside/outside bet and an equal house edge — `roulette_game.gd`
- The roulette ball's continuous solved path into the pre-decided pocket — `roulette_seat.gd`
- The slot machine's exact, tested RTP (≈96.7 %), mouse-dragged lever, reels stopping on decided symbols, jackpot bell/coins, themed cabinets — `slot_machine_game.gd`, `slot_seat.gd`
- Unbiased, seedable RNG — `casino_rng.gd`
- The seat pattern: camera glides to the table, game played in-world, minimal overlay, `busy` lock — `casino_seat.gd`, `casino_overlay.gd`

**Weapons & combat**
- Weapon data schema and tuning (damage, pellets, spread, recoil, fire rate) — `weapon_data.gd`
- Interruptible per-round reload (becomes revolver/rifle/shotgun loading) — `weapon_holder.gd` `_reload_step`
- Moving gun parts (cylinder turn, hammer, pump, ejected casings) — `_fire_parts`
- Tracers, impacts, muzzle flash/smoke, hitmarkers, floating damage text — `weapon_fx.gd`, `combat_hud.gd`
- Recoil with recovery and trauma camera shake — `player.gd`
- Headshots — `health.gd`
- Procedural weapon modelling with named moving parts — `tools/build_weapons.gd`

**NPC & AI**
- Behaviour-state architecture and the 8 behaviours — `systems/npc/behaviors/`
- Event-pushed perception (`NpcDirector.report`) and nearest-responder help calls
- Daily routines at tagged places (STAY/WANDER/PATROL/HIDE) — `npc_profile.gd`, `routine_step.gd`, `npc_place.gd`
- Staggered, distance-scaled thinking (performance) — `npc.gd`
- Procedural, varied low-poly bodies stable per name — `npc_model.gd`
- Barks with throttling and voice pitch per NPC, "gun pointed at me" reactions, cower/phone poses
- NPCs taken over by events (`scripted`) — `world_event.gd`

**Economy, data & progression**
- Single cash chokepoint with validation, Result codes and transaction history — `economy.gd`
- Atomic buy/sell, shop rules with sell ratio < 1 (no buy-then-sell exploit) — `shop_data.gd`
- Generic stacking inventory with round pools — `inventory.gd`
- Mission availability gates, chains, time limits, beacon, talk hand-ins — `missions.gd`
- Milestones, contacts, unlocks, `meets()` — `progression.gd`
- Toasts and tracker — `notifications.gd`
- World-event scheduler rules (max one, quiet gaps, cooldowns) — `world_events.gd`

**Feel & tech**
- Movement feel: acceleration, coyote time, jump buffer, jump cut, fall damage — `player.gd`
- Lag-free camera (top-level, driven in `_process`) with physics interpolation on
- Day/night cycle with night lights and glow materials — `day_night_cycle.gd`
- Synthesised SFX with variants and buses; generated music/ambience; zone cross-fades — `sfx.gd`, `build_audio.gd`, `audio_director.gd`
- Versioned save system — `save_game.gd`
- The procedural content pipeline and its consistent low-poly look — `tools/build_*.gd`, `mesh_kit.gd`
- Reusable UI frame and choice dialog — `menu_window.gd`, `choice_dialog.gd`
- The 13-suite headless test harness and screenshot tools — `tests/`, `tools/screenshot*.gd`
