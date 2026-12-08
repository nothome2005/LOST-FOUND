class_name BenchAutomation
extends Node

## Runs independently purchased opening and confiscation stations at the existing bench.
signal review_requested(luggage: Suitcase, reason: String)
signal automation_rejected(luggage: Suitcase, reason: String)
signal cleared(luggage: Suitcase)

@export var opener: AutomationStation
@export var confiscator: AutomationStation
@export_range(0.1, 1.0, 0.05, "suffix:s") var opening_time: float = 0.3

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _gripper: Marker3D = %Gripper
@onready var _auto_gripper: Marker3D = %AutoGripper
@onready var _press_slot: Marker3D = %AutomaticPressSlot
@onready var _inline_mount: Marker3D = %InlineOpenerMount
@onready var _auto_confiscator_mount: Marker3D = %AutoConfiscatorMount
@onready var _auto_red_tube: SortingTube = %AutoRedTube
@onready var _manual_opener_pose: Transform3D = opener.global_transform
@onready var _manual_confiscator_pose: Transform3D = confiscator.global_transform

var workbench: StaticBody3D
var _line_bag: Suitcase
var _automatic_bag: Suitcase
var _working: bool
var _inline_enabled: bool = false
var _overdrive: bool = false


## Exposes when the press and arm can take custody independently of the workbench.
func has_automatic_processing() -> bool:
	return opener.installed and confiscator.installed


## Scales inline press cycle time when High-Speed Conveyor Motor overdrive is active.
func set_overdrive(enabled: bool) -> void:
	_overdrive = enabled


## Returns whether the manual workbench opener can currently be triggered on the docked case.
func can_operate_manual_opener() -> bool:
	if not opener.installed or _inline_enabled or not is_instance_valid(workbench) or is_instance_valid(_automatic_bag):
		return false
	var luggage: Suitcase = workbench.get("item") as Suitcase
	return luggage != null and luggage.opening != null


## Returns a dynamic status prompt for the manual workbench opener pedal/gantry.
func get_manual_opener_prompt() -> String:
	if not opener.installed or _inline_enabled:
		return "Inline auto-workbench active"
	if not is_instance_valid(workbench):
		return "Workbench unavailable"
	var luggage: Suitcase = workbench.get("item") as Suitcase
	if luggage == null:
		return "Place a closed case on the workbench"
	if luggage.opening != null and luggage.opening.is_lid_open():
		return "E  ·  Close Case (0.2s)"
	var problem: String = automatic_opening_problem(luggage)
	if not problem.is_empty():
		return problem + " · Open manually"
	return "E  ·  Pneumatic Open (0.3s)"


## Triggers the manual workbench opener (called from pedal E or Space during inspection).
func trigger_manual_opener() -> bool:
	if not opener.installed or _inline_enabled:
		return false
	_run_opener(&"opener")
	return true


## Mounts the purchased press above the active fixture.
func set_inline_layout(enabled: bool) -> void:
	_inline_enabled = enabled
	opener.global_transform = _inline_mount.global_transform if enabled else _manual_opener_pose
	PhysicsServer3D.body_set_state(opener.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, opener.global_transform)
	var manual_model: Node3D = opener.get_node_or_null("%ManualModel") as Node3D
	if manual_model == null:
		manual_model = opener.get_node_or_null("Model") as Node3D
	var manual_pedal: Node3D = opener.get_node_or_null("%ManualPedal") as Node3D
	var inline_model: Node3D = opener.get_node_or_null("%InlineModel") as Node3D
	var body_col: CollisionShape3D = opener.get_node_or_null("%BodyCollision") as CollisionShape3D
	var inline_col: CollisionShape3D = opener.get_node_or_null("%InlineDeckCollision") as CollisionShape3D
	if manual_model != null:
		manual_model.visible = not enabled
	if manual_pedal != null:
		manual_pedal.visible = not enabled
	if inline_model != null:
		inline_model.visible = enabled
	if body_col != null:
		body_col.disabled = enabled
	if inline_col != null:
		inline_col.disabled = not enabled
	confiscator.global_transform = _auto_confiscator_mount.global_transform if enabled else _manual_confiscator_pose
	PhysicsServer3D.body_set_state(confiscator.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, confiscator.global_transform)
	if is_instance_valid(_auto_red_tube):
		_auto_red_tube.visible = enabled
		_auto_red_tube.collision_layer = 1 if enabled else 0
		_auto_red_tube.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED


