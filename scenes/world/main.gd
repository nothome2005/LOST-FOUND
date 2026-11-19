extends Node3D

@onready var hud: CanvasLayer = %HUD

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if hud.is_settings_open():
			hud.close_settings()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		set_paused(true)

func set_paused(value: bool) -> void:
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	hud.show_pause(value)

func _on_resume_requested() -> void:
	set_paused(false)

func _on_quit_requested() -> void:
	get_tree().quit()
