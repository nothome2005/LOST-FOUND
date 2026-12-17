extends Node3D

const CHEAT_MENU_SCENE_PATH: String = "res://scenes/ui/cheat_menu.tscn"

@onready var hud: CanvasLayer = %HUD
@onready var _sorting_operation: Node = %SortingOperation
@onready var _arrival_intro: HangarArrivalIntro = %ArrivalIntro
@onready var _tutorial: CanvasLayer = %TutorialCoordinator
@onready var _ending_director: EndingDirector = %EndingDirector


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ensure_contraband_systems()
	_attach_cheat_menu_if_enabled()


func _attach_cheat_menu_if_enabled() -> void:
	if not OS.has_feature("cheat_menu"):
		return
	if not ResourceLoader.exists(CHEAT_MENU_SCENE_PATH):
		return
	var cheat_scene: PackedScene = ResourceLoader.load(CHEAT_MENU_SCENE_PATH) as PackedScene
	if cheat_scene == null or hud == null:
		return
	var cheat_menu: Node = cheat_scene.instantiate()
	cheat_menu.name = "CheatMenu"
	hud.add_child(cheat_menu)


## Starts the authored walk when entering the shift from the main menu.
func start_arrival_intro() -> void:
	hud.hide()
	_tutorial.set_intro_active(true)
	_arrival_intro.start()


## Suppresses gameplay input while the first-person camera follows the intro.
func _input(_event: InputEvent) -> void:
	if _arrival_intro.is_running():
		get_viewport().set_input_as_handled()


func _on_arrival_intro_finished() -> void:
	hud.show()
	_tutorial.set_intro_active(false)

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
	
	# 2. Verify contraband ClaimsBoard
	var board: Node = find_child("ClaimsBoard", true, false)
	if board != null:
		if board.get_script() == null:
			board.set_script(preload("res://scenes/world/claims_board.gd"))
			board._ready()
		elif board.has_method("refresh_board"):
			board.call("refresh_board")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _ending_director != null and _ending_director.is_running():
			get_viewport().set_input_as_handled()
			return
		if hud.is_settings_open():
			hud.close_settings()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not _arrival_intro.is_running() and not (_ending_director != null and _ending_director.is_running()) and not _sorting_operation.call("is_unattended"):
		set_paused(true)

func set_paused(value: bool) -> void:
	if value:
		if hud.has_method(&"is_tech_tree_open") and bool(hud.call(&"is_tech_tree_open")):
			hud.call(&"close_tech_tree")
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	hud.show_pause(value)

func _on_resume_requested() -> void:
	set_paused(false)

func _on_quit_requested() -> void:
	get_tree().quit()
