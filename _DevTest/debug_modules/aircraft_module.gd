extends Node

## Sets the AN-225 state and cargo capacity for test runs with adaptive background spawning.

@export_group("State")
## Moves the aircraft onto the apron and makes it visible on launch.
@export var reveal: bool = false
## Lowers the rear ramp to its open pose right away.
@export var ramp_open: bool = false
## Starts the looping engine idle ambience.
@export var engine_idle: bool = false

@export_group("Cargo")
## Maximum luggage pieces inside the AN-225 cargo hold (0..5000).
@export_range(0, 5000, 1) var max_aircraft_baggage: int = 15

## True while measuring baseline FPS before background cargo generation.
var is_measuring_fps: bool = false
## True while adaptive background cargo generation is running.
var is_spawning_background: bool = false
## Number of luggage items currently instantiated in the hold.
var current_hold_count: int = 15
## Allows testing the background coroutine even in headless test runs.
var force_adaptive_spawn: bool = false

var _spawning_started: bool = false

## Backwards-compatibility alias for hold_bag_count.
var hold_bag_count: int:
	get:
		return max_aircraft_baggage
	set(value):
		max_aircraft_baggage = value


func prepare(_main: Node) -> void:
	pass


func apply(main: Node) -> void:
	_apply_cargo(main)
	if not (reveal or ramp_open or engine_idle):
		return
	var aircraft: An225Mriya = main.get_node("Aircraft")
	aircraft.reveal()
	if ramp_open:
		aircraft.open_ramp()
		var animation: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
		animation.seek(animation.current_animation_length, true)
	if engine_idle:
		aircraft.start_engine_idle()


func _apply_cargo(main: Node) -> void:
	if _spawning_started:
		return

	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var bags: Array[Node] = hold.get_children()

	# Ensure all existing hold bags have active luggage collision and frozen stability
	for bag: Node in bags:
		if bag is RigidBody3D:
			var rb: RigidBody3D = bag as RigidBody3D
			rb.freeze = true
			rb.collision_layer = 2
			rb.collision_mask = 7

	current_hold_count = bags.size()

	if bags.size() == max_aircraft_baggage:
		return

	if bags.size() > max_aircraft_baggage:
		for index: int in range(max_aircraft_baggage, bags.size()):
			var bag: Node = bags[index]
			hold.remove_child(bag)
			bag.queue_free()
		current_hold_count = max_aircraft_baggage
	elif bags.size() < max_aircraft_baggage and bags.size() > 0:
		var needed: int = max_aircraft_baggage - bags.size()
		if DisplayServer.get_name().to_lower().contains("headless") and not force_adaptive_spawn:
			# Headless mode (automated tests): spawn immediately without frame waiting
			_spawn_all_immediate(hold, bags, needed)
			current_hold_count = max_aircraft_baggage
		else:
			# Interactive gameplay mode: measure baseline FPS and adaptively spawn in background
			_spawning_started = true
			is_measuring_fps = true
			_spawn_adaptive_coroutine(main, hold, bags, needed)


func _spawn_all_immediate(hold: Node3D, template_bags: Array[Node], needed: int) -> void:
	var template_count: int = template_bags.size()
	for i: int in range(needed):
		_spawn_one_bag(hold, template_bags, template_count, i)


func _spawn_adaptive_coroutine(main: Node, hold: Node3D, template_bags: Array[Node], needed: int) -> void:
	var template_count: int = template_bags.size()
	if template_count == 0:
		is_measuring_fps = false
		is_spawning_background = false
		return

	# --- PHASE 1: Measure baseline FPS during the first ~1.5 seconds (90 frames) ---
	is_measuring_fps = true
	var measure_frames: int = 20 if force_adaptive_spawn else 90
	var fps_samples: Array[float] = []
	for _i: int in range(measure_frames):
		if not is_instance_valid(main) or not main.is_inside_tree() or not is_instance_valid(hold):
			is_measuring_fps = false
			is_spawning_background = false
			return
		await main.get_tree().process_frame
		var fps: float = Engine.get_frames_per_second()
		if fps > 5.0:
			fps_samples.append(fps)

	var baseline_fps: float = 60.0
	if not fps_samples.is_empty():
		var total: float = 0.0
		for f: float in fps_samples:
			total += f
		baseline_fps = total / float(fps_samples.size())
	baseline_fps = clampf(baseline_fps, 30.0, 300.0)
	var min_acceptable_fps: float = baseline_fps * 0.85

	is_measuring_fps = false
	is_spawning_background = true

	# --- PHASE 2: Dynamic time-budgeted background spawning ---
	var current_extra: int = 0
	var base_budget_usec: int = 2500 # 2.5 ms base budget per frame

	while current_extra < needed:
		if not is_instance_valid(main) or not main.is_inside_tree() or not is_instance_valid(hold):
			break

		var current_fps: float = Engine.get_frames_per_second()
		var budget_usec: int = base_budget_usec

		if current_fps < min_acceptable_fps and current_fps > 5.0:
			# FPS dropped: throttle down budget
			budget_usec = 800
			if current_fps < min_acceptable_fps * 0.8:
				# Heavy drop: yield an entire frame without spawning
				await main.get_tree().process_frame
				continue
		elif current_fps > baseline_fps * 0.98:
			# Healthy FPS: slightly expand budget
			budget_usec = 3500

		var start_time_usec: int = Time.get_ticks_usec()
		while (Time.get_ticks_usec() - start_time_usec) < budget_usec and current_extra < needed:
			_spawn_one_bag(hold, template_bags, template_count, current_extra)
			current_extra += 1
			current_hold_count = template_bags.size() + current_extra

		await main.get_tree().process_frame

	is_spawning_background = false
	current_hold_count = max_aircraft_baggage


