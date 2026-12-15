extends RayCast3D

## Coordinates player raycasting, interactable target detection, context prompt generation,
## and delegates carry physics, workbench inspection, and placement to child components.

const FindItem = preload("res://scenes/items/find_item.gd")
const CarryComponent = preload("res://scenes/player/carry_component.gd")
const WorkbenchInspectorComponent = preload("res://scenes/player/workbench_inspector_component.gd")

signal context_changed(item_name: String, action: String, carrying: bool)
signal item_picked_up(item: RigidBody3D)
signal find_exhibited(item: FindItem)
signal lid_slammed(seam: Transform3D, along_zipper: bool)
signal focus_changed(target: RigidBody3D)
signal inspection_cursor_changed(cursor: StringName)
signal baggage_docked_on_workbench(item: RigidBody3D)
signal find_drag_started(item: FindItem)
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
var placement_component: InteractionPlacement

var held_item: RigidBody3D:
	get:
		return carry_component.held_item if carry_component != null else null
	set(val):
		if carry_component != null:
			carry_component.held_item = val

var _target: RigidBody3D
var _hovered_sorting_tube: Node
var _door: Node3D
var _cart: Node
var _pushed_cart: Node
var _last_context: String = ""
var _last_focus: RigidBody3D
var _last_inspection_cursor: StringName
var _carrier: CharacterBody3D


func _ready() -> void:
	carry_component = get_node_or_null("CarryComponent") as CarryComponent
	if carry_component == null:
		carry_component = CarryComponent.new()
		carry_component.name = "CarryComponent"
		add_child(carry_component)
	carry_component.setup(carry_anchor, carry_clearance)

	inspector_component = get_node_or_null("WorkbenchInspectorComponent") as WorkbenchInspectorComponent
	if inspector_component == null:
		inspector_component = WorkbenchInspectorComponent.new()
		inspector_component.name = "WorkbenchInspectorComponent"
		add_child(inspector_component)
	if not inspector_component.lid_slammed.is_connected(lid_slammed.emit):
		inspector_component.lid_slammed.connect(lid_slammed.emit)

	placement_component = get_node_or_null("InteractionPlacement") as InteractionPlacement
	if placement_component == null:
		placement_component = InteractionPlacement.new()
		placement_component.name = "InteractionPlacement"
		add_child(placement_component)


func _physics_process(delta: float) -> void:
	if carry_component != null:
		carry_component.physics_update(delta, _get_carrier())
	_update_context()


func _get_carrier() -> CharacterBody3D:
	if _carrier == null or not is_instance_valid(_carrier):
		_carrier = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _carrier


# --- Carry & Cart Delegations ---

func rotate_held_item(relative: Vector2) -> void:
	if carry_component != null: carry_component.rotate_held_item(relative)

func end_drag_held_item() -> void:
	if carry_component != null: carry_component.end_drag_held_item()

func apply_camera_sway(relative: Vector2) -> void:
	if carry_component != null: carry_component.apply_camera_sway(relative)

func zoom_carry(direction: float) -> void:
	if carry_component != null: carry_component.zoom_carry(direction)

func reset_carry_inspection() -> void:
	if carry_component != null: carry_component.reset_carry_inspection()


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
	if placement_component.sorting_tube != null and held_item is FindItem and not held_item.is_in_group("intake_bin"):
		var tube_item: FindItem = carry_component.release_held_item() as FindItem
		if tube_item != null:
			placement_component.sorting_tube.call("suck_item", tube_item)
		_update_context()
		return
	var forward: Vector3 = -global_transform.basis.z
	var bin_targeted: bool = placement_component.is_bin_targeted(held_item, _last_focus)
	var target_bin: Node = placement_component.get_target_bin(held_item, _last_focus)
	carry_component.throw_item(_get_carrier(), bin_targeted, target_bin, forward, is_colliding(), get_collision_point())
	_update_context()


## Releases the pushed cart or drops the held item cleanly onto the floor.
func drop_held_item() -> RigidBody3D:
	if is_pushing_cart():
		stop_pushing_cart()
		return null
	if held_item == null or carry_component == null:
		return null
	var dropped: RigidBody3D = carry_component.drop_held_item(_get_carrier(), -global_transform.basis.z)
	_update_context()
	return dropped


