extends PanelContainer

## Renders a catalog product and submits purchases to the shift economy.

@export var product_id: StringName

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _title: Label = %ProductName
@onready var _description: Label = %Description
@onready var _buy: Button = %Buy

var _product: EquipmentProduct


func _ready() -> void:
	_product = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(product_id)
	assert(_product != null, "Equipment card has no catalog product.")
	_title.text = _product.display_name
	_description.text = _product.description
	_economy.balance_changed.connect(_refresh)
	_economy.equipment_availability_changed.connect(_refresh)
	_economy.equipment_purchased.connect(_refresh)
	_refresh()


func _refresh(_changed: Variant = null) -> void:
	var owned: bool = _economy.owns_equipment(product_id)
	var prerequisite: EquipmentProduct = _economy.get_missing_prerequisite(product_id)
	if owned:
		_buy.disabled = true
		_buy.text = "OWNED"
	elif prerequisite != null:
		_buy.disabled = true
		_buy.text = "REQUIRES: %s" % prerequisite.display_name
	else:
		_buy.disabled = not _economy.equipment_available or _economy.balance < _product.price
		_buy.text = "ORDER · %d CR" % _product.price


func _on_buy_pressed() -> void:
	_economy.purchase_equipment(product_id)
