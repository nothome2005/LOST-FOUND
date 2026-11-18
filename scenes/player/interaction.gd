extends RayCast3D

signal context_changed(item_name: String, action: String, carrying: bool)

@export var carry_anchor: Marker3D
@export var carry_clearance: ShapeCast3D

@onready var _carry_origin: Vector3 = carry_clearance.position

var held_item: RigidBody3D
var _target: RigidBody3D
var _placement: Transform3D
var _can_place: bool = false
var _last_context: String = ""

func _physics_process(_delta: float) -> void:
	_update_context()

func interact() -> void:
	force_raycast_update()
	_update_context()
	if held_item != null:
		if _can_place:
			var item: RigidBody3D = held_item
			held_item = null
			item.place(_placement)
			carry_clearance.remove_exception(item)
	elif _target != null:
		held_item = _target
		carry_clearance.add_exception(held_item)
		held_item.pick_up(carry_anchor)
	_update_context()

func _update_context() -> void:
	var collider: Object = get_collider() if is_colliding() else null
	_target = collider as RigidBody3D if collider is Node and collider.is_in_group("luggage") else null
	var item_name: String = ""
	var action: String = ""
	if held_item != null:
		_update_carry_position()
		item_name = held_item.display_name
		_can_place = false
		if is_colliding() and get_collision_normal().dot(Vector3.UP) > 0.7:
			var yaw: float = carry_anchor.global_rotation.y
			_placement = Transform3D(Basis(Vector3.UP, yaw), get_collision_point() + Vector3.UP * 0.035)
			_can_place = held_item.can_place(_placement)
		action = "E  ·  Поставить" if _can_place else "Наведите на свободное место на полу или столе"
	elif _target != null:
		item_name = _target.display_name
		action = "E  ·  Взять"
	var context: String = item_name + action + str(held_item != null)
	if context != _last_context:
		_last_context = context
		context_changed.emit(item_name, action, held_item != null)

func _update_carry_position() -> void:
	carry_clearance.position = _carry_origin
	var target: Vector3 = carry_clearance.target_position
	carry_clearance.target_position = Vector3.ZERO
	var sphere: SphereShape3D = carry_clearance.shape
	for attempt: int in range(3):
		carry_clearance.force_shapecast_update()
		if not carry_clearance.is_colliding():
			break
		for index: int in range(carry_clearance.get_collision_count()):
			var normal: Vector3 = carry_clearance.get_collision_normal(index)
			var point: Vector3 = carry_clearance.get_collision_point(index)
			var distance: float = (carry_clearance.global_position - point).dot(normal)
			carry_clearance.global_position += normal * maxf(0.0, sphere.radius + 0.03 - distance)
	carry_clearance.target_position = target
	carry_clearance.force_shapecast_update()
	var fraction: float = carry_clearance.get_closest_collision_safe_fraction()
	carry_anchor.position = carry_clearance.position - _carry_origin + carry_clearance.target_position * fraction
