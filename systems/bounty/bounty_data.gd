class_name BountyData
extends Resource
## One wanted poster (GDD core loop: take a bounty, track the outlaw, bring
## them in dead or alive, collect at the sheriff). Alive pays the full reward
## and earns honour; dead pays `dead_percent` and costs honour.

@export var id := ""
@export var target_name := ""
@export var crime := ""
@export var reward := 100
@export_range(0, 100) var dead_percent := 50
@export_range(1, 5) var danger := 1  ## stars on the poster; also the gang size
@export var health := 120
@export var hint := ""  ## where the target was last seen
@export var hideout := ""  ## camp node name (OutlawCamp, SilverMine, DryGulchRanch); "" = any
@export var taunts: PackedStringArray = []  ## shouted in the fight
@export var surrender_lines: PackedStringArray = []
@export var fame := 10  ## reputation on hand-in
## How the target behaves when you come for them (GDD §5 target profiles):
## steady = holds the hideout; scared = bolts when they see you (and gives up
## easy); smart = slips off to another hideout once the gang starts falling;
## aggressive = calls you out to a quick-draw duel. Corrupt = `bribe` > 0.
@export_enum("steady", "scared", "smart", "aggressive") var temper := "steady"
@export_range(-1, 4) var gang := -1  ## gang size; -1 = from the danger stars
## "The Wrong Man": once he gives up he swears he was framed - you choose to
## bring him in anyway or let him go (and learn something for the story).
@export var maybe_innocent := false
## Gang Leader (GDD §5): miners held at the hideout. Cut them loose for a bonus;
## once the gang spots you they start shooting them.
@export_range(0, 4) var hostages := 0
@export_range(0, 5) var story_act := 0  ## the poster only goes up in this act of the story (0 = from the start)
## Runaway (GDD §5): unarmed; walk up and talk them round. Three things to
## say; `persuade_answer` is the one that works (-1 = no talking to this one).
@export var persuade: PackedStringArray = []
@export var persuade_answer := -1
@export var persuade_question := ""
@export var unarmed := false
## High Value (GDD §5): a multi-phase fight. Half hurt, they fall back, patch up
## and whistle in more guns; badly hurt, they call you out to a duel.
@export var boss := false
@export var secret := false
@export var min_fame := 0  ## legendary posters: only on the board from this fame on  ## off the board until someone sells you the name (the "secret offer" event)
@export var bribe := 0  ## a corrupt target offers this to be let go once they surrender (0 = never)
@export var greedy := false  ## a thief at heart: walks out to fool's gold left in sight of the hideout (Bait)
@export var deals_at := ""  ## a table in town (path under the region) where the target sits dealing (CardShark); his gang waits at the hideout


func alive_reward() -> int:
	return reward


func dead_reward() -> int:
	return reward * dead_percent / 100
