extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _wait_frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

## The window can lose focus during unattended runs, which pauses the game.
func _ensure_active() -> void:
	if paused and current_scene != null and current_scene.has_method("set_paused"):
		current_scene.set_paused(false)
		await _wait_frames(2)

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)

func _overlay_count(bag: RigidBody3D) -> int:
	var count: int = 0
	for node: Node in bag.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).material_overlay != null:
			count += 1
	return count

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _wait_frames(90)
	await _ensure_active()
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var hud: CanvasLayer = world.get_node("HUD")
	var tag: PanelContainer = hud.get_node("%FocusTag")
	var context_panel: PanelContainer = hud.get_node("%ContextPanel")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")

	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.14, 0))
	await _wait_frames(15)
	await _ensure_active()
	await _wait_frames(5)
	await _capture("interaction_highlight_aim")
	var material: ShaderMaterial = player.get_node("FocusHighlight").highlight_material
	_check(material.next_pass == null, "the highlight draws the contour only")
	_check(_overlay_count(bag) > 0, "aimed luggage receives the contour overlay")
	_check(tag.visible, "floating prompt is visible on the aimed luggage")
	_check(not context_panel.visible, "bottom context panel yields to the floating prompt")

	var probe_steps: int = 0
	while interaction.get_collider() == bag and probe_steps < 40:
		camera.rotation.y -= 0.01
		interaction.force_raycast_update()
		probe_steps += 1
	await _wait_frames(3)
	await _ensure_active()
	_check(probe_steps < 40, "the reticle can leave the suitcase")
	_check(interaction.get("_target") == bag, "a near miss still selects the aimed suitcase")
	_check(_overlay_count(bag) > 0, "the near-miss target keeps its contour")
	await _capture("interaction_highlight_near_miss")

	camera.rotation.x = 0.4
	await _wait_frames(15)
	await _ensure_active()
	await _wait_frames(2)
	_check(_overlay_count(bag) == 0, "highlight clears when the reticle leaves the luggage")
	_check(not tag.visible, "floating prompt hides when nothing is aimed at")
	await _capture("interaction_highlight_none")

	_check(bench.place_item(bag), "the workbench docks the starter case")
	bag = bench.get("item") as RigidBody3D
	_check(is_instance_valid(bag), "the docked case is the full interactive scene")
	player.position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.14, 0))
	await _wait_frames(15)
	await _ensure_active()
	await _wait_frames(5)
	_check(interaction.get("_target") == bag, "the docked case is still pickable")
	_check(_overlay_count(bag) == 0, "docked luggage gets no contour on the workbench")
	_check(not tag.visible, "docked luggage gets no floating prompt")
	_check(context_panel.visible, "the workbench prompt stays in the bottom panel")
	await _capture("interaction_highlight_workbench")

	player.position = Vector3(0.1, 0.05, 3.0)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(-1.7, 0.75, 3.45))
	await _wait_frames(15)
	await _ensure_active()
	await _wait_frames(2)
	await _capture("interaction_highlight_pile")

	var decor: RigidBody3D = world.get_node("Baggage/PileDecor/DecorDuffelFront")
	player.position = Vector3(-0.5, 0.05, 5.5)
	player.velocity = Vector3.ZERO
	camera.look_at(decor.global_position + Vector3(0, 0.2, 0))
	await _wait_frames(15)
	await _ensure_active()
	await _wait_frames(2)
	_check(interaction.get("_target") == decor, "the aimed pile bag is selected, not the bag behind it")
	_check(_overlay_count(decor) > 0, "the aimed pile bag receives the contour")
	_check(tag.visible, "the floating prompt names the aimed pile bag")
	await _capture("interaction_highlight_pile_front")
	interaction.call("interact")
	await _wait_frames(10)
	_check(interaction.get("held_item") == decor, "the aimed pile bag can actually be taken")

	print("HIGHLIGHT TESTS: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)
