class_name EquipmentCatalog
extends Resource

## Service terminal equipment available from the start of the shift.

@export var products: Array[EquipmentProduct]

## Finds a product by its stable ID.
func find_product(id: StringName) -> EquipmentProduct:
	for product: EquipmentProduct in products:
		if product.id == id:
			return product
	return null