## Returns the landing target for the pneumatic flipper based on active press layout.
func get_transfer_target(automatic: bool) -> Vector3:
	if automatic:
		return _press_slot.global_position + Vector3.UP * 0.08
	if is_instance_valid(workbench):
		return workbench.global_position + Vector3(-0.30, 0.95, 0.0)
	return _press_slot.global_position


func can_accept_automatic() -> bool:
	return has_automatic_processing() and not is_instance_valid(_automatic_bag)


## Checks installed heads before the flipper brings a shipment to the press.
func automatic_opening_problem(luggage: Suitcase) -> String:
	if luggage.requires_manual_review():
		return "Protected shipment"
	if luggage.get_compartment().bag_kind == "metal_case" and not _economy.owns_equipment(&"hydraulic_cutters"):
		return "Metal case requires hydraulic cutters"
	if luggage.opening.needs_laser() and not _economy.owns_equipment(&"laser_cutter"):
		return "Combination lock requires a laser cutter"
	return ""


func accept_automatic(luggage: Suitcase) -> bool:
	if not can_accept_automatic():
		return false
	_automatic_bag = luggage
	luggage.dock_automatically(_press_slot)
	_open_automatically(luggage)
	return true


func _open_automatically(luggage: Suitcase) -> void:
	opener.run_cycle()
	# Let the overhead press pistons visibly strike down before popping the lid open.
	await get_tree().create_timer(0.11).timeout
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		_automatic_bag = null
		return
	var cycle_duration: float = opening_time * (0.85 if _overdrive else 1.0)
	if not await luggage.opening.auto_open(cycle_duration, _economy.owns_equipment(&"laser_cutter")):
		_reject_automatic(luggage, "Opening cycle could not release the lock")


func _reject_automatic(luggage: Suitcase, reason: String) -> void:
	_automatic_bag = null
	automation_rejected.emit(luggage, reason)


## Checks whether a bag can travel to the bench before the flipper fires.
func can_deliver(luggage: Suitcase) -> bool:
	return is_instance_valid(workbench) and workbench.call("can_accept", luggage)


## Accepts a bag only when the physical slot is free.
func deliver(luggage: Suitcase, review: bool, archives_on_clearance: bool = false) -> bool:
	if not is_instance_valid(workbench) or not workbench.call("place_item", luggage):
		return false
	if not review:
		if archives_on_clearance:
			_line_bag = luggage
		if opener.installed:
			_run_opener()
	return true


## Operates the authored pedal on the currently docked suitcase.
func _run_opener(_product_id: StringName = &"") -> void:
	if not opener.installed or not is_instance_valid(workbench) or is_instance_valid(_automatic_bag):
		return
	var luggage: Suitcase = workbench.get("item") as Suitcase
	if luggage == null:
		if _product_id != &"":
			_economy.notification_posted.emit("BENCH OPENER", "Place a closed case on the workbench first.", false)
		return
	if luggage.opening.is_lid_open():
		opener.run_cycle()
		await luggage.opening.auto_close(0.22)
		return
	var problem: String = automatic_opening_problem(luggage)
	if not problem.is_empty():
		if luggage.requires_manual_review():
			review_requested.emit(luggage, problem)
		else:
			_economy.notification_posted.emit("BENCH OPENER", problem, false)
		return
	var has_laser: bool = _economy.owns_equipment(&"laser_cutter")
	if not luggage.opening.can_auto_open(has_laser):
		_economy.notification_posted.emit("BENCH OPENER", "Finish or release the active lock first.", false)
		return
	opener.run_cycle()
	await luggage.opening.auto_open(opening_time, has_laser)


