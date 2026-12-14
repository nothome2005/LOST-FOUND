class_name MainMenu
extends Node3D

## Connects the menu overlays and flies the camera into the vortex when a shift starts.

@export_file("*.tscn") var main_scene_path: String = "res://scenes/world/main.tscn"
@export_group("Debug")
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
@onready var _settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings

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
	for pair: Array in [[start_button, 1.04], [settings_button, 1.03], [quit_button, 1.03], [about_button, 1.05], [about_close_button, 1.04], [secrets_close_button, 1.04]]:
		UiFeedback.attach_button(pair[0] as Control, float(pair[1]), 0.95, 0.12)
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
	if not event is InputEventMouse or unlock_secrets_3d == null:
		return
	if settings_layer.visible or about_layer.visible or secrets_layer.visible:
		return
	await get_tree().physics_frame
	if _is_transitioning or settings_layer.visible or about_layer.visible or secrets_layer.visible:
		return
	if event is InputEventMouseMotion:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _raycast_unlock_secrets((event as InputEventMouseMotion).position) else Input.CURSOR_ARROW)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _raycast_unlock_secrets(mb.position):
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			_on_secrets_opened()


func _start_idle_sway() -> void:
	_kill_tween(_idle_tween)
	if button_anchor == null:
		return
	_idle_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(button_anchor, "position:y", _button_anchor_base_y - 3.5, 2.4)
	_idle_tween.tween_property(button_anchor, "position:y", _button_anchor_base_y + 3.5, 2.4)


func _start_fade_in() -> void:
	_kill_tween(_fade_in)
	_fade_in = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	_fade_in.tween_property(fade_rect, "modulate:a", 0.0, 0.55)
	if _is_transitioning:
		return
	if title_anchor != null:
		var title_y: float = title_anchor.position.y
		title_anchor.modulate.a = 0.0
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
	_kill_tween(_fade_in)
	_kill_tween(_idle_tween)
	transition_sfx.pitch_scale = randf_range(0.9, 1.1)
	transition_sfx.play()
	UiFeedback.tween_scale(start_button, Vector2(0.92, 0.92), 0.12)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(front_menu, "modulate:a", 0.0, 0.25)
	if button_anchor != null:
		tw.tween_property(button_anchor, "scale", Vector2(0.85, 0.85), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(vortex_items, "speed_multiplier", 3.4, 1.0)
	tw.tween_property(camera, "position", dive_target.global_position, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(camera, "rotation:z", 0.22, 1.45)
	tw.tween_property(camera, "fov", 58.0, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if music_player != null and music_player.playing:
		tw.tween_property(music_player, "volume_db", -45.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(fade_rect, "modulate:a", 1.0, 0.5).set_delay(0.95)
	tw.chain().tween_callback(_enter_world.bind(load_error))
	start_button.disabled = true


func _enter_world(load_error: Error) -> void:
	var error: Error = load_error
	if error == OK:
		await get_tree().process_frame
		error = fade_canvas.change_to_scene(ResourceLoader.load_threaded_get(main_scene_path) as PackedScene)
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


func _open_overlay(layer: CanvasLayer, backdrop: ColorRect, panel: Control) -> void:
	if _is_transitioning:
		return
	_kill_tween(_layer_tween)
	front_menu.hide()
	layer.show()
	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	if backdrop != null:
		backdrop.modulate.a = 0.0
		_layer_tween.tween_property(backdrop, "modulate:a", 1.0, 0.18)
	if panel != null:
		panel.pivot_offset = panel.size * 0.5
		panel.scale = Vector2(0.92, 0.92)
		panel.modulate.a = 0.0
		_layer_tween.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_layer_tween.tween_property(panel, "modulate:a", 1.0, 0.18)


func _close_overlay(layer: CanvasLayer, focus_btn: Control, animate_front: bool = true) -> void:
	_kill_tween(_layer_tween)
	layer.hide()
	front_menu.show()
	focus_btn.grab_focus()
	if not animate_front:
		return
	front_menu.modulate.a = 0.0
	_layer_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_layer_tween.tween_property(front_menu, "modulate:a", 1.0, 0.18)
	if button_anchor != null:
		button_anchor.scale = Vector2(0.96, 0.96)
		_layer_tween.tween_property(button_anchor, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_settings_opened() -> void:
	_open_overlay(settings_layer, settings_backdrop, settings_folder_wrapper)
	settings_menu.show_menu()


func _on_settings_closed() -> void:
	_close_overlay(settings_layer, settings_button)


func _on_about_opened() -> void:
	_open_overlay(about_layer, about_backdrop, about_panel)
	about_close_button.grab_focus()


func _on_about_closed() -> void:
	_close_overlay(about_layer, about_button)


func _on_quit() -> void:
	if not _is_transitioning:
		if quit_button != null:
			UiFeedback.tween_scale(quit_button, Vector2(0.92, 0.92), 0.12)
		get_tree().quit()


func _raycast_unlock_secrets(screen_pos: Vector2) -> bool:
	if camera == null or unlock_secrets_3d == null or not unlock_secrets_3d.visible:
		return false
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen_pos) * 20.0, 16))
	return not hit.is_empty() and hit.get("collider") == unlock_secrets_3d


func _populate_secrets_ui() -> void:
	if _settings == null or secrets_list == null:
		return
	if secrets_enabled_check != null:
		secrets_enabled_check.set_pressed_no_signal(_settings.is_secrets_enabled())
	for child: Node in secrets_list.get_children():
		child.queue_free()
	for def: Dictionary in _settings.get_secret_event_definitions():
		var ev_id: StringName = def["id"] as StringName
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		var label := Label.new()
		label.text = String(def["title"])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override(&"font_color", Color(0.18, 0.14, 0.10, 1.0))
		var pct_label := Label.new()
		pct_label.custom_minimum_size = Vector2(52, 0)
		pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct_label.add_theme_color_override(&"font_color", Color(0.25, 0.18, 0.12, 1.0))
		var slider := HSlider.new()
		slider.max_value = 100.0
		slider.step = 5.0
		slider.custom_minimum_size = Vector2(180, 24)
		var init_pct: float = roundf(_settings.get_secret_chance(ev_id) * 100.0)
		slider.value = init_pct
		pct_label.text = "%d%%" % int(init_pct)
		slider.editable = _settings.is_secrets_enabled()
		slider.value_changed.connect(func(val: float) -> void:
			pct_label.text = "%d%%" % int(val)
			_settings.set_secret_chance(ev_id, val / 100.0))
		for n: Control in [label, slider, pct_label]:
			row.add_child(n)
		secrets_list.add_child(row)


func _on_secrets_enabled_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.set_secrets_enabled(enabled)
	if secrets_list != null:
		for row: Node in secrets_list.get_children():
			for child: Node in row.get_children():
				if child is HSlider:
					(child as HSlider).editable = enabled


func _on_secrets_opened() -> void:
	_populate_secrets_ui()
	_open_overlay(secrets_layer, secrets_backdrop, secrets_panel)
	secrets_close_button.grab_focus()


func _on_secrets_closed() -> void:
	if _settings != null:
		_settings.save_settings()
	_close_overlay(secrets_layer, start_button, false)


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
