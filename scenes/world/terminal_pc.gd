class_name TerminalPC
extends StaticBody3D

## Interactive shift management and directive terminal PC in the hangar.
## Integrates with interaction system via door/door_leaf interface.

@export var prompt_name: String = "Shift Supervisor Workstation"
@export var prompt_action: String = "E  ·  Log into System"

@onready var ui: TerminalPCUI = %TerminalPCUI

func _ready() -> void:
	add_to_group("door")
	add_to_group("door_leaf")
	# Tag child collision shapes with door_leaf for player raycast detection
	for child in find_children("*", "CollisionShape3D", true, false):
		child.add_to_group("door_leaf")
	if ui != null:
		ui.closed.connect(_on_ui_closed)
	_setup_screen_glow()

func _setup_screen_glow() -> void:
	var mon_mesh = find_child("MonitorMesh", true, false) as MeshInstance3D
	if mon_mesh != null:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.04, 0.16, 0.08)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.9, 0.45)
		mat.emission_energy_multiplier = 1.4
		mat.roughness = 0.2
		mon_mesh.set_surface_override_material(3, mat)

## Display name shown in HUD
func get_door_name() -> String:
	return prompt_name

## Action prompt in HUD
func get_door_prompt() -> String:
	return prompt_action

## Called on interact key press
func toggle_door() -> void:
	interact()

func interact() -> void:
	if ui != null:
		ui.open()

func _on_ui_closed() -> void:
	pass
