extends SceneTree

## Check the interactive tags against the reference coordinates.
func _initialize() -> void:
	_verify.call_deferred()

## Capture the live menu and verify the two modal panels.
func _verify() -> void:
	change_scene_to_file("res://scenes/ui/dossier_menu.tscn")
	await scene_changed
	var menu: Node = current_scene
	for dimensions: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1280, 800)]:
		if DisplayServer.get_name() == &"headless":
			break
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.size = dimensions
		await create_timer(1.1).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://_DevTest/screenshots/dossier_%d.png" % dimensions.y)
		for button: Button in [menu.start_button, menu.settings_button, menu.quit_button, menu.about_button]:
			print(button.name, button.get_global_rect(), root.size)
	for button: Button in [menu.settings_button, menu.about_button]:
		var point: Vector2 = button.get_global_transform() * (button.size * 0.5)
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = point
		root.push_input(motion, true)
		await create_timer(0.2).timeout
		for down: bool in [true, false]:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = point
			click.pressed = down
			root.push_input(click, true)
		await process_frame
		print("Overlay ", button.name, " ", menu.settings_layer.visible, " ", menu.about_layer.visible)
		var cancel: InputEventAction = InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		menu._unhandled_input(cancel)
		await create_timer(0.4).timeout
		print("Returned ", menu.front_menu.visible)
	if DisplayServer.get_name() != &"headless":
		quit()
		return
	menu.start_button.pressed.emit()
	await create_timer(0.7).timeout
	print("Dive ", menu.camera.position, " speed ", menu.vortex_items.speed_multiplier)
	await create_timer(2.5).timeout
	print("Active scene ", current_scene.scene_file_path if current_scene else "loading")
	quit()
