# BOUNTY — Phase 11 launch plan (demo, optimisation, asset pack)

Status 2026-12-05 (early morning): every gameplay feature in the GDD is in and covered by the
headless suites (19 suites + the two-process co-op test). This file tracks the launch work:
what's done, the numbers it was measured with, and what's left.

## 1. The itch.io asset pack

The folder the user added (`Low Poly Wild West/`) turned out to be the same "Low Poly Wild
West" kit the town is already built from: all 154 FBX files are byte-identical to
`assets/models/wild_west/`. It's gitignored and has a `.gdignore`, so Godot doesn't import it
twice. The kit has no characters, horses or trees, so those stay procedural.

Done with kit pieces that weren't used yet:
- **Hats:** western NPCs (and the player's avatar) wear the kit's cowboy hat (`hat_a`),
  gambler's hat (`hat_b`) and top hat (`hat_c`, shopkeepers), tinted per wearer
  (`NpcModel.KIT_HATS`, `_kit_hat`). Island hats stay hand-built.

- **Room dressing** (`RedCreekTown._dressing()`): a jail cell (`cell_wall`, `cell_door`) and a
  desk in the sheriff's office; glasses and three more bottles on the saloon bar (the old
  bottles stood inside the counter, now on top); a hat table at Abe's (the three kit hats);
  three horseshoes over the stable door, a hayloft ladder, buckets and a trough inside.
- **The jail has a prisoner:** the last outlaw brought in alive sits in the cell
  (`jail_prisoner()`, a posed figure with no AI, so nothing for co-op to sync) and talks
  through the bars. It's rebuilt from `Bounties.completed` after a load.

- **Barricades** (GDD §9, "dynamite: buildings, barricades"): `Barricade` (planks, an X and
  a painted KEEP OUT; bullets do nothing, a stick of dynamite within 6 m blows it into
  flying planks; blown stays blown through a save, stat `blown_<id>`). The silver mine's
  shaft is now a real 9 m tunnel (pit props, rails, a lantern) boarded at the mouth, with a
  `Strongbox` at the end ($150, 2 dynamite, cartridges, a bandage, and a note pointing at
  the canyon; once per player, stat `stash_<id>`). The note's payoff: a boarded rock
  outcrop on Blackstone Canyon's west wall (`_canyon_cache`) with Crow's share ($250).
- **Dynamite in co-op:** partners now see and hear every blast (`Coop.share_blast` →
  `Dynamite.boom`) and lose the same barricades; damage still goes through the host.

