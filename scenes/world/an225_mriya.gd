class_name An225Mriya
extends Node3D

## Opens the rear cargo ramp and runs the ground-idle engine ambience.

## The aircraft has arrived and its ramp has finished lowering.
signal cargo_ready

## World position the aircraft occupies once it lands.
@export var landing_position: Vector3 = Vector3(78, 0, 8)
## Authored baggage variants carried in later consignments.
@export var shipment_scenes: Array[PackedScene]
## Number of bags delivered to the hold in a new consignment.
@export_range(1, 4, 1) var shipment_size: int = 4
## Center-to-center spacing for the incoming bags across the cargo bay.
@export_range(0.5, 1.5, 0.05, "suffix:m") var shipment_spacing: float = 0.9

@export_group("Cargo Hold")
## Maximum luggage pieces inside the initial CargoVolume hold (0 = empty, 5000 = full 7x12x60 hold).
@export_range(0, 5040, 1) var max_aircraft_baggage: int = 5000

@onready var _animation: AnimationPlayer = %AnimationPlayer
@onready var _engine_audio: AudioStreamPlayer3D = %EngineAudio
@onready var _hydraulic_audio: AudioStreamPlayer3D = %HydraulicAudio
@onready var cargo_hold: Node3D = %CargoHoldBags
@onready var cargo_exit: Marker3D = %CargoExit
@onready var ramp_foot: Marker3D = %RampFoot
@onready var _shipment_row: Marker3D = %ShipmentRow

## True while the ramp is lowered onto the apron.
var is_ramp_open: bool = false
## True once the ramp finishes lowering and is ready for unloading.
var cargo_accessible: bool = false


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return
	var volume: CargoVolume = get_node_or_null("CargoHoldBags/CargoVolume") as CargoVolume
	if volume == null:
		return
	if max_aircraft_baggage <= 0:
		volume.get_parent().remove_child(volume)
		volume.queue_free()
		return
	var per_layer: int = maxi(volume.dimensions.x * volume.dimensions.y, 1)
	volume.dimensions.z = clampi(ceili(float(max_aircraft_baggage) / float(per_layer)), 1, 60)


## Moves the aircraft into its landing spot and reveals it.
func reveal() -> void:
	global_position = landing_position
	show()


## Lowers the ramp and plays the hydraulic pump.
func open_ramp() -> void:
	if is_ramp_open or _animation.is_playing():
		return
	is_ramp_open = true
	_animation.play("open_ramp")
	_hydraulic_audio.play()


## Raises the ramp back into the tail.
func close_ramp() -> void:
	if not is_ramp_open or _animation.is_playing():
		return
	is_ramp_open = false
	cargo_accessible = false
	_animation.play("close_ramp")
	_hydraulic_audio.play()


## Fades the six-engine idle in for the landing beat and keeps it running outside.
func start_engine_idle() -> void:
	if _engine_audio.playing:
		return
	_engine_audio.volume_db = -38.0
	_engine_audio.play()
	create_tween().tween_property(_engine_audio, "volume_db", -8.0, 2.4)


func _on_ramp_animation_finished(clip: StringName) -> void:
	if clip == &"open_ramp" and visible and is_ramp_open:
		cargo_accessible = true
		cargo_ready.emit()


## Finds a physical bag in the regular cargo hold or the exposed shell.
func nearest_cargo() -> BaggageBase:
	if not cargo_accessible:
		return null
	var nearest: BaggageBase
	var closest: float = INF
	for child: Node in cargo_hold.get_children():
		var bag: BaggageBase = child as BaggageBase
		if child is CargoVolume:
			bag = (child as CargoVolume).nearest_exposed_bag(cargo_exit.global_position)
		if not is_instance_valid(bag) or bag.is_queued_for_deletion() or bag.collision_layer == 0 or not bag.can_pick_up():
			continue
		if bag.inspection_view != null or bag.has_meta(&"automation_handled"):
			continue
		var distance: float = cargo_exit.global_position.distance_squared_to(bag.global_position)
		if distance < closest:
			closest = distance
			nearest = bag
	return nearest


## Restocks the regular hold when its current consignment has been unloaded.
func replenish_hold() -> void:
	if not cargo_accessible or shipment_scenes.is_empty():
		return
	for child: Node in cargo_hold.get_children():
		if child is CargoVolume or (child is BaggageBase and not child.is_queued_for_deletion()):
			return
	for index: int in range(shipment_size):
		var source: PackedScene = shipment_scenes.pick_random()
		var bag: BaggageBase = source.instantiate() as BaggageBase
		var lateral_offset: float = (float(index) - (shipment_size - 1) * 0.5) * shipment_spacing
		bag.shipment_seed = -1
		bag.position = cargo_hold.to_local(_shipment_row.to_global(Vector3(lateral_offset, 0, 0)))
		cargo_hold.add_child(bag)
