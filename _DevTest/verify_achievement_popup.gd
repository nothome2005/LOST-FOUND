extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var hud_scene: PackedScene = load("res://scenes/ui/hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	root.add_child(hud)

	for i in range(4):
		await process_frame

	var directives: Node = root.get_node_or_null("Directives")
	if directives != null:
		directives.record_archived_luggage(1, 25)

	# Wait 0.45s so the pop-in tween finishes and the banner is fully visible
	await create_timer(0.45).timeout
	var toast: Control = hud.get_node_or_null("%AchievementToast") as Control
	if toast != null:
		print("TOAST pos=", toast.position, " size=", toast.size, " scale=", toast.scale, " anchors=", [toast.anchor_left, toast.anchor_top, toast.anchor_right, toast.anchor_bottom])

	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/hud_achievement_popup.png"))

	hud.queue_free()
	await process_frame
	quit.call_deferred(0)
