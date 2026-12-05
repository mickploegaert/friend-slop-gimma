# Generated content: do not hand-edit

These files are **build output**. Running the builder overwrites them, so any change made in the Godot editor is lost.
To change them, edit the builder script and run it again.

| Output | Written by | Run with |
|---|---|---|
| `materials/*.tres` (palette + `water.tres`) | `tools/build_palm_bay.gd` (`make_materials`) | `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/build_palm_bay.gd` |
| `world/props/*.tscn` | `tools/build_palm_bay.gd` (`make_props`) | same |
| `world/buildings/*.tscn` | `tools/build_palm_bay.gd` (`make_buildings`) | same |
| `world/weapons/*.tscn` | `tools/build_weapons.gd` (called by `build_palm_bay.gd`) | same |
| `world/palm_bay/palm_bay.tscn`, `palm_bay_navmesh.res` | `tools/build_palm_bay.gd` (`make_palm_bay`) | same |
| `npcs/npc.tscn` | `tools/build_palm_bay.gd` (`make_npc`) | same |
| `assets/audio/**/*.res` (music, ambience, footsteps, some SFX) | `tools/build_audio.gd` | `… --script res://tools/build_audio.gd` |

**Hand-made (safe to edit in the editor):** everything in `scenes/`, `player/`, `ui/`, `data/`, `systems/`, `tests/`, and the scripts in `world/props/` (`sign.gd`, `sign_fit.gd`, `bob.gd`) and `world/water/water.gdshader`.

Visuals that are built **at runtime** from code (not saved as files): NPC bodies (`npcs/npc_model.gd`), playing cards (`systems/casino/world/playing_card.gd`), chips (`casino_props.gd`), table/wheel/slot geometry (the `*_seat.gd` scripts), all synthesised SFX (`systems/audio/sfx.gd`).

**BOUNTY / Red Creek is built at runtime too:** `world/red_creek/red_creek_town.gd` builds the town, people, navmesh, camp and station from the data tables at the top of the script (`BUILDINGS`, `TOWNSFOLK`, `PLACES`) using the Low Poly Wild West kit in `assets/models/wild_west/`. You edit the tables, not a generated scene. The same goes for the horse (`characters/horse/horse.gd`), the train (`world/red_creek/train.gd`), the camp (`world/red_creek/camp.gd`) and the saloon tables (`world/props/dice_table.gd`, `poker_table.gd`, `bounty_board.gd`). `world/red_creek/red_creek.tscn` only holds the sky, sun and day/night cycle and is safe to edit.
The kit has no rocks, backyards or animals, so those are built in code as well: `world/props/rock.gd` (mesas, buttes,
hoodoos, the arch, dead trees), `world/props/backyard.gd` (outhouses, firewood, washing lines, hay, the garden, the pump;
laid out by `RedCreekTown.YARDS`), `world/props/porch_lanterns.gd` (the lanterns lit at night) and `world/wildlife/`
(deer, vultures).

During the BOUNTY migration the builder will be split into a library and one builder per location (see `docs/BOUNTY_MIGRATION_PLAN.md`, §6). This file gets updated then.
