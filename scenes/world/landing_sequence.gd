class_name LandingSequence
extends Node

## Locks the exit and reveals the landed AN-225 when the penultimate pile bag is lifted.

signal sequence_finished

@export_group("Scene Links")
@export var bag_root: Node3D
@export var door: HangarDoor
@export var aircraft: An225Mriya
@export var shake: CameraShake
@export var rumble: AudioStreamPlayer
@export var thud: AudioStreamPlayer3D

@export_group("Timing")
## How long the exit stays sealed while the aircraft rolls in.
@export_range(2.0, 20.0, 0.1, "suffix:s") var lock_duration: float = 7.5

@onready var _unlock_timer: Timer = %UnlockTimer

var _picked_ids: Dictionary = {}
var _total_bags: int = 0
var _started: bool = false
var _arrived: bool = false


func _ready() -> void:
	for child: Node in bag_root.get_children():
		if child.is_in_group("luggage"):
			_total_bags += 1
	assert(_total_bags > 1, "LandingSequence needs the hangar baggage pile.")


## Called by the interaction ray before the bag leaves the pile.
func _on_item_picked_up(item: RigidBody3D) -> void:
	if _started or item == null or not bag_root.is_ancestor_of(item):
		return
	var id: int = item.get_instance_id()
	if _picked_ids.has(id):
		return
	_picked_ids[id] = true
	if _picked_ids.size() == _total_bags - 1:
		_start_landing()


func _start_landing() -> void:
	if _started or _arrived:
		return
	_started = true
	door.force_close_and_lock()
	aircraft.reveal()
	aircraft.start_engine_idle()
	thud.play()
	rumble.volume_db = -60.0
	rumble.play()
	var fade: Tween = create_tween()
	fade.tween_property(rumble, "volume_db", -8.0, 1.2)
	fade.tween_interval(3.0)
	fade.tween_property(rumble, "volume_db", -60.0, 2.6)
	fade.tween_callback(rumble.stop)
	shake.add_trauma(0.18)
	var buildup: Tween = create_tween()
	buildup.tween_method(shake.set_sustain, 0.02, 0.45, 2.4)
	_unlock_timer.start(lock_duration)


func _on_unlock_timer_timeout() -> void:
	door.unlock()
	shake.set_sustain(0.0)
	shake.add_trauma(0.28)
	aircraft.open_ramp()


func _finish_arrival() -> void:
	if _arrived:
		return
	_arrived = true
	sequence_finished.emit()
