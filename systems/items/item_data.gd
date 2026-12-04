class_name ItemData
extends Resource
## Reusable item definition. One .tres per item in data/items/.

enum Category { GENERAL, FOOD, WEAPON, AMMO, VALUABLE, CONTRABAND, GEAR }

const CATEGORY_NAMES := {
	Category.GENERAL: "General",
	Category.FOOD: "Food & drink",
	Category.WEAPON: "Weapon",
	Category.AMMO: "Ammunition",
	Category.VALUABLE: "Valuable",
	Category.CONTRABAND: "Shady",
	Category.GEAR: "Gear",
}
const CATEGORY_COLORS := {
	Category.GENERAL: Color(0.55, 0.75, 0.85),
	Category.FOOD: Color(0.95, 0.65, 0.3),
	Category.WEAPON: Color(0.85, 0.35, 0.35),
	Category.AMMO: Color(0.85, 0.7, 0.35),
	Category.VALUABLE: Color(1.0, 0.82, 0.3),
	Category.CONTRABAND: Color(0.7, 0.45, 0.9),
	Category.GEAR: Color(0.6, 0.8, 0.5),
}

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var category: Category = Category.GENERAL
## Base value in whole dollars. Shops derive buy/sell prices from it.
@export_range(0, 1000000) var value := 0
@export_range(1, 999) var max_stack := 1
@export var icon: Texture2D
@export var sellable := true
## Ammo units (magazine, speedloader, box of shells): rounds a full one holds.
## 0 = not an ammo unit. The inventory tracks each unit's own fill.
@export_range(0, 100) var rounds := 0
## Gear (see Gear): which slot it fills, and what it does while carried.
@export var gear_slot := ""  ## "" (not gear), hat, body or bag
@export_range(0.0, 0.6) var armor := 0.0  ## body: share of each hit soaked up
@export_range(0.0, 1.0) var head_armor := 0.0  ## hat: taken off the headshot multiplier
@export_range(0, 24) var extra_slots := 0  ## bag: more inventory room


func category_name() -> String:
	return TranslationServer.translate(CATEGORY_NAMES[category])


func category_color() -> Color:
	return CATEGORY_COLORS[category]


const DIR := "res://data/items/"
static var _paths := {}  # id -> path (paths only: no resources kept alive past quit)


## Looks an item up by id (saves, events). null if unknown.
static func find(item_id: String) -> ItemData:
	if _paths.is_empty():
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				var it: ItemData = load(DIR + f)
				_paths[it.id] = DIR + f
	return load(_paths[item_id]) if _paths.has(item_id) else null
