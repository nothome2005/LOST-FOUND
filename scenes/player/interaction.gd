extends RayCast3D

## Coordinates player raycasting, interactable target detection, context prompt generation,
## and delegates carry physics to CarryComponent and workbench inspection to WorkbenchInspectorComponent.

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")
const CarryComponent = preload("res://scenes/player/carry_component.gd")
const WorkbenchInspectorComponent = preload("res://scenes/player/workbench_inspector_component.gd")

signal context_changed(item_name: String, action: String, carrying: bool)
## A pile bag left its parent slot; emitted before the carry reparent.
signal item_picked_up(item: RigidBody3D)
## The player successfully placed a find in an exhibit slot.
signal find_exhibited(item: FindItem)
## A sharp manual closure reached the seam of a held lid.
signal lid_slammed(seam: Transform3D, along_zipper: bool)
## The luggage highlighted by the reticle, or null when nothing is aimed at.
signal focus_changed(target: RigidBody3D)
## Selects the workbench cursor. An empty name restores the system cursor.
signal inspection_cursor_changed(cursor: StringName)
## Emitted after luggage is placed onto the workbench slot and is ready for inspection.
signal baggage_docked_on_workbench(item: RigidBody3D)
## Reports when the inspection cursor grabs a find.
signal find_drag_started(item: FindItem)
## Explains why a requested baggage action cannot be performed.
signal baggage_action_blocked(reason: StringName)

@export var carry_anchor: Marker3D
@export var carry_clearance: ShapeCast3D
## Separate aim ray for baggage mechanisms so placement still uses the body ray.
@export var lock_ray: RayCast3D

@onready var _body_ray_target: Vector3 = target_position
@onready var _lock_ray_target: Vector3 = lock_ray.target_position if lock_ray != null else Vector3(0, 0, -3.2)
@onready var _aim_assist: AimAssist = %AimAssist
@onready var _inspection_tools: InspectionTools = %InspectionTools

var carry_component: CarryComponent
var inspector_component: WorkbenchInspectorComponent

var held_item: RigidBody3D:
	get:
		return carry_component.held_item if carry_component != null else null
	set(val):
		if carry_component != null:
			carry_component.held_item = val

var _target: RigidBody3D
var _workbench: StaticBody3D
var _bin_workbench: StaticBody3D
var _find_drop_parent: Node3D
var _shelf: Node
var _sorting_tube: Node
var _hovered_sorting_tube: Node
var _door: Node3D
var _cart: Node
var _pushed_cart: Node
var _placement: Transform3D
var _can_place: bool = false
var _drop_gravity: bool = false
var _last_context: String = ""
var _last_focus: RigidBody3D
var _last_inspection_cursor: StringName
var _carrier: CharacterBody3D


func _ready() -> void:
	carry_component = CarryComponent.new()
	carry_component.name = "CarryComponent"
	add_child(carry_component)
	carry_component.setup(carry_anchor, carry_clearance)

	inspector_component = WorkbenchInspectorComponent.new()
	inspector_component.name = "WorkbenchInspectorComponent"
	add_child(inspector_component)
	inspector_component.lid_slammed.connect(lid_slammed.emit)


func _physics_process(delta: float) -> void:
	if carry_component != null:
		carry_component.physics_update(delta, _get_carrier())
	_update_context()


func _get_carrier() -> CharacterBody3D:
	if _carrier == null or not is_instance_valid(_carrier):
		_carrier = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _carrier


# --- Carry Delegations ---

func rotate_held_item(relative: Vector2) -> void:
	if carry_component != null:
		carry_component.rotate_held_item(relative)


func end_drag_held_item() -> void:
	if carry_component != null:
		carry_component.end_drag_held_item()


func apply_camera_sway(relative: Vector2) -> void:
	if carry_component != null:
		carry_component.apply_camera_sway(relative)


func zoom_carry(direction: float) -> void:
	if carry_component != null:
		carry_component.zoom_carry(direction)


func reset_carry_inspection() -> void:
	if carry_component != null:
		carry_component.reset_carry_inspection()


func constrain_carry_velocity(vel: Vector3) -> Vector3:
	var out_vel: Vector3 = carry_component.constrain_carry_velocity(vel) if carry_component != null else vel
	if is_pushing_cart() and _pushed_cart.has_method(&"get_push_speed_scale"):
		var scale_val: float = float(_pushed_cart.call(&"get_push_speed_scale"))
		out_vel.x *= scale_val
		out_vel.z *= scale_val
	return out_vel


