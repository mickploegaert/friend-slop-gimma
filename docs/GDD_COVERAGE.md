# GDD coverage: every line of the design document, checked against the game

This is a line-by-line pass over `BOUNTY_Game_Design_Document.docx` (2026-12-05, about 09:45). For
every feature the GDD names, it records where the feature lives and what tests it. **In** means it's
built and a test covers it. **Partial** means part of what the GDD asks for is built and the rest
is listed. **Open** means it isn't built yet. Marketing and the business model (§20–21) are plans,
not features, and aren't listed.

## §1 At a glance
| GDD | Status | Where / evidence |
|---|---|---|
| Low-poly co-op Wild West, 1–4 players | In | `Coop` (ENet, host-authoritative); `coop_test` (2 processes) and `coop_load_test` (4) |
| Third-person | In | `third_person_test` |
| One central town in a compact frontier region | In | `world/red_creek/red_creek_town.gd`; `red_creek_test` |

## §3 Story
| GDD | Status | Where / evidence |
|---|---|---|
| Cast: Marshal Elias Ward, Mara Bell, Silas Crow, Jonah Pike, Evelyn Ward, The Broker | In | `Story.CAST`, `data/bounties/silas_crow.tres` |
| Acts I–V (Nobody, The Trail, No Clean Hands, The Red Creek Job, Wanted) with their beats | In | `Story.ACTS`, beats in `systems/story/story.gd`; story checks in `red_creek_test` |
| Endings: Law, Outlaw, Free Agents, Double-Cross | In | `Story.ENDINGS`, `Story.final_choice`, `Factions.ENDINGS` |

## §4 Core loop
| GDD | Status | Where / evidence |
|---|---|---|
| Posters in town; choose by reward, difficulty, info | In | Bounty board (`Bounties.available`) |
| Talk to NPCs, gamble, or buy information | In | Witnesses, Kitty's rumours, the Broker's secret posters |
| Travel by horse, wagon or train | In | Horses; stage line and train tickets (`world/props/passage.gd`, test "the stage to Dry Gulch…") |
| Track by trails, witnesses, campfires, footprints, rumours | In | `TrackClue`, witnesses, rumours, binoculars, compass leads |
| Capture alive, kill, or another way | In | Hogtie or lasso, kill plus proof (hat), bribe, persuasion, release |
| Bring the target or proof back; claim money and reputation | In | `Bounties.claim`; test "claim pays full" |
| Shop or saloon afterwards; new story threads | In | Shops, saloon games, `Story` |

