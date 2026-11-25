class_name InspectionTools
extends Node3D

## Represents the terminal purchases equipped at the player's camera.

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _grip: Node3D = %ToolGrip
@onready var _beam: SpotLight3D = %UvBeam

var equipped: StringName


func _ready() -> void:
	_economy.equipment_availability_changed.connect(_on_equipment_availability_changed)


func _on_equipment_availability_changed() -> void:
	if not _economy.equipment_available:
		_select(&"")


## Cycles owned tools and back to an empty hand.
func cycle_tool() -> void:
	var available: Array[StringName] = [&""]
	for model: Node3D in _grip.get_children():
		var id: StringName = model.get_meta(&"product_id")
		if _economy.is_equipment_active(id):
			available.append(id)
	if available.size() == 1:
		return
	_select(available[(available.find(equipped) + 1) % available.size()])
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(equipped)
	_economy.notification_posted.emit("INSPECTION TOOLS", "Tools stowed" if product == null else product.display_name, true)


## Clicking the UV lamp or using the keyboard switches the beam.
func toggle_uv() -> bool:
	if not _economy.is_equipment_active(&"uv_light"):
		return false
	if equipped != &"uv_light":
		_select(&"uv_light")
	_beam.visible = not _beam.visible
	return true


## Stows the handheld model while carrying bulky luggage or finds.
func set_carrying(carrying: bool) -> void:
	if _grip != null:
		_grip.visible = not carrying


## Steers the UV spotlight onto the inspection cursor during close-up bag checks.
func aim_uv_at(world_point: Vector3) -> void:
	if _beam != null and _beam.global_position.distance_squared_to(world_point) > 0.0025:
		_beam.look_at(world_point, Vector3.UP)


## Restores forward UV beam orientation after leaving workbench inspection.
func reset_uv_aim() -> void:
	if _beam != null:
		_beam.rotation = Vector3.ZERO


func _select(id: StringName) -> void:
	equipped = id
	_beam.hide()
	for model: Node3D in _grip.get_children():
		model.visible = model.get_meta(&"product_id") == id


## Only exposes ink in the focused cone with an unobstructed line of sight.
func illuminates(point: Vector3, baggage: CollisionObject3D) -> bool:
	if not _beam.visible:
		return false
	var offset: Vector3 = point - _beam.global_position
	if offset.length_squared() > _beam.spot_range * _beam.spot_range:
		return false
	if offset.normalized().dot(-_beam.global_basis.z) < cos(deg_to_rad(_beam.spot_angle)):
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_beam.global_position, point, 1)
	ray.exclude = [baggage.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
