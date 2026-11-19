extends Node

## Captures the pause folder in small windows to prove the layout never clips.

const MAIN_SCENE: PackedScene = preload("res://scenes/world/main.tscn")
const SHOT_DIR: String = "res://_DevTest/screenshots/"
const SIZES: Array[Vector2i] = [Vector2i(1024, 640), Vector2i(1280, 600)]


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var world: Node3D = MAIN_SCENE.instantiate()
	add_child(world)
	await _wait_frames(30)
	for size: Vector2i in SIZES:
		DisplayServer.window_set_size(size)
		await _wait_frames(10)
		world.call("set_paused", true)
		await _wait_frames(22)
		await _capture("pause_small_%dx%d" % [size.x, size.y])
		world.call("set_paused", false)
		await _wait_frames(6)
	print("SMALL WINDOW SCREENSHOTS COMPLETE")
	get_tree().quit()


func _wait_frames(count: int) -> void:
	for index: int in range(count):
		await get_tree().process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURE: " + filename)
