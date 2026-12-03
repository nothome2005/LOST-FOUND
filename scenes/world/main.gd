extends Node3D

@onready var hud: CanvasLayer = %HUD
@onready var _sorting_operation: Node = %SortingOperation

func _enter_tree() -> void:
	var economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
	economy.set_equipment_available(false)


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ensure_contraband_systems()

func _ensure_contraband_systems() -> void:
	# 1. Ensure shift PC exists near workstation (next to workbench and board)
	var pc: Node = find_child("TerminalPC", true, false)
	if pc == null:
		var pc_scene: PackedScene = preload("res://scenes/world/terminal_pc.tscn")
		var pc_instance: Node3D = pc_scene.instantiate() as Node3D
		pc_instance.name = "TerminalPC"
		add_child(pc_instance)
		pc_instance.position = Vector3(3.4, 0, 1.7)
		pc_instance.rotation_degrees = Vector3(0, 90, 0)
	else:
		var pc3d: Node3D = pc as Node3D
		if pc3d != null:
			pc3d.position = Vector3(3.4, 0, 1.7)
			pc3d.rotation_degrees = Vector3(0, 90, 0)
	
	# 2. Verify notice boards NoticeBoard and ClaimsBoard
	for board_name in ["NoticeBoard", "ClaimsBoard"]:
		var board: Node = find_child(board_name, true, false)
		if board != null:
			if board.get_script() == null:
				board.set_script(preload("res://scenes/world/claims_board.gd"))
				board._ready()
			elif board.has_method("refresh_board"):
				board.call("refresh_board")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if hud.is_settings_open():
			hud.close_settings()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not _sorting_operation.call("is_unattended"):
		set_paused(true)

func set_paused(value: bool) -> void:
	if value:
		var terminal: TerminalPCUI = get_tree().get_first_node_in_group(&"shift_terminal_ui") as TerminalPCUI
		if terminal != null and terminal.visible:
			terminal.close()
		if hud.has_method(&"is_tech_tree_open") and bool(hud.call(&"is_tech_tree_open")):
			hud.call(&"close_tech_tree")
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	hud.show_pause(value)

func _on_resume_requested() -> void:
	set_paused(false)

func _on_quit_requested() -> void:
	get_tree().quit()
