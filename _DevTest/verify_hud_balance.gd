extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.16, 0.19, 0.21, 1.0)
	bg.size = Vector2(1280, 800)
	root.add_child(bg)

	var hud_scene: PackedScene = load("res://scenes/ui/hud.tscn")
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	root.add_child(hud)
	current_scene = hud

	var economy: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	var out_dir: String = "res://_DevTest/screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	await _wait_frames(4)
	await _save_png(out_dir + "/verify_hud_balance_idle.png")

	if economy != null:
		economy.balance = 85
		economy.balance_changed.emit(85)
		economy.notification_posted.emit("ITEM CONFISCATED", "Wristwatch (+45 CR)", true)
		await create_timer(0.18).timeout
		await _wait_frames(2)
		await _save_png(out_dir + "/verify_hud_balance_credit.png")

		await create_timer(0.6).timeout
		economy.balance = 45
		economy.balance_changed.emit(45)
		economy.notification_posted.emit("SECURITY BREACH!", "1 prohibited item sent to archive (-40 CR)", false)
		await create_timer(0.12).timeout
		await _wait_frames(2)
		await _save_png(out_dir + "/verify_hud_balance_fine.png")

	print("VERIFY_HUD_BALANCE_DONE")
	quit(0)


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _save_png(res_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(res_path))