func pick_up_direct(pickup_item: RigidBody3D) -> void:
	if pickup_item == null or not pickup_item.can_pick_up() or carry_component == null:
		return
	item_picked_up.emit(pickup_item)
	carry_component.pick_up(pickup_item, _get_carrier())
	_update_context()


func is_pushing_cart() -> bool:
	return is_instance_valid(_pushed_cart) and bool(_pushed_cart.call(&"is_pushed"))


func stop_pushing_cart() -> void:
	if is_instance_valid(_pushed_cart) and _pushed_cart.has_method(&"stop_push"):
		_pushed_cart.call(&"stop_push")
	_pushed_cart = null
	_update_context()


func throw_item() -> void:
	if is_pushing_cart():
		stop_pushing_cart()
		return
	if held_item == null or is_dragging() or carry_component == null:
		return
	if _sorting_tube != null and held_item is FindItem and not held_item.is_in_group("intake_bin"):
		var tube_item: FindItem = carry_component.release_held_item() as FindItem
		if tube_item != null:
			_sorting_tube.call("suck_item", tube_item)
		_update_context()
		return
	var forward: Vector3 = -global_transform.basis.z
	var is_bin_targeted: bool = not held_item.is_in_group("intake_bin") and (
		(_find_drop_parent != null and _find_drop_parent.is_in_group("intake_bin_contents")) \
		or (_last_focus != null and _last_focus != held_item and _last_focus.is_in_group("intake_bin"))
	)
	var target_bin: Node = _last_focus if (_last_focus != null and _last_focus != held_item and _last_focus.is_in_group("intake_bin")) \
		else (_find_drop_parent.get_parent() if (_find_drop_parent != null and not held_item.is_in_group("intake_bin")) else null)
	carry_component.throw_item(_get_carrier(), is_bin_targeted, target_bin, forward, is_colliding(), get_collision_point())
	_update_context()


# --- Workbench Inspection Delegations ---

func get_inspection_item() -> RigidBody3D:
	if held_item != null:
		return null
	_refresh_rays()
	if is_instance_valid(_target) and is_instance_valid(_target.get("inspection_view")):
		return _target
	var area: Area3D = _aimed_baggage_area()
	return _docked_ancestor(area)


func set_inspection_item(item: RigidBody3D) -> void:
	if inspector_component != null:
		inspector_component.set_inspection_item(item)
	if item == null and _inspection_tools != null:
		_inspection_tools.reset_uv_aim()
	target_position = _body_ray_target
	if lock_ray != null:
		lock_ray.target_position = _lock_ray_target
	_refresh_rays()


func aim_inspection_pointer(pointer: Vector2, camera: Camera3D) -> void:
	if inspector_component != null and lock_ray != null:
		inspector_component.aim_pointer(pointer, camera, self, lock_ray, _body_ray_target.length(), _lock_ray_target.length())
	if _inspection_tools != null and camera != null:
		var uv_target: Vector3 = get_collision_point() if is_colliding() else camera.project_ray_origin(pointer) + camera.project_ray_normal(pointer) * 1.4
		_inspection_tools.aim_uv_at(uv_target)
	_update_context()


## Outside physics the enabled rays and context refresh on the next tick.
func _refresh_rays() -> void:
	if not Engine.is_in_physics_frame():
		return
	force_raycast_update()
	if lock_ray != null:
		lock_ray.force_raycast_update()
	_update_context()


## Re-evaluates the HUD prompt and cursor after tool changes.
func refresh_context() -> void:
	_update_context()


func operate_baggage() -> void:
	if held_item != null or is_dragging():
		return
	_refresh_rays()
	var area: Area3D = _aimed_baggage_area()
	var lock: BaggageLock = _resolve_lock(area)
	if lock != null and _inspection_tools != null and lock.apply_inspection_tool(_inspection_tools.equipped, area):
		if _inspection_tools.equipped != &"lockpick":
			_inspection_tools.play_tool_action(_inspection_tools.equipped)
		_update_context()
		return
	var aimed_find: FindItem = _aimed_find_item()
	if area == null and aimed_find == null and _inspection_tools != null and _inspection_tools.equipped == &"uv_light":
		_inspection_tools.toggle_uv()
		_update_context()
		return
	var col_pt: Vector3 = lock_ray.get_collision_point() if lock_ray != null else Vector3.ZERO
	if inspector_component != null:
		inspector_component.operate(area, col_pt, aimed_find)
		if aimed_find != null and inspector_component.is_dragging_find_item():
			find_drag_started.emit(aimed_find)
		elif lock == null and not inspector_component.is_dragging():
			_report_locked_lid_at_pointer()
	_update_context()


