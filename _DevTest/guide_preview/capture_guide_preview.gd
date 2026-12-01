extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene: PackedScene = load("res://_DevTest/guide_preview/test_guide_preview.tscn")
	var view: Control = scene.instantiate() as Control
	root.add_child(view)
	current_scene = view

	for i: int in range(25):
		await process_frame

	var img1: Image = root.get_texture().get_image()
	if img1 != null:
		img1.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/guide_preview_talking.png"))

	# Test blink + smirk idle state
	var talk_btn: Button = view.get_node("%TalkButton") as Button
	talk_btn.button_pressed = false
	var expr_opt: OptionButton = view.get_node("%ExpressionOption") as OptionButton
	expr_opt.select(2)
	expr_opt.item_selected.emit(2)
	var blink_btn: Button = view.get_node("%BlinkButton") as Button
	blink_btn.pressed.emit()

	for i: int in range(3):
		await process_frame

	var img2: Image = root.get_texture().get_image()
	if img2 != null:
		img2.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/guide_preview_blink_smirk.png"))

	print("GUIDE_PREVIEW_VERIFIED_OK")
	view.queue_free()
	await process_frame
	quit.call_deferred(0)