func _spawn_one_bag(hold: Node3D, template_bags: Array[Node], template_count: int, index: int) -> void:
	var template: Node3D = template_bags[index % template_count] as Node3D
	var clone: RigidBody3D = template.duplicate() as RigidBody3D
	clone.freeze = true
	clone.collision_layer = 2
	clone.collision_mask = 7

	if clone is PileBag:
		var pb: PileBag = clone as PileBag
		pb.bag_color = Color.WHITE
		pb.sticker_index = -1
		pb.tag_index = -1

	clone.transform = _get_cargo_slot_transform(index)
	hold.add_child(clone)


func _get_cargo_slot_transform(index: int) -> Transform3D:
	var side_x_columns: Array[float] = [-1.45, -0.90, 0.90, 1.45]
	var center_x_columns: Array[float] = [-0.35, 0.35]
	var z_min: float = -23.5
	var step_z: float = 0.65
	var rows_count: int = 28
	var side_layer_capacity: int = side_x_columns.size() * rows_count # 112
	var side_total_capacity: int = side_layer_capacity * 10            # 1120

	var cur_x: float = 0.0
	var cur_y: float = 5.02
	var cur_z: float = 0.0

	if index < side_total_capacity:
		var layer: int = index / side_layer_capacity
		var in_layer: int = index % side_layer_capacity
		var row: int = in_layer / side_x_columns.size()
		var col: int = in_layer % side_x_columns.size()
		cur_x = side_x_columns[col]
		cur_z = z_min + float(row) * step_z
		cur_y = 5.02 + float(layer) * 0.32
	else:
		var overflow_idx: int = index - side_total_capacity
		var overflow_layer_cap: int = center_x_columns.size() * rows_count # 56
		var layer: int = overflow_idx / overflow_layer_cap
		var in_layer: int = overflow_idx % overflow_layer_cap
		var row: int = in_layer / center_x_columns.size()
		var col: int = in_layer % center_x_columns.size()
		cur_x = center_x_columns[col]
		cur_z = z_min + float(row) * step_z
		cur_y = 5.02 + float(layer) * 0.32
		if cur_y > 8.5:
			cur_y = 5.02 + randf_range(0.1, 3.2)
			cur_x = randf_range(-1.45, 1.45)
			cur_z = randf_range(-23.5, -5.8)

	var pos: Vector3 = Vector3(
		cur_x + randf_range(-0.02, 0.02),
		cur_y,
		cur_z + randf_range(-0.02, 0.02)
	)
	var rot: Basis = Basis(Vector3.UP, randf_range(-0.06, 0.06))
	return Transform3D(rot, pos)


func describe() -> String:
	var status_str: String = "на перроне" if (reveal or ramp_open or engine_idle) else "за кадром"
	var count_str: String = ""
	if is_measuring_fps:
		count_str = "груз %d шт. (заспавнено %d из %d, замер FPS: %.0f...)" % [
			max_aircraft_baggage, current_hold_count, max_aircraft_baggage, Engine.get_frames_per_second()
		]
	elif is_spawning_background:
		count_str = "груз %d шт. (заспавнено %d из %d, фоновый спавн, %.0f FPS)" % [
			max_aircraft_baggage, current_hold_count, max_aircraft_baggage, Engine.get_frames_per_second()
		]
	else:
		count_str = "груз %d шт. (заспавнено %d из %d)" % [
			max_aircraft_baggage, current_hold_count, max_aircraft_baggage
		]

	var parts: PackedStringArray = ["Самолёт: %s, %s" % [status_str, count_str]]
	if ramp_open:
		parts.append("трап открыт")
	if engine_idle:
		parts.append("двигатели")
	return ", ".join(parts)
