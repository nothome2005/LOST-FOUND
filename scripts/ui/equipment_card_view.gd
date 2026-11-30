extends PanelContainer

## Renders a catalog product and submits purchases to the shift economy.

@export var product_id: StringName
@export var style_ready: StyleBoxFlat
@export var style_owned: StyleBoxFlat
@export var style_locked: StyleBoxFlat

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _category_tag: Label = %CategoryTag
@onready var _status_tag: Label = %StatusTag
@onready var _price_tag: Label = %PriceTag
@onready var _title: Label = %ProductName
@onready var _description: Label = %Description
@onready var _buy: Button = %Buy

var _product: EquipmentProduct


func _ready() -> void:
	_product = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(product_id)
	assert(_product != null, "Equipment card has no catalog product.")
	_category_tag.text = _product.category.to_upper()
	_title.text = _product.display_name
	_description.text = _product.description
	_price_tag.text = "%d CR" % _product.price
	_economy.balance_changed.connect(_refresh)
	_economy.equipment_availability_changed.connect(_refresh)
	_economy.equipment_purchased.connect(_refresh)
	_refresh()


func _refresh(_changed: Variant = null) -> void:
	var owned: bool = _economy.owns_equipment(product_id)
	var prerequisite: EquipmentProduct = _economy.get_missing_prerequisite(product_id)
	if owned:
		_buy.disabled = true
		var dismantled: bool = String(product_id).begins_with("turtle") and _economy.owns_equipment(&"vacuum")
		_buy.text = "DISMANTLED" if dismantled else "✓ INSTALLED"
		_status_tag.text = "· DISMANTLED" if dismantled else "· INSTALLED"
		_status_tag.modulate = Color(0.65, 0.72, 0.68) if dismantled else Color(0.95, 0.78, 0.36)
		_price_tag.text = "ACTIVE" if not dismantled else "ARCHIVED"
		_price_tag.modulate = Color(0.45, 0.95, 0.56) if not dismantled else Color(0.65, 0.72, 0.68)
		if style_owned != null:
			add_theme_stylebox_override(&"panel", style_owned)
	elif prerequisite != null:
		_buy.disabled = true
		_buy.text = "REQUIRES: %s" % prerequisite.display_name
		_status_tag.text = "· LOCKED"
		_status_tag.modulate = Color(0.58, 0.66, 0.62)
		_price_tag.text = "%d CR" % _product.price
		_price_tag.modulate = Color(0.55, 0.62, 0.58)
		if style_locked != null:
			add_theme_stylebox_override(&"panel", style_locked)
	else:
		var can_afford: bool = _economy.balance >= _product.price
		var available: bool = _economy.equipment_available
		_buy.disabled = not available or not can_afford
		_buy.text = "ORDER · %d CR" % _product.price
		if not available:
			_status_tag.text = "· STANDBY"
			_status_tag.modulate = Color(0.66, 0.72, 0.68)
			_price_tag.modulate = Color(0.66, 0.72, 0.68)
			if style_locked != null:
				add_theme_stylebox_override(&"panel", style_locked)
		elif can_afford:
			_status_tag.text = "· READY TO ORDER"
			_status_tag.modulate = Color(0.42, 0.96, 0.56)
			_price_tag.text = "%d CR" % _product.price
			_price_tag.modulate = Color(0.96, 0.8, 0.36)
			if style_ready != null:
				add_theme_stylebox_override(&"panel", style_ready)
		else:
			_status_tag.text = "· NEED +%d CR" % (_product.price - _economy.balance)
			_status_tag.modulate = Color(0.95, 0.48, 0.38)
			_price_tag.text = "%d CR" % _product.price
			_price_tag.modulate = Color(0.95, 0.54, 0.42)
			if style_locked != null:
				add_theme_stylebox_override(&"panel", style_locked)


func _on_buy_pressed() -> void:
	_economy.purchase_equipment(product_id)
