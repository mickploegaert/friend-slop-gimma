# BOUNTY: Steam store page kit

Everything the store page needs that can be made from the game itself. What's left needs a
Steamworks partner account (see the end).

## Copy

**Name:** BOUNTY

**Short description** (under 300 characters):
> Ride into Red Creek with up to three friends, take a poster off the sheriff's board and bring
> the outlaw in, alive for full pay or dead for less. Then lose it all at the saloon's poker
> table.

**About this game:**
> Red Creek is a frontier town on the railroad. Folks open their shops at dawn, drink at the
> saloon at night and have plenty to say about you. On the sheriff's board hang sixteen wanted
> posters: bank robbers, card sharks, a snake-oil doctor, a gang boss holed up in the silver mine,
> two names you only learn by paying for them, and a legend who only shows up once your name is
> known across the territory.
>
> Track your target to the Outlaw Camp, Blackstone Canyon or the burned-out Dry Gulch ranch. Every
> hunt can turn: the outlaw might be wounded, hire guns or ride off, and rival hunters might come
> for your prize. Hogtie him for the full reward or put him down for less. Some can be talked out
> of a fight, some will offer you a bribe, and one of them might be the wrong man.
>
> Between hunts, Red Creek has plenty going on: duels in Main Street, brawls in the saloon, horse
> races, golden caravans to guard, a train to guard (or sell its schedule to the Crow gang), deer
> to hunt on Pine Ridge, and poker, blackjack, roulette and liar's dice to play.
>
> Ride alone or with up to four riders in co-op. Your fame grows with every poster, and the town
> remembers whether you were a hero or an outlaw.

**Features:**
- 1-4 player online co-op (the host's town, everyone's hunt); optional PvP
- 16 bounties with their own personalities, hideouts and tricks, brought in alive or dead
- A living town: shop hours, routines, gossip, and townsfolk who talk about what you did
- Random hunt modifiers and twists, so no two hunts play the same
- Street duels, saloon brawls, horse races, ambushes, caravans, robberies and rival hunters
- Saloon games: poker, blackjack, roulette, liar's dice and whiskey
- Horses to hire from the stables (or ride off with), whistle for, and lose when they throw you
- Hunting on Pine Ridge: skin the deer and sell the hides
- Fame tiers that open up legendary posters and gear

**Suggested tags:** Western, Co-op, Online Co-Op, Open World, Action, Low Poly, Multiplayer,
Gambling, Hunting, Third Person

**Languages:** English. Every string goes through `tr()`, so a translation can be added later
as a `.po` file. None ship yet.

**System requirements (Windows):**
- OS: Windows 10 or 11, 64-bit
- Graphics: Vulkan 1.0 or Direct3D 12 support (Godot 4.7 Forward+ renderer)
- Storage: 200 MB (the build is about 125 MB)
- Network: broadband for online co-op
- Memory: 4 GB. The build peaks at about 0.9 GB.
- Measured on the dev PC (RTX 3060 Ti, i5-13600KF) with the exported `BOUNTY.exe` at 1920×1080:
  it holds 240 fps over Red Creek (the display or driver caps it there; the game sets no cap)
  and uses about 0.9 GB of memory. The minimum processor and graphics card **still need a
  low-end PC to test on** before the page lists them.

## Art

Rendered from the game with `tools/red_creek_shots.gd` and the spot files in
`tools/store_art/`. The output goes to `build/store/` (not committed). Each file is the exact size
Steam asks for:

| File | Steam slot | Size |
|---|---|---|
| `header_capsule_920x430.png` | Header capsule | 920×430 |
| `main_capsule_1232x706.png` | Main capsule | 1232×706 |
| `small_capsule_462x174.png` | Small capsule | 462×174 |
| `library_capsule_600x900.png` | Library capsule | 600×900 |
| `library_hero_1920x620.png` | Library hero (no logo, as Steam asks) | 1920×620 |
| `01_…` to `09_…png` | Screenshots | 1920×1080 |

To render them again (needs a window, about 10 s each):

```sh
for spec in "screenshots 1920x1080" "header_capsule 920x430" "main_capsule 1232x706" \
            "small_capsule 462x174" "library_capsule 600x900" "library_hero 1920x620"; do
  set -- $spec
  godot --path . --resolution $2 --script res://tools/red_creek_shots.gd -- \
      "$(pwd)/build/store" "$(pwd)/tools/store_art/$1.json"
done
```

Spot keys added for this: `hour` (time of day), `title` / `line` / `title_size` (logo text),
`accept` (take a poster first, so the gang is at the hideout) and `noplayer`.

The logo is the game's own font with an outline. A designed logo would make the capsules
stronger; it's the one piece of store art worth paying an artist for.

**Trailer:** `tools/trailer.gd`, 63 seconds (see the script header for the record and ffmpeg
commands). Output: `build/trailer/bounty_trailer.mp4`, 1920×1080, 30 fps, with the game's own
sound. Movie Maker ignores `--resolution`, so 1080p needs an `override.cfg` in a copy of the project;
the script's header explains how. The sound is what plays in the game at that spot (the frontier
guitar, wind, the saloon, the train). A composed trailer track would lift it, but it isn't needed:
Steam autoplays trailers muted.

## What needs the user's Steamworks account

1. Join Steamworks (the Steam Direct fee, tax and bank forms) and create the app. That gives the
   **app ID**, and a second one for the demo.
2. Fill in the store page from this file and upload the art and trailer.
3. Upload the builds with SteamPipe: `build/full/` (BOUNTY.exe + BOUNTY.pck) to the main app,
   `build/demo/` to the demo app. Make them with
   `godot --headless --export-release "Windows (full game)"` and `"Windows (Steam demo)"`.
4. Optional, after that: GodotSteam for achievements and Steam-friend invites. Co-op works
   without it (direct IP from the title screen's **Ride with friends**). Steam's relay would
   remove the port forwarding, but it needs the app ID to test.
