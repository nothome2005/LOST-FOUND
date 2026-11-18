extends StaticBody3D

## Resting pose used for docking and opening a case.
@export var slot: Marker3D
## Camera pose from which the player works on the docked case.
@export var inspection_view: Marker3D

## Current occupant. Its pickup signal frees the slot.
var item: RigidBody3D

## Returns whether the workbench can dock the candidate.
func can_accept(candidate: RigidBody3D) -> bool:
	return not is_instance_valid(item) and candidate.can_place(slot.global_transform)

## Occupies the slot until the case is picked up.
func place_item(candidate: RigidBody3D) -> bool:
	if not can_accept(candidate):
		return false
	item = candidate
	item.picked_up.connect(_on_item_picked_up, CONNECT_ONE_SHOT)
	item.dock(slot, inspection_view)
	return true

func _on_item_picked_up() -> void:
	item = null
