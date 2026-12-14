extends SceneTree

## Check that local visual themes inherit the global UI audio.
var failed: bool = false
## Capture real samples before the system output device.
var capture: AudioEffectCapture = AudioEffectCapture.new()

## Wait for autoloads before loading the menu scripts.
func _initialize() -> void:
	_verify.call_deferred()

## Exercise both menus and the settings controls embedded in the dossier.
func _verify() -> void:
	print("Audio bus ", ProjectSettings.get_setting("audio/buses/gui_theme_bus"))
	for path: String in ["dossier_menu", "main_menu", "menu_notebook_page"]:
		var packed: PackedScene = load("res://scenes/ui/" + path + ".tscn")
		var menu: Node = packed.instantiate()
		root.add_child(menu)
		await process_frame
		if path == "dossier_menu":
			await _measure(menu)
			await create_timer(0.45).timeout
		var count: int = 0
		for node: Node in menu.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if control is BaseButton or control is TabBar:
				_check(control, [&"hover_sound", &"focus_sound", &"pressed_disabled_sound", &"pressed_sound"])
				count += 1
			elif control is Slider:
				_check(control, [&"focus_sound", &"drag_started_sound", &"drag_ended_sound", &"value_changed_sound", &"value_change_rejected_sound"])
				count += 1
		print(path, " checked ", count)
		menu.queue_free()
		await process_frame
	await create_timer(0.65).timeout
	print("Audio verification failed = ", failed)
	quit(int(failed))

## Validate streams after theme inheritance, including variations.
func _check(control: Control, names: Array[StringName]) -> void:
	for key: StringName in names:
		var stream: AudioStream = control.get_theme_sound(key)
		if key == &"pressed_sound":
			if not stream is AudioStreamRandomizer or (stream as AudioStreamRandomizer).get_stream(0) == null:
				failed = true
				push_error("%s missing press sound" % control.name)
		elif stream != null:
			failed = true
			push_error("%s unexpected %s" % [control.name, key])


## Move between controls, then click the last one.
func _measure(menu: Node) -> void:
	var bus: int = AudioServer.get_bus_index(&"SFX")
	AudioServer.add_bus_effect(bus, capture)
	await create_timer(1.1).timeout
	var point: Vector2
	for key: String in ["%StartButton", "%QuitButton", "%AboutButton", "%SettingsButton"]:
		var button: Button = menu.get_node(key) as Button
		point = button.get_global_transform() * (button.size * 0.5)
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = point
		capture.clear_buffer()
		root.push_input(motion, true)
		button.grab_focus()
		await _peak(bus, key, false)
	capture.clear_buffer()
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event, true)
	await _peak(bus, "press", true)
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)


## Check the bus over several mixer blocks, including the attack.
func _peak(bus: int, cue: String, audible: bool) -> void:
	var peak: float = 0.0
	for frame: int in 14:
		await create_timer(0.012).timeout
		for sample: Vector2 in capture.get_buffer(capture.get_frames_available()):
			peak = maxf(peak, absf(sample.x))
	print(cue, " ", AudioServer.get_bus_name(bus), " dB peak ", linear_to_db(peak))
	if (peak >= 0.001) != audible:
		failed = true
