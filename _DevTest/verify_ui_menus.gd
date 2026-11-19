extends Node

const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const SHOT_DIR: String = "res://_DevTest/screenshots/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	add_child(hud)

	await _wait_frames(10)

	# Show pause overlay
	hud.call("show_pause", true)
	await _wait_frames(30)

	var folder: Control = hud.get_node("%FolderWrapper") as Control
	var pause_page: Control = hud.get_node("%PausePage") as Control
	var settings_menu: SettingsMenu = hud.get_node("%SettingsMenu") as SettingsMenu

	print("=== PAUSE MENU MEASUREMENTS ===")
	print("FolderWrapper size: ", folder.size)
	print("PausePage size: ", pause_page.size)

	await _capture("test_pause_menu")

	# Switch to settings
	hud.get_node("%SettingsButton").emit_signal("pressed")
	await _wait_frames(25)

	print("=== SETTINGS MENU MEASUREMENTS ===")
	print("FolderWrapper size: ", folder.size)
	print("SettingsMenu size: ", settings_menu.size)

	await _capture("test_settings_audio")

	# Switch to Graphics tab
	var tabs: TabContainer = settings_menu.get_node("%Tabs") as TabContainer
	tabs.current_tab = 1
	await _wait_frames(25)

	await _capture("test_settings_graphics_initial")

	# Toggle VSync and Fullscreen to test tween effects
	var vsync: CheckButton = settings_menu.get_node("%VSyncCheck") as CheckButton
	vsync.button_pressed = not vsync.button_pressed
	await _wait_frames(20)

	await _capture("test_settings_graphics_toggled")

	print("UI VERIFICATION COMPLETE!")
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for index: int in range(count):
		await get_tree().process_frame


func _capture(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURED: " + filename)
