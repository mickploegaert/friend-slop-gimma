class_name BusinessData
extends Resource
## A business the player can buy (one .tres per business in data/businesses/).
## Shops sell `supply_item` units to customers each game hour; the money waits
## in the register until the player collects it at the business desk.
## No supply item = passive income per hour (e.g. a share in the casino).

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var location := ""  ## where to find it, for the UI
@export var illegal := false
@export var price := 1000
@export_group("Requirements")
@export var min_level := 0
@export var contact := ""
@export var required_unlock := ""
@export_group("Trade")
@export var supply_item: ItemData
@export var sale_price := 10  ## per unit sold to a customer
@export var customers_per_hour := 6.0
@export var stock_capacity := 30
@export var register_capacity := 500
@export var passive_per_hour := 0
@export_range(0.0, 1.0) var raid_chance_per_hour := 0.0  ## illegal: police may take stock + register
@export var reputation_on_buy := 5
@export var upgrades: Array[BusinessUpgrade] = []
