extends Node

## Places the player at a chosen spot for the run.

@export var spawn_position: Vector3 = Vector3(0.0, 0.05, 4.5)
## Yaw in degrees; -90 looks east toward the apron gate.
@export_range(-180.0, 180.0, 1.0, "degrees") var yaw: float = 0.0


func apply(main: Node) -> void:
	var player: CharacterBody3D = main.get_node("Player")
	player.global_position = spawn_position
	player.rotation.y = deg_to_rad(yaw)
	player.velocity = Vector3.ZERO


func describe() -> String:
	return "Player: (%.1f, %.1f, %.1f), %.0f°" % [spawn_position.x, spawn_position.y, spawn_position.z, yaw]
