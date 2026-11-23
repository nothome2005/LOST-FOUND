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
@onready var start_button: Button = %StartButton
@onready var settings_button: Button = %SettingsButton
@onready var about_button: Button = %AboutButton
@onready var settings_layer: CanvasLayer = %SettingsLayer
@onready var settings_menu: SettingsMenu = %SettingsMenu
@onready var about_layer: CanvasLayer = %AboutLayer
@onready var about_close_button: Button = %AboutCloseButton
@onready var fade_canvas: SceneTransitionCanvas = %FadeCanvas
@onready var fade_rect: ColorRect = %FadeRect
@onready var transition_sfx: AudioStreamPlayer = %TransitionSFX

var _is_transitioning: bool = false
var _fade_in: Tween


func _ready() -> void:
	if skip_menu or OS.get_cmdline_user_args().has("--skip-menu") or OS.get_cmdline_args().has("--skip-menu"):
		get_tree().change_scene_to_file.call_deferred(main_scene_path)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	start_button.grab_focus()
	fade_rect.show()
	_start_fade_in()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or _is_transitioning:
		return
	if settings_layer.visible:
		settings_menu.close_menu()
	elif about_layer.visible:
		_on_about_closed()
	else:
		return
	get_viewport().set_input_as_handled()


## Opens the menu from black and also restores it if the world cannot load.
func _start_fade_in() -> void:
	_fade_in = create_tween().set_trans(Tween.TRANS_SINE)
	_fade_in.tween_property(fade_rect, "modulate:a", 0.0, 0.55)


func _on_start_shift() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	var load_error: Error = ResourceLoader.load_threaded_request(main_scene_path, "PackedScene")
	_fade_in.kill()
	transition_sfx.pitch_scale = randf_range(0.9, 1.1)
	transition_sfx.play()

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(front_menu, "modulate:a", 0.0, 0.25)
	tween.tween_property(vortex_items, "speed_multiplier", 3.4, 1.0)
	tween.tween_property(camera, "position", dive_target.global_position, 1.45) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(camera, "rotation:z", 0.22, 1.45)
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
	vortex_items.speed_multiplier = 1.0
	front_menu.modulate.a = 1.0
	start_button.disabled = false
	_is_transitioning = false
	_start_fade_in()
	start_button.grab_focus()


func _on_settings_opened() -> void:
	if _is_transitioning:
		return
	front_menu.hide()
	settings_layer.show()
	settings_menu.show_menu()


func _on_settings_closed() -> void:
	settings_layer.hide()
	front_menu.show()
	settings_button.grab_focus()


func _on_about_opened() -> void:
	if _is_transitioning:
		return
	front_menu.hide()
	about_layer.show()
	about_close_button.grab_focus()


func _on_about_closed() -> void:
	about_layer.hide()
	front_menu.show()
	about_button.grab_focus()


func _on_quit() -> void:
	if not _is_transitioning:
		get_tree().quit()
