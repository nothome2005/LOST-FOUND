extends RayCast3D

signal context_changed(item_name: String, action: String, carrying: bool)

@export var carry_anchor: Marker3D
@export var carry_clearance: ShapeCast3D
## Separate aim ray for baggage mechanisms so placement still uses the body ray.
@export var lock_ray: RayCast3D

@onready var _carry_origin: Vector3 = carry_clearance.position
@onready var _carry_target: Vector3 = carry_clearance.target_position
@onready var _extended_anchor: Vector3 = _carry_origin + _carry_target

var held_item: RigidBody3D
var _target: RigidBody3D
var _workbench: StaticBody3D
var _placement: Transform3D
var _can_place: bool = false
var _last_context: String = ""
## The mechanism held until the player releases the mouse button.
var _grabbed_lock: BaggageLock
## The lid held until the player releases the mouse button.
var _grabbed_lid: BaggageOpening
## Camera used to display the current pull direction.
var _drag_view: Camera3D

func _physics_process(_delta: float) -> void:
	_update_context()

func interact() -> void:
	if is_dragging():
		return
	force_raycast_update()
	_update_context()
	if held_item != null:
		if _can_place:
			var item: RigidBody3D = held_item
			if _workbench != null:
				if not _workbench.place_item(item):
					return
			else:
				item.place(_placement)
			held_item = null
			carry_clearance.remove_exception(item)
	elif _target != null and _target.can_pick_up():
		held_item = _target
		carry_clearance.add_exception(held_item)
		held_item.pick_up(carry_anchor)
	_update_context()

## Grabs the aimed lid or operates a lock.
func operate_baggage() -> void:
	if held_item != null or is_dragging():
		return
	force_raycast_update()
	lock_ray.force_raycast_update()
	_update_context()
	var area: Area3D = _aimed_baggage_area()
	if area == null:
		return
	var lock: BaggageLock = area.owner as BaggageLock
	var opening: BaggageOpening = area.owner as BaggageOpening
	if lock != null:
		if lock.begin_drag(area):
			_grabbed_lock = lock
		else:
			lock.operate(area)
	elif opening != null and opening.begin_lid_drag(area):
		_grabbed_lid = opening
	_update_context()

## Suppresses the regular controls while a mechanism is held.
func is_dragging() -> bool:
	return is_instance_valid(_grabbed_lock) or is_instance_valid(_grabbed_lid)

## Routes mouse movement to the held mechanism even after it moves away from the reticle.
func drag_baggage(motion: Vector2, camera: Camera3D) -> void:
	if not is_dragging():
		return
	if is_instance_valid(_grabbed_lock):
		_drag_view = camera
		_grabbed_lock.drag(motion, camera)
	else:
		_grabbed_lid.drag_lid(motion, camera)
	_update_context()

## Releases the grip on mouse-up or when the game pauses.
func release_baggage() -> void:
	if not is_dragging():
		return
	if is_instance_valid(_grabbed_lock):
		_grabbed_lock.end_drag()
	if is_instance_valid(_grabbed_lid):
		_grabbed_lid.end_lid_drag()
	_grabbed_lock = null
	_grabbed_lid = null
	_drag_view = null
	_update_context()

func _aimed_baggage_area() -> Area3D:
	var area: Area3D = lock_ray.get_collider() as Area3D
	if area == null:
		return null
	var lock: BaggageLock = area.owner as BaggageLock
	var opening: BaggageOpening = area.owner as BaggageOpening
	if not ((lock != null and lock.can_operate(area))
			or (opening != null and opening.can_grab_lid(area))):
		return null
	if is_colliding() and (_target == null or not _target.is_ancestor_of(area)):
		var ray_origin: Vector3 = global_position
		if ray_origin.distance_squared_to(get_collision_point()) < ray_origin.distance_squared_to(lock_ray.get_collision_point()):
			return null
	return area

func _update_context() -> void:
	var collider: Object = get_collider() if is_colliding() else null
	_target = collider as RigidBody3D if collider is Node and collider.is_in_group("luggage") else null
	var item_name: String = ""
	var action: String = ""
	_workbench = null
	if held_item != null:
		_update_carry_position()
		item_name = held_item.display_name
		_can_place = false
		if is_colliding() and get_collision_normal().dot(Vector3.UP) > 0.7:
			if collider is StaticBody3D and collider.has_method("can_accept"):
				_workbench = collider as StaticBody3D
				_can_place = _workbench.can_accept(held_item)
			else:
				var yaw: float = carry_anchor.global_rotation.y
				_placement = Transform3D(Basis(Vector3.UP, yaw), get_collision_point() + Vector3.UP * 0.035)
				_can_place = held_item.can_place(_placement)
		if _workbench != null:
			action = "E  ·  Поставить на верстак" if _can_place else "Верстак занят"
		else:
			action = "E  ·  Поставить" if _can_place else "Наведите на свободное место на полу или столе"
	elif is_instance_valid(_grabbed_lock):
		item_name = _grabbed_lock.display_name
		action = _grabbed_lock.get_drag_prompt(_drag_view)
	elif is_instance_valid(_grabbed_lid):
		item_name = "Крышка"
		action = _grabbed_lid.get_drag_prompt()
	else:
		var area: Area3D = _aimed_baggage_area()
		var lock: BaggageLock = area.owner as BaggageLock if area != null else null
		var opening: BaggageOpening = area.owner as BaggageOpening if area != null else null
		if lock != null:
			item_name = lock.display_name
			action = lock.get_prompt(area)
		elif opening != null:
			item_name = "Крышка"
			action = opening.get_grip_prompt()
		elif _target != null:
			item_name = _target.display_name
			action = _target.get_opening_prompt()
	var context: String = item_name + action + str(held_item != null)
	if context != _last_context:
		_last_context = context
		context_changed.emit(item_name, action, held_item != null)

## Constrains player movement velocity into blocking obstacles while carrying luggage.
func constrain_carry_velocity(vel: Vector3) -> Vector3:
	if held_item == null or not carry_clearance.is_colliding():
		return vel
	var fraction: float = carry_clearance.get_closest_collision_safe_fraction()
	if fraction > 0.25:
		return vel
	for index: int in range(carry_clearance.get_collision_count()):
		var normal: Vector3 = carry_clearance.get_collision_normal(index)
		if normal.dot(Vector3.UP) < 0.6 and vel.dot(normal) < 0.0:
			vel -= normal * vel.dot(normal)
	return vel

func _update_carry_position() -> void:
	carry_clearance.position = _carry_origin
	var target: Vector3 = carry_clearance.target_position
	carry_clearance.target_position = Vector3.ZERO
	var sphere: SphereShape3D = carry_clearance.shape as SphereShape3D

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
	var anchor: Vector3 = carry_clearance.position - _carry_origin + carry_clearance.target_position * fraction
	# Carried luggage must never pass behind the camera or into the player's body.
	anchor.z = minf(anchor.z, -0.01)
	carry_anchor.position = anchor
