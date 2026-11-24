class_name BaggageContentsData
extends Resource

const BaggageSlotRecord = preload("res://scripts/resources/baggage_slot_record.gd")

## Persistent data representation of all items inside a piece of baggage.

@export var is_generated: bool = false
## Machine manifests stay virtual until the player or press opens the bag.
@export var awaiting_first_open: bool = false
@export var slots: Array[BaggageSlotRecord] = []

## Returns records of all items currently remaining inside the baggage.
func get_active_records() -> Array[BaggageSlotRecord]:
	var result: Array[BaggageSlotRecord] = []
	for slot: BaggageSlotRecord in slots:
		if not slot.is_removed:
			result.append(slot)
	return result

## Returns records of all items that were removed from the baggage.
func get_removed_records() -> Array[BaggageSlotRecord]:
	var result: Array[BaggageSlotRecord] = []
	for slot: BaggageSlotRecord in slots:
		if slot.is_removed:
			result.append(slot)
	return result

## Finds an existing record by item ID.
func find_record(item_id: StringName) -> BaggageSlotRecord:
	for slot: BaggageSlotRecord in slots:
		if slot.item_id == item_id:
			return slot
	return null

## Adds or updates an item record in the baggage.
func add_or_update_record(item_id: StringName, pose: Transform3D, is_removed_flag: bool = false) -> BaggageSlotRecord:
	var existing: BaggageSlotRecord = find_record(item_id)
	if existing != null:
		existing.local_transform = pose
		existing.is_removed = is_removed_flag
		return existing
	var record: BaggageSlotRecord = BaggageSlotRecord.new(item_id, pose, is_removed_flag)
	slots.append(record)
	return record

## Updates the stored relative transform of an item.
func set_item_pose(item_id: StringName, pose: Transform3D) -> void:
	var existing: BaggageSlotRecord = find_record(item_id)
	if existing != null:
		existing.local_transform = pose

## Marks whether an item is currently removed from the bag.
func set_removed(item_id: StringName, removed: bool) -> void:
	var existing: BaggageSlotRecord = find_record(item_id)
	if existing != null:
		existing.is_removed = removed
