extends RigidBody3D

signal picked_up

@export var display_name: String = "Чемодан"
## The assembled body's locks and lid grip.
@export var opening: BaggageOpening

@onready var collision: CollisionShape3D = %CollisionShape3D

var _home: Node
var _pickup_tween: Tween
## The workbench's inspection viewpoint while the item is docked.
var inspection_view: Marker3D

func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	opening.set_at_workbench(false)
	inspection_view = null
	_home = get_parent()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(anchor)
	_pickup_tween = create_tween().set_parallel(true)
	_pickup_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "position", Vector3.ZERO, 0.18)
	_pickup_tween.tween_property(self, "rotation", Vector3.ZERO, 0.18)
	picked_up.emit()

## Keeps the larger, open geometry from being carried with the closed collision shape.
func can_pick_up() -> bool:
	return opening.can_carry()

## Exposes the case's current action to the interaction ray.
func get_opening_prompt() -> String:
	return opening.get_prompt()

func can_place(at: Transform3D) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = at * collision.transform
	query.collision_mask = 7
	query.exclude = [get_rid()]
	query.margin = 0.008
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func place(at: Transform3D) -> void:
	_set_down(at, false)

## Fixes the bag at the workbench slot while the player operates the locks.
func dock(slot: Marker3D, view: Marker3D) -> void:
	_set_down(slot.global_transform, true)
	inspection_view = view
	opening.set_at_workbench(true)

func _set_down(at: Transform3D, docked: bool) -> void:
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()
	if _home != null and get_parent() != _home:
		reparent(_home)
	global_transform = at
	collision_layer = 2
	collision_mask = 7
	freeze = docked
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
