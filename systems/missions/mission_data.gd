class_name MissionData
extends Resource
## One mission (one .tres per mission in data/missions/). The goal decides how
## progress is counted; Missions (autoload) tracks it and pays the reward.

enum Kind { DELIVERY, TRADE, CASINO, COMBAT, DISCOVERY, REQUEST, BUSINESS }
enum Goal {
	REACH,  ## go to a place (target = NpcPlace tag)
	DELIVER,  ## carry `provide_item` (given on accept) to place `target`
	BRING,  ## hand `count` x `item` to the NPC named `target` (talk to them)
	TALK,  ## talk to the NPC named `target`
	CASINO_WINS,  ## win `count` casino rounds
	KNOCKOUT,  ## knock out `count` NPCs: node name or profile id = `target`
	OWN_BUSINESSES,  ## own `count` businesses
}

const KIND_NAMES := {Kind.DELIVERY: "Levering", Kind.TRADE: "Handel", Kind.CASINO: "Casino", Kind.COMBAT: "Gevecht",
	Kind.DISCOVERY: "Ontdekking", Kind.REQUEST: "Verzoek", Kind.BUSINESS: "Zaken"}
const KIND_COLORS := {Kind.DELIVERY: Color(0.45, 0.75, 1), Kind.TRADE: Color(1, 0.75, 0.35), Kind.CASINO: Color(1, 0.4, 0.75),
	Kind.COMBAT: Color(1, 0.4, 0.35), Kind.DISCOVERY: Color(0.5, 1, 0.6), Kind.REQUEST: Color(0.8, 0.65, 1), Kind.BUSINESS: Color(1, 0.85, 0.3)}

@export var id := ""
@export var title := ""
@export var objective := ""  ## one clear instruction, shown in the tracker
@export_multiline var description := ""
@export var kind := Kind.REQUEST
@export var giver := ""  ## who asks, for flavour
@export var region := ""  ## map it belongs to ("" = palm_bay, "red_creek"...); other maps don't offer it
@export_group("Availability")
@export var min_level := 0
@export var contact := ""  ## needs this contact to be offered
@export var required_unlock := ""
@export var after_mission := ""  ## offered once this mission is done
@export var repeatable := false
@export var illegal := false
@export_group("Goal")
@export var goal := Goal.REACH
@export var target := ""
@export var item: ItemData
@export var count := 1
@export var provide_item: ItemData
@export var provide_count := 1
@export var time_limit := 0.0  ## seconds, 0 = none
@export_group("Reward")
@export var reward_cash := 0
@export var reward_reputation := 0
@export var reward_item: ItemData
@export var reward_contact := ""
@export var reward_unlocks: PackedStringArray = []


func kind_name() -> String:
	return KIND_NAMES[kind]


func kind_color() -> Color:
	return KIND_COLORS[kind]