func is_dragging() -> bool:
	return inspector_component != null and inspector_component.is_dragging()


func is_dragging_find_item() -> bool:
	return inspector_component != null and inspector_component.is_dragging_find_item()


## Returns the find currently being held or dragged toward a destination.
func get_active_find() -> FindItem:
	if held_item is FindItem:
		return held_item as FindItem
	return inspector_component.get_grabbed_find_item() if inspector_component != null else null


## Reports the closed-lid prerequisite on a pickup attempt.
func report_lid_blocks_pickup(luggage: Suitcase) -> void:
	if luggage != null and luggage.opening != null and luggage.opening.get_lid_progress() > 0.0:
		baggage_action_blocked.emit(&"lid_open")


func _report_locked_lid_at_pointer() -> void:
	var luggage: Suitcase = get_inspection_item() as Suitcase
	var camera: Camera3D = get_viewport().get_camera_3d()
	if luggage == null or luggage.opening == null or camera == null:
		return
	var opening: BaggageOpening = luggage.opening
	var grip: Area3D = opening.lid_grip
	if grip == null or opening.can_grab_lid(grip) or not opening.can_carry() or camera.is_position_behind(grip.global_position):
		return
	if camera.unproject_position(grip.global_position).distance_to(get_viewport().get_mouse_position()) <= 54.0:
		for mechanism: BaggageLock in opening.locks:
			if mechanism.slider != null and not mechanism.is_released():
				baggage_action_blocked.emit(&"zipper_locked")
				return


func is_dragging_zipper() -> bool:
	return inspector_component != null and inspector_component.is_dragging_zipper()


func rotate_inspection_find_item(angle_rad: float) -> bool:
	if inspector_component != null:
		var ok: bool = inspector_component.rotate_find_item(angle_rad, _aimed_find_item())
		if ok:
			_update_context()
		return ok
	return false


func drag_baggage(motion: Vector2, camera: Camera3D) -> void:
	if inspector_component != null:
		inspector_component.drag_baggage(motion, camera)
		_update_context()


func update_lid_grip() -> void:
	if inspector_component != null and lock_ray != null:
		inspector_component.update_lid_grip(lock_ray)


func release_baggage() -> void:
	if inspector_component != null:
		inspector_component.release_baggage()
		_update_context()


# --- Interaction & Placement ---

## Resolve the entire action on a physics tick, including aim and placement.
func interact() -> void:
	if not Engine.is_in_physics_frame():
		await get_tree().physics_frame
		if not can_process():
			return
	if is_dragging():
		return
	_refresh_rays()
	if is_pushing_cart():
		if _door != null:
			_door.call("toggle_door")
		else:
			stop_pushing_cart()
		_update_context()
		return
	if held_item != null:
		if _can_place and carry_component != null:
			var item: RigidBody3D = held_item
			var placed_in_bag: bool = false
			var docked_on_workbench: RigidBody3D = null
			if item is FindItem and not item.is_in_group("intake_bin"):
				var comp: BaggageCompartment = _find_compartment_at(get_collision_point())
				if comp != null:
					comp.put_item_inside(item as FindItem)
					placed_in_bag = true
			if not placed_in_bag:
				if _bin_workbench != null:
					if not _bin_workbench.call("dock_bin", item):
						return
				elif _sorting_tube != null and item is FindItem:
					if not _sorting_tube.call("suck_item", item):
						return
				elif _workbench != null and not (item is FindItem):
					if not _workbench.place_item(item):
						return
					var docked: RigidBody3D = _workbench.get("item") as RigidBody3D
					if is_instance_valid(docked) and is_instance_valid(docked.get("inspection_view")):
						docked_on_workbench = docked
				elif _cart != null and not (item is FindItem):
					if not _cart.call(&"load_bag", item):
						return
				elif _shelf != null and (item is FindItem):
					if not _shelf.call("place_item", item, _placement):
						return
					find_exhibited.emit(item as FindItem)
				else:
					if _drop_gravity:
						item.global_transform = _placement
						if is_instance_valid(_find_drop_parent) and item.get_parent() != _find_drop_parent:
							item.reparent(_find_drop_parent)
						item.throw(Vector3.DOWN * 0.4, Vector3.ZERO)
					else:
						item.place(_placement)
						if is_instance_valid(_find_drop_parent) and item.get_parent() != _find_drop_parent:
							item.reparent(_find_drop_parent)
						if not (item is FindItem) and _is_aiming_at_impact_floor():
							carry_component.spawn_floor_puff_at(get_collision_point(), get_collision_normal())
					_drop_gravity = false
			carry_component.release_held_item()
			if docked_on_workbench != null:
				_update_context()
				baggage_docked_on_workbench.emit(docked_on_workbench)
				return
	elif _target != null and _target.can_pick_up():
		var pickup_item: RigidBody3D = _target
		if pickup_item.has_method("prepare_live"):
			var live: RigidBody3D = pickup_item.call("prepare_live") as RigidBody3D
			if live != null:
				if _last_focus == pickup_item:
					_last_focus = null
					focus_changed.emit(null)
				pickup_item.queue_free()
				pickup_item = live
				_target = live
		pick_up_direct(pickup_item)
	elif _aimed_find_item() != null and _aimed_find_item().can_pick_up():
		pick_up_direct(_aimed_find_item())
	elif _target is Suitcase:
		report_lid_blocks_pickup(_target as Suitcase)
	elif _cart != null:
		if _cart.call(&"start_push", _get_carrier()):
			_pushed_cart = _cart
	elif _door != null:
		_door.call("toggle_door")
	_update_context()


