extends CharacterBody3D

## Updates the HUD when the player switches to or from the inspection view.
signal inspection_changed(active: bool)

@export_group("Movement")
@export_range(1.0, 8.0, 0.1, "suffix:m/s") var walk_speed: float = 3.4
@export_range(1.0, 10.0, 0.1, "suffix:m/s") var sprint_speed: float = 5.2
@export_range(1.0, 40.0, 0.5) var acceleration: float = 18.0
@export_group("Look")
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0022
## Duration of the transition between first-person and the workbench view.
@export_range(0.1, 0.8, 0.01, "suffix:s") var inspection_transition: float = 0.28
## Field of view used to frame the case and its opened lid.
@export_range(25.0, 75.0, 1.0, "degrees") var inspection_fov: float = 45.0
## Minimum field of view allowed when zooming in during workbench inspection.
@export_range(15.0, 40.0, 1.0, "degrees") var inspection_fov_min: float = 25.0
## Maximum field of view allowed when zooming out during workbench inspection.
@export_range(50.0, 90.0, 1.0, "degrees") var inspection_fov_max: float = 72.0

@onready var camera: Camera3D = %Camera3D
@onready var interaction: RayCast3D = %Interaction
@onready var inspection_audio: AudioStreamPlayer = %InspectionAudio
@onready var _inspection_tools: InspectionTools = %InspectionTools
@onready var _coffee_timer: Timer = %CoffeeTimer

var _inspection_item: RigidBody3D
var _in_inspection_view: bool = false
var _walk_view: Transform3D
var _walk_fov: float
var _view_tween: Tween
var _is_rotating_held_item: bool = false
var _last_lmb_click_time: int = 0
var _coffee_multiplier: float = 1.0
var _terminal_open: bool = false
var _field_manual_open: bool = false


func _ready() -> void:
	_walk_view = camera.transform
	_walk_fov = camera.fov
	if _inspection_tools != null and not _inspection_tools.tools_state_changed.is_connected(_on_tools_state_changed):
		_inspection_tools.tools_state_changed.connect(_on_tools_state_changed)
	if interaction != null and not interaction.baggage_docked_on_workbench.is_connected(_on_baggage_docked_on_workbench):
		interaction.baggage_docked_on_workbench.connect(_on_baggage_docked_on_workbench)


func _on_tools_state_changed(_equipped_id: StringName, _uv_active: bool, _carrying: bool) -> void:
	if is_inspecting() and interaction != null:
		interaction.refresh_context()


## Locks world movement and input while using the workstation terminal UI.
func set_terminal_open(active: bool) -> void:
	_terminal_open = active
	if active and interaction != null and interaction.is_pushing_cart():
		interaction.stop_pushing_cart()


## Reports whether a terminal or dossier currently owns player input.
func is_terminal_open() -> bool:
	return _terminal_open


## Gives manual page navigation and clicks priority over world input.
func set_field_manual_open(active: bool) -> void:
	_field_manual_open = active
	if active and interaction != null and interaction.is_pushing_cart():
		interaction.stop_pushing_cart()


