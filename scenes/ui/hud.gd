extends CanvasLayer

signal resume_requested
signal quit_requested

@onready var context_panel: PanelContainer = %ContextPanel
@onready var item_name_label: Label = %ItemName
@onready var action_label: Label = %Action
@onready var carry_status: Label = %CarryStatus
@onready var crosshair: Label = %Crosshair
@onready var pause_overlay: ColorRect = %PauseOverlay
@onready var resume_button: Button = %ResumeButton

func show_context(item_name: String, action: String, carrying: bool) -> void:
	context_panel.visible = not item_name.is_empty()
	item_name_label.text = item_name
	action_label.text = action
	carry_status.text = "БАГАЖ В РУКАХ" if carrying else "РУКИ СВОБОДНЫ"
	crosshair.text = "○" if not item_name.is_empty() else "·"

func show_pause(value: bool) -> void:
	pause_overlay.visible = value
	if value:
		resume_button.grab_focus()

func _on_resume_pressed() -> void:
	resume_requested.emit()

func _on_quit_pressed() -> void:
	quit_requested.emit()