func _is_aiming_at_impact_floor() -> bool:
	if not is_colliding():
		return false
	var collider: CollisionObject3D = get_collider() as CollisionObject3D
	if collider == null:
		return false
	var owner_id: int = collider.shape_find_owner(get_collider_shape())
	var surface: Node = collider.shape_owner_get_owner(owner_id) as Node
	return surface != null and surface.is_in_group(&"throw_impact_floor")


func _find_ancestor(start: Node, predicate: Callable, stop_at_luggage: bool = false) -> Node:
	var node: Node = start
	while node != null:
		if stop_at_luggage and node.is_in_group("luggage"):
			break
		if predicate.call(node):
			return node
		node = node.get_parent()
	return null


func _aimed_door(collider: Object) -> Node3D:
	var node: Node = collider as Node
	if node == null or not node.is_in_group("door_leaf"):
		return null
	var door: Node3D = _find_ancestor(node, func(n: Node) -> bool: return n.is_in_group("door") and n.has_method("toggle_door")) as Node3D
	if door != null and door.has_method("is_door_available") and not door.call("is_door_available"):
		return null
	return door


func _aimed_shelf(collider: Object) -> Node:
	return _find_ancestor(collider as Node, func(n: Node) -> bool: return n.is_in_group("display_shelf") or n.has_method("can_accept_item"))


func _docked_ancestor(area: Area3D) -> RigidBody3D:
	return _find_ancestor(area, func(n: Node) -> bool: return n.is_in_group("luggage") and is_instance_valid(n.get("inspection_view"))) as RigidBody3D


func _aimed_find_item() -> FindItem:
	var is_find := func(n: Node) -> bool: return n is FindItem
	if lock_ray != null:
		var found: FindItem = _find_ancestor(lock_ray.get_collider() as Area3D, is_find) as FindItem
		if found != null:
			return found
	return _find_ancestor(get_collider() as Node, is_find) as FindItem


func get_aimed_find_item() -> FindItem:
	return _aimed_find_item()


func _find_compartment_at(point: Vector3) -> BaggageCompartment:
	if _target != null and _target.has_method("is_point_inside_compartment"):
		if _target.call("is_point_inside_compartment", point):
			return _target.call("get_compartment") as BaggageCompartment
	for node: Node in get_tree().get_nodes_in_group("luggage"):
		if node.has_method("is_point_inside_compartment"):
			if node.call("is_point_inside_compartment", point):
				return node.call("get_compartment") as BaggageCompartment
	return null


func _resolve_lock(area: Area3D) -> BaggageLock:
	if area == null:
		return null
	if area.owner is BaggageLock:
		return area.owner as BaggageLock
	return _find_ancestor(area.get_parent(), func(n: Node) -> bool: return n is BaggageLock, true) as BaggageLock


func _resolve_opening(area: Area3D) -> BaggageOpening:
	if area == null:
		return null
	if area.owner is BaggageOpening:
		return area.owner as BaggageOpening
	return _find_ancestor(area.get_parent(), func(n: Node) -> bool: return n is BaggageOpening, true) as BaggageOpening