## Finds prohibited records only after the lid has opened.
func _on_work_timeout() -> void:
	if _working or not confiscator.installed or not is_instance_valid(workbench):
		return
	var automatic: bool = is_instance_valid(_automatic_bag)
	var luggage: Suitcase = _automatic_bag if automatic else workbench.get("item") as Suitcase
	if luggage == null or not luggage.opening.is_ready_for_arm() or luggage.requires_manual_review():
		return
	var bin: FindItem = workbench.get("intake_bin") as FindItem
	var red_tube: SortingTube = _auto_red_tube if automatic else (workbench.call("get_red_sorting_tube") as SortingTube if workbench.has_method("get_red_sorting_tube") else null)
	if not is_instance_valid(bin) and not is_instance_valid(red_tube):
		if automatic:
			_reject_automatic(luggage, "Secured intake is unavailable")
		return
	if not automatic and is_instance_valid(bin) and bin.get_parent() != workbench.get("bin_dock"):
		return
	var player_node: Node = get_tree().get_first_node_in_group(&"player")
	var dragged_find: FindItem = _get_dragged_find_item(player_node)
	var compartment: BaggageCompartment = luggage.get_compartment()
	for record: BaggageSlotRecord in luggage.get_manifest().get_active_records():
		if not _economy.is_item_prohibited(record.item_id):
			continue
		var find: FindItem = compartment.live_items.get(record.item_id) as FindItem
		if is_instance_valid(find) and find == dragged_find:
			return
		if is_instance_valid(find) and find.get_parent() == compartment and (automatic or find.collision_layer != 0):
			_take_find(find, bin, compartment, automatic)
		elif automatic:
			_reject_automatic(luggage, "The arm could not locate a flagged find")
		return
	if automatic:
		_automatic_bag = null
		cleared.emit(luggage)
	elif luggage == _line_bag and not luggage.has_meta(&"manual_review"):
		if player_node != null and player_node.call("is_inspecting") and player_node.get("_inspection_item") == luggage:
			return
		_line_bag = null
		cleared.emit(luggage)
	elif not luggage.is_empty_for_archive() and not luggage.is_cleared_by_arm():
		luggage.mark_arm_cleared()


func _get_dragged_find_item(player_node: Node) -> FindItem:
	if player_node == null:
		return null
	var interaction: Node = player_node.get("interaction") as Node
	if interaction == null:
		return null
	var inspector: Node = interaction.get("inspector_component") as Node
	if inspector == null:
		return null
	return inspector.call("get_grabbed_find_item") as FindItem


func _take_find(find: FindItem, bin: FindItem, compartment: BaggageCompartment, automatic: bool) -> void:
	_working = true
	var active_gripper: Marker3D = _auto_gripper if automatic else _gripper
	var arm_anim: AnimationPlayer = confiscator.get_node_or_null("%MachineAnimation") as AnimationPlayer
	var anim_speed: float = 0.72 if _overdrive else 0.62
	if arm_anim != null:
		arm_anim.speed_scale = anim_speed
	confiscator.run_cycle()
	# Phase 1: Wait for the mechanical arm to swing over the open suitcase before grabbing the item.
	var reach_delay: float = 0.11 / anim_speed
	await get_tree().create_timer(reach_delay).timeout
	if not is_instance_valid(find) or find.is_queued_for_deletion():
		_working = false
		return
	find.pick_up(active_gripper)
	find.cancel_pickup_tween()
	var dock: Marker3D = workbench.get("bin_dock") as Marker3D
	var red_tube: SortingTube = _auto_red_tube if automatic else (workbench.call("get_red_sorting_tube") as SortingTube if workbench.has_method("get_red_sorting_tube") else null)
	var destination: Vector3 = red_tube.global_position if is_instance_valid(red_tube) else (dock.global_position if automatic else bin.global_position)
	# Phase 2: Lift out of the suitcase in sync with the claw clamping, then swing smoothly over the Red Tube.
	var lift_duration: float = 0.10 / anim_speed
	var swing_duration: float = 0.18 / anim_speed
	var transit: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	transit.tween_property(find, "global_position", active_gripper.global_position, lift_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	transit.tween_property(find, "global_position", destination + Vector3.UP * 0.28, swing_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await transit.finished
	if not is_instance_valid(find) or find.is_queued_for_deletion():
		_working = false
		return
	if is_instance_valid(red_tube):
		red_tube.suck_item(find)
	elif is_instance_valid(bin) and (automatic or bin.get_parent() == dock):
		bin.call("accept_automatic_deposit", find, automatic)
	elif is_instance_valid(compartment):
		compartment.put_item_inside(find)
	else:
		find.place(find.global_transform)
	# Brief mechanical settle beat before releasing the cleared case to the return rollers.
	await get_tree().create_timer(0.14).timeout
	_working = false