# --- Workbench Inspection Delegations ---

func get_inspection_item() -> RigidBody3D:
	if held_item != null:
		return null
	_refresh_rays()
	if is_instance_valid(_target) and is_instance_valid(_target.get("inspection_view")):
		return _target
	return InteractionQueries.docked_ancestor(_aimed_baggage_area())


func set_inspection_item(item: RigidBody3D) -> void:
	if inspector_component != null: inspector_component.set_inspection_item(item)
	if item == null and _inspection_tools != null: _inspection_tools.reset_uv_aim()
	target_position = _body_ray_target
	if lock_ray != null: lock_ray.target_position = _lock_ray_target
	_refresh_rays()


func aim_inspection_pointer(pointer: Vector2, camera: Camera3D) -> void:
	if inspector_component != null and lock_ray != null:
		inspector_component.aim_pointer(pointer, camera, self, lock_ray, _body_ray_target.length(), _lock_ray_target.length())
	if _inspection_tools != null and camera != null:
		var uv_target: Vector3 = get_collision_point() if is_colliding() else camera.project_ray_origin(pointer) + camera.project_ray_normal(pointer) * 1.4
		_inspection_tools.aim_uv_at(uv_target)
	_update_context()


func refresh_context() -> void:
	_update_context()


func operate_baggage() -> void:
	if held_item != null or is_dragging():
		return
	_refresh_rays()
	var area: Area3D = _aimed_baggage_area()
	var lock: BaggageLock = InteractionQueries.resolve_lock(area)
	if lock != null and _inspection_tools != null and lock.apply_inspection_tool(_inspection_tools.equipped, area):
		if _inspection_tools.equipped != &"lockpick":
			_inspection_tools.play_tool_action(_inspection_tools.equipped)
		_update_context()
		return
	var aimed_find: FindItem = get_aimed_find_item()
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

func is_dragging_zipper() -> bool:
	return inspector_component != null and inspector_component.is_dragging_zipper()

func get_aimed_find_item() -> FindItem:
	return InteractionQueries.aimed_find_item(self, lock_ray)

func get_active_find() -> FindItem:
	if held_item is FindItem:
		return held_item as FindItem
	return inspector_component.get_grabbed_find_item() if inspector_component != null else null

func report_lid_blocks_pickup(luggage: Suitcase) -> void:
	if luggage != null and luggage.opening != null and luggage.opening.get_lid_progress() > 0.0:
		baggage_action_blocked.emit(&"lid_open")

func rotate_inspection_find_item(angle_rad: float) -> bool:
	if inspector_component == null:
		return false
	var ok: bool = inspector_component.rotate_find_item(angle_rad, get_aimed_find_item())
	if ok: _update_context()
	return ok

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

func interact() -> void:
	if not Engine.is_in_physics_frame():
		await get_tree().physics_frame
		if not can_process():
			return
	if is_dragging():
		return
	_refresh_rays()
	if is_pushing_cart():
		if _door != null: _door.call("toggle_door")
		else: stop_pushing_cart()
		_update_context()
		return
	if held_item != null:
		var res: Dictionary = placement_component.place_held(self, carry_component, held_item, _target)
		if res["exhibited_find"] != null:
			find_exhibited.emit(res["exhibited_find"] as FindItem)
		if res["docked_workbench"] != null:
			_update_context()
			baggage_docked_on_workbench.emit(res["docked_workbench"] as RigidBody3D)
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
	elif get_aimed_find_item() != null and get_aimed_find_item().can_pick_up():
		pick_up_direct(get_aimed_find_item())
	elif _target is Suitcase:
		report_lid_blocks_pickup(_target as Suitcase)
	elif _cart != null:
		if _cart.call(&"start_push", _get_carrier()):
			_pushed_cart = _cart
	elif _door != null:
		_door.call("toggle_door")
	_update_context()


# --- Context Prompt & Focus ---

func _refresh_rays() -> void:
	if not Engine.is_in_physics_frame():
		return
	force_raycast_update()
	if lock_ray != null:
		lock_ray.force_raycast_update()
	_update_context()


