class_name An225Mriya
extends Node3D

## Opens the rear cargo ramp and runs the ground-idle engine ambience.

## The aircraft has arrived and its ramp has finished lowering.
signal cargo_ready
## All cargo slots inside the hold have been completely excavated.
signal hold_cleared
## The player boarded the flight deck within the post-arrival escape window.
signal cockpit_escape_triggered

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

@export_group("Approach")
## Starting offset relative to landing_position when sweeping in on final approach.
@export var approach_start_offset: Vector3 = Vector3(-120.0, 24.0, -4.0)
## Touchdown point offset relative to landing_position prior to braking rollout.
@export var touchdown_offset: Vector3 = Vector3(-24.0, 0.0, 0.0)
## Nose-up pitch flare angle at main-gear touchdown.
@export_range(0.0, 12.0, 0.5, "suffix:deg") var flare_pitch_deg: float = 5.5

@export_group("Endings")
## Time window after arrival during which the cockpit bulkhead door can trigger the stowaway ending.
@export_range(5.0, 600.0, 5.0, "suffix:s") var cockpit_escape_window: float = 300.0

@onready var _animation: AnimationPlayer = %AnimationPlayer
@onready var _engine_audio: AudioStreamPlayer3D = %EngineAudio
@onready var _hydraulic_audio: AudioStreamPlayer3D = %HydraulicAudio
@onready var _landing_light: SpotLight3D = %LandingLight
@onready var _beacon_light: OmniLight3D = %AntiCollisionBeacon
@onready var _cockpit_door: CockpitDoor = get_node_or_null("%CockpitDoor") as CockpitDoor
@onready var _cockpit_escape_timer: Timer = get_node_or_null("%CockpitEscapeTimer") as Timer
@onready var cargo_hold: Node3D = %CargoHoldBags
@onready var cargo_exit: Marker3D = %CargoExit
@onready var ramp_foot: Marker3D = %RampFoot
@onready var _shipment_row: Marker3D = %ShipmentRow

## True while the ramp is lowered onto the apron.
var is_ramp_open: bool = false
## True once the ramp finishes lowering and is ready for unloading.
var cargo_accessible: bool = false

var _base_rotation: Vector3 = Vector3.ZERO
var _approach_tween: Tween
var _beacon_tween: Tween
var _hold_cleared: bool = false
var _cockpit_escape_used: bool = false


func _ready() -> void:
	_base_rotation = rotation
	var volume: CargoVolume = get_node_or_null("CargoHoldBags/CargoVolume") as CargoVolume
	if volume != null and not volume.volume_emptied.is_connected(_on_cargo_volume_emptied):
		volume.volume_emptied.connect(_on_cargo_volume_emptied)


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
	rotation = _base_rotation
	show()


