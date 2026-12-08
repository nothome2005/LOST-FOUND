class_name TerminalPC
extends StaticBody3D

## Non-functional workstation PC prop in the hangar.
## Attempting to interact with it triggers a character line on the HUD.

@export var prompt_name: String = "Workstation PC"
@export var prompt_action: String = "E  ·  Use Computer"
@export var speech_line: String = "I don't know how to use this, I'm not a hacker."


func _ready() -> void:
	add_to_group("door")
	add_to_group("door_leaf")
	for child: Node in find_children("*", "CollisionShape3D", true, false):
		child.add_to_group("door_leaf")


## Display name shown in HUD.
func get_door_name() -> String:
	return prompt_name


## Action prompt in HUD.
func get_door_prompt() -> String:
	return prompt_action


## Called on interact key press.
func toggle_door() -> void:
	interact()


func interact() -> void:
	get_tree().call_group(&"hud", &"show_speech", speech_line)