func _aimed_baggage_area() -> Area3D:
	if lock_ray == null:
		return null
	var area: Area3D = lock_ray.get_collider() as Area3D
	if area == null:
		return null
	var inspecting_item: RigidBody3D = inspector_component.get_inspection_item() if inspector_component != null else null
	if is_instance_valid(inspecting_item) and not inspecting_item.is_ancestor_of(area):
		return null
	var lock: BaggageLock = _resolve_lock(area)
	var opening: BaggageOpening = _resolve_opening(area)
	if not ((lock != null and lock.can_operate(area)) or (opening != null and opening.can_grab_lid(area))):
		return null
	if is_colliding() and (_target == null or not _target.is_ancestor_of(area)):
		var occluder: Object = get_collider()
		var is_bench_opener: bool = occluder is AutomationStation and (occluder as AutomationStation).product_id == &"opener"
		if not is_bench_opener:
			var ray_origin: Vector3 = global_position
			if ray_origin.distance_squared_to(get_collision_point()) < ray_origin.distance_squared_to(lock_ray.get_collision_point()):
				return null
	return area


func _is_frozen_luggage(body: Object) -> bool:
	var rigid: RigidBody3D = body as RigidBody3D
	if rigid == null or not rigid.freeze or rigid.is_in_group("intake_bin"):
		return false
	if is_instance_valid(rigid.get("inspection_view")):
		return false
	return true


func _format_find_title(find_item: FindItem) -> String:
	return find_item.get_header_badge() + "\n" + find_item.display_name


func _format_find_action(find_item: FindItem, prompt: String) -> String:
	var desc: String = find_item.get_description()
	return (desc + "\n\n" if not desc.is_empty() else "") + prompt


# --- Context Prompt Generation ---

func _update_context() -> void:
	# Aim assist and placement both query the physics space.
	if not Engine.is_in_physics_frame():
		return
	var collider: Object = get_collider() if is_colliding() else null
	_target = collider as RigidBody3D if collider is Node and collider.is_in_group("luggage") else null
	var inspecting_item: RigidBody3D = inspector_component.get_inspection_item() if inspector_component != null else null
	var inspecting: bool = is_instance_valid(inspecting_item)
	var aimed_find: FindItem = _aimed_find_item() if held_item == null else null
	_workbench = null
	_bin_workbench = null
	_find_drop_parent = null
	_shelf = null
	_sorting_tube = null
	_door = null
	_cart = null

	if not is_pushing_cart():
		_pushed_cart = null

	var result: Dictionary = _build_pushing_context(collider) if is_pushing_cart() \
		else (_build_held_context(collider) if held_item != null \
		else _build_idle_context(collider, inspecting, inspecting_item, aimed_find))
	var item_name: String = result["item_name"]
	var action: String = result["action"]
	var cursor: StringName = result["cursor"]

	if inspecting:
		var bench_auto: Node = get_tree().get_first_node_in_group(&"bench_automation")
		if bench_auto != null and bench_auto.has_method(&"can_operate_manual_opener") and bool(bench_auto.call(&"can_operate_manual_opener")):
			var is_lid_open: bool = inspecting_item is Suitcase and (inspecting_item as Suitcase).opening != null and (inspecting_item as Suitcase).opening.is_lid_open()
			action += "   Space  ·  Close Case" if is_lid_open else "   Space  ·  Bench Opener"
		action += "   Esc  ·  Exit"
		var pressed_cur: StringName = inspector_component.get_pressed_lock_cursor() if inspector_component != null else &""
		if pressed_cur != &"":
			cursor = pressed_cur
	else:
		cursor = &""

	if _inspection_tools != null:
		_inspection_tools.set_carrying(held_item != null)

	if cursor != _last_inspection_cursor:
		_last_inspection_cursor = cursor
		inspection_cursor_changed.emit(cursor)

	var context: String = item_name + action + str(held_item != null)
	if context != _last_context:
		_last_context = context
		context_changed.emit(item_name, action, held_item != null)

	var next_hovered_tube: Node = null
	if _sorting_tube != null and is_colliding():
		var aperture_center: Vector3 = _sorting_tube.call("get_aperture_center") as Vector3 if _sorting_tube.has_method("get_aperture_center") else (_sorting_tube as Node3D).global_position
		if global_position.distance_to(aperture_center) <= 1.25 and _sorting_tube.has_method("is_over_tube") and bool(_sorting_tube.call("is_over_tube", get_collision_point())):
			next_hovered_tube = _sorting_tube

	if next_hovered_tube != _hovered_sorting_tube:
		if is_instance_valid(_hovered_sorting_tube) and _hovered_sorting_tube.has_method("set_aim_hovered"):
			_hovered_sorting_tube.call("set_aim_hovered", false)
		_hovered_sorting_tube = next_hovered_tube
		if is_instance_valid(_hovered_sorting_tube) and _hovered_sorting_tube.has_method("set_aim_hovered"):
			_hovered_sorting_tube.call("set_aim_hovered", true)

	_emit_focus_target(collider, inspecting, aimed_find)


