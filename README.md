# BOUNTY

Third-person low-poly Wild West bounty hunting, alone or with a posse of up to four. Godot 4.7, GDScript.

> **Voorheen PARADISE LOST** (first-person sandbox op het tropische eiland San Cordoba; zie `docs/BOUNTY_MIGRATION_PLAN.md`). De laatste PARADISE LOST-versie staat onder git-tag `paradise-lost-final`. Sinds de naamswissel staan instellingen en saves in `%APPDATA%/Godot/app_userdata/BOUNTY/`.
>
> **Let op:** `materials/`, `world/props|buildings|weapons|palm_bay/`, `npcs/npc.tscn` en `assets/audio/` worden gegenereerd door de builders in `tools/`. Handmatige wijzigingen gaan verloren; zie `docs/GENERATED_CONTENT.md`.

## BOUNTY: playing Red Creek
Open `project.godot` in Godot 4.7.2 and press **F5**. The main scene is now `scenes/red_creek_main.tscn` (Red Creek, Wild West). Palm Bay is still there in `scenes/main.tscn`; the older tests use it.

The game opens on a **title screen** (a slow ride over Red Creek): **Continue** (shows the act, cash, posters and when it was saved), **New game** (asks first if there's a save, and keeps the old one as `savegame.bak.json`), Settings and Quit. **It saves by itself:** after every bounty you bring in, at every new act, when you sleep at camp or in the hotel, every 5 minutes, and when you quit. Saves live in `user://savegame.json` (`%APPDATA%/Godot/app_userdata/BOUNTY/`). Starting with `-- notitle`, `-- --host` or `-- --join=<IP>` skips the title and carries on from the save.

| Key | Action |
|---|---|
| WASD / Shift / Space | walk, sprint, jump. On a horse: trot, gallop, jump |
| Mouse / RMB | look / aim (closer over-the-shoulder camera, tighter spread) |
| V | switch between third and first person |
| LMB · R · 1-4 · X | shoot or swing · reload · weapon slot · holster |
| G | throw dynamite (from Gus, $40) |
| B | binoculars (zoom; spots your bounty target) |
| Q | lasso: hold someone for a few seconds; a wounded bounty target gets hogtied |
| E | use / talk / mount and dismount a horse |
| C | wrap a bandage: +40 health (Abe sells them; one in each camp supply crate) |
| H | whistle for your horse |
| J | journal (missions) |
| F8 | co-op: host / join / leave |
| Esc | pause menu: resume, settings, co-op, the full key list, quit |

**What's in Red Creek**
- **Buildings:** sheriff, bank, saloon (2 storeys), hotel (stairs up to a room: $2 a night buys morning, full health and a save), doctor, general store, gunsmith, bounty office, house and stables. They're built from the Low Poly Wild West kit (`assets/models/wild_west`, itch.io, free use) by `world/red_creek/red_creek_town.gd`. Around town: a station and a steam train, a creek, desert and mesas, and wagon trails out to an outlaw camp (north-east), the old silver mine (north-west), the burned-out Dry Gulch ranch (south), Blackstone Canyon (a narrow rock pass east of the creek) and your own camp (west). Further out: rolling hills, banded mesas and Pine Ridge, a wooded hill far to the west. Each outlaw has a fixed hideout, named on their poster. Blackstone Canyon fights are vertical: two of the gang hold the rock ledges above the camp with rifles (they don't come down), and an old lookout just inside the canyon mouth (stairs up the north wall to a railed deck) lets one of the posse cover the others from up high.
- **Bounties:** wanted posters at the bounty office or the sheriff's porch (11 targets, 2 secret ones you can buy, a legendary one for famous hunters, plus Silas Crow in the story's last act). A gang stands watch at the hideout and opens fire when they spot you (they look around, and hear you up close). Every target has a temper: the snake-oil doctor bolts when he sees you (run him down and he folds), the horse thief slips off to another hideout once his gang starts falling, and the card shark calls you out to a quick-draw duel (win and he's winged and yours; lose and you take a bullet). Hurt outlaws dive behind crates, rocks and walls, duck, and pop up to shoot; walk round their cover to flush them out. **Runaway:** Lily Harlan ($400, alive only) ran off to the trapper's cabin on Pine Ridge. She's unarmed: walk up and talk her round (say the right thing and she comes quietly, the wrong thing and she bolts). **Wanted Alive:** Professor Ambrose Kettle ($700) blew the rail bridge, and the railroad wants him in court, so dead he pays nothing. **High Value:** Silas Crow fights in phases: half hurt, he falls back, patches up and whistles in two more guns; badly hurt, he calls you out to a duel. **Gang Leader:** Ike Garner ($800) holds the old silver mine with two miners tied up by the fire. Sneak in and cut them loose (E) for +$75 each; once the gang spots you, they start shooting the miners still tied (-$100 each). **The Wrong Man:** Caleb Shaw ($500) swears he was framed. Bring him in anyway, or let him go for honour and a clue about who writes the posters. **High Noon:** Deacon Hale ($900) waits alone in the middle of Main Street and calls you out to a fast duel. **Last Train:** Ezra Vance ($1,200) rides the evening train with two hired guns. The passenger coach is walkable: jump onto its end platform at the station (or on the line), walk in between the benches, and they go for their guns. The compass follows the train. Sometimes the outlaw is still riding out to the hideout (on horseback: when a fight starts, or at the hideout, they get down and leave the horse standing, free for the taking) when you take the poster: catch them on the trail (Kitty's rumours tell you which way). **Tracking:** every hunt leaves clues - a cold campfire off the trail with prints leading on, and a townsperson who saw the outlaw ride out. Examine them (E), ask around, buy Kitty's rumour or spot the outlaw through the binoculars: each gives a lead, shown on the compass at the top of the screen (a vague lead is a faint marker with a ~distance, a sighting a sharp one). In co-op the posse shares the clues and the compass. Wear a target down until they surrender, then hogtie them with E or the lasso for the full reward and +honour. A hogtied outlaw follows you on the rope. Killing them pays 50% and costs honour, and the sheriff wants proof: the dead man's hat falls by the body, so pick it up (E; any rider in the posse can) before you collect. Corrupt targets (the bank robber, the train robber) offer a bribe when they surrender: take the money and they ride free, but you lose honour and the law's trust, and the outlaws like you more. Collect your reward at the board. Fame plus honour gives you a title: Drifter → Known Gun → Seasoned Hunter → Hero of Red Creek / Notorious Outlaw.
- **Saloon:** blackjack (with side bets) and roulette with dealers, Liar's Dice ($25 buy-in, ones are wild, the AI bluffs),
  five-card draw poker, and whiskey ($2: you get a little health back but the view sways).
