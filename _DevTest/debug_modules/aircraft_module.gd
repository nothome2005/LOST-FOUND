extends Node

## Sets the AN-225 state for runs that skip the landing approach.

@export_group("State")
## Moves the aircraft onto the apron and makes it visible on launch.
@export var reveal: bool = false
## Lowers the rear ramp to its open pose right away.
@export var ramp_open: bool = false
## Starts the looping engine idle ambience.
@export var engine_idle: bool = false

@export_group("Cargo")
## Cargo-hold bags left inside the aircraft.
@export_range(0, 15, 1) var hold_bag_count: int = 15


func apply(main: Node) -> void:
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var bags: Array[Node] = hold.get_children()
	for index: int in range(hold_bag_count, bags.size()):
		var bag: Node = bags[index]
		hold.remove_child(bag)
		bag.queue_free()
	if not (reveal or ramp_open or engine_idle):
		return
	aircraft.reveal()
	if ramp_open:
		aircraft.open_ramp()
		var animation: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
		animation.seek(animation.current_animation_length, true)
	if engine_idle:
		aircraft.start_engine_idle()


func describe() -> String:
	if not (reveal or ramp_open or engine_idle):
		return "Самолёт: за кадром"
	var parts: PackedStringArray = ["Самолёт: на перроне"]
	if ramp_open:
		parts.append("трап открыт")
	if engine_idle:
		parts.append("двигатели")
	parts.append("холд %d шт." % hold_bag_count)
	return ", ".join(parts)
