class_name BusinessUpgrade
extends Resource
## One improvement of a business; bought in order.

@export var title := ""
@export_multiline var description := ""
@export var cost := 1000
@export var customers_bonus := 0.0  ## +0.5 = 50% more customers
@export var stock_bonus := 0
@export var register_bonus := 0
@export var price_bonus := 0  ## $ more per unit sold
@export var passive_bonus := 0  ## $ more per hour (businesses without stock)
@export_range(0.0, 1.0) var raid_factor := 1.0  ## multiplies raid chance
@export var unlocks: PackedStringArray = []