func _build_pushing_context(collider: Object) -> Dictionary:
	_door = _aimed_door(collider)
	var item_name: String = str(_pushed_cart.get("display_name"))
	if _pushed_cart.has_method(&"get_bag_count") and _pushed_cart.has_method(&"get_capacity"):
		var count: int = int(_pushed_cart.call(&"get_bag_count"))
		var cap: int = int(_pushed_cart.call(&"get_capacity"))
		item_name = "%s (%d/%d)" % [item_name, count, cap]
	var action: String = ("%s   RMB  ·  Release Cart" % str(_door.call("get_door_prompt"))) if _door != null else "E  ·  Release Cart"
	return {"item_name": item_name, "action": action, "cursor": &"pointer"}


func _build_held_context(collider: Object) -> Dictionary:
	if carry_component != null:
		carry_component.update_carry_position()
	var item_name: String = held_item.display_name
	var action: String = ""
	_can_place = false
	if is_colliding() and not (held_item is FindItem):
		var cart: Node = _find_ancestor(collider as Node, func(n: Node) -> bool: return n.is_in_group(&"luggage_cart"))
		if cart != null:
			_cart = cart
			_can_place = bool(cart.call(&"can_accept_bag", held_item))
	if _cart == null and is_colliding() and not _is_frozen_luggage(collider):
		if held_item is FindItem:
			action = _evaluate_find_placement(collider)
		else:
			var is_luggage_surface: bool = collider is BaggageBase
			var normal: Vector3 = get_collision_normal().normalized()
			var min_up_dot: float = 0.55 if is_luggage_surface else 0.7
			if (collider is StaticBody3D and collider.has_method("get_placement_prompt")) or normal.dot(Vector3.UP) > min_up_dot:
				if collider is StaticBody3D and collider.has_method("can_accept"):
					_workbench = collider as StaticBody3D
					_can_place = _workbench.can_accept(held_item)
				elif normal.dot(Vector3.UP) > min_up_dot:
					var yaw: float = carry_anchor.global_rotation.y if carry_anchor != null else 0.0
					var place_basis: Basis = Basis(Vector3.UP, yaw)
					if is_luggage_surface and normal.dot(Vector3.UP) < 0.999:
						place_basis = (Basis(Quaternion(Vector3.UP, normal)) * place_basis).orthonormalized()
					var offset: Vector3 = normal * 0.035 if is_luggage_surface else Vector3.UP * 0.035
					_placement = Transform3D(place_basis, get_collision_point() + offset)
					_can_place = held_item.can_place(_placement)
				_drop_gravity = false
	if held_item is FindItem:
		var find_held: FindItem = held_item as FindItem
		item_name = _format_find_title(find_held)
		var is_bin_targeted: bool = not held_item.is_in_group("intake_bin") and (
			(_find_drop_parent != null and _find_drop_parent.is_in_group("intake_bin_contents")) \
			or (collider != null and collider != held_item and collider.is_in_group("intake_bin"))
		)
		var drop_label: String = "RMB  ·  Drop into Container" if is_bin_targeted else ("RMB  ·  Drop Container" if held_item.is_in_group("intake_bin") else "RMB  ·  Drop")
		var prompt: String = (action + "   " + drop_label + "   LMB  ·  Inspect") if _can_place \
			else ((action + "   " + drop_label) if _shelf != null else (drop_label + "   LMB  ·  Inspect"))
		action = _format_find_action(find_held, prompt)
	elif _cart != null:
		action = str(_cart.call(&"get_load_prompt")) + "   RMB  ·  Drop"
	elif _workbench != null:
		if _workbench.has_method("get_placement_prompt"):
			action = _workbench.call("get_placement_prompt", held_item) + "   RMB  ·  Drop"
		else:
			action = ("E  ·  To Workbench" if _can_place else "Workbench occupied") + "   RMB  ·  Drop"
	else:
		action = "E  ·  Place Down" if _can_place else "RMB  ·  Drop   LMB  ·  Inspect"
	return {"item_name": item_name, "action": action, "cursor": &"pointer"}


