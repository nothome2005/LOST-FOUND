extends Node

## Renders the settings page so its layout can be reviewed as an image.

const MAIN_SCENE: PackedScene = preload("res://scenes/world/main.tscn")
const SHOT_DIR: String = "res://_DevTest/screenshots/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var world: Node3D = MAIN_SCENE.instantiate()
	add_child(world)
	await _wait_frames(45)
	world.call("set_paused", true)
	await _wait_frames(22)
	await _capture("07_pause")
	var hud: CanvasLayer = world.get_node("HUD")
	var menu: SettingsMenu = hud.get_node("%SettingsMenu")
	(hud.get_node("%SettingsButton") as Button).pressed.emit()
	await _wait_frames(16)
	await _capture("settings_menu_audio")
	(menu.get_node("%Tabs") as TabContainer).current_tab = 1
	await _wait_frames(16)
	await _capture("settings_menu_graphics")
	print("SETTINGS SCREENSHOTS COMPLETE")
	get_tree().quit()


func _wait_frames(count: int) -> void:
	for index: int in range(count):
		await get_tree().process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURE: " + filename)
