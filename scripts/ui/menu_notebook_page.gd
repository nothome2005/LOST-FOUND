class_name MenuNotebookPage
extends Control

## Main menu notebook page UI.

signal start_shift_requested
signal load_requested
signal settings_requested
signal about_requested
signal quit_requested

@onready var start_button: Button = %StartButton
@onready var load_button: Button = %LoadButton
@onready var settings_button: Button = %SettingsButton
@onready var about_button: Button = %AboutButton
@onready var quit_button: Button = %QuitButton

@onready var hover_sfx: AudioStreamPlayer = %HoverSFX
@onready var click_sfx: AudioStreamPlayer = %ClickSFX

var _btn_labels: Dictionary = {}

func _ready() -> void:
	_setup_button(start_button, start_shift_requested)
	_setup_button(load_button, load_requested)
	_setup_button(settings_button, settings_requested)
	_setup_button(about_button, about_requested)
	_setup_button(quit_button, quit_requested)

func _setup_button(btn: Button, target_signal: Signal) -> void:
	if btn == null:
		return
	var raw_text: String = btn.text
	_btn_labels[btn] = raw_text

	btn.mouse_entered.connect(func():
		btn.text = "->  " + raw_text
		if hover_sfx != null and hover_sfx.stream != null:
			hover_sfx.pitch_scale = randf_range(0.95, 1.05)
			hover_sfx.play()
	)
	btn.mouse_exited.connect(func():
		btn.text = raw_text
	)
	btn.pressed.connect(func():
		if click_sfx != null and click_sfx.stream != null:
			click_sfx.play()
		target_signal.emit()
	)
