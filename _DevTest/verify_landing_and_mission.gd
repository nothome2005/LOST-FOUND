extends SceneTree

## Verifies full 16s AN-225 tense landing sequence, trail beacons, outdoor MissionBanner UI, and captures screenshots.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	await process_frame
	root.size = Vector2i(1280, 800)

	var settings: GameSettings = root.get_node("Settings") as GameSettings
	settings.set_show_tutorial_hints(true)
	var out_dir: String = "res://_DevTest/screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var main: Node3D = packed.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	await physics_frame
	await process_frame

	var director: CanvasLayer = main.get_node("%TutorialCoordinator") as CanvasLayer
	var notebook: TutorialNotebook = director.get_node("%TutorialNotebook") as TutorialNotebook
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var door: HangarDoor = main.get_node("Hangar/Architecture/Walls/RightFront") as HangarDoor
	var hud: CanvasLayer = main.get_node("%HUD") as CanvasLayer
	var aircraft: An225Mriya = main.get_node("Aircraft") as An225Mriya
	var sequence: LandingSequence = main.get_node("LandingSequence") as LandingSequence
	var bay_light: SpotLight3D = main.get_node("Hangar/Lighting/BayLightRear") as SpotLight3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D

	director.set_intro_active(false)
	player.set_physics_process(false)
	interaction.set_physics_process(false)
	var base_energy: float = bay_light.light_energy

	_check(is_equal_approx(sequence.lock_duration, 16.0), "LandingSequence default lock_duration should be 16.0s")
	_check(sequence.klaxon != null and sequence.rattle != null and sequence.unlock_sfx != null, "Tension audio nodes wired")
	_check(sequence.warning_siren != null and not sequence.flicker_lights.is_empty(), "WarningSiren 3D mesh & flicker fixtures wired")

	# Trigger landing cleanly via penultimate baggage pickup.
	var pile: Node3D = main.get_node("Baggage")
	var bags: Array[RigidBody3D] = []
	for child: Node in pile.get_children():
		if child is RigidBody3D:
			bags.append(child as RigidBody3D)
	for i: int in range(bags.size() - 1):
		sequence._on_item_picked_up(bags[i])

	_check(door.is_locked and not door.is_open, "Hangar exit locked immediately upon approach")
	_check(sequence.warning_siren.is_alarm_active(), "WarningSiren 3D strobe activated")
	_check(sequence.rumble.playing and sequence.klaxon.playing, "Approach roar and klaxon playing")
	_check(aircraft.visible and aircraft.global_position.x < aircraft.landing_position.x, "AN-225 gliding inbound from west")

	# Frame the newly modeled wall-mounted red klaxon + caged Fresnel strobe above the EXIT door during lockdown!
	player.global_position = Vector3(2.25, 0.9, 3.55)
	camera.look_at(sequence.warning_siren.global_position + Vector3(-0.08, 0.12, 0.0))
	await _wait(0.82)
	await _save_png(out_dir + "/verify_warning_siren_active.png")

	# Also look toward the East Middle window as the AN-225 sweeps across the tarmac in approach lights & alarm glow.
	player.global_position = Vector3(2.8, 0.25, -0.5)
	camera.look_at(Vector3(38.0, 4.2, 6.0))
	await _wait(5.9)
	await _save_png(out_dir + "/verify_landing_approach.png")

	# Wait for the full 16.0s tension sequence to unlock the door cleanly.
	var remaining: float = maxf(sequence.lock_duration - 6.72 + 0.5, 1.0)
	await _wait(remaining)

	_check(sequence.is_door_unlocked() and not door.is_locked, "Exit door unlocked after full 16s approach & rollout")
	_check(not sequence.warning_siren.is_alarm_active(), "WarningSiren 3D strobe turned off cleanly at unlock")
	_check(is_equal_approx(bay_light.light_energy, base_energy), "Hangar lighting energy restored identically")
	_check(aircraft.global_position.is_equal_approx(aircraft.landing_position), "Aircraft finished at exact landing_position")
	_check(director.get("_flags").get(&"go_outside_active", false), "go_outside beacon guidance activated on unlock")
	_check(not notebook.visible, "No tutorial video notebook pops up for opening exit doors")

	# Open exit door and capture multi-beacon guidance leading outside toward AN-225 ramp.
	door.toggle_door()
	await _wait(1.3)
	player.global_position = Vector3(1.4, 0.05, 4.0)
	camera.look_at(Vector3(18.0, 1.65, 6.5))
	await process_frame
	await process_frame
	var markers: TutorialObjectives = director.get_node("%TutorialMarkers") as TutorialObjectives
	var wp_label: RichTextLabel = markers.get_node("%WaypointLabel") as RichTextLabel
	_check(markers.visible and markers.get_node("%TrailBeacons").visible, "Trail beacons visible through open doorway")
	_check(markers.get_node("%Waypoint").visible and "OUTSIDE" in wp_label.text, "Waypoint shows OUTSIDE guidance, got: " + wp_label.text)
	await _save_png(out_dir + "/verify_outside_beacons.png")

	# Step outside -> MissionBanner delays 4.0 seconds before appearing, then stays ~5.0 seconds total on screen.
	player.global_position = Vector3(9.5, 0.05, 5.2)
	camera.look_at(Vector3(62.0, 4.2, 8.0))
	director._on_interior_changed(false)
	await _wait(1.0)
	_check(not hud.is_mission_banner_active(), "MissionBanner waits 4 seconds after leaving hangar before showing")
	await _wait(3.35)
	_check(hud.is_mission_banner_active(), "Outdoor MissionBanner launches ~4s after exiting hangar")
	var banner: MissionBanner = hud.get_mission_banner()
	_check(banner.intro_duration * 1.15 + banner.hold_duration + banner.outro_duration >= 4.95, "MissionBanner stays visible ~5.0s")
	await _wait(3.2)
	_check(hud.is_mission_banner_active() and banner.visible and is_equal_approx(banner.modulate.a, 1.0), "MissionBanner stays at full 1.0 alpha through hold window (no premature fade)")
	_check(not markers.get_node("%TrailBeacons").visible and not markers.get_node("%Waypoint").visible, "Beacons pause cleanly while MissionBanner is centered")
	await _save_png(out_dir + "/verify_mission_banner.png")
	await _wait(2.2)
	_check(not hud.is_mission_banner_active(), "MissionBanner fades out cleanly right after ~5.0s total display window")

	# Exit past the yard gate (x >= 18.2) for the first time -> BAGGAGE CART video tutorial pops up immediately.
	var cart: TerminalBaggageCart = main.get_node("TerminalBaggageCart") as TerminalBaggageCart
	player.global_position = Vector3(18.5, 0.05, 10.5)
	camera.look_at(cart.global_position + Vector3(0.0, 0.7, 0.0))
	await process_frame
	await process_frame
	_check(notebook.visible and notebook.get_node("%StepTitleLabel").text == "BAGGAGE CART", "First time exiting past the yard gate opens BAGGAGE CART video tutorial")
	cart.start_push(player)
	await process_frame
	_check(director.get("_progress").is_completed(&"jit_baggage_cart"), "Pushing TerminalBaggageCart completes jit_baggage_cart tutorial")
	cart.stop_push()
	if notebook.visible:
		notebook.confirm()
		await process_frame
	player.global_position = Vector3(16.0, 0.05, 10.5)
	await process_frame
	player.global_position = Vector3(19.0, 0.05, 10.5)
	await process_frame
	_check(not notebook.visible, "Re-crossing the gate does not re-open BAGGAGE CART tutorial")

	# Board the aircraft ramp -> tutorial completes & beacons clear.
	player.global_position = Vector3(47.0, 2.5, 8.0)
	await process_frame
	await process_frame
	_check(not director.get("_flags").get(&"go_outside_active", true), "Beacons deactivated upon boarding AN-225 ramp")
	_check(director.get("_flags").get(&"boarded_aircraft", false), "boarded_aircraft flag recorded upon boarding")

	main.queue_free()
	await process_frame

	# Verify freeing main after landing unlock while still inside does not trigger banner/audio during teardown.
	var second: Node3D = packed.instantiate() as Node3D
	root.add_child(second)
	current_scene = second
	await physics_frame
	var second_dir: CanvasLayer = second.get_node("%TutorialCoordinator") as CanvasLayer
	second_dir.set_intro_active(false)
	second_dir.call(&"_on_landing_door_unlocked")
	var announced_on_exit: Array[bool] = [false]
	second_dir.tree_exiting.connect(func() -> void:
		announced_on_exit[0] = bool(second_dir.get("_mission_announced")))
	second.queue_free()
	await process_frame
	await process_frame
	_check(not announced_on_exit[0], "Scene teardown does not trigger outdoor MissionBanner")

	print("LANDING_AND_MISSION_DONE failures=%d" % _failures)
	quit(1 if _failures > 0 else 0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _save_png(res_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var err: Error = img.save_png(ProjectSettings.globalize_path(res_path))
	_check(err == OK, "Saved screenshot " + res_path)