## §5 Bounty types and target behaviour
| GDD | Status | Where / evidence |
|---|---|---|
| Thief: chase, interrogate, lure, duel | Partial | Chase (scared or bolting targets), lure (fool's gold, `Bait`), duel (aggressive targets). "Interrogate" is covered only by questioning witnesses: you can't question the thief himself. |
| Gang Leader: frontal, stealth, free hostages | In | Ike Garner at the silver mine; hostage cut-loose tests |
| Train Robber: intercept the train, follow, **duel on the train** | Partial | Intercepting and the fight in the coach work (Last Train). There's no duel on the train. |
| Runaway: find, persuade, bring in alive | In | Lily Harlan; tests "the right words: she comes quietly" |
| Wanted Alive: lasso, stun, ambush | In | Lasso, ax handle (`WeaponData.stuns`; test "lays him out alive"), ambush |
| High Value: phases, unique boss | In | Silas Crow phases (`_boss_check`) |
| Scared flees, smart relocates, aggressive duels, corrupt bribes | In | `temper` on every poster; tests for each |

## §6 World
| GDD | Status | Where / evidence |
|---|---|---|
| Red Creek: sheriff, saloon, shop, gunsmith, stable, bank | In | `BUILDINGS` in `red_creek_town.gd` |
| Dustfall Desert: ambushes, caravans, hideouts | Partial | The open desert with ambushes, the Golden Caravan and hideouts is all there, but the map never names it "Dustfall Desert". |
| Blackstone Canyon: cliffs, caves, sniper positions | In | Ledge riflemen, lookout deck, cache tunnel (§4f in LAUNCH_PLAN) |
| Old Mine: gold, outlaws, hidden clues | In | Silver mine, dynamite tunnel, gang leader |
| Pine Ridge: forest, tracking, camps, rare targets | In | Pine Ridge, trapper's cabin, Lily |
| Rail Line: trains, robberies, chases | In | `Train`, train robbery event, Last Train |
| Outlaw Camp: elite enemies, story missions | In | `OutlawCamp`; Silas Crow's last act |

## §7 Saloon
| GDD | Status | Where / evidence |
|---|---|---|
| Poker, blackjack, dice | In | `PokerTable`, `BlackjackSeat`, `DiceTable`; `casino_test`, `coop_test` |
| Drinking: temporary effect, bad decisions | In | Whiskey and drunkenness (`drunk`) |
| Arm wrestling, shooting contest | In | `ArmWrestle`, Sharp-Eye Sally; `red_creek_test` |
| NPC rumours | In | Kitty's rumours |
| Duels: **players** or NPCs challenge each other | Partial | NPC street duels and player-vs-NPC duels work. Two players can't call each other out. |
| Live bets (a duel, a horse race) | In | Street-duel odds, horse race; test "bet paid at the odds" |
| Gambling stays optional | In | No bounty needs a game |

## §8 Progression and economy
| GDD | Status | Where / evidence |
|---|---|---|
| Fame titles at 0 / 50 / 200 / 500 / 1000+ | In | `Fame.TIERS`; test "Fame tiers" |
| Nobody: basic revolver, simple bounties | Partial | Every gun and every poster except the legendary one is open from the start. |
| Bounty Hunter: **new weapons, better posters** | Open | At 50 you only get cheaper rumours. Gus's rifle and shotgun and the bigger posters aren't held back until then. |
| Gunslinger: faster reloads, better horses | In | Reload ×0.8, Thunder for hire; tests |
| Outlaw/Hero: faction perks, **high-risk missions** | Partial | The perks are there (10% off, or fences pay 25% more). No missions open at 500. |
| Legend: **unique cosmetics**, legendary posters | Partial | Legendary poster (ghost rider) is in. There's no Legend-only clothing. |
| Spend money on guns, ammo, horses, saddles, lasso and tracking gear, clothes, camp upgrades, gambling, information | In | Gus, Abe, the stables, the camp upgrades, the saloon, the Broker |

## §9 Weapons and tools
| GDD | Status | Where / evidence |
|---|---|---|
| Revolver, rifle, shotgun, knife | In | `WeaponData.PATHS`; `weapon_test` |
| Lasso (capture, traversal, chaos) | In | `player/lasso.gd`; "Lasso tricks" tests |
| Dynamite (buildings, barricades, groups) | In | `Dynamite`, barricades |
| Binoculars | In | Hold to look; sightings give leads |
| Medkit | In | Bandage roll (+40) |

## §10 Horses
| GDD | Status | Where / evidence |
|---|---|---|
| Every player has a horse | In | Hire, steal, or the camp hitching post |
| Speed, stamina, control | In | Gait speeds, the wind bar (stamina), steering |
| Spook at shots and explosions | In | `Horse.spook`; rear, throw, bolt; tests |
| Chase targets; steal a target's horse | In | Mounted outlaws leave their horse; horse thief |
| Wagon and train as extra transport | In | Stage line, tickets, riding on the roofs |

## §11 Co-op moments
| GDD | Status | Where / evidence |
|---|---|---|
| Track, overwatch, saloon info, gamble the money away | In | Shared leads and compass; each rider has their own wallet |
| A target escapes and everyone mounts up | In | Fleeing and bolting targets |
| A shot lamp starts a fight | In | `SaloonLamp` → `brawl` |
| **A duel turns into a full saloon brawl** | Open | Brawls start from a lamp or at random, not from a duel. |
| A bribe: the group decides who keeps it | In | `Coop.bribe_vote`; `coop_test` |

## §12 Events
All nine are in: ambush, a bank robbery the sheriff needs help with, train robbery, rival
hunters, a secret poster, the gold transport, saloon fight, horse thief, and a target who moves
when you wait too long (`WorldEvents.KINDS`; `event_test`, `red_creek_test`).

## §13 UI
| GDD | Status | Where / evidence |
|---|---|---|
| Minimal HUD, poster as mission UI, compass at the top | In | HUD, poster window, compass leads |
| Clear payout and reputation reward | In | Claim notification |
| Map with landmarks; not everything revealed at once | In | `MapUI.reveal` and `is_seen` (you uncover it as you ride) |
| Inventory wheel | In | `ToolWheel` |
| Physical interaction with tables, bar and NPCs | In | Interactables |

## §14 Art
Low-poly kit buildings, NPCs in different hats (`NpcModel.KIT_HATS`), simple weapon models, and a
day/night cycle (sunsets, nights) are in. These are judged by eye: screenshots come from
`tools/red_creek_shots.gd`.

## §15 Audio
| GDD | Status | Where / evidence |
|---|---|---|
| Saloon: piano, glass, cards, chatter | In | Saloon music zone (electric-piano lounge loop and crowd); glass when a lamp breaks |
| Outside: wind, birds, horse sounds, distant gunshots | Partial | Red Creek plays frontier ambience: wind, birds, a far gunshot now and then (`AudioDirector`; test "outside: frontier guitar and wind"). **Horses make no sound yet** (no snort, whinny or hooves). |
| Punchy weapon sounds | In | `Sfx` shots |
| Bounty-complete sting; a cue per wanted target | In | `bounty_sting`, `cue_<temper>` |
| Story moments: western guitar, percussion | In | Guitar stings; the frontier loop (`music/frontier.res`, from `tools/build_audio.gd`) |

## §16 Example missions
| GDD | Status | Where / evidence |
|---|---|---|
| **The Card Shark** ($350): in the saloon; catch him cheating, beat him at cards, or follow him to his gang | Partial | He's a $150 aggressive target at the outlaw camp who calls you out to a duel. The saloon version (catch him cheating, beat him at cards, follow him) isn't built. |
| Dead or Alive ($700 / $450): a violent outlaw in a canyon | In | The train robber in Blackstone Canyon: $650 alive, $325 dead (`dead_percent`) |
| Last Train ($1,200) | In | Ezra Vance |
| The Wrong Man ($500 + clue) | In | Caleb Shaw |
| High Noon ($900) | In | Deacon Hale |
| The Golden Caravan ($1,500+) | In | Caravan event |

## §17–19 Scope, roadmap, MVP
All the must-have and high systems are in. Phase 3's "lobby, reconnect basics" is partial: the
F8 co-op window hosts and joins at any time, and a partner who drops is cleaned up. Joining again
after a drop isn't tested, and there's no lobby screen before the game starts. The Steam demo build is in (`demo_test`). Real `.exe` builds need
the export templates installed, and the store page needs Steamworks. Both need the user.

## §23 The ultimate vision
Every beat of the example evening works: a big payout, red at the roulette wheel, a target on
the train, rival hunters, a shoot-out, the target escaping, a rider coming off and the horse
running.

## Still open (next)
1. Fame unlocks: rifle and shotgun at Gus's and the bigger posters from Bounty Hunter (50), a
   few high-risk posters from 500, and a Legend-only outfit. Several tests take these posters
   with no fame, so they need a fame setup first.
2. The Card Shark as in §16: he deals at the saloon. Catch him cheating, beat him at cards, or
   follow him out to his gang.
3. Player-vs-player duels (§7), and a duel in the saloon that turns into a brawl (§11).
4. A duel on the train roof for the Train Robber (§5).
5. "Dustfall Desert" named on the map (§6), and interrogating a caught thief for the hideout (§5).
6. Horse sounds (§15): snorts, whinnies and hooves.
