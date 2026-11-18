extends RigidBody3D

@export var display_name: String = "Чемодан"

@onready var collision: CollisionShape3D = %CollisionShape3D

var _home: Node
var _pickup_tween: Tween

func pick_up(anchor: Node3D) -> void:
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

func can_place(at: Transform3D) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = at * collision.transform
	query.collision_mask = 7
	query.exclude = [get_rid()]
	query.margin = 0.008
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func place(at: Transform3D) -> void:
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()
	reparent(_home)
	global_transform = at
	collision_layer = 2
	collision_mask = 7
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
