extends SceneTree

## Visual and integration check for the upgraded 3D TerminalPC model and TerminalPCUI OS.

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


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(8)

	var hangar: Node3D = world.get_node("Hangar")
	var pc: TerminalPC = hangar.get_node("Equipment/TerminalPC") as TerminalPC
	_check(pc != null, "TerminalPC not found in Hangar/Equipment")

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var hud: CanvasLayer = world.get_node("HUD")
	var dm: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy

	# 0. Verify TerminalPC is locked and screen is powered off before AN-225 arrival
	_check(not dm.equipment_available, "equipment_available must start false")
	_check(not pc.monitor_glow.visible, "MonitorGlow must be off while TerminalPC is unusable")
	_check(is_zero_approx(float(pc.screen_material.get_shader_parameter(&"power_on"))), "CRT power_on must be 0.0 while TerminalPC is unusable")
	_check(pc.get_door_prompt() == pc.prompt_offline, "Prompt must indicate TerminalPC is offline before arrival")
	pc.interact()
	await _wait_frames(2)
	_check(not pc.ui.visible, "TerminalPCUI must not open while TerminalPC is unusable")

	hud.visible = false
	camera.fov = 52.0
	player.position = pc.global_position + Vector3(-1.45, 0.0, 0.45)
	await _wait_frames(2)
	camera.look_at(pc.global_position + Vector3(0.08, 0.86, 0.0))
	await _wait_frames(4)
	await _capture("verify_terminal_3d_offline")

	# Populate a realistic mid-shift state before taking 3D & UI shots
	dm.set_equipment_available(true)
	await _wait_frames(2)
	_check(pc.monitor_glow.visible, "MonitorGlow must turn on once equipment_available is true")
	_check(is_equal_approx(float(pc.screen_material.get_shader_parameter(&"power_on")), 1.0), "CRT power_on must be 1.0 once usable")
	_check(pc.get_door_prompt() == pc.prompt_action, "Prompt must allow logging in once usable")
	dm.balance = 1450
	dm.emit_signal("balance_changed", dm.balance)
	dm.confiscate_item(&"wristwatch", "Wristwatch")
	dm.process_scrap_item(&"sunglasses", "Sunglasses", 24)
	dm.record_sorting_error(&"folded_scarf", "Folded Scarf", 15, false)
	dm.record_archived_luggage(3, 20)
	dm.purchase_equipment(&"conveyor")
	dm.purchase_equipment(&"turtle")
	dm.purchase_equipment(&"tape_player")
	dm.purchase_equipment(&"cassette_set")
	dm.purchase_equipment(&"desk_fan")
	await _wait_frames(6)

	# 1. Close-up 3D shot of TerminalPC + amenities + live CRT screen
	hud.visible = false
	camera.fov = 52.0
	player.position = pc.global_position + Vector3(-1.45, 0.0, 0.45)
	await _wait_frames(2)
	camera.look_at(pc.global_position + Vector3(0.08, 0.86, 0.0))
	await _wait_frames(6)
	await _capture("verify_terminal_3d_quarter")

	# 2. Front close-up on the CRT monitor & keyboard to verify screen UV orientation
	player.position = pc.global_position + Vector3(-0.78, 0.0, 0.02)
	await _wait_frames(2)
	camera.look_at(pc.global_position + Vector3(0.14, 0.96, 0.0))
	await _wait_frames(6)
	await _capture("verify_terminal_3d_screen")

	# 3. Open TerminalPCUI (restore HUD visibility first to verify HUD hides itself!)
	hud.visible = true
	pc.interact()
	await _wait_frames(6)

	var ui: TerminalPCUI = pc.ui
	_check(ui.visible, "TerminalPCUI must be visible after interact()")
	var hud_layout: Control = hud.get_node("%Layout") as Control
	var hud_crosshair: Control = hud.get_node("%CrosshairCenter") as Control
	_check(not hud_layout.visible, "HUD Layout must be hidden while TerminalPCUI is open")
	_check(not hud_crosshair.visible, "HUD CrosshairCenter must be hidden while TerminalPCUI is open")

	# Tab 0: Security Directives
	ui.tab_container.current_tab = 0
	await _wait_frames(4)
	await _capture("verify_terminal_ui_directives")

	# Tab 1: Equipment Shop
	ui.tab_container.current_tab = 1
	await _wait_frames(4)
	await _capture("verify_terminal_ui_shop")

	# Tab 2: Shift Log & Telemetry
	ui.tab_container.current_tab = 2
	await _wait_frames(4)
	await _capture("verify_terminal_ui_log")

	# Close terminal and verify HUD restores cleanly
	ui.close()
	await _wait_frames(4)
	_check(not ui.visible, "TerminalPCUI must close cleanly")
	_check(hud_layout.visible, "HUD Layout must restore when TerminalPCUI closes")
	_check(hud_crosshair.visible, "HUD CrosshairCenter must restore when TerminalPCUI closes")

	world.queue_free()
	await _wait_frames(2)
	print("TERMINAL PC VERIFICATION: ", "ALL PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
