# BOUNTY — Phase 11 launch plan (demo, optimisation, new asset pack)

Status 2026-12-05: every gameplay feature in the GDD is in and covered by the headless
suites (16 suites + the two-process co-op test). This file plans the work that is left.
Each item lists what to change, where, and how to check it in the next Godot testing window.

## 1. New itch.io asset pack (waiting for the folder)

When the folder arrives, unzip it to `assets/models/<pack_name>/` (keep the zip gitignored
like `Low Poly Wild West.zip`). The swaps, in order of payoff:

| What | Today | Where to swap | Check |
|---|---|---|---|
| Horses | procedural torso/head/saddle meshes | `characters/horse/horse.gd` (`MeshInstance3D` body build, ~line 317) | red_creek_test horse checks; rider sits in the saddle (`npc_animator` "ride" pose offset 0.82 m may need retuning) |
| NPC bodies / hats | `npcs/npc_model.gd` runtime low-poly body | keep the `ArmL/ArmR/LegL/LegR` node names, or the animator and the slung/ride poses break | npc_test, red_creek_test (ride, cower, slung) |
| Stagecoach team, train cars | box horses, built shells | `world/props/stagecoach.gd`, `world/red_creek/train.gd` (`_car`, `_coach_shell`) | caravan + Last Train tests (the coach interior must stay walkable) |
| Hideout dressing | Wild West kit pieces via `place()` | `world/red_creek/red_creek_town.gd` (`_ranch`, mine, camp, canyon, Pine Ridge cabin) | the "buildings"/"hideouts" counts in red_creek_test |
| Nature (pines, rocks, mesas) | cylinders/cones, stacked slabs | `_pine_ridge()`, `_desert()` | walk/ride tests: slopes must stay under ~35° |

Rules: one `place()`-style loader per pack (`kit()` is per-folder), collisions stay simple
boxes/cylinders, and the map/compass don't need changes (they read positions, not meshes).

## 2. Optimisation targets

- **Startup:** `Sfx._pluck` synthesises 5 stings in GDScript at boot. Bake them with
  `tools/build_audio.gd` into `assets/audio/sfx/*.res` (already loaded by name, overriding the synth).
- **NPCs:** brains already think every 0.25 s near / 1 s far (`FAR_DISTANCE` 50 m) and skip
  animation when far. Next: stop `move_and_slide` for far NPCs standing still, and cap event
  spawns (ambush gang, robbers) at 6 alive NPCs from events at once.
- **World:** 140 desert props + 55 pines + mesas as separate nodes. Move cacti/pines to
  `MultiMeshInstance3D` (one per kind) with simple static collision; expect the biggest draw-call win.
- **Map:** `map_canvas.gd` redraws twice a second while open; fine. Fog uses 26 Progression stats,
  no save-size concern.
- **Co-op:** NPC sync already only sends changed poses; measure bandwidth with 4 players during
  a bank robbery (most NPCs moving at once).

Check: add a `perf_test` suite that loads Red Creek, spawns an ambush + robbery and logs the
average frame time over 10 s headless (`Performance.TIME_PROCESS`), with a budget to fail on.

## 3. Steam demo scope (GDD §19 MVP, trimmed)

- Red Creek, the trails, the silver mine and the outlaw camp (map fog keeps the rest blank).
- Posters: Card Shark, Snake Oil, Horse Thief, Gang Leader (hostages), Runaway.
- Saloon: blackjack, Liar's Dice, poker, arm wrestling, shooting contest; Lucky Lou's high stakes.
- Story: Acts I–II (posters → ledger → Pike), ending on a "to be continued" card.
- Co-op 1–4 on; PvP toggle hidden in the demo.
- Gate: a `DEMO` flag in `project.godot` (`application/config/demo`) read by `Bounties.available()`,
  `Story._advance()` and the board. Test with a `demo_test` suite.

## 4. Next testing window — checklist

1. Run all suites + `coop_test host/client` (baseline: all green at commit `c3a575d`).
2. If the asset pack is in: import, swap horses first, rerun red_creek_test + coop.
3. Bake the stings; check `Sfx.has_sound("bounty_sting")` still holds (red_creek_test).
4. MultiMesh the desert props; rerun palm_bay_walk/red_creek ride checks for collisions.
5. Add `perf_test` and `demo_test`.
