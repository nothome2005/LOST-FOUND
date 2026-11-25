class_name MainMenu
extends Node3D

## Connects the menu overlays and flies the camera into the vortex when a shift starts.

## Scene entered after the vortex transition.
@export_file("*.tscn") var main_scene_path: String = "res://scenes/world/main.tscn"

@export_group("Debug")
## Если включено, главное меню пропускается и игра сразу переходит в игровой мир.
@export var skip_menu: bool = false

@onready var camera: Camera3D = %Camera3D
@onready var dive_target: Marker3D = %DiveTarget
@onready var vortex_items: VortexItemsController = %VortexItems
@onready var front_menu: Control = %FrontMenu
@onready var title_anchor: Control = front_menu.get_node_or_null("TitleAnchor") as Control
@onready var button_anchor: Control = front_menu.get_node_or_null("ButtonAnchor") as Control
@onready var footer: Control = front_menu.get_node_or_null("Footer") as Control
@onready var start_button: Button = %StartButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var about_button: Button = %AboutButton
@onready var settings_layer: CanvasLayer = %SettingsLayer
@onready var settings_backdrop: ColorRect = settings_layer.get_node_or_null("Backdrop") as ColorRect
@onready var settings_folder_wrapper: Control = settings_layer.get_node_or_null("Center/FolderWrapper") as Control
@onready var settings_menu: SettingsMenu = %SettingsMenu
@onready var about_layer: CanvasLayer = %AboutLayer
@onready var about_backdrop: ColorRect = about_layer.get_node_or_null("Backdrop") as ColorRect
@onready var about_panel: Control = about_layer.get_node_or_null("Center/AboutPanel") as Control
@onready var about_close_button: Button = %AboutCloseButton
@onready var unlock_secrets_3d: StaticBody3D = get_node_or_null("%UnlockSecretsButton") as StaticBody3D
@onready var secrets_layer: CanvasLayer = %SecretsLayer
@onready var secrets_backdrop: ColorRect = secrets_layer.get_node_or_null("Backdrop") as ColorRect
@onready var secrets_panel: Control = secrets_layer.get_node_or_null("Center/SecretsPanel") as Control
@onready var secrets_enabled_check: CheckButton = %SecretsEnabledCheck
@onready var secrets_list: VBoxContainer = %SecretsList
@onready var secrets_close_button: Button = %SecretsCloseButton
@onready var fade_canvas: SceneTransitionCanvas = %FadeCanvas
@onready var fade_rect: ColorRect = %FadeRect
@onready var transition_sfx: AudioStreamPlayer = %TransitionSFX
@onready var music_player: AudioStreamPlayer = %MusicPlayer

var _is_transitioning: bool = false
var _fade_in: Tween
var _idle_tween: Tween
var _layer_tween: Tween
var _button_anchor_base_y: float = 0.0


func _ready() -> void:
	if skip_menu or OS.get_cmdline_user_args().has("--skip-menu") or OS.get_cmdline_args().has("--skip-menu"):
		get_tree().change_scene_to_file.call_deferred(main_scene_path)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_attach_button_feedback(start_button, 1.04)
	_attach_button_feedback(settings_button, 1.03)
	_attach_button_feedback(quit_button, 1.03)
	_attach_button_feedback(about_button, 1.05)
	_attach_button_feedback(about_close_button, 1.04)
	_attach_button_feedback(secrets_close_button, 1.04)
	if secrets_close_button != null:
		secrets_close_button.pressed.connect(_on_secrets_closed)
	if secrets_enabled_check != null:
		secrets_enabled_check.toggled.connect(_on_secrets_enabled_toggled)
	_populate_secrets_ui()

	if button_anchor != null:
		_button_anchor_base_y = button_anchor.position.y
		_start_idle_sway()

	start_button.grab_focus()
	fade_rect.show()
	_start_fade_in()


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return
	if event.is_action_pressed(&"ui_cancel"):
		if settings_layer.visible:
			settings_menu.close_menu()
		elif about_layer.visible:
			_on_about_closed()
		elif secrets_layer.visible:
			_on_secrets_closed()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not settings_layer.visible and not about_layer.visible and not secrets_layer.visible:
		if event is InputEventMouseMotion:
			var hovered: bool = _raycast_unlock_secrets((event as InputEventMouseMotion).position)
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hovered else Input.CURSOR_ARROW)
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _raycast_unlock_secrets(mb.position):
				Input.set_default_cursor_shape(Input.CURSOR_ARROW)
				_on_secrets_opened()
				get_viewport().set_input_as_handled()


func _start_idle_sway() -> void:
	if _idle_tween and _idle_tween.is_valid():
		_idle_tween.kill()
	if button_anchor == null:
		return
	_idle_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(button_anchor, "position:y", _button_anchor_base_y - 3.5, 2.4)
	_idle_tween.tween_property(button_anchor, "position:y", _button_anchor_base_y + 3.5, 2.4)


