class_name ArchiveHatch
extends Node3D

## Floor hatch for the archive descent shaft.
## Controls sliding panels and sound effects on opening and closing.

# 1. Signals
signal opened
signal closed

# 2. Exported parameters
@export_group("Audio")
## Sound of sliding hatch doors
@export var slide_audio: AudioStreamPlayer3D
## Sound of hatch doors sealing/locking
@export var latch_audio: AudioStreamPlayer3D

# 3. @onready node references
@onready var animation_player: AnimationPlayer = %AnimationPlayer
@onready var _door_left_collision: AnimatableBody3D = %DoorLeftCollision
@onready var _door_right_collision: AnimatableBody3D = %DoorRightCollision

# 4. State variables
var is_open: bool = false


func _ready() -> void:
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)


## Returns current hatch state.
func is_hatch_open() -> bool:
	return is_open


## Hides the floor hatch and disables its door leaves when AutomaticReceiver replaces the manual lift.
func set_automatic_override(hidden: bool) -> void:
	visible = not hidden
	for body: AnimatableBody3D in [_door_left_collision, _door_right_collision]:
		if body == null:
			continue
		body.collision_layer = 0 if hidden else 1
		for child: Node in body.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = hidden


## Smoothly opens hatch doors.
func open_hatch() -> void:
	if is_open or (animation_player != null and animation_player.is_playing()):
		return
	is_open = true
	if slide_audio != null:
		slide_audio.play()
	if animation_player != null:
		animation_player.play(&"open")


## Smoothly closes hatch doors.
func close_hatch() -> void:
	if not is_open or (animation_player != null and animation_player.is_playing()):
		return
	is_open = false
	if slide_audio != null:
		slide_audio.play()
	if animation_player != null:
		animation_player.play(&"close")


func _on_animation_finished(anim_name: StringName) -> void:
	if slide_audio != null and slide_audio.playing:
		slide_audio.stop()
	if anim_name == &"open":
		opened.emit()
	elif anim_name == &"close":
		if latch_audio != null:
			latch_audio.play()
		closed.emit()
