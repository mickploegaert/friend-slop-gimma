# GDD coverage: every line of the design document, checked against the game

This is a line-by-line pass over `BOUNTY_Game_Design_Document.docx` (2026-12-05, about 09:45; re-checked
against the document's own text at about 11:25, which found the three gaps under "Still open"). For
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
| Story via gameplay, NPCs and short dialogues (§22) | In | The beats (`Story._script`), each choice answered in character (`Story.REPLIES`; tests "and she answers what you said", "every story choice gets a reply"), and between them every named townsperson talks about the act, your choices, your fame and your poster (`TownTalk`; tests "Mara talks about where the story is" ff.) |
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
| Thief: chase, interrogate, lure, duel | In | Chase (scared or bolting targets), interrogate (press a caught thief: he gives up the buried loot, `Bounties.interrogate`; test "he talks"), lure (fool's gold, `Bait`), duel (aggressive targets) |
| Gang Leader: frontal, stealth, free hostages | In | Ike Garner at the silver mine; hostage cut-loose tests |
| Train Robber: intercept the train, follow, duel on the train | In | Last Train: board the coach and Ezra Vance calls you out there (`_ride_the_train`; tests "he calls you out: a duel on the train", "outdraw him: winged, alive") |
| Runaway: find, persuade, bring in alive | In | Lily Harlan; tests "the right words: she comes quietly" |
| Wanted Alive: lasso, stun, ambush | In | Lasso, ax handle (`WeaponData.stuns`; test "lays him out alive"), ambush |
| High Value: phases, unique boss | In | Silas Crow phases (`_boss_check`) |
| Scared flees, smart relocates, aggressive duels, corrupt bribes | In | `temper` on every poster; tests for each |
| Every bounty: a target, context, clues, a location, a possible twist | In | Target, crime, clues and hideout on every poster; twists written into some (the innocent man, hostages, the card shark) and rolled on ordinary hunts (`Bounties.TWISTS`: the reward goes up, rival hunters ride for him; test "twist: the poster goes up mid-hunt") |

## §6 World
| GDD | Status | Where / evidence |
|---|---|---|
| Red Creek: sheriff, saloon, shop, gunsmith, stable, bank | In | `BUILDINGS` in `red_creek_town.gd` |
| Dustfall Desert: ambushes, caravans, hideouts | In | The open country with the ambushes, the caravan and hideouts, named on the map (`MapUi.LANDMARKS`) |
| Blackstone Canyon: cliffs, caves, sniper positions | In | Ledge riflemen, lookout deck, cache tunnel (§4f in LAUNCH_PLAN) |
| Old Mine: gold, outlaws, hidden clues | In | Silver mine, dynamite tunnel, gang leader |
| Pine Ridge: forest, tracking, camps, rare targets | In | Pine Ridge, trapper's cabin, Lily |
| Pine Ridge "Bos / jacht" (forest / hunting): game to hunt | In | `Deer`: three herds graze, look up and bolt (from riders sooner, and from gunfire); shoot, skin (E) for a hide and venison, Abe buys both; the herd fills up again. Host runs it in co-op (`Coop._herd`). Buzzards over Dustfall and the canyon (`Vultures`). Tests "walk up on a deer and it bolts" ff. |
| Rail Line: trains, robberies, chases | In | `Train`, train robbery event, Last Train |
| Outlaw Camp: elite enemies, story missions | In | `OutlawCamp`; Silas Crow's last act |

## §7 Saloon
| GDD | Status | Where / evidence |
|---|---|---|
| Poker, blackjack, dice | In | `PokerTable`, `BlackjackSeat`, `DiceTable`; `casino_test`, `coop_test` |
| Drinking: temporary effect, hilarious animations, bad decisions | In | Whiskey sways your view and spreads your aim, then wears off (`Player.drunk`); your rider staggers and hiccups, sent to partners with the co-op state (tests "drunk: he sways and hiccups", "a drunk partner staggers on our screen too") |
| Arm wrestling, shooting contest | In | `ArmWrestle`, Sharp-Eye Sally; `red_creek_test` |
| NPC rumours | In | Kitty's rumours |
| Duels: players or NPCs challenge each other | In | NPC street duels, player vs NPC, and partner vs partner in co-op (E on a partner: `Coop.call_out`; tested in `coop_test`) |
| Live bets (a duel, a horse race) | In | Street-duel odds, horse race; test "bet paid at the odds" |
| Gambling stays optional | In | No bounty needs a game |

## §8 Progression and economy
| GDD | Status | Where / evidence |
|---|---|---|
| Fame titles at 0 / 50 / 200 / 500 / 1000+ | In | `Fame.TIERS`; test "Fame tiers" |
| Nobody: basic revolver, simple bounties | In | Gus sells the revolver; rifle and shotgun are `min_fame 50`; only the simple posters are up |
| Bounty Hunter: new weapons, better posters | In | Rifle, shotgun, and the Gang Leader, Professor and Train Robber posters at 50 (test "fame 50: a Bounty Hunter") |
| Gunslinger: faster reloads, better horses | In | Reload ×0.8, Thunder for hire; tests |
| Outlaw/Hero: faction perks, high-risk missions | In | 10% off, or fences pay 25% more; High Noon and Last Train go up at 500 |
| Legend: unique cosmetics, legendary posters | In | The ghost rider's poster, and Abe's Ivory Stetson (worn: an ivory hat on your avatar) |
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
| A duel turns into a full saloon brawl | In | Foul the Main Street duel and the saloon empties into the street (`saloon_brawl.spill`; test "a fouled duel turns into a brawl") |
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
day/night cycle (sunsets, nights) are in. "A dusty desert with stylized rock formations": banded,
flat-shaded sandstone built by `Rock` (mesas, buttes, hoodoos, spires, boulders, an arch), since the
kit has no rocks. Dustfall Desert has hoodoo clusters, the arch, dead trees and bleached skulls; the
Outlaw Camp has tents, a fire ring, a lookout tower and a fence; the silver mine sits in a ridge.
Main Street has backyards too: an outhouse on every lot, firewood with a chopping block, washing on
the line, the saloon's empties, hay behind the stables, a vegetable patch with a scarecrow behind
the house, a hen house whose hens peck about and scatter from anyone who walks up (`Chickens`), and
a hand pump (`Backyard`, laid out in `RedCreekTown.YARDS`). Their meshes are shared,
so they're batched. red_creek_test checks that every lot has a privy, and that the townsfolk's spots
behind the buildings stay clear and reachable. After dark the porch lanterns along Main Street are
lit (`PorchLanterns`: a flame and a small flickering light each, in the cycle's `night_lights`, so
they cost nothing by day). Looks are judged by eye: screenshots come from
`tools/red_creek_shots.gd`.

## §15 Audio
| GDD | Status | Where / evidence |
|---|---|---|
| Saloon: piano, glass, cards, chatter | In | Saloon music zone (electric-piano lounge loop and crowd); glass when a lamp breaks |
| Outside: wind, birds, horse sounds, distant gunshots | In | Frontier ambience: wind, birds, a far gunshot now and then (`AudioDirector`). Horses clop with their strides, snort standing about, and whinny when they rear, bolt or answer your whistle. |
| Punchy weapon sounds | In | `Sfx` shots |
| Bounty-complete sting; a cue per wanted target | In | `bounty_sting`, `cue_<temper>` |
| Story moments: western guitar, percussion | In | Guitar stings; the frontier loop (`music/frontier.res`, from `tools/build_audio.gd`) |

## §16 Example missions
| GDD | Status | Where / evidence |
|---|---|---|
| The Card Shark ($350): in the saloon; catch him cheating, beat him at cards, or follow him to his gang | In | "Gentleman" Lou Marchetti deals at Mara's poker table (`CardShark`, `saloon_shark.tres`): call him when he palms a card, beat him in a $25 hand, or follow him out to his gang. Tests "The Card Shark" ff. |
| Dead or Alive ($700 / $450): a violent outlaw in a canyon | In | The train robber in Blackstone Canyon: $650 alive, $325 dead (`dead_percent`) |
| Last Train ($1,200) | In | Ezra Vance |
| The Wrong Man ($500 + clue) | In | Caleb Shaw |
| High Noon ($900) | In | Deacon Hale |
| The Golden Caravan ($1,500+) | In | Caravan event |

## §17–19 Scope, roadmap, MVP
All the must-have and high systems are in. Phase 3's "lobby, reconnect basics" is in: the title
screen's **Ride with friends** is the lobby (rider names, host or join by address, the posse listed
by name, the host rides out and every rider's game starts), names ride over partners' heads, and the
last host's address is remembered for a rejoin (`Coop` lobby section; `lobby_test`, two processes:
join, ride out together, drop and rejoin with one body per rider). The F8 window still hosts and
joins in game. The Steam demo build is in (`demo_test`). The real `.exe` builds are made
(`build/full/BOUNTY.exe` and `build/demo/BOUNTY Demo.exe`, official 4.7.2 templates), and
the phase 10 trailer is recorded by `tools/trailer.gd`. The store page needs a Steamworks
account, which only the user can set up; its copy and art are ready (`docs/STORE_PAGE.md`).

## §22 Risks
| GDD | Status | Where / evidence |
|---|---|---|
| Bounties mustn't feel the same: target personalities + modifiers + events | In | Personalities (`temper`), the nine events, and a modifier rolled per hunt (`Bounties.MODIFIERS`: wounded, hired guns, skittish, armed to the teeth; tests "a hunt rolls a modifier and a twist" ff.) |

## §23 The ultimate vision
Every beat of the example evening works: a big payout, red at the roulette wheel, a target on
the train, rival hunters, a shoot-out, the target escaping, a rider coming off and the horse
running.

## Still open
Nothing from the GDD's feature lists (re-checked against the document's text; the three gaps that
pass found are built). The `.exe` builds and the trailer are done. What remains needs the user's
own Steamworks account: the app ID and publishing the store page (its copy and art are in
`docs/STORE_PAGE.md`).