The hotel has an upper floor: a staircase up the back-left wall to a landing, a walkable
floor (invisible collision slabs under the kit's tiles) and a room with a bed. Wilma's $2 buys
a night (`RedCreekTown.rent_room`: morning, mended, sober, saved). The stairs are built from
boxes over an invisible ramp so a character body can walk them; the kit's stair models are
still unused, since their steps don't line up with a 2.2 m storey. The kit's 1.5 m wall pieces
(`small_window_a`, `small_door_a`) used to leave 0.75 m holes either side of them in a 3 m
slot (the saloon and hotel backs, the house door); `RedCreekTown.wall()` now boards those up.

If a different pack arrives (horses, characters, trees), the swap table still applies:

| What | Today | Where to swap |
|---|---|---|
| Horses | procedural `NpcModel.Parts` meshes | `characters/horse/horse.gd` (~line 314); keep the rider "ride" pose offset |
| NPC bodies | `npcs/npc_model.gd` runtime low-poly body | keep `ArmL/ArmR/LegL/LegR` node names (animator, slung/ride poses) |
| Stagecoach team, train cars | built shells | `world/props/stagecoach.gd`, `world/red_creek/train.gd` |
| Pines, rocks, mesas | cylinders/cones, stacked slabs | `_pine_ridge()`, `_desert()` (slopes under ~35°) |

## 2. Optimisation — done, with numbers

Measured with `perf_test` (headless: scripts + physics) and `perf_test render_only` run in a
window (draw calls from five spots; needs a GPU).

| | Before | After |
|---|---|---|
| Main street draw calls (High) | 2,231 | ~1,450 (Low ~980, Medium ~1,100) |
| Drawn objects, main street | 4,188 | ~1,500 |
| Main-pass draw calls, whole map | 2,597 | ~744 |
| Ambush start (spawning the gang) | 57 ms hitch | 12 ms |
| Script + physics per frame | 0.3–0.6 ms | same (was never the problem) |
| Load | 2.5 s | 2.6 s from source, 1.35 s from the exported pack |

What did it:
- **`SceneryInstancer`** (`systems/render/scenery_instancer.gd`): every static, script-free
  mesh used 3+ times (walls, roofs, posts, cacti, rails, pines) is drawn by a MultiMesh per
  128 m map cell — 1,197 pieces in 127 batches. Originals are hidden, not freed (collision
  and node paths unchanged). Merging meshes into one (`SurfaceTool.append_from`) was tried
  first and dropped: it reads every mesh back from the GPU and took load from 3 s to 12 s.
- **NPC parts:** `Parts.commit()` paints plain colours as vertex colours on one shared
  material per finish (matte/satin/metal), so a body part is 1–3 surfaces instead of one per
  colour. The shirt stays its own material (it flashes when hit). Townsfolk: 477 → 274.
- **NPC pistol preloaded** (`NpcCombat.GUN`): its first load was the ambush hitch.
- **Stings baked** to `assets/audio/sfx/*.res` (`build_audio.gd -- stings`); the synth stays
  as the fallback.
- **Graphics presets** (pause menu → Settings): High (as designed), Medium (2 cascades to
  80 m, no SSAO), Low (1 cascade to 45 m, no SSAO/MSAA, FSR at 77%).

Notes for later:
- Load time is mostly the first compile of the NPC scripts (~1 s, shows up under
  `_table` in the profiler). Exported builds tokenize scripts, which helps.
- Headless Godot naps 6.9 ms a frame (it can't draw); `perf_test` turns that off
  (`OS.low_processor_usage_mode_sleep_usec = 0`) to measure real work.
- `Performance.TIME_PROCESS` is the *worst* frame of the last second, not the average.
- Profiling: `godot --headless -d --profiling --path . --script res://tests/run.gd -- perf_test`
  prints per-function times; `tools/mesh_census.gd` lists draw calls per town group.

## 3. Steam demo — done

`Demo` (`systems/core/demo.gd`) is on with the export preset's custom feature tag `demo`
(or `application/config/demo=true` while testing in the editor).
- Posters: Card Shark, Snake Oil, Horse Thief, Gang Leader (hostages), Runaway. No secret
  names for sale.
- Story: Acts I–II. Where Act III would start, a "TO BE CONTINUED" card fades in
  (`DemoEndCard`); "Keep riding" leaves the town open.
- Board shows `[DEMO]` and, once the five are in, "That's every poster in the demo".
- Co-op 1–4 on; PvP switch hidden and refused.
- `demo_test` covers all of it, and that switching back gives the full game.

Export presets are in `export_presets.cfg`: **Windows (full game)** and **Windows (Steam
demo)** (custom feature `demo`, product name "BOUNTY Demo"). Both leave out `tests/`,
`tools/`, `docs/` and `*.md`, and ship scripts as compressed binary tokens. The project is
now called **BOUNTY** (`config/name`; `user://` is `app_userdata/BOUNTY`, and there were no
saves to move).

Checked without export templates (none installed on this machine): `--export-pack` builds
both `.pck` files (16 MB each) and the plain editor binary runs them with `--main-pack`.
The demo pack reports `Demo.on() == true`, the full pack `false`; Red Creek loads in
**1.35 s from the pack vs 2.76 s from source** (tokenized scripts compile faster). For the
`.exe`, install the 4.7.2 export templates (Editor → Manage Export Templates) and run
`godot --headless --export-release "Windows (Steam demo)"`.

**Real builds (2026-12-05):** the official 4.7.2 templates are installed (Windows x86_64,
in `%APPDATA%/Godot/export_templates/4.7.2.stable`). `--export-release` makes
`build/full/BOUNTY.exe` and `build/demo/BOUNTY Demo.exe`, each with a 17 MB `.pck` beside it.
Both start headless with no errors; the verbose log shows the Red Creek scene, the NPCs and the kit
models loading from the pack. Windowed at 1080p on the dev PC, the full `.exe` holds 240 fps (the
display's cap) and peaks at about 0.9 GB of memory. Store copy, art and the Steam checklist:
`docs/STORE_PAGE.md`.

**Trailer (GDD phase 10):** `tools/trailer.gd` records a 63-second teaser with Godot's Movie
Maker: the title over the desert, Main Street, a poster, the Outlaw Camp gang, the canyon,
Dustfall, the deer on Pine Ridge, a saloon brawl, the train coming in, the town at sunset, and an
end card. The command is in the script's header; ffmpeg turns the `.avi` into
`build/trailer/bounty_trailer.mp4`.

## 4. Settings & pause menu — done

`Settings` autoload (`user://settings.cfg`): volume per bus (Master, Music, SFX, Ambience,
UI), mouse sensitivity, field of view, fullscreen, v-sync, graphics preset, and key bindings
(`Settings.REBINDABLE`, 20 actions; a rebind replaces the keyboard/mouse events and keeps
gamepad ones; clashes are reported, not blocked). Esc opens the pause menu: Resume,
Settings (General / Keys pages), Co-op (F8), Controls (key list read from the input map, so
it follows rebinds), Quit. `settings_test` covers presets, buses, player, rebinding,
save/load and both pages of the window.

## 4b. Title screen & saving — done

Until now nothing outside the tests ever called `SaveGame`: a player lost everything on
quitting. Now:
- `scenes/red_creek_main.gd` opens `TitleScreen` when the game is launched (Godot's
  `current_scene`; tests and tools add Red Creek themselves and get no title, no autosave).
- Title: Continue (with a summary of the save), New game (confirms; the old save becomes
  `savegame.bak.json`), Settings, Quit. Esc can't skip it. A camera circles the town.
- `Autosaver` (added once a game is picked): every bounty claimed, every new act, every
  5 minutes, on window close; sleeping at camp and "Quit to desktop" save too. The pause
  menu says how long ago it saved.
- The save now includes the story log; loading a save refills the sheriff's cell
  (`Bounties.load_data` emits `changed`).
- What a save doesn't keep (by design, as before): the poster you're on (it goes back on
  the board), shop stock, NPC state, running events.
- `title_test` covers all of it with its own save files (`SaveGame.file`).

## 4c. Proof of a kill — done

GDD §4: "return with the target **or proof**". A killed target is now `"dead"`: his hat
(his own kit hat, tint and all, or a plain one) falls by the body as `Bounties.proof`.
Picking it up (`take_proof()`, through `Coop.bounty_action("proof")` so any partner can)
makes it `"killed"`, which the board pays as before. No proof, no pay. If the body is gone
the sheriff takes your word (no soft-lock).

## 4d. Horse thief event — done

GDD §12's last missing event: `systems/events/kinds/horse_theft.gd` (id `theft`). A thief
mounts the nearest of Eli's free horses and rides the trail to Dry Gulch; stop him (dead,
roped out of the saddle, or hands up) within 140 m for $40, +law, +fame; either way the
horse is led back to its stall afterwards. `Horse.halt()` now stops any horse an NPC rider
leaves (they used to coast on at a gallop).

## 4e. Saloon lamps and brawls — done

GDD §11's "a player shoots a lamp by accident and a fight breaks out" and §12's saloon
fight: three `SaloonLamp`s hang over the saloon's tables (layer 5, so bullets hit them but
nobody walks into them). One bullet brings a lamp down: the light goes out, Coop
`share_lamp` drops it for every partner, and a rider's shot starts the `brawl` event
(`systems/events/kinds/saloon_brawl.gd`, which can also start on its own while you're in the
saloon). Four brawlers (regulars topped up with drifters) fight with fists and carry meta
`brawling`: their punches raise no alarm (no deputies), and they hit back whoever hits
them. $10 per brawler a rider floors, -$5 if you shot the lamp.

## 4f. Blackstone Canyon, vertical combat — done

GDD §6 gives the canyon "cliffs, caves, sniper positions". The canyon's hideout markers
Spawn2/Spawn3 now stand on the first rock ledge (meta `perch`), so on a canyon poster two of
the gang are riflemen up there: `attack` keeps a percher where he is (no cover runs, no
walking off the ledge) and gives him 28 m of reach. `_canyon_lookout` builds a plank deck
4 m up the north wall near the mouth, reached by `wood_stairs` (the helper the hotel stairs
use too), with rails and crates to shoot over.

Fixed on the way:
- Outlaws, robbers and rival hunters are "criminal" brawlers handed a gun, and they used the
  profile's 1.7 m reach, so they walked up to you before firing. `Npc.attack_reach()` gives
  anyone fighting with a gun their profile lacks 14 m (a deputy's reach). Cover-peeking uses it too.
- NPCs couldn't step onto the boardwalks (the navmesh climbs 0.3 m; a capsule doesn't), so
  paths along the porches snagged on the ends. `NpcMotor._step_up` lifts them over edges
  below 0.25 m; walls still stop them.
- A scared target picks its way out with rays at knee and chest height plus a body-wide
  sweep, so it no longer bolts into a cart's shafts.
- The horse thief rides on whatever happens round him (meta `bolting`), and Eli only pays
  when a rider stopped him.

## 4g. The last GDD gaps — done

The section-by-section pass on 2026-12-05 left five things the GDD asks for. All five are in now:

- **§4 "travel by horse, wagon or train":** a stage-line post by the stagecoach at the stables
  (Dry Gulch, Blackstone Canyon, the old silver mine, Pine Ridge: $4-5, set down 30 m short of
  the trail end) and a ticket window on the station platform (the west and east halts: $3).
  Paying fades to black and moves you there an hour later. Your horse stays in town; whistle for
  it. `world/props/passage.gd`.
- **§5 Thief, "lure":** a sack of fool's gold ($8 at Abe's, on the tool wheel). Greedy posters
  (`BountyData.greedy`: horse thief, bank robber, train robber, snake-oil doctor) walk out to it
  if it's within 70 m of them and no rider is within 12 m of it. They kneel and count it for 8 s.
  Get within 3.5 m while they're counting and they surrender. In co-op, a sack set down on any
  machine goes down on all of them. Only the host's copy (where the bounty runs) lures, and the
  partners' copies go when it does. `world/props/bait.gd`.
