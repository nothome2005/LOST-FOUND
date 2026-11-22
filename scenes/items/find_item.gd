class_name FindItem
extends RigidBody3D

const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

## An interactive belonging found inside luggage or placed on surfaces.

signal picked_up
signal dropped

@export var item_data: FindItemData

@onready var collision_shape: CollisionShape3D = %CollisionShape3D
@onready var grip_area: Area3D = %ItemGrip
@onready var grip_shape: CollisionShape3D = %GripCollisionShape
@onready var model_container: Node3D = %ModelContainer
@onready var drop_audio: AudioStreamPlayer3D = %DropAudio
@onready var pickup_audio: AudioStreamPlayer3D = %PickupAudio

var item_id: StringName = &""
var display_name: String = "Предмет"
var source_baggage: Node
var _home: Node
var _pickup_tween: Tween

func _ready() -> void:
	add_to_group("find_item")
	if item_data != null and item_id == &"":
		setup_item(item_data)

## Initializes the item visuals, collision shapes and metadata from resource data.
func setup_item(data: FindItemData) -> void:
	item_data = data
	item_id = data.id
	display_name = data.display_name
	
	# Clear previous model instances if any
	for child: Node in model_container.get_children():
		child.queue_free()
	
	if not data.model_path.is_empty():
		var scene: PackedScene = load(data.model_path) as PackedScene
		if scene != null:
			var model: Node3D = scene.instantiate() as Node3D
			if model != null:
				model_container.add_child(model)

	# Configure collision shapes matching the item's dimensions
	var box: BoxShape3D = BoxShape3D.new()
	box.size = data.collision_size
	
	collision_shape.shape = box
	collision_shape.position = data.collision_center
	
	var grip_box: BoxShape3D = BoxShape3D.new()
	grip_box.size = data.collision_size + Vector3(0.015, 0.015, 0.015)
	grip_shape.shape = grip_box
	grip_shape.position = data.collision_center

## Audio feedback when grabbed.
func play_pickup() -> void:
	if pickup_audio != null and pickup_audio.stream != null:
		pickup_audio.play()

## Audio feedback when placed.
func play_drop() -> void:
	if drop_audio != null and drop_audio.stream != null:
		drop_audio.play()

## Returns whether the item can be picked up.
func can_pick_up() -> bool:
	return true

## First-person carry interface matching suitcase.gd.
func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	if get_parent() != anchor:
		var p: Node = get_parent()
		if not (p is BaggageCompartment):
			_home = p
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(anchor)
	var pivot_offset: Vector3 = get_carry_pivot_offset()
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()
	_pickup_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "position", -pivot_offset, 0.16)
	_pickup_tween.tween_property(self, "rotation", Vector3.ZERO, 0.16)
	_notify_removed_from_source_baggage()
	play_pickup()
	picked_up.emit()

## Cancels pickup tween if the player immediately inspects or rotates the item.
func cancel_pickup_tween() -> void:
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()

## Center point around which the item rotates and centers when carried.
func get_carry_pivot_offset() -> Vector3:
	if item_data != null:
		return item_data.collision_center
	if collision_shape != null:
		return collision_shape.position
	return Vector3.ZERO

## Half-depth of the item bounding box along the view axis.
func get_carry_half_depth() -> float:
	if collision_shape != null and collision_shape.shape is BoxShape3D:
		var box: BoxShape3D = collision_shape.shape as BoxShape3D
		return box.size.z * 0.5 + absf(collision_shape.position.z)
	return 0.06

## Determines the appropriate world scene node to parent into when placed or thrown.
func _get_world_parent() -> Node:
	if is_instance_valid(_home) and not (_home is BaggageCompartment) and _home.is_inside_tree():
		return _home
	if is_instance_valid(source_baggage) and source_baggage.get_parent() != null:
		return source_baggage.get_parent()
	var current: Node = get_tree().current_scene if get_tree() != null else null
	if current != null:
		return current
	return get_parent()

## Marks the item as removed from its origin compartment so it doesn't despawn when bag leaves table.
func _notify_removed_from_source_baggage() -> void:
	if is_instance_valid(source_baggage) and source_baggage.has_method("get_compartment"):
		var comp: Variant = source_baggage.call("get_compartment")
		if comp != null and comp.get("contents_data") != null:
			comp.contents_data.set_removed(item_id, true)
			comp.live_items.erase(item_id)
			if comp.has_signal("item_taken_out"):
				comp.item_taken_out.emit(self)
			if comp.has_signal("contents_changed"):
				comp.contents_changed.emit()

func can_place(_at: Transform3D) -> bool:
	return true

func place(at: Transform3D) -> void:
	cancel_pickup_tween()
	var world_parent: Node = _get_world_parent()
	if world_parent != null and get_parent() != world_parent:
		reparent(world_parent)
	global_transform = at
	freeze = true
	collision_layer = 2
	collision_mask = 7
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_notify_removed_from_source_baggage()
	play_drop()
	dropped.emit()

func throw(velocity: Vector3, spin: Vector3) -> void:
	cancel_pickup_tween()
	var world_parent: Node = _get_world_parent()
	if world_parent != null and get_parent() != world_parent:
		reparent(world_parent)
	freeze = false
	collision_layer = 2
	collision_mask = 7
	linear_velocity = velocity
	angular_velocity = spin
	_notify_removed_from_source_baggage()