func _evaluate_find_placement(collider: Object) -> String:
	var is_bin: bool = held_item.is_in_group("intake_bin")
	var comp: BaggageCompartment = null if is_bin else _find_compartment_at(get_collision_point())
	var shelf: Node = null if is_bin else _aimed_shelf(collider)
	var surface: Node = collider as Node
	if is_bin and surface != null and surface.has_method("can_dock_bin") \
			and surface.call("can_dock_bin", held_item, get_collision_point()):
		_bin_workbench = surface as StaticBody3D
		_can_place = true
		return "E  ·  Return Container"
	if comp != null:
		_can_place = true
		return "E  ·  Place in Baggage"
	if shelf != null and shelf.has_method("can_accept_item") and shelf.call("can_accept_item", held_item):
		_shelf = shelf
		_placement = shelf.call("get_placement_for", held_item, get_collision_point())
		_can_place = true
		return "E  ·  Place on Shelf"
	if shelf != null and shelf.has_method("has_free_slot") and not shelf.call("has_free_slot"):
		_shelf = shelf
		_can_place = false
		return "Shelf is full"
	if not is_bin and surface != null and surface.is_in_group("sorting_tube"):
		_sorting_tube = surface
		_can_place = true
		return surface.call("get_deposit_prompt")
	if not is_bin and surface != null and surface.has_method("get_sorting_tube_at") \
			and surface.call("get_sorting_tube_at", get_collision_point()) != null:
		_sorting_tube = surface.call("get_sorting_tube_at", get_collision_point())
		_can_place = true
		return _sorting_tube.call("get_deposit_prompt")
	if not is_bin and surface != null and surface.has_method("get_find_drop"):
		var drop_point: Vector3 = get_collision_point()
		var points_down: bool = get_collision_normal().dot(Vector3.UP) > 0.7
		var is_over_bin_opening: bool = false
		if surface.is_in_group("intake_bin"):
			var height: float = (surface as Node3D).global_position.y + float(surface.get("floor_height"))
			var direction: Vector3 = to_global(target_position) - global_position
			var projected_point: Variant = Plane(Vector3.UP, height).intersects_ray(global_position, direction) if direction.y < 0.0 else null
			if projected_point != null:
				drop_point = projected_point
				points_down = true
			is_over_bin_opening = true
		elif surface.has_method("can_dock_bin"):
			var dock_bin: Node = surface.get("intake_bin")
			if dock_bin != null and dock_bin.has_method("is_over_bin") and dock_bin.call("is_over_bin", drop_point):
				is_over_bin_opening = true
		if points_down:
			var basis: Basis = Basis(Vector3.UP, carry_anchor.global_rotation.y) if carry_anchor != null else Basis.IDENTITY
			var landing: Dictionary = surface.call("get_find_drop", held_item, drop_point, basis)
			if not landing.is_empty():
				_find_drop_parent = landing["parent"]
				_placement = landing["pose"]
				_can_place = true
				_drop_gravity = false
				return "E  ·  Place in Container" if _find_drop_parent.is_in_group("intake_bin_contents") else "E  ·  Place Down"
			if is_over_bin_opening:
				var target_bin: Node = surface if surface.is_in_group("intake_bin") else surface.get("intake_bin")
				_find_drop_parent = target_bin.get("contents") if target_bin != null and target_bin.get("contents") != null else target_bin
				var yaw: float = carry_anchor.global_rotation.y if carry_anchor != null else 0.0
				_placement = Transform3D(Basis(Vector3.UP, yaw), drop_point + Vector3.UP * 0.10)
				_can_place = true
				_drop_gravity = true
				return "E  ·  Drop into Container"
	if get_collision_normal().dot(Vector3.UP) > 0.7:
		var find_item: FindItem = held_item as FindItem
		var bottom_y: float = (find_item.item_data.collision_size.y * 0.5 - find_item.item_data.collision_center.y) if find_item.item_data != null else 0.02
		var yaw: float = carry_anchor.global_rotation.y if carry_anchor != null else 0.0
		_placement = Transform3D(Basis(Vector3.UP, yaw), get_collision_point() + Vector3.UP * maxf(0.005, bottom_y))
		_can_place = true
		_drop_gravity = false
		return "E  ·  Place Down"
	return ""