func _unhandled_input(event: InputEvent) -> void:
	if _terminal_open or _field_manual_open:
		return
	if is_inspecting() or _is_mouse_captured():
		if event.is_action_pressed(&"cycle_inspection_tool"):
			_inspection_tools.cycle_tool()
			get_viewport().set_input_as_handled()
			return
		for slot_idx: int in range(4):
			if event.is_action_pressed(StringName("equip_tool_%d" % (slot_idx + 1))):
				if _inspection_tools.select_slot(slot_idx):
					get_viewport().set_input_as_handled()
					return
		if event.is_action_pressed(&"toggle_uv_lamp") and _inspection_tools.toggle_uv():
			get_viewport().set_input_as_handled()
			return
		if not is_inspecting() and interaction.held_item == null and event.is_action_pressed(&"operate_baggage") and _inspection_tools.equipped == &"uv_light":
			_inspection_tools.toggle_uv()
			get_viewport().set_input_as_handled()
			return
	if is_inspecting():
		_handle_inspection_input(event)
		return
	if _view_tween != null and _view_tween.is_running():
		return
	if event.is_action_pressed("inspect_baggage"):
		if interaction != null and interaction.is_pushing_cart():
			interaction.stop_pushing_cart()
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		await get_tree().physics_frame
		if can_process() and not _terminal_open and not _field_manual_open and not is_inspecting():
			_begin_inspection()
		return
	if not _is_mouse_captured():
		return
	if event is InputEventMouseButton and interaction.held_item != null:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var now: int = Time.get_ticks_msec()
				if event.double_click or (now - _last_lmb_click_time <= 320):
					_last_lmb_click_time = 0
					_is_rotating_held_item = false
					interaction.reset_carry_inspection()
					get_viewport().set_input_as_handled()
					return
				_last_lmb_click_time = now
			else:
				interaction.end_drag_held_item()
			_is_rotating_held_item = event.pressed
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			interaction.zoom_carry(1.0)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			interaction.zoom_carry(-1.0)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
			interaction.reset_carry_inspection()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		if _is_rotating_held_item and interaction.held_item != null:
			if event.relative.length_squared() > 16.0:
				_last_lmb_click_time = 0
			interaction.rotate_held_item(event.relative)
			get_viewport().set_input_as_handled()
		else:
			_is_rotating_held_item = false
			_handle_mouse_motion(event)
	elif event.is_action_pressed("interact"):
		_is_rotating_held_item = false
		interaction.interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("throw_item"):
		_is_rotating_held_item = false
		interaction.throw_item()
		get_viewport().set_input_as_handled()

## Reports whether the first-person view owns the captured mouse.
func _is_mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless" or DisplayServer.get_name() == "mock"


## Rotates the first-person view while exploring the hangar.
func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	rotate_y(-event.relative.x * mouse_sensitivity)
	camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity, -1.35, 1.35)
	if interaction.held_item != null:
		interaction.apply_camera_sway(event.relative)


## Returns whether the player is working on the specified case or in any inspection view.
func is_inspecting(target: RigidBody3D = null) -> bool:
	return _in_inspection_view and is_instance_valid(_inspection_item) and (target == null or target == _inspection_item)


func _on_baggage_docked_on_workbench(item: RigidBody3D) -> void:
	if is_inspecting() or _terminal_open:
		return
	if _view_tween != null and _view_tween.is_running():
		return
	_begin_inspection(item)


func _begin_inspection(target_item: RigidBody3D = null) -> void:
	var item: RigidBody3D = target_item if is_instance_valid(target_item) else interaction.get_inspection_item()
	if item == null:
		return
	var viewpoint: Marker3D = item.get("inspection_view") as Marker3D
	if not is_instance_valid(viewpoint):
		return
	_inspection_item = item
	_in_inspection_view = true
	_walk_view = camera.transform
	_walk_fov = camera.fov
	interaction.set_inspection_item(item)
	inspection_changed.emit(true)
	inspection_audio.play()
	_slide_camera(global_transform.affine_inverse() * viewpoint.global_transform, inspection_fov)
	_view_tween.finished.connect(_show_inspection_pointer)


func _show_inspection_pointer() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().physics_frame
	if is_inspecting():
		interaction.aim_inspection_pointer(get_viewport().get_mouse_position(), camera)


