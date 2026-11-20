extends Node

## Sets the AN-225 state and cargo capacity for test runs with adaptive background spawning.
## For large baggage counts (> 60), utilizes the 3-Tier Dynamic Cargo Shell (CargoVolume)
## to eliminate frame-by-frame background spawning overhead and maintain high FPS.

const CargoVolume = preload("res://scripts/baggage/cargo_volume.gd")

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
## Forces using the 3-Tier Dynamic Cargo Shell even for smaller batch sizes.
@export var use_cargo_shell: bool = false

## True while measuring baseline FPS before background cargo generation.
var is_measuring_fps: bool = false
## True while adaptive background cargo generation is running.
var is_spawning_background: bool = false
## Number of luggage items currently instantiated in the hold.
var current_hold_count: int = 15
## Allows testing the background coroutine even in headless test runs.
var force_adaptive_spawn: bool = false

var _spawning_started: bool = false
var _cargo_volumes: Array[CargoVolume] = []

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

	# Large hold scale (> 60 bags) or explicit shell mode:
	# Use the 3-Tier Dynamic Cargo Shell (CargoVolume) to eliminate background spawning lag.
	if (max_aircraft_baggage > 60 or use_cargo_shell) and not force_adaptive_spawn:
		_apply_dynamic_cargo_shell(hold, bags)
		return

	# Standard direct batch (<= 60 bags):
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
		# Fast immediate placement (taking < 5 ms for <= 60 bags, avoiding any frame drops)
		_spawn_all_immediate(hold, bags, needed)
		current_hold_count = max_aircraft_baggage


## Builds dual-stack (Port and Starboard) 3-Tier Dynamic Cargo Shells with an open central aisle.
func _apply_dynamic_cargo_shell(hold: Node3D, placeholder_bags: Array[Node]) -> void:
	# Clean up placeholder templates
	for bag: Node in placeholder_bags:
		hold.remove_child(bag)
		bag.queue_free()

	_cargo_volumes.clear()

	# Split capacity evenly between Port and Starboard walls
	var bags_per_side: int = ceili(float(max_aircraft_baggage) * 0.5)
	var width_per_side: int = 2
	var height_per_side: int = 6
	var per_layer: int = width_per_side * height_per_side # 12 bags per depth step
	var depth: int = maxi(2, ceili(float(bags_per_side) / float(per_layer)))

	# 1. Port side stack (Left wall, X around -1.15)
	var port_volume: CargoVolume = CargoVolume.new()
	port_volume.name = "CargoVolumePort"
	port_volume.dimensions = Vector3i(width_per_side, height_per_side, depth)
	port_volume.slot_spacing = Vector3(0.55, 0.35, 0.65)
	port_volume.position = Vector3(-1.15, 5.02, -23.5)
	port_volume.active_front_depth = 1
	port_volume.frozen_support_depth = 1
	port_volume.generation_seed = 101

	# 2. Starboard side stack (Right wall, X around +1.15)
	var stbd_volume: CargoVolume = CargoVolume.new()
	stbd_volume.name = "CargoVolumeStarboard"
	stbd_volume.dimensions = Vector3i(width_per_side, height_per_side, depth)
	stbd_volume.slot_spacing = Vector3(0.55, 0.35, 0.65)
	stbd_volume.position = Vector3(1.15, 5.02, -23.5)
	stbd_volume.active_front_depth = 1
	stbd_volume.frozen_support_depth = 1
	stbd_volume.generation_seed = 202

	hold.add_child(port_volume)
	hold.add_child(stbd_volume)

	port_volume.generate_volume()
	stbd_volume.generate_volume()

	_cargo_volumes.append(port_volume)
	_cargo_volumes.append(stbd_volume)

	is_measuring_fps = false
	is_spawning_background = false
	current_hold_count = max_aircraft_baggage


func _spawn_all_immediate(hold: Node3D, template_bags: Array[Node], needed: int) -> void:
	var template_count: int = template_bags.size()
	for i: int in range(needed):
		_spawn_one_bag(hold, template_bags, template_count, i)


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
	if not _cargo_volumes.is_empty():
		var total_manifested: int = 0
		for v: CargoVolume in _cargo_volumes:
			total_manifested += v.get_manifested_node_count()
		count_str = "груз %d шт. (активных нод: %d, 3-Tier Shell, %.0f FPS)" % [
			max_aircraft_baggage, total_manifested, Engine.get_frames_per_second()
		]
	elif is_measuring_fps:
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
