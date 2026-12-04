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

During the BOUNTY migration the builder will be split into a library and one builder per location (see `docs/BOUNTY_MIGRATION_PLAN.md`, §6). This file gets updated then.