## Flies the AN-225 over the hangar, flares for touchdown, and brakes cleanly into landing_position.
func animate_landing(approach_time: float, rollout_time: float) -> void:
	if _approach_tween != null:
		_approach_tween.kill()
	if _beacon_tween != null:
		_beacon_tween.kill()

	var start_pos: Vector3 = landing_position + approach_start_offset
	var pass_pos: Vector3 = landing_position + Vector3(touchdown_offset.x - 38.0, 9.5, approach_start_offset.z * 0.25)
	var touchdown_pos: Vector3 = landing_position + touchdown_offset
	var flare_x: float = -deg_to_rad(flare_pitch_deg)
	var dive_x: float = deg_to_rad(2.5)
	var overhead_t: float = approach_time * 0.45
	var flare_t: float = maxf(approach_time - overhead_t, 0.1)
	var settle_t: float = clampf(rollout_time * 0.28, 0.12, 1.4)
	var roll_t: float = maxf(rollout_time - settle_t, 0.15)

	global_position = start_pos
	rotation = _base_rotation + Vector3(dive_x, 0.0, 0.045)
	show()
	_start_approach_lights(approach_time + rollout_time)

	_approach_tween = create_tween()
	# Phase 1a: Overfly the hangar roof high and slightly banked.
	_approach_tween.set_parallel(true)
	_approach_tween.tween_property(self, "global_position", pass_pos, overhead_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_approach_tween.tween_property(self, "rotation", _base_rotation + Vector3(0.0, 0.0, 0.0), overhead_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Phase 1b: Nose-high flare down past the east yard fence to main-gear touchdown.
	_approach_tween.set_parallel(false)
	_approach_tween.tween_interval(0.0)
	_approach_tween.set_parallel(true)
	_approach_tween.tween_property(self, "global_position", touchdown_pos, flare_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_approach_tween.tween_property(self, "rotation:x", _base_rotation.x + flare_x, flare_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Phase 2a: Main gear compresses (-0.22m), pitches nose onto front strut during initial braking.
	_approach_tween.set_parallel(false)
	_approach_tween.tween_interval(0.0)
	_approach_tween.set_parallel(true)
	_approach_tween.tween_property(self, "global_position", touchdown_pos.lerp(landing_position, 0.35) + Vector3(0.0, -0.22, 0.0), settle_t * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_approach_tween.tween_property(self, "rotation:x", _base_rotation.x + deg_to_rad(1.4), settle_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	# Phase 2b: Rebound to parked stance while decelerating smoothly onto landing_position.
	_approach_tween.set_parallel(false)
	_approach_tween.tween_interval(0.0)
	_approach_tween.set_parallel(true)
	_approach_tween.tween_property(self, "global_position", landing_position, roll_t + settle_t * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_approach_tween.tween_property(self, "rotation", _base_rotation, roll_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_approach_tween.set_parallel(false)
	_approach_tween.tween_callback(reset_approach_lights)


## Extinguishes approach headlights and anti-collision beacon once parked.
func reset_approach_lights() -> void:
	if _beacon_tween != null:
		_beacon_tween.kill()
		_beacon_tween = null
	if is_instance_valid(_landing_light):
		_landing_light.light_energy = 0.0
		_landing_light.visible = false
	if is_instance_valid(_beacon_light):
		_beacon_light.light_energy = 0.0
		_beacon_light.visible = false


## Snaps the aircraft safely into its parked transform and clears landing visuals.
func finish_parking() -> void:
	if _approach_tween != null:
		_approach_tween.kill()
		_approach_tween = null
	reveal()
	reset_approach_lights()


func _start_approach_lights(total_duration: float) -> void:
	if is_instance_valid(_landing_light):
		_landing_light.visible = true
		_landing_light.light_energy = 0.0
		var light_tw: Tween = create_tween()
		light_tw.tween_property(_landing_light, "light_energy", 26.0, minf(1.8, total_duration * 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		light_tw.tween_interval(maxf(total_duration * 0.58 - 1.2, 0.1))
		light_tw.tween_property(_landing_light, "light_energy", 0.0, maxf(total_duration * 0.17, 0.3)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_beacon_light):
		_beacon_light.visible = true
		_beacon_light.light_energy = 0.0
		_beacon_tween = create_tween().set_loops(maxi(int(ceili(total_duration / 0.85)), 2))
		_beacon_tween.tween_property(_beacon_light, "light_energy", 8.5, 0.06).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_beacon_tween.tween_property(_beacon_light, "light_energy", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_beacon_tween.tween_interval(0.55)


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


## Reports whether a world-space point lies inside the aircraft cargo hold.
func is_point_in_hold(world_pos: Vector3) -> bool:
	var local: Vector3 = to_local(world_pos)
	return absf(local.x) <= 3.1 and local.y >= 4.4 and local.y <= 9.8 and local.z >= -25.6 and local.z <= -1.2


## Reports whether a world-space point lies on the lowered rear cargo ramp.
func is_point_on_ramp(world_pos: Vector3) -> bool:
	var local: Vector3 = to_local(world_pos)
	return absf(local.x) <= 3.1 and local.y >= 0.6 and local.y <= 6.2 and local.z < -25.0 and local.z >= -38.5


## Finds a physical bag in the regular cargo hold, loose touched bags in the hold, or the exposed shell.
func nearest_cargo() -> BaggageBase:
	if not cargo_accessible:
		return null
	var exit_pos: Vector3 = cargo_exit.global_position
	var loose_nearest: BaggageBase = _nearest_loose_hold_bag(exit_pos)
	if loose_nearest != null:
		return loose_nearest

	var nearest: BaggageBase
	var closest: float = INF
	for child: Node in cargo_hold.get_children():
		var bag: BaggageBase = child as BaggageBase
		if child is CargoVolume:
			bag = (child as CargoVolume).nearest_exposed_bag(exit_pos)
		if not _is_valid_cargo_bag(bag):
			continue
		var distance: float = exit_pos.distance_squared_to(bag.global_position)
		if distance < closest:
			closest = distance
			nearest = bag
	return nearest


func _nearest_loose_hold_bag(origin: Vector3) -> BaggageBase:
	var nearest: BaggageBase
	var closest: float = INF
	var tree: SceneTree = get_tree()
	if tree != null:
		var push_carts: Array[Node] = tree.get_nodes_in_group(&"push_cart")
		for node: Node in tree.get_nodes_in_group(&"luggage"):
			var bag: BaggageBase = node as BaggageBase
			if not _is_valid_cargo_bag(bag) or bag.freeze or bag.has_meta(&"cargo_coord"):
				continue
			if not is_point_in_hold(bag.global_position):
				continue
			if _is_bag_on_cart(bag, push_carts):
				continue
			var distance: float = origin.distance_squared_to(bag.global_position)
			if distance < closest:
				closest = distance
				nearest = bag
		if nearest == null:
			var optimizer: Node = tree.get_first_node_in_group(&"world_baggage_optimizer")
			if optimizer != null and optimizer.has_method(&"claim_nearest_record_in_hold"):
				return optimizer.call(&"claim_nearest_record_in_hold", self, origin) as BaggageBase
	return nearest


func _is_bag_on_cart(bag: BaggageBase, push_carts: Array[Node]) -> bool:
	var cursor: Node = bag.get_parent()
	while is_instance_valid(cursor):
		if cursor.is_in_group(&"luggage_cart") or cursor.is_in_group(&"push_cart"):
			return true
		cursor = cursor.get_parent()
	for cart: Node in push_carts:
		if is_instance_valid(cart) and cart.has_method(&"is_bag_on_cart") and bool(cart.call(&"is_bag_on_cart", bag)):
			return true
	return false


func _is_valid_cargo_bag(bag: BaggageBase) -> bool:
	if not is_instance_valid(bag) or bag.is_queued_for_deletion() or not bag.visible or bag.collision_layer == 0:
		return false
	if bag.get_collision_layer_value(BaggageBase.PILE_DECOR_LAYER) or not bag.can_pick_up():
		return false
	if bag.inspection_view != null or bag.has_meta(&"automation_handled") or bag.has_meta(&"archive_in_transit"):
		return false
	if bag.freeze and bag.freeze_mode == RigidBody3D.FREEZE_MODE_KINEMATIC:
		return false
	return true


## Restocks the regular hold when its current consignment has been unloaded.
func replenish_hold() -> void:
	if _hold_cleared or not cargo_accessible or shipment_scenes.is_empty():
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


## Opens the 5-minute window to board the cockpit bulkhead right after arrival.
func start_cockpit_escape_window() -> void:
	if _cockpit_escape_used:
		return
	if _cockpit_door != null:
		_cockpit_door.escape_available = true
	if _cockpit_escape_timer != null:
		_cockpit_escape_timer.start(cockpit_escape_window)


## Reports whether the secret cockpit bulkhead escape is currently open.
func is_cockpit_escape_available() -> bool:
	return _cockpit_door != null and _cockpit_door.escape_available and not _cockpit_escape_used


## Reports whether all cargo slots inside the aircraft hold have been cleared.
func is_hold_cleared() -> bool:
	return _hold_cleared


## Accelerates the empty aircraft down the runway and lifts off into the sky.
func animate_takeoff(rollout_time: float = 4.2, climb_time: float = 5.5) -> void:
	if _approach_tween != null:
		_approach_tween.kill()
	if _beacon_tween != null:
		_beacon_tween.kill()
	_start_approach_lights(rollout_time + climb_time)
	if is_instance_valid(_engine_audio):
		if not _engine_audio.playing:
			_engine_audio.play()
		var eng_tw: Tween = create_tween().set_parallel(true)
		eng_tw.tween_property(_engine_audio, "volume_db", 2.0, rollout_time * 0.7)
		eng_tw.tween_property(_engine_audio, "pitch_scale", 1.24, rollout_time)

	var rotate_pos: Vector3 = global_position + Vector3(82.0, 0.0, 0.0)
	var liftoff_pos: Vector3 = rotate_pos + Vector3(135.0, 44.0, -8.0)
	var climb_pitch: float = _base_rotation.x - deg_to_rad(11.5)

	_approach_tween = create_tween()
	_approach_tween.tween_property(self, "global_position", rotate_pos, rollout_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_approach_tween.set_parallel(true)
	_approach_tween.tween_property(self, "global_position", liftoff_pos, climb_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_approach_tween.tween_property(self, "rotation:x", climb_pitch, climb_time * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_approach_tween.tween_property(self, "rotation:z", _base_rotation.z - deg_to_rad(4.5), climb_time * 0.65).set_delay(climb_time * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_cargo_volume_emptied() -> void:
	if _hold_cleared:
		return
	_hold_cleared = true
	hold_cleared.emit()


func _on_cockpit_escape_requested() -> void:
	if _cockpit_escape_used:
		return
	_cockpit_escape_used = true
	if _cockpit_escape_timer != null:
		_cockpit_escape_timer.stop()
	cockpit_escape_triggered.emit()


func _on_cockpit_escape_expired() -> void:
	if _cockpit_door != null:
		_cockpit_door.escape_available = false
