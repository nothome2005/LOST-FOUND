extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	await process_frame
	root.size = Vector2i(1280, 800)
	var test_scene: PackedScene = load("res://_DevTest/test_tutorial_notebook.tscn")
	var host: Control = test_scene.instantiate() as Control
	root.add_child(host)
	current_scene = host
	host.get_node("%TestControlsBar").visible = false

	var nb: TutorialNotebook = host.get_node("%TutorialNotebook") as TutorialNotebook
	nb.notebook_data = load("res://resources/ui/tutorial_pages_en.tres") as TutorialNotebookData
	nb._apply_cover_data()

	var markers_scene: PackedScene = load("res://scenes/ui/tutorial_markers.tscn")
	var markers: TutorialObjectives = markers_scene.instantiate() as TutorialObjectives
	host.add_child(markers)

	var out_dir: String = "res://_DevTest/screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	var dummy_btn: Button = Button.new()
	dummy_btn.position = Vector2(28, 24)
	dummy_btn.size = Vector2(188, 54)
	host.add_child(dummy_btn)
	markers.show_spotlight(dummy_btn, "OPEN DOSSIER [TAB]")

	var failures: int = 0
	var instructions: RichTextLabel = nb.get_node("%InstructionsRichText")
	var heading: RichTextLabel = nb.get_node("%InstructionsHeadingLabel")
	var tip: RichTextLabel = nb.get_node("%TipLabel")
	var video: VideoStreamPlayer = nb.get_node("%PreviewVideo")
	var progress: ProgressBar = nb.get_node("%VideoProgress")
	if nb.notebook_data.pages.size() != 16:
		failures += 1
		printerr("FAIL: Expected 16 tutorial pages")

	# Capture closed cover first
	nb.set_preview_state(0.0, 0.0, 1.555, true, false, false)
	await _wait_frames(4)
	if await _save_png(out_dir + "/verify_cover.png") != OK:
		failures += 1

	for i: int in range(nb.notebook_data.pages.size()):
		var page: TutorialPageData = nb.notebook_data.pages[i]
		nb.open_steps([page.step_id])
		await nb.opened
		await _wait_frames(3)
		var lines: int = instructions.get_line_count()
		var ch: int = instructions.get_content_height()
		var sy: float = instructions.size.y
		print("Page %d (%s): lines=%d content_h=%d box_h=%.1f heading_h=%d tip_h=%d" % [
			i + 1, page.step_id, lines, ch, sy, heading.get_content_height(), tip.get_content_height()
		])
		if lines != 3 or page.instructions_bbcode.split("\n").size() != 3:
			failures += 1
			printerr("FAIL: %s expected 3 lines, got %d" % [page.step_id, lines])
		if float(ch) > sy:
			failures += 1
			printerr("FAIL: %s content_height %d > size.y %.1f" % [page.step_id, ch, sy])
		if heading.get_content_height() > heading.size.y or tip.get_content_height() > tip.size.y:
			failures += 1
			printerr("FAIL: %s heading or tip overflows" % page.step_id)
		if not video.is_playing() or progress.value <= 0.0:
			failures += 1
			printerr("FAIL: %s video did not advance" % page.step_id)
		if await _save_png(out_dir + "/verify_page_%02d_%s.png" % [i + 1, page.step_id]) != OK:
			failures += 1

	if not await _preview_loops(video):
		failures += 1
		printerr("FAIL: The final preview did not loop")
	print("VERIFY_DONE failures=%d" % failures)
	quit(failures)


func _preview_loops(video: VideoStreamPlayer) -> bool:
	var deadline: SceneTreeTimer = create_timer(maxf(video.get_stream_length(), 6.0) + 1.0)
	var previous: float = video.stream_position
	while video.is_playing() and deadline.time_left > 0.0:
		await process_frame
		var position: float = video.stream_position
		if position + 0.5 < previous:
			return true
		previous = position
	return false


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _save_png(res_path: String) -> Error:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 800):
		printerr("FAIL: Screenshot is %s, expected 1280x800" % img.get_size())
		return ERR_INVALID_DATA
	var result: Error = img.save_png(ProjectSettings.globalize_path(res_path))
	if result != OK:
		printerr("FAIL: Screenshot %s could not be saved (%s)" % [res_path, error_string(result)])
	return result
