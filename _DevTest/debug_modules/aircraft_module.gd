extends Node

## Sets the AN-225 state and cargo capacity for test runs.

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

## Backwards-compatibility alias for hold_bag_count.
var hold_bag_count: int:
	get:
		return max_aircraft_baggage
	set(value):
		max_aircraft_baggage = value


func prepare(main: Node) -> void:
	_apply_cargo(main)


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

	if bags.size() == max_aircraft_baggage:
		return

	if bags.size() > max_aircraft_baggage:
		for index: int in range(max_aircraft_baggage, bags.size()):
			var bag: Node = bags[index]
			hold.remove_child(bag)
			bag.queue_free()
	elif bags.size() < max_aircraft_baggage and bags.size() > 0:
		var needed: int = max_aircraft_baggage - bags.size()
		var template_count: int = bags.size()

		# Cargo bay layout: side stacks along port and starboard leaving a 1.3m central aisle
		var side_x_columns: Array[float] = [-1.45, -0.90, 0.90, 1.45]
		var center_x_columns: Array[float] = [-0.35, 0.35]
		var z_min: float = -23.5 # Near nose bulkhead
		var z_max: float = -5.8  # Clear of the rear ramp
		var y_min: float = 5.02  # Hold floor surface
		var current_extra: int = 0
		var layer: int = 0

		while current_extra < needed:
			var cur_y: float = y_min + float(layer) * 0.32
			if cur_y > 8.5:
				cur_y = y_min + randf_range(0.05, 3.2)

			# Prefer side bays with a clear central walkway; only overflow to center when stacks are high
			var x_cols: Array[float] = side_x_columns
			if layer >= 10:
				x_cols = side_x_columns + center_x_columns

			var cur_z: float = z_min
			while cur_z <= z_max and current_extra < needed:
				for cur_x: float in x_cols:
					if current_extra >= needed:
						break
					var template: Node3D = bags[current_extra % template_count] as Node3D
					var clone: RigidBody3D = template.duplicate() as RigidBody3D
					clone.freeze = true
					clone.collision_layer = 2
					clone.collision_mask = 7

					if clone is PileBag:
						var pb: PileBag = clone as PileBag
						pb.bag_color = Color.WHITE
						pb.sticker_index = -1
						pb.tag_index = -1

					clone.position = Vector3(
						cur_x + randf_range(-0.02, 0.02),
						cur_y,
						cur_z + randf_range(-0.02, 0.02)
					)
					clone.rotation.y = randf_range(-0.06, 0.06)
					hold.add_child(clone)
					current_extra += 1
				cur_z += 0.65
			layer += 1


func describe() -> String:
	var status_str: String = "на перроне" if (reveal or ramp_open or engine_idle) else "за кадром"
	var parts: PackedStringArray = ["Самолёт: %s, груз %d шт." % [status_str, max_aircraft_baggage]]
	if ramp_open:
		parts.append("трап открыт")
	if engine_idle:
		parts.append("двигатели")
	return ", ".join(parts)
