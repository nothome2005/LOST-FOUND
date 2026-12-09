class_name ThrowLandingEffect
extends CPUParticles3D

## Plays one dust burst where a freely thrown body lands.
@export_group("Impact")
## Minimum approach speed into the floor for a visible impact.
@export_range(0.1, 5.0, 0.1, "suffix:m/s") var minimum_speed: float = 1.4

var _item: RigidBody3D
var _incoming_velocity: Vector3


## Starts observing this throw after the carry component applies its launch velocity.
func watch(item: RigidBody3D) -> void:
	_item = item
	_incoming_velocity = item.linear_velocity
	item.tree_exiting.connect(queue_free, CONNECT_ONE_SHOT)


## Plays the dust burst immediately at the given floor contact point.
func play_at(point: Vector3, normal: Vector3) -> void:
	global_position = point + normal * 0.025
	set_physics_process(false)
	restart()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_item) or _item.freeze or _item.sleeping or is_queued_for_deletion():
		queue_free()
		return
	var state: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(_item.get_rid())
	if state == null:
		return
	for index: int in state.get_contact_count():
		var normal: Vector3 = state.get_contact_local_normal(index)
		if normal.y < 0.65 or -_incoming_velocity.dot(normal) < minimum_speed:
			continue
		var collider: CollisionObject3D = state.get_contact_collider_object(index) as CollisionObject3D
		if collider == null:
			continue
		var owner_id: int = collider.shape_find_owner(state.get_contact_collider_shape(index))
		var surface: Node = collider.shape_owner_get_owner(owner_id) as Node
		if surface != null and surface.is_in_group(&"throw_impact_floor"):
			global_position = state.get_contact_collider_position(index) + normal * 0.025
			_item.tree_exiting.disconnect(queue_free)
			_item = null
			set_physics_process(false)
			restart()
			return
	_incoming_velocity = state.linear_velocity