func _aimed_baggage_area() -> Area3D:
	var inspecting_item: RigidBody3D = inspector_component.get_inspection_item() if inspector_component != null else null
	return InteractionQueries.aimed_baggage_area(self, lock_ray, _target, inspecting_item)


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


func _update_context() -> void:
	if not Engine.is_in_physics_frame():
		return
	var collider: Object = get_collider() if is_colliding() else null
	_target = collider as RigidBody3D if collider is Node and collider.is_in_group("luggage") else null
	var inspecting_item: RigidBody3D = inspector_component.get_inspection_item() if inspector_component != null else null
	var inspecting: bool = is_instance_valid(inspecting_item)
	var aimed_find: FindItem = get_aimed_find_item() if held_item == null else null
	placement_component.reset()
	_door = null
	_cart = null
	if not is_pushing_cart():
		_pushed_cart = null

	var result: Dictionary
	if is_pushing_cart():
		result = _build_pushing_context(collider)
	elif held_item != null:
		if carry_component != null: carry_component.update_carry_position()
		result = placement_component.evaluate_held(self, carry_anchor, held_item, _target, collider)
	else:
		result = _build_idle_context(collider, inspecting, inspecting_item, aimed_find)

	var item_name: String = result["item_name"]
	var action: String = result["action"]
	var cursor: StringName = result["cursor"] if inspecting else &""
	if inspecting:
		var bench_auto: Node = get_tree().get_first_node_in_group(&"bench_automation")
		if bench_auto != null and bench_auto.has_method(&"can_operate_manual_opener") and bool(bench_auto.call(&"can_operate_manual_opener")):
			var is_lid_open: bool = inspecting_item is Suitcase and (inspecting_item as Suitcase).opening != null and (inspecting_item as Suitcase).opening.is_lid_open()
			action += "   Space  ·  Close Case" if is_lid_open else "   Space  ·  Bench Opener"
		action += "   Esc  ·  Exit"
		var pressed_cur: StringName = inspector_component.get_pressed_lock_cursor() if inspector_component != null else &""
		if pressed_cur != &"":
			cursor = pressed_cur

	if _inspection_tools != null:
		_inspection_tools.set_carrying(held_item != null)
	if cursor != _last_inspection_cursor:
		_last_inspection_cursor = cursor
		inspection_cursor_changed.emit(cursor)
	var context: String = item_name + action + str(held_item != null)
	if context != _last_context:
		_last_context = context
		context_changed.emit(item_name, action, held_item != null)

	_update_sorting_tube_hover()
	_emit_focus_target(collider, inspecting, aimed_find)


func _update_sorting_tube_hover() -> void:
	var tube: Node = placement_component.sorting_tube
	var next_hovered: Node = null
	if tube != null and is_colliding():
		var center: Vector3 = tube.call("get_aperture_center") as Vector3 if tube.has_method("get_aperture_center") else (tube as Node3D).global_position
		if global_position.distance_to(center) <= 1.25 and tube.has_method("is_over_tube") and bool(tube.call("is_over_tube", get_collision_point())):
			next_hovered = tube
	if next_hovered != _hovered_sorting_tube:
		if is_instance_valid(_hovered_sorting_tube) and _hovered_sorting_tube.has_method("set_aim_hovered"):
			_hovered_sorting_tube.call("set_aim_hovered", false)
		_hovered_sorting_tube = next_hovered
		if is_instance_valid(_hovered_sorting_tube) and _hovered_sorting_tube.has_method("set_aim_hovered"):
			_hovered_sorting_tube.call("set_aim_hovered", true)


func _build_pushing_context(collider: Object) -> Dictionary:
	_door = InteractionQueries.aimed_door(collider)
	var item_name: String = str(_pushed_cart.get("display_name"))
	if _pushed_cart.has_method(&"get_bag_count") and _pushed_cart.has_method(&"get_capacity"):
		item_name = "%s (%d/%d)" % [item_name, int(_pushed_cart.call(&"get_bag_count")), int(_pushed_cart.call(&"get_capacity"))]
	var action: String = ("%s   RMB  ·  Release Cart" % str(_door.call("get_door_prompt"))) if _door != null else "E  ·  Release Cart"
	return {"item_name": item_name, "action": action, "cursor": &"pointer"}