- **Kitty's rumours:** the tip jar on the bar ($5). With a bounty out, Kitty tells you roughly where your target is (direction and distance); otherwise you get town gossip. In co-op your partners hear the tip too.
- **Duel:** challenge Slim Calloway on Main Street ($50). Fire only after "DRAW!". Drawing early is a foul. Now and then two townsfolk fall out and settle it in the street: get within 30 m and the bookie takes your bet ($10, $25 or $50 on either one, at the odds he calls). The loser goes down winged; nobody dies.
- **Train robberies:** every third train that arrives brings outlaws to the station. Stop them all and the railroad pays you.
- **Map and pings:** **M** opens the territory map: the town, the trails, the railway, the hills and the hideouts, drawn in as you ride near them (what you've uncovered is saved), with you, your posse and your lead on the target. **Z** pings the spot you're looking at (or click the map): a pillar of light, a marker on the compass and the map, seen by everyone in your posse for 30 seconds.
- **Weapon & tool wheel:** hold the **middle mouse button** (or **Left Alt**), push the mouse toward a slice and let go: holster, draw any gun you carry, throw the lasso or a stick of dynamite, or wrap a bandage. The camera holds still while you choose.
- **High stakes:** now and then "Lucky" Lou Prescott sits down across from you in the saloon for a game of high card - and he doesn't want your money. You put up your gun, your blood (40 health), something from your saddlebags, or a quarter of your next bounty; he puts up cash or a name nobody's posted. "No deal" is always an option.
- **Music:** a guitar sting when a bounty's brought in, and a short motif for each kind of target (steady, scared, smart, aggressive) when you take their poster.
- **Fame:** bring outlaws in and your fame grows: Nobody -> Bounty Hunter (50: Kitty's rumours cost $3) -> Gunslinger (200: reloads 20% quicker, and Eli hires you Thunder, the fastest, longest-winded horse in the stables, $25) -> Hero of Red Creek *or* Notorious Outlaw at 500 (your honour decides: heroes get 10% off in every shop, outlaws get 25% more for what they sell) -> Legend of the West (1000: reloads 30% quicker, and the legendary poster for Cyrus "Ghost Rider" Vale, $2,500, goes up). The journal (J) shows your tier and what the next one brings, and how much of the territory you've explored.
- **Lasso tricks:** rope a rider and you yank them out of the saddle (their horse is left standing for the taking); rope a loose horse and it trots over and follows you.
- **Horses:** hire Biscuit or Dusty at the stables ($5), or steal Clint's Ghost from the saloon rail: anyone who sees it shouts "horse thief", the law comes after you, and your honour drops either way. Your own horse waits at camp once you buy the hitching-post upgrade. Ride with a hogtied outlaw and they're thrown over the saddle behind you. A gallop lasts about 12 seconds before the horse is blown (the bar under the compass shows its wind); it only trots until it has caught its breath. Horses shy at gunshots, and a close blast makes a ridden one rear.
- **Saloon games and live bets:** arm-wrestle Big Earl at the table by the saloon window ($10: hammer LMB to push his arm down; whiskey helps and hurts), the shooting contest at the east end of town (Sharp-Eye Sally sets a score, then you get 12 seconds to break more of her six bottles: $10 entry, $25 prize), street duels between townsfolk, and the odd horse race down the canyon trail (back Lightning, Old Molasses or Sidewinder at the bookie's odds). **Saloon brawls:** shoot one of the oil lamps over the tables (on purpose or not) and the room turns on you; brawls also break out on their own now and then. Four brawlers swing fists at each other and at whoever shot the lamp; Kitty pays $10 for every one you put on the floor (less $5 for the lamp), and the law doesn't care about a fistfight, only gunfire. The lamp's back up a few minutes later.
- **Trouble on the frontier (random events):** road agents ambush you out on the trails (fight them for what's in their pockets, or ride for it); robbers burst out of the bank and run for the west trail (the bank pays $90 for each one you stop before they're out of town); the Cobb brothers read the same poster as you and ride for your target's hideout (beat them there or stop them, or the poster comes down); a drifter swings up on one of Eli's horses and gallops for Dry Gulch (shoot him or lasso him out of the saddle before he's clear of town: Eli pays $40 and the horse goes back in its stall); and a man in a grey duster sells you a name that never made the sheriff's board ($60: a secret poster only you know about - Hollis "Undertaker" Graves or "Mother" Ruth Calloway). Leave a poster sitting too long (8 minutes with nobody near) and the target gets restless and moves to another hideout.
- **The Golden Caravan:** now and then a stagecoach carries the silver mine's gold down the north-west trail to the bank. Road agents stop it halfway. Drive them off and see it to the bank ($300 and reputation), rob the strongbox yourself ($1,500; the law and your honour suffer), or both: save it, then rob it. Leave it alone and the bandits take the gold. You can ride on its roof like the train's.
- **Gear:** carry it and it counts (the best piece per slot): a Black Stetson ($35, headshots hurt less), a Leather Duster ($45, -12% damage) or Gus's Steel-Plate Vest ($150, -30%), and Big Saddlebags ($60, +8 slots, a bedroll on your back). Abe sells the hat, duster and bags. Your character wears what you carry. With the six-shooter out, the HUD shows its cylinder chamber by chamber.
- **Camp (west of town):** a ledger with upgrades: bedroll (sleep and respawn at camp), ammo crate, trophy wall (+15% on bounties), your own horse.
- **Factions & endings:** the law, the outlaws and the railroad keep track of what you do. Once every poster is done, the board shows your ending: Marshal of Red Creek, The Railroad's Gun, or King of the Badlands.
- **Story:** 6 starter missions beginning with "A Stranger in Red Creek", then the five-act campaign from the design doc, told through Red Creek's named people. **Act I, Nobody:** bring in a bounty and Mara Bell (the saloon's owner) shows you the crow stamped on the posters. **Act II, The Trail:** buy (or squeeze) a ledger page from the Broker at the hotel, and take up or turn down Jonah Pike, a rival hunter (as partners he finds your targets for a fifth of the pay). **Act III, No Clean Hands:** Marshal Elias Ward asks for your help against Silas Crow, then Crow's letter asks you to hear his side. **Act IV, The Red Creek Job:** Evelyn Ward, the railroad's director, needs the payroll train guarded: guard it, sell the schedule to Crow, or do both. **Act V, Wanted:** Silas Crow's $1,500 poster goes up. He calls you out to a duel; once he's beaten you choose the ending: hand him to Ward (**LAW**), ride with him (**OUTLAW**), let him go (**FREE AGENTS**), or take his gold and leave everyone with nothing (**DOUBLE-CROSS**). The journal (J) shows the act and where to go next; "(!)" on a talk prompt means someone has a scene for you.
- **Gunsmith Gus:** revolver, lever-action rifle, shotgun, Bowie knife, ammunition.
- **Townsfolk talk Western now:** deputies, drifters, shopkeepers, dealers and visitors from back East each have their own English lines (`systems/npc/western_barks.gd`). Palm Bay keeps its old Dutch lines.
- **Co-op (2-4 players over LAN or the internet):** press **F8** in game to host or to join by typing an address (port 24873). The host can switch **PvP** on there (off by default: co-op first). You can also start from the command line with `-- --host` or `-- --join=<IP>`. Everyone sees each other walk, ride and look around. The host runs the townsfolk and everyone sees them in the same place with the same wounds. Shots land through the host, friendly fire is off, and Esc no longer freezes the world while others are playing. When the host takes a poster, the outlaws show up for everyone, and every rider gets the reward when it's collected. Partners on horseback show up riding the same horse. Everyone can take, turn in or drop posters at any board; the host's game handles it and all boards stay in step. If a partner goes down, walk up and press E to help them up (in co-op you have 16 seconds before they respawn). **Liar's Dice is shared:** partners standing at the dice table when the host sits down are dealt in (each pays the buy-in; the winner takes the pot). **So is five-card draw:** partners at the poker table are dealt in, each antes and bets their own money, and everyone sees the showdown. **Roulette has one wheel:** whoever spins, the host picks the number and everyone seated with chips down plays that spin. At blackjack each player plays their own hands against the dealer, and the others at the table see how the round went.

**Settings (Esc → Settings):** volume for master, music, effects, ambience and interface; mouse sensitivity and field of view; fullscreen and v-sync; graphics **High** (as designed), **Medium** (shorter shadows, no ambient occlusion) or **Low** (for older PCs and handhelds). The **Keys** page rebinds 20 actions to any key or mouse button (it warns when a key is already in use; Esc cancels; "Reset keys" puts the defaults back). Saved in `user://settings.cfg`.

**The sheriff's jail:** the last outlaw you brought in alive sits in the cell at the back of the sheriff's office, and has a word or two for you through the bars.

**Barricades:** the old silver mine is boarded up. Bullets won't open it; a stick of dynamite (the gunsmith sells them) will, and there's a strongbox at the end of the tunnel, with a note that sends you on to a second boarded-up cache in Blackstone Canyon. In co-op your partners see the blast too.

**Steam demo:** export with the custom feature tag `demo` (or set `application/config/demo=true` to try it in the editor): five posters, the story up to the end of Act II and a "to be continued" card, co-op without PvP. See `docs/LAUNCH_PLAN.md`.

**Performance:** repeated scenery (walls, roofs, posts, cacti, rails, pines) is drawn with GPU instancing (`SceneryInstancer`), townsfolk use vertex colours, so main street went from ~2,200 to ~1,450 draw calls. `perf_test` checks frame cost, event hitches and load time headless; run it in a window with `render_only` for draw calls per spot and per preset.

Tests for BOUNTY: `third_person_test`, `demo_test`, `settings_test`, `title_test` (title screen, autosave, continue, starting over), `perf_test`, `red_creek_test` (town, bounties, Liar's Dice, horses, duel, lasso, camp, train, story), and `coop_test`, which needs two processes at once: run it with `host`, then with `client` (see the top of `tests/coop_test.gd`). `coop_load_test` runs a full posse (one `host` and `client 1`, `client 2`, `client 3`) and checks the host's upload in a quiet town and during a bank robbery. `tests/screenshot.gd` saves pictures of the town from a real window (no `--headless`).

## Starten (Palm Bay)
Open `project.godot` in Godot 4.7.2. Palm Bay: `scenes/main.tscn`.

Besturing: WASD lopen, Shift sprinten (vooruit), Spatie springen (kort tikken = lagere sprong), muis kijken.
Esc = pauze + muis vrij; linkermuisklik of Esc = verder + muis vast.
Instellingen (snelheid, sprong, muisgevoeligheid, FOV, head bob) staan als exports op `player/player.tscn` (Inspector).
Al gemapt voor later: E `interact`, R `reload`, LMB `primary_action`, RMB `secondary_action`.

## Structuur
Elke feature-map bevat zijn eigen scene + script samen.

| Map | Inhoud |
|---|---|
| `scenes/` | Top-level scenes (`main.tscn` = world + player + HUD) |
| `player/` | First-person controller |
| `world/` | Omgevingen (`test_island.tscn` = testomgeving, tijdelijk greybox) |
| `systems/` | Losse game-systemen; `game_manager.gd` is de autoload (pauze, muis). Toekomstig: economy, casino, combat, vehicles, events — elk een eigen script |
| `ui/` | HUD en menu's |
| `npcs/` | NPC-scenes en AI |
| `materials/` | Gedeeld kleurpalet (`.tres`) |
| `assets/` | Modellen en textures |
| `audio/` | Geluid en muziek |
| `scripts/` | Gedeelde helpers die niet bij één feature horen |
| `systems/economy`, `systems/inventory`, `systems/shops` | Geld (enige plek waar cash verandert), inventory, winkels (`data/shops/*.tres`) |
| `systems/casino`, `systems/casino/world`, `ui/casino` | Blackjack/Roulette/Slots: regels + geld in `*_game.gd`; het spel speelt zich af op de tafel zelf (`*_seat.gd`, een `CasinoSeat` als `Game`-node in de tafelscène): camera naar de tafel, dealer deelt 3D-kaarten, wiel + balletje landen altijd op het berekende nummer, rollen stoppen op de berekende symbolen, hendel trekken met de muis. `ui/casino/casino_overlay.gd` = alleen de inzetbalk |
| `systems/weapons`, `systems/combat`, `data/weapons` | `WeaponData` (nieuw wapen = nieuwe `.tres` + pad in `WeaponData.PATHS` + model met `Muzzle`), `WeaponFx`, `Health` |
| `systems/npc`, `npcs/`, `data/npcs` | NPC-systeem: `NpcProfile` (persoonlijkheid + dagroutine), gedragsmodules in `systems/npc/behaviors`, `NpcDirector` (events, hulp inroepen). Nieuwe persoonlijkheid = nieuwe `.tres`. Uiterlijk: `npcs/npc_model.gd` bouwt elk lichaam bij runtime (huidskleur, bouw, kapsel, baard, gezicht, kleding per rol, lopende benen), vast per NPC-naam |
| `systems/progression` | `Progression`: levels (Nobody → Island Legend), reputatie, contacten, mijlpalen, unlocks. `Notify.push()` voor meldingen |
| `systems/business`, `data/businesses` | `Businesses`: kopen, voorraad, klanten per speluur, kassa, upgrades, invallen (illegaal). Nieuwe zaak = nieuwe `.tres` + balie in de builder |
| `systems/missions`, `data/missions` | `Missions`: 7 soorten (levering, handel, casino, gevecht, ontdekking, verzoek, zaken), voortgang, tijdslimiet, beloning, baken. Nieuwe missie = nieuwe `.tres` |
| `systems/events` | `WorldEvents`: planner (max 1 tegelijk, ≥120 s rust, cooldown per soort) + 6 events in `kinds/` |
| `systems/save/save_game.gd` | Save-voorbereiding: `SaveGame.collect()/apply()/save_file()/load_file()` (JSON, versie 1) |
| `systems/core/players.gd`, `player/player_input.gd`, `systems/combat/combat.gd`, `systems/audio/audio_zone.gd` | BOUNTY-fundament: `Players.local()/all()/nearest()` i.p.v. de groep "player"; `PlayerInput` (intentie i.p.v. direct `Input`); `Combat.hit()` = enige plek waar schade wordt gedaan (PvP optioneel); `AudioZone` = muziek/voetstappen per gebied i.p.v. coördinaten in code. NPC's hebben een `npc_id` (`NpcDirector.find_npc`) |
| `systems/render/mesh_kit.gd` | Low-poly mesh-helpers (driehoeken met vertex-kleuren), gebruikt door de builders én door runtime-visuals (casinotafels, kaarten, fiches) |
| `tools/build_palm_bay.gd` | Genereert Palm Bay, props, gebouwen (incl. casino-interieur). Wapenmodellen: `tools/build_weapons.gd` (bewegende delen: Slide, Magazine, Cylinder, Hammer, Pump, Bolt). Audio: `tools/build_audio.gd` (muziek, ambience, voetstappen → `assets/audio`). Kaart: dorpsplan (kustweg, Plaza del Flamenco, terras met Calle Alta, hellingen, trap, mirador, steeg) bovenaan `build_palm_bay.gd`. Foto's: `tools/screenshot.gd` (JSON met camera/speler/casino-shots, optioneel `hide`) en `tools/npc_lineup.gd` |
| `world/props/sign_fit.gd` | `SignFit`: laat bordtekst altijd binnen het bord passen |
| `systems/audio` | `Sfx` (UI/SFX-bussen, 3D-geluid, varianten) en `AudioDirector` (muziek casino/eiland, golven, wind, krekels, meeuwen) |
| `world/red_creek/` | BOUNTY: `red_creek_town.gd` (town, people, navmesh, camp, station), `train.gd`, `camp.gd` (`HunterCamp`) |
| `systems/bounty`, `data/bounties` | `Bounties` autoload + `BountyData` (wanted posters) |
| `systems/casino/liars_dice_game.gd`, `world/props/dice_table.gd` | Liar's Dice (rules + table with UI) |
| `systems/duel`, `characters/horse`, `player/lasso.gd` | Duel, rideable `Horse`, `Lasso` |
| `tests/` | Zie hieronder; `run.gd` is de runner |

## Test
Elke test draait via de runner (vanuit de map met de Godot-exe):
```
Godot_v4.7.2-stable_win64_console.exe --headless --path <projectmap> --script res://tests/run.gd -- <test>
```
Tests: `smoke_test`, `player_test`, `palm_bay_walk_test`, `interaction_test`, `economy_test`, `shop_test`, `casino_test`, `casino_world_test`, `weapon_test`, `npc_test`, `progression_test`, `mission_test`, `event_test`, `players_test`, `third_person_test`, `red_creek_test`. Random events staan in tests uit (behalve `event_test`).

## Besturing (combat)
LMB schieten/slaan · R herladen · 1-4 wapenslot (nogmaals = volgende in slot) · muiswiel wisselen · X holster.
Slot 1 slagwapens, 2 pistolen, 3 SMG, 4 shotgun. Wapens worden ongeladen verkocht: koop munitie in de Armería.

Casino: E aan een tafel = gaan zitten. Blackjack: ←/→ inzet, Spatie delen, 1 kaart, 2 passen, 3 verdubbelen. Roulette: 1-3 fiche, klik op het vilt (rechts = terugnemen), Spatie draaien, R herhalen, ⌫ wissen. Gokkast: sleep de hendel omlaag of Spatie, ←/→ inzet. Esc = opstaan.

## Besturing (zaken)

J journaal (missies, carrière, zaken) · E bij een balie: zaak kopen/beheren · E bij een NPC met (!) of missie: praten/afgeven.