func _build_idle_context(collider: Object, inspecting: bool, inspecting_item: RigidBody3D, aimed_find: FindItem) -> Dictionary:
	var item_name: String = ""
	var action: String = ""
	var cursor: StringName = &"pointer"
	if inspector_component != null and inspector_component.is_dragging_zipper():
		var lock: BaggageLock = inspector_component.get_grabbed_lock()
		item_name = lock.display_name if lock != null else ""
		action = lock.get_drag_prompt(inspector_component.get_drag_view()) if lock != null else ""
		cursor = &"zipper_held"
	elif inspector_component != null and is_instance_valid(inspector_component.get_grabbed_lid()):
		item_name = "Holding Lid"
		cursor = &"lid_held"
	elif inspector_component != null and inspector_component.is_dragging_find_item():
		var find_drag: FindItem = inspector_component.get_grabbed_find_item()
		item_name = _format_find_title(find_drag)
		action = _format_find_action(find_drag, "RMB / Scroll  ·  Rotate   LMB  ·  Place")
		cursor = &"lid_held"
	else:
		var area: Area3D = _aimed_baggage_area()
		var lock: BaggageLock = _resolve_lock(area)
		var opening: BaggageOpening = _resolve_opening(area)
		if inspecting and lock != null:
			item_name = lock.display_name
			action = lock.get_prompt(area)
			cursor = &"zipper" if lock.drag_path != null else (&"latch" if lock.dials.is_empty() else &"dial")
		elif inspecting and opening != null:
			item_name = "Lid"
			action = opening.get_grip_prompt()
			cursor = &"lid"
		elif inspecting and aimed_find != null:
			item_name = _format_find_title(aimed_find)
			action = _format_find_action(aimed_find, "E  ·  Retrieve" if aimed_find.is_in_group("intake_bin") else "LMB  ·  Move   RMB  ·  Rotate   E  ·  Take")
			cursor = &"lid"
		elif inspecting and inspecting_item != null:
			item_name = inspecting_item.display_name
			action = inspecting_item.get_opening_prompt()
		else:
			if _target == null and _aim_assist != null:
				_target = _aim_assist.probe(_body_ray_target.length())
			if _target != null:
				item_name = _target.display_name
				if is_instance_valid(_target.get("inspection_view")):
					action = "F  ·  Inspect   E  ·  Take" if _target.can_pick_up() else "F  ·  Inspect"
				else:
					action = _target.get_opening_prompt()
			elif aimed_find != null:
				item_name = _format_find_title(aimed_find)
				action = _format_find_action(aimed_find, "E  ·  Take Container" if aimed_find.is_in_group("intake_bin") else "E  ·  Take")
			else:
				_cart = _find_ancestor(collider as Node, func(n: Node) -> bool: return n.is_in_group(&"luggage_cart") or n.is_in_group(&"push_cart"))
				if _cart != null:
					item_name = str(_cart.get("display_name"))
					action = str(_cart.call(&"get_cart_prompt"))
				else:
					_door = _aimed_door(collider)
					if _door != null:
						item_name = _door.call("get_door_name")
						action = _door.call("get_door_prompt")
	return {"item_name": item_name, "action": action, "cursor": cursor}


func _emit_focus_target(collider: Object, inspecting: bool, aimed_find: FindItem) -> void:
	var focus_target: RigidBody3D = null
	if not inspecting and not is_pushing_cart():
		if held_item == null:
			if _target != null and not is_instance_valid(_target.get("inspection_view")):
				focus_target = _target
			elif aimed_find != null:
				focus_target = aimed_find
		elif held_item is FindItem and not held_item.is_in_group("intake_bin"):
			if collider != null and collider.is_in_group("intake_bin"):
				focus_target = collider as RigidBody3D
			elif _workbench != null and is_instance_valid(_workbench.get("intake_bin")):
				var wb_bin: RigidBody3D = _workbench.get("intake_bin") as RigidBody3D
				if wb_bin != null and wb_bin.has_method("is_over_bin") and wb_bin.call("is_over_bin", get_collision_point()):
					focus_target = wb_bin

	if not is_instance_valid(_last_focus):
		_last_focus = null
	if focus_target != _last_focus:
		_last_focus = focus_target
		focus_changed.emit(focus_target)
