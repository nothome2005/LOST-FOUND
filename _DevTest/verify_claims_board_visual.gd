extends SceneTree

const SHOT_DIR: String = "res://_DevTest/screenshots/"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURE: " + filename)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		printerr("FAIL: " + msg)
		_failures += 1


func _verify_sheet_idle(world: Node, board: ClaimsBoard, label: String) -> void:
	# Measure actual GPU draw calls: idle UPDATE_ONCE vs UPDATE_DISABLED vs UPDATE_ALWAYS.
	await RenderingServer.frame_post_draw
	var draws_once_idle: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

	var all_boards: Array[Node] = world.get_tree().get_nodes_in_group("claims_board")
	for b_node: Node in all_boards:
		if b_node is ClaimsBoard:
			for s: ClaimsBoardSheet in (b_node as ClaimsBoard)._sheets:
				if s.visible:
					s.sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
					s.preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await _wait_frames(2)
	await RenderingServer.frame_post_draw
	var draws_always: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

	for b_node: Node in all_boards:
		if b_node is ClaimsBoard:
			for s: ClaimsBoardSheet in (b_node as ClaimsBoard)._sheets:
				if s.visible:
					s.sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
					s.preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _wait_frames(2)
	await RenderingServer.frame_post_draw
	var draws_disabled: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

	print("%s draw_calls: idle_once=%d, disabled=%d, always=%d (saved=%d)" % [
		label, draws_once_idle, draws_disabled, draws_always, draws_always - draws_once_idle
	])
	_check(
		draws_once_idle <= draws_disabled + 2,
		"%s: Idle UPDATE_ONCE draw calls (%d) should match UPDATE_DISABLED (%d)!" % [label, draws_once_idle, draws_disabled]
	)
	_check(
		draws_always > draws_once_idle,
		"%s: UPDATE_ALWAYS (%d) should have more draw calls than idle UPDATE_ONCE (%d)!" % [label, draws_always, draws_once_idle]
	)
	# Trigger refresh again so sheet remains crisp after test toggling.
	board.refresh_board()
	await _wait_frames(4)


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(8)

	var hangar: Node3D = world.get_node("Hangar")
	var claims_board: ClaimsBoard = hangar.get_node("Equipment/ClaimsBoard") as ClaimsBoard
	_check(claims_board != null, "ClaimsBoard not found")
	_check(hangar.get_node_or_null("Equipment/NoticeBoard") == null, "NoticeBoard must be removed")
	_check(world.get_tree().get_nodes_in_group("claims_board").size() == 1, "Exactly one claims_board must exist")

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var hud: CanvasLayer = world.get_node("HUD")
	hud.visible = false
	camera.fov = 55.0
	var front_dir: Vector3 = -claims_board.global_transform.basis.z.normalized()
	player.position = claims_board.global_position + front_dir * 1.65
	await _wait_frames(4)
	camera.look_at(claims_board.global_position + Vector3(0.0, 1.56, 0.0))
	await _wait_frames(4)

	await _verify_sheet_idle(world, claims_board, "Initial")
	await _capture("claims_board_redesign_wanted")

	# Confiscate wristwatch: item must remain prohibited for the duration of the circular
	var dm: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	_check(dm.get_board_entries(4).size() == 1, "Starter circular must have 1 prohibited item")
	dm.confiscate_item(&"wristwatch", "Wristwatch")
	_check(dm.is_item_prohibited(&"wristwatch"), "Wristwatch must stay prohibited during active circular")
	await _wait_frames(6)
	await _capture("claims_board_redesign_confiscated")

	# Test 4 simultaneous prohibited items (max escalation)
	var ContrabandEntryScript = preload("res://scripts/resources/contraband_entry.gd")
	var sheets: Array[ClaimsBoardSheet] = claims_board._sheets
	if sheets.size() >= 4:
		var specs: Array[Array] = [
			[&"sealed_dispatch", "Sealed Dispatch", 150],
			[&"sunglasses", "Sunglasses", 50],
			[&"water_bottle", "Water Bottle", 35],
			[&"toy_duck", "Rubber Duck", 40],
		]
		var xs: Array[float] = claims_board._compute_slot_x_positions(4)
		for i: int in range(4):
			var e = ContrabandEntryScript.new()
			e.item_id = specs[i][0]
			e.display_name = specs[i][1]
			e.reward_per_unit = specs[i][2]
			sheets[i].position = Vector3(xs[i], ClaimsBoard.BOARD_SURFACE_Y, ClaimsBoard.BOARD_SURFACE_Z)
			sheets[i].scale = Vector3.ONE * 0.90
			sheets[i].setup_entry(e)
		await _wait_frames(6)
		await _capture("claims_board_redesign_edge_cases")

	world.queue_free()
	print("CLAIMS BOARD TEST: ", "ALL PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