func _build_idle_context(collider: Object, inspecting: bool, inspecting_item: RigidBody3D, aimed_find: FindItem) -> Dictionary:
	if inspector_component != null and inspector_component.is_dragging_zipper():
		var lock: BaggageLock = inspector_component.get_grabbed_lock()
		return {"item_name": lock.display_name if lock != null else "", "action": lock.get_drag_prompt(inspector_component.get_drag_view()) if lock != null else "", "cursor": &"zipper_held"}
	if inspector_component != null and is_instance_valid(inspector_component.get_grabbed_lid()):
		return {"item_name": "Holding Lid", "action": "", "cursor": &"lid_held"}
	if inspector_component != null and inspector_component.is_dragging_find_item():
		var find_drag: FindItem = inspector_component.get_grabbed_find_item()
		return {"item_name": InteractionQueries.format_find_title(find_drag), "action": InteractionQueries.format_find_action(find_drag, "RMB / Scroll  ·  Rotate   LMB  ·  Place"), "cursor": &"lid_held"}

	var area: Area3D = _aimed_baggage_area()
	var lock: BaggageLock = InteractionQueries.resolve_lock(area)
	var opening: BaggageOpening = InteractionQueries.resolve_opening(area)
	if inspecting and lock != null:
		return {"item_name": lock.display_name, "action": lock.get_prompt(area), "cursor": &"zipper" if lock.drag_path != null else (&"latch" if lock.dials.is_empty() else &"dial")}
	if inspecting and opening != null:
		return {"item_name": "Lid", "action": opening.get_grip_prompt(), "cursor": &"lid"}
	if inspecting and aimed_find != null:
		return {"item_name": InteractionQueries.format_find_title(aimed_find), "action": InteractionQueries.format_find_action(aimed_find, "E  ·  Retrieve" if aimed_find.is_in_group("intake_bin") else "LMB  ·  Move   RMB  ·  Rotate   E  ·  Take"), "cursor": &"lid"}
	if inspecting and inspecting_item != null:
		return {"item_name": inspecting_item.display_name, "action": inspecting_item.get_opening_prompt(), "cursor": &"pointer"}

	if _target == null and _aim_assist != null:
		_target = _aim_assist.probe(_body_ray_target.length())
	if _target != null:
		var act: String = ("F  ·  Inspect   E  ·  Take" if _target.can_pick_up() else "F  ·  Inspect") if is_instance_valid(_target.get("inspection_view")) else _target.get_opening_prompt()
		return {"item_name": _target.display_name, "action": act, "cursor": &"pointer"}
	if aimed_find != null:
		return {"item_name": InteractionQueries.format_find_title(aimed_find), "action": InteractionQueries.format_find_action(aimed_find, "E  ·  Take Container" if aimed_find.is_in_group("intake_bin") else "E  ·  Take"), "cursor": &"pointer"}
	_cart = InteractionQueries.find_ancestor(collider as Node, func(n: Node) -> bool: return n.is_in_group(&"luggage_cart") or n.is_in_group(&"push_cart"))
	if _cart != null:
		return {"item_name": str(_cart.get("display_name")), "action": str(_cart.call(&"get_cart_prompt")), "cursor": &"pointer"}
	_door = InteractionQueries.aimed_door(collider)
	if _door != null:
		return {"item_name": _door.call("get_door_name"), "action": _door.call("get_door_prompt"), "cursor": &"pointer"}
	return {"item_name": "", "action": "", "cursor": &"pointer"}


func _emit_focus_target(collider: Object, inspecting: bool, aimed_find: FindItem) -> void:
	var focus_target: RigidBody3D = null
	if not inspecting and not is_pushing_cart():
		if held_item == null:
			if _target != null and not is_instance_valid(_target.get("inspection_view")):
				focus_target = _target
			elif aimed_find != null:
				focus_target = aimed_find
		else:
			focus_target = placement_component.get_focus_bin(self, held_item, collider)
	if not is_instance_valid(_last_focus):
		_last_focus = null
	if focus_target != _last_focus:
		_last_focus = focus_target
		focus_changed.emit(focus_target)
