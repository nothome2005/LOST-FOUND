class_name CockpitDoor
extends StaticBody3D

## Interactive bulkhead door at the front of the AN-225 cargo hold leading to the flight deck.

signal escape_requested

@export_group("Prompts")
## Display name shown in the HUD context panel.
@export var door_name: String = "Flight Deck Bulkhead"
## Action prompt while the 5-minute boarding window is still active.
@export var active_prompt: String = "E  ·  Board Flight Deck"
## Action prompt after the flight crew has left the cockpit.
@export var expired_prompt: String = "Sealed  ·  Crew Off Duty"
## Speech line shown if the player tries the door after the window expires.
@export var expired_speech: String = "The pilots already headed to the terminal canteen. Guess I'm stuck sorting."

@onready var _latch_audio: AudioStreamPlayer3D = get_node_or_null("LatchAudio") as AudioStreamPlayer3D
@onready var _contour_highlight: MeshInstance3D = get_node_or_null("%ContourHighlight") as MeshInstance3D

## True during the escape window right after aircraft arrival.
var escape_available: bool = false:
	set(value):
		escape_available = value
		_update_contour_visibility()
var _triggered: bool = false


func _ready() -> void:
	add_to_group(&"door")
	add_to_group(&"door_leaf")
	for child: Node in find_children("*", "CollisionShape3D", true, false):
		child.add_to_group(&"door_leaf")
	_update_contour_visibility()


func get_door_name() -> String:
	return door_name


func get_door_prompt() -> String:
	if _triggered:
		return "Boarding..."
	return active_prompt if escape_available else expired_prompt


func toggle_door() -> void:
	if _triggered:
		return
	if _latch_audio != null:
		_latch_audio.play()
	if escape_available:
		_triggered = true
		_update_contour_visibility()
		escape_requested.emit()
	else:
		get_tree().call_group(&"hud", &"show_speech", expired_speech)


func _update_contour_visibility() -> void:
	if _contour_highlight != null:
		_contour_highlight.visible = escape_available and not _triggered
