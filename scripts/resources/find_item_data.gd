class_name FindItemData
extends Resource

## Configuration resource defining a findable item that can sit inside baggage.

@export_group("Identity")
## Unique ID corresponding to the asset name (e.g. &"toy_duck").
@export var id: StringName = &""
## Localized display name shown in the UI.
@export var display_name: String = "Item"
## Category classification (e.g. "Electronics", "Clothing & Accessories", "Souvenirs", "Travel Gear").
@export var category: String = "Personal Effects"
## Rich flavor description / inspection lore for this belonging.
@export_multiline var description: String = ""

@export_group("Economy & Gameplay")
## Whether this item is active and allowed to spawn in baggage.
@export var enabled: bool = true
## Rarity tier: 1 = Typical (10-30 cr), 2 = Uncommon (40-90 cr), 3 = Rare (100-220 cr).
@export_range(1, 3, 1) var rarity: int = 1
## Base market value in credits according to GDD.
@export var base_value: int = 15
## Requires the shipment to be reviewed by the operator before archive routing.
@export var protected_shipment: bool = false

@export_group("Visuals & Physics")
## Path to the GLB model asset.
@export_file("*.glb") var model_path: String = ""
## Uniform visual scale applied to the loaded GLB model inside FindItem.
@export_range(0.1, 5.0, 0.05) var model_scale: float = 1.0
## Bounding box size for physics collision.
@export var collision_size: Vector3 = Vector3(0.1, 0.1, 0.1)
## Offset of the bounding center relative to model origin.
@export var collision_center: Vector3 = Vector3.ZERO
## Natural resting rotation in degrees when placed into luggage (e.g. lying flat for bottles).
@export var natural_rotation_deg: Vector3 = Vector3.ZERO
## Optional display rotation in degrees when exhibited on the DisplayShelf.
@export var shelf_rotation_deg: Vector3 = Vector3.ZERO
## Material type for tactile audio response: "metal", "ceramic", "cloth", "paper", "plastic", "general".
@export var material_type: String = "general"
## Optional custom liquid ShaderMaterial applied to any BottleLiquid mesh inside the model.
@export var liquid_material: Material
## Optional custom glass ShaderMaterial applied to any BottleGlass mesh inside the model.
@export var glass_material: Material

@export_group("Baggage Packing")
## Individual resting orientation, wall alignment, and offsets per baggage type.
@export var baggage_placements: Array[BaggageItemPlacement] = []


## Returns the individual placement override for bag_kind, falling back to "default" if configured.
func get_baggage_placement(bag_kind: String) -> BaggageItemPlacement:
	var fallback: BaggageItemPlacement = null
	for entry: BaggageItemPlacement in baggage_placements:
		if entry == null:
			continue
		if entry.bag_kind == bag_kind:
			return entry
		if entry.bag_kind == "default" or entry.bag_kind.is_empty():
			fallback = entry
	return fallback
