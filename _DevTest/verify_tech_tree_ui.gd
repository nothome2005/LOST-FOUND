extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var directives: Node = root.get_node_or_null("Directives")
	if directives != null:
		directives.record_item_discovered(&"toy_duck")
		directives.record_item_discovered(&"alarm_clock")
		directives.record_item_discovered(&"travel_camera")
		directives.record_item_discovered(&"crowbar")
		directives.record_archived_luggage(3, 25)

	var scene: PackedScene = load("res://scenes/ui/tech_tree_overlay.tscn")
	var ui: TechTreeOverlay = scene.instantiate() as TechTreeOverlay
	root.add_child(ui)
	ui.visible = true
	ui._switch_tab(&"bestiary", false)
	ui._selected_bestiary_id = &"toy_duck"
	ui._refresh_all()

	for i in range(10):
		await process_frame

	var img_b: Image = root.get_texture().get_image()
	if img_b != null:
		img_b.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/tech_tree_bestiary.png"))

	ui._switch_tab(&"achievements", false)
	ui._selected_achievement_id = &"first_bag"
	ui._refresh_all()

	for i in range(6):
		await process_frame

	var img_a: Image = root.get_texture().get_image()
	if img_a != null:
		img_a.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/tech_tree_achievements.png"))

	ui.queue_free()
	await process_frame
	quit.call_deferred(0)