## Opens the menu from black with staggered reveals and also restores it if the world cannot load.
func _start_fade_in() -> void:
	if _fade_in and _fade_in.is_valid():
		_fade_in.kill()
	_fade_in = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	_fade_in.tween_property(fade_rect, "modulate:a", 0.0, 0.55)

	if not _is_transitioning:
		if title_anchor != null:
			title_anchor.modulate.a = 0.0
			var title_y: float = title_anchor.position.y
			title_anchor.position.y = title_y - 14.0
			_fade_in.tween_property(title_anchor, "modulate:a", 1.0, 0.45).set_delay(0.06)
			_fade_in.tween_property(title_anchor, "position:y", title_y, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.06)

		if button_anchor != null:
			button_anchor.modulate.a = 0.0
			button_anchor.scale = Vector2(0.92, 0.92)
			_fade_in.tween_property(button_anchor, "modulate:a", 1.0, 0.42).set_delay(0.14)
			_fade_in.tween_property(button_anchor, "scale", Vector2.ONE, 0.46).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.14)

		if footer != null:
			footer.modulate.a = 0.0
			_fade_in.tween_property(footer, "modulate:a", 1.0, 0.35).set_delay(0.25)


func _on_start_shift() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	var load_error: Error = ResourceLoader.load_threaded_request(main_scene_path, "PackedScene")
	if _fade_in and _fade_in.is_valid():
		_fade_in.kill()
	if _idle_tween and _idle_tween.is_valid():
		_idle_tween.kill()

	transition_sfx.pitch_scale = randf_range(0.9, 1.1)
	transition_sfx.play()

	_tween_button_scale(start_button, Vector2(0.92, 0.92))

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(front_menu, "modulate:a", 0.0, 0.25)
	if button_anchor != null:
		tween.tween_property(button_anchor, "scale", Vector2(0.85, 0.85), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(vortex_items, "speed_multiplier", 3.4, 1.0)
	tween.tween_property(camera, "position", dive_target.global_position, 1.45) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(camera, "rotation:z", 0.22, 1.45)
	tween.tween_property(camera, "fov", 58.0, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if music_player != null and music_player.playing:
		tween.tween_property(music_player, "volume_db", -45.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(fade_rect, "modulate:a", 1.0, 0.5).set_delay(0.95)
	tween.chain().tween_callback(_enter_world.bind(load_error))
	start_button.disabled = true


## Finishes loading underneath the fully opaque fade before activating the world.
func _enter_world(load_error: Error) -> void:
	var error: Error = load_error
	if error == OK:
		# Give the black frame a chance to render before waiting for any remaining work.
		await get_tree().process_frame
		var world: PackedScene = ResourceLoader.load_threaded_get(main_scene_path) as PackedScene
		error = fade_canvas.change_to_scene(world)
		if error == OK:
			return
	push_error("Unable to enter the game scene: %s" % error_string(error))
	camera.position = Vector3.ZERO
	camera.rotation.z = 0.0
	camera.fov = 50.0
	if button_anchor != null:
		button_anchor.scale = Vector2.ONE
		button_anchor.position.y = _button_anchor_base_y
		_start_idle_sway()
	vortex_items.speed_multiplier = 1.0
	front_menu.modulate.a = 1.0
	start_button.disabled = false
	_is_transitioning = false
	_start_fade_in()
	start_button.grab_focus()


func _on_settings_opened() -> void:
	if _is_transitioning:
		return
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	front_menu.hide()
	settings_layer.show()
	settings_menu.show_menu()

	if settings_backdrop != null:
		settings_backdrop.modulate.a = 0.0
	if settings_folder_wrapper != null:
		settings_folder_wrapper.pivot_offset = settings_folder_wrapper.size * 0.5
		settings_folder_wrapper.scale = Vector2(0.92, 0.92)
		settings_folder_wrapper.modulate.a = 0.0

	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	if settings_backdrop != null:
		_layer_tween.tween_property(settings_backdrop, "modulate:a", 1.0, 0.18)
	if settings_folder_wrapper != null:
		_layer_tween.tween_property(settings_folder_wrapper, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_layer_tween.tween_property(settings_folder_wrapper, "modulate:a", 1.0, 0.18)


func _on_settings_closed() -> void:
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	settings_layer.hide()
	front_menu.show()
	settings_button.grab_focus()

	front_menu.modulate.a = 0.0
	if button_anchor != null:
		button_anchor.scale = Vector2(0.96, 0.96)

	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_layer_tween.tween_property(front_menu, "modulate:a", 1.0, 0.18)
	if button_anchor != null:
		_layer_tween.tween_property(button_anchor, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_about_opened() -> void:
	if _is_transitioning:
		return
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	front_menu.hide()
	about_layer.show()
	about_close_button.grab_focus()

	if about_backdrop != null:
		about_backdrop.modulate.a = 0.0
	if about_panel != null:
		about_panel.pivot_offset = about_panel.size * 0.5
		about_panel.scale = Vector2(0.92, 0.92)
		about_panel.modulate.a = 0.0

	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	if about_backdrop != null:
		_layer_tween.tween_property(about_backdrop, "modulate:a", 1.0, 0.18)
	if about_panel != null:
		_layer_tween.tween_property(about_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_layer_tween.tween_property(about_panel, "modulate:a", 1.0, 0.18)


func _on_about_closed() -> void:
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	about_layer.hide()
	front_menu.show()
	about_button.grab_focus()

	front_menu.modulate.a = 0.0
	if button_anchor != null:
		button_anchor.scale = Vector2(0.96, 0.96)

	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_layer_tween.tween_property(front_menu, "modulate:a", 1.0, 0.18)
	if button_anchor != null:
		_layer_tween.tween_property(button_anchor, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _attach_button_feedback(button: Button, scale_factor: float = 1.03) -> void:
	if button == null:
		return
	button.pivot_offset = button.custom_minimum_size * 0.5
	button.mouse_entered.connect(func() -> void: _tween_button_scale(button, Vector2(scale_factor, scale_factor)))
	button.mouse_exited.connect(func() -> void: _tween_button_scale(button, Vector2.ONE))
	button.focus_entered.connect(func() -> void: _tween_button_scale(button, Vector2(scale_factor, scale_factor)))
	button.focus_exited.connect(func() -> void: _tween_button_scale(button, Vector2.ONE))
	button.button_down.connect(func() -> void: _tween_button_scale(button, Vector2(0.95, 0.95)))
	button.button_up.connect(func() -> void:
		var target: Vector2 = Vector2(scale_factor, scale_factor) if button.has_focus() or button.is_hovered() else Vector2.ONE
		_tween_button_scale(button, target)
	)


func _tween_button_scale(button: Button, target_scale: Vector2) -> void:
	button.pivot_offset = button.size * 0.5
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(button, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_quit() -> void:
	if not _is_transitioning:
		if quit_button != null:
			_tween_button_scale(quit_button, Vector2(0.92, 0.92))
		get_tree().quit()


func _raycast_unlock_secrets(screen_pos: Vector2) -> bool:
	if camera == null or unlock_secrets_3d == null or not unlock_secrets_3d.visible:
		return false
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + dir * 20.0, 16)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == unlock_secrets_3d


func _populate_secrets_ui() -> void:
	var settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	if settings == null or secrets_list == null:
		return
	if secrets_enabled_check != null:
		secrets_enabled_check.set_pressed_no_signal(settings.is_secrets_enabled())
	for child: Node in secrets_list.get_children():
		child.queue_free()
	for def: Dictionary in settings.get_secret_event_definitions():
		var ev_id: StringName = def["id"] as StringName
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label: Label = Label.new()
		label.text = String(def["title"])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override("font_color", Color(0.18, 0.14, 0.10, 1.0))
		row.add_child(label)

		var pct_label: Label = Label.new()
		pct_label.custom_minimum_size = Vector2(52, 0)
		pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12, 1.0))

		var slider: HSlider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 5.0
		slider.custom_minimum_size = Vector2(180, 24)
		var init_pct: float = roundf(settings.get_secret_chance(ev_id) * 100.0)
		slider.value = init_pct
		pct_label.text = "%d%%" % int(init_pct)
		slider.editable = settings.is_secrets_enabled()
		slider.value_changed.connect(func(val: float) -> void:
			pct_label.text = "%d%%" % int(val)
			settings.set_secret_chance(ev_id, val / 100.0)
		)
		row.add_child(slider)
		row.add_child(pct_label)
		secrets_list.add_child(row)


func _on_secrets_enabled_toggled(enabled: bool) -> void:
	var settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	if settings != null:
		settings.set_secrets_enabled(enabled)
	if secrets_list != null:
		for row: Node in secrets_list.get_children():
			for child: Node in row.get_children():
				if child is HSlider:
					(child as HSlider).editable = enabled


func _on_secrets_opened() -> void:
	if _is_transitioning:
		return
	_populate_secrets_ui()
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	front_menu.hide()
	secrets_layer.show()
	secrets_close_button.grab_focus()
	if secrets_backdrop != null:
		secrets_backdrop.modulate.a = 0.0
	if secrets_panel != null:
		secrets_panel.pivot_offset = secrets_panel.size * 0.5
		secrets_panel.scale = Vector2(0.92, 0.92)
		secrets_panel.modulate.a = 0.0
	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	if secrets_backdrop != null:
		_layer_tween.tween_property(secrets_backdrop, "modulate:a", 1.0, 0.18)
	if secrets_panel != null:
		_layer_tween.tween_property(secrets_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_layer_tween.tween_property(secrets_panel, "modulate:a", 1.0, 0.18)


func _on_secrets_closed() -> void:
	var settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	if settings != null:
		settings.save_settings()
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	secrets_layer.hide()
	front_menu.show()
	start_button.grab_focus()