func _end_inspection(animate: bool) -> void:
	var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check") if is_inside_tree() else null
	if skill_check != null and skill_check.has_method(&"cancel"):
		skill_check.call(&"cancel")
	if _view_tween != null:
		_view_tween.kill()
	_inspection_item = null
	_in_inspection_view = false
	interaction.set_inspection_item(null)
	inspection_changed.emit(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if get_tree().paused else Input.MOUSE_MODE_CAPTURED
	if animate:
		inspection_audio.play()
		_slide_camera(_walk_view, _walk_fov)
	else:
		camera.transform = _walk_view
		camera.fov = _walk_fov


func _slide_camera(pose: Transform3D, fov: float) -> void:
	_view_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_view_tween.tween_property(camera, "transform", pose, inspection_transition)
	_view_tween.tween_property(camera, "fov", fov, inspection_transition)


func _handle_inspection_input(event: InputEvent) -> void:
	var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check") if is_inside_tree() else null
	if skill_check != null and skill_check.call(&"is_active"):
		if event.is_action_pressed("pause") or event.is_action_pressed("inspect_baggage") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			skill_check.call(&"cancel")
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.is_action("ui_accept")):
			skill_check.call(&"attempt_hit")
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			skill_check.call(&"attempt_hit")
			get_viewport().set_input_as_handled()
			return
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("inspect_baggage"):
		_end_inspection(true)
		get_viewport().set_input_as_handled()
		return
	if _view_tween != null and _view_tween.is_running():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		var bench_auto: Node = get_tree().get_first_node_in_group(&"bench_automation")
		if bench_auto != null and bench_auto.has_method(&"can_operate_manual_opener") and bool(bench_auto.call(&"can_operate_manual_opener")):
			bench_auto.call(&"trigger_manual_opener")
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.is_action("operate_baggage")):
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		await get_tree().physics_frame
		if not is_inspecting() or not can_process():
			return
		interaction.aim_inspection_pointer(event.position, camera)
		if event is InputEventMouseMotion:
			interaction.drag_baggage(event.relative, camera)
			interaction.update_lid_grip()
		elif event.pressed:
			interaction.operate_baggage()
		else:
			interaction.update_lid_grip()
			interaction.release_baggage()
	elif event.is_action_pressed("interact"):
		var aimed_find: FindItem = interaction.get_aimed_find_item()
		if aimed_find != null and aimed_find.can_pick_up():
			_end_inspection(false)
			interaction.pick_up_direct(aimed_find)
			get_viewport().set_input_as_handled()
			return
		interaction.report_lid_blocks_pickup(_inspection_item as Suitcase)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if interaction.rotate_inspection_find_item(deg_to_rad(45.0)):
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if interaction.is_dragging_find_item():
				interaction.rotate_inspection_find_item(deg_to_rad(15.0))
			else:
				camera.fov = maxf(inspection_fov_min, camera.fov - 3.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if interaction.is_dragging_find_item():
				interaction.rotate_inspection_find_item(deg_to_rad(-15.0))
			else:
				camera.fov = minf(inspection_fov_max, camera.fov + 3.0)
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		_is_rotating_held_item = false
		_last_lmb_click_time = 0
		if interaction != null:
			interaction.end_drag_held_item()
			if interaction.is_pushing_cart():
				interaction.stop_pushing_cart()
		if is_inspecting() or (_view_tween != null and _view_tween.is_running()):
			_end_inspection(false)
		else:
			interaction.release_baggage()

func _physics_process(delta: float) -> void:
	if _in_inspection_view and (not is_instance_valid(_inspection_item) or not is_instance_valid(_inspection_item.get("inspection_view"))):
		_end_inspection(true)
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction: Vector3 = global_basis * Vector3(input.x, 0.0, input.y)
	var speed: float = sprint_speed if Input.is_action_pressed("sprint") else walk_speed * _coffee_multiplier
	if _terminal_open or _field_manual_open or is_inspecting() or (_view_tween != null and _view_tween.is_running()):
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
		velocity = interaction.constrain_carry_velocity(velocity)
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	move_and_slide()


## Starts or refreshes the coffee boost without multiplying repeated drinks.
func apply_coffee(multiplier: float, duration: float) -> void:
	_coffee_multiplier = multiplier
	_coffee_timer.start(duration)


func _on_coffee_timer_timeout() -> void:
	_coffee_multiplier = 1.0
