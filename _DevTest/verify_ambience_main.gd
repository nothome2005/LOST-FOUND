extends Node

## Drives the real world scene to confirm the outdoor garden ambience
## follows the player across the hangar interior zone.

const MAIN_SCENE: PackedScene = preload("res://scenes/world/main.tscn")

var _failures: int = 0


func _ready() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var world: Node = MAIN_SCENE.instantiate()
	add_child(world)
	var ambience: OutdoorAmbience = world.get_node("OutdoorAmbience") as OutdoorAmbience
	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	await get_tree().create_timer(0.4).timeout
	_check(ambience.playing, "the garden plays together with the world")
	_check(is_equal_approx(ambience.volume_db, ambience.indoor_volume_db),
			"the garden starts muffled while the player stands in the hangar")
	player.global_position = Vector3(24.0, 1.0, 18.0)
	await get_tree().create_timer(ambience.transition_duration + 0.5).timeout
	_check(is_equal_approx(ambience.volume_db, ambience.outdoor_volume_db),
			"stepping into the yard brings the garden to full level")
	player.global_position = Vector3(0.0, 0.2, 0.0)
	await get_tree().create_timer(ambience.transition_duration + 0.5).timeout
	_check(is_equal_approx(ambience.volume_db, ambience.indoor_volume_db),
			"returning under the roof muffles the garden again")
	print("AMBIENCE MAIN RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK   ", message)
	else:
		_failures += 1
		push_error("FAIL " + message)
