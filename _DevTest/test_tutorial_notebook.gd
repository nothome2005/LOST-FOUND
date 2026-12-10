extends Control

## Interactive & automated visual verification harness for TutorialNotebook.
## Pass `--capture-tutorial` on the command line to capture animation stage PNGs.

@onready var _notebook: TutorialNotebook = %TutorialNotebook
@onready var _controls_bar: Control = %TestControlsBar
@onready var _open_btn: Button = %OpenBtn
@onready var _close_btn: Button = %CloseBtn
@onready var _prev_btn: Button = %PrevBtn
@onready var _next_btn: Button = %NextBtn


func _ready() -> void:
	_open_btn.pressed.connect(func() -> void: _notebook.open_notebook(0))
	_close_btn.pressed.connect(func() -> void: _notebook.close_notebook())
	_prev_btn.pressed.connect(func() -> void: _notebook.prev_page())
	_next_btn.pressed.connect(func() -> void: _notebook.next_page())

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--capture-tutorial"):
		_controls_bar.visible = false
		_run_capture_sequence()
	else:
		_notebook.open_notebook(0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.physical_keycode == KEY_O:
		_notebook.open_notebook(0)
	elif key_event.physical_keycode == KEY_C:
		_notebook.close_notebook()


func _run_capture_sequence() -> void:
	var out_dir: String = "res://_DevTest/screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	# 1. Closed notebook hanging after sliding down
	_notebook.set_preview_state(0.0, 0.0, 1.555, true, false, false)
	await _wait_frames(4)
	_save_frame(out_dir + "/tutorial_01_closed.png")

	# 2. Front cover mid-flip (0 -> 90 deg), revealing top page behind it
	_notebook.set_preview_state(0.0, 0.85, 1.555, true, false, false)
	await _wait_frames(4)
	_save_frame(out_dir + "/tutorial_02_unfold_front.png")

	# 3. Bottom page mid-unfold (90 -> 0 deg), swinging down with 3D perspective
	_notebook.set_preview_state(0.0, 1.555, 0.78, false, true, false)
	await _wait_frames(4)
	_save_frame(out_dir + "/tutorial_03_unfold_bottom.png")

	# 4. Fully open final state (Page 1/4 + confirm button)
	_notebook.set_preview_state(0.0, 1.555, 0.0, false, true, true)
	await _wait_frames(4)
	_save_frame(out_dir + "/tutorial_04_open_page1.png")

	# 5. Live open_notebook() animation test + page flip to Page 2/4
	_notebook.open_notebook(0)
	await _notebook.opened
	_notebook.go_to_page(1)
	await get_tree().create_timer(0.45).timeout
	await _wait_frames(3)
	_save_frame(out_dir + "/tutorial_05_open_page2.png")

	print("CAPTURE_DONE")
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame


func _save_frame(res_path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var err: Error = img.save_png(abs_path)
	print("Saved ", res_path, " -> err=", err)