- **§5 Wanted Alive, "stun":** an ax handle at Gus's ($15; `WeaponData.stuns`). The blow that
  would kill the bounty target leaves him at 1 health, kneeling, with no bribe on offer. Hogtie
  him for the full alive reward. Co-op hits carry the stun flag to the host.
- **§23 "his horse runs off":** a blast within 5 m throws the rider (12 damage) and the horse
  bolts at a gallop for 3.5-5 s. Being shot out of the saddle makes it bolt too.
  `Horse.throw_rider` / `Horse.bolt`.
- **§11 "the group decides who keeps the bribe":** with partners online, E on a surrendered
  briber opens a vote on every machine: the rope, split it evenly, or the rider who caught him
  keeps it. Most votes win. A tie, or no votes within 20 s, means the rope. On a split, the
  odd dollars go to the catcher. Riders with no share still take the law's grudge. Tested in
  `coop_test`: both vote split, and $300 becomes $150 each.

## 5. Co-op traffic with a full posse — measured

`coop_load_test` (one host and three clients on one machine, everyone riding circles round
Main Street; budget 40 KB/s per partner, ≈1 Mbit/s up for three):

| | NPCs synced | Host sends | Per partner | Packets/s |
|---|---|---|---|---|
| Quiet town | 22 | 48 KB/s | 16 KB/s | 220 |
| Bank robbery | 27 | 57 KB/s | 19 KB/s | 246 |

