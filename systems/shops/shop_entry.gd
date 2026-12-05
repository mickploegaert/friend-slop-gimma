class_name ShopEntry
extends Resource
## One product in a shop's assortment.

@export var item: ItemData
## Price in dollars; 0 = the item's base value.
@export_range(0, 1000000) var price := 0
## -1 = unlimited.
@export var stock := -1
## GDD §8: only sold to hunters this famous (Progression.reputation); 0 = anyone.
@export var min_fame := 0
