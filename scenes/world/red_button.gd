class_name RedButton
extends Node3D

## Wall-mounted industrial button to trigger archive lift descent.
## Integrates with player interaction system via "door" group and "door_leaf" collider.

# 1. Signals
signal activated

# 2. Exported parameters
@export_group("Prompts")
## Name shown in HUD
@export var button_name: String = "Archive Lift Button"
## Prompt in idle state
@export var prompt_idle: String = "E  ·  Start Lift"
## Prompt while lift is operating
@export var prompt_busy: String = "Archive in motion"
## Prompt when player is inside the cage
@export var prompt_locked: String = "Cannot activate from inside cage"

@export_group("Audio")
## Click sound on button press
@export var click_audio: AudioStreamPlayer3D

# 3. @onready node references
@onready var animation_player: AnimationPlayer = %AnimationPlayer
@onready var indicator_light: OmniLight3D = %IndicatorLight

# 4. State variables
var is_busy: bool = false
var is_locked_by_cage: bool = false


func _ready() -> void:
	add_to_group("door")
	_update_indicator()


## Returns display name for interaction HUD.
func get_door_name() -> String:
	return button_name


## Returns action prompt for interaction HUD.
func get_door_prompt() -> String:
	if is_busy:
		return prompt_busy
	if is_locked_by_cage:
		return prompt_locked
	return prompt_idle


## Called by player interaction system on interact key press.
func toggle_door() -> void:
	interact()


## Triggers button press and notifies listeners.
func interact() -> void:
	if is_busy or is_locked_by_cage:
		return
	if click_audio != null:
		click_audio.play()
	if animation_player != null and animation_player.has_animation(&"press"):
		animation_player.play(&"press")
	activated.emit()


## Sets button busy status (while lift completes its cycle).
func set_busy(busy: bool) -> void:
	is_busy = busy
	_update_indicator()


## Locks the button while the player is inside the archive cage.
func set_locked_by_cage(locked: bool) -> void:
	if is_locked_by_cage == locked:
		return
	is_locked_by_cage = locked
	_update_indicator()


func _update_indicator() -> void:
	if indicator_light != null:
		if is_busy:
			indicator_light.light_color = Color(0.95, 0.2, 0.1) # Red-orange while moving
		elif is_locked_by_cage:
			indicator_light.light_color = Color(0.95, 0.5, 0.1) # Amber (safety lockout)
		else:
			indicator_light.light_color = Color(0.2, 0.95, 0.3) # Green when idle