About 0.45 Mbit/s of upload for the host with three partners, which any home connection
handles. Most of it is the 10 Hz townsfolk snapshot (`Coop._send_npcs`, 9 floats + an id
string per NPC). If a bigger town needs it: skip NPCs that haven't moved since the last
snapshot, and send small ids instead of strings once a client knows the NPC.

## 6. Next

1. ~~Install export templates and make the real `.exe` builds~~ (done, see §3); trailer done.
   Left for the user: the Steamworks partner account, the app ID and the store page (the copy and
   art are ready in `docs/STORE_PAGE.md`).
2. The GDD is covered line by line (`docs/GDD_COVERAGE.md`). The last pass added fame unlocks
   (50 / 500 / Legend), the saloon Card Shark, partner duels and a fouled duel that empties the
   saloon, a duel on the Last Train, interrogating a caught thief, horse sounds and Dustfall Desert
   on the map.
3. Optional: the saloon's upper floor the same way, if a scene needs it (the GDD doesn't ask for one).

Done since the first draft: kit pieces placed (§1), the hotel's upper floor (§1), rebindable
keys (§4), export presets and the project name (§3), co-op traffic with four players (§5).
`travel` (riders, robbers, fleeing targets) now follows the navmesh while it's in town, so
someone who sets off from behind a building goes round it instead of running into it.
