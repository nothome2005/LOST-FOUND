extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_PATH: String = "res://_DevTest/screenshots/test_excavation_view.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	root.add_child(sandbox)
	current_scene = sandbox

	for i in range(5):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	aircraft.reveal()
	aircraft.open_ramp()
	var anim: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
	anim.seek(anim.current_animation_length, true)

	for i in range(5):
		await process_frame

	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	# Now excavate 16 bags in the center, exactly as the user did!
	print("Excavating center bags (x = 2, 3, 4, y = 4, 5, 6, 7)...")
	for y in range(4, 8):
		for x in range(2, 5):
			vol.excavate_slot(Vector3i(x, y, 0))

	# Wait for physics settling and collapse
	for i in range(60):
		await physics_frame

	print("After excavation & collapse: manifested = %d, virtual = %d" % [
		vol.get_manifested_node_count(), vol.get_virtual_slot_count()
	])

	var player: Node3D = main.get_node("Player")
	player.global_position = Vector3(53.5, 5.05, 8.0)
	var cam: Camera3D = player.get_node("ShakePivot/Camera3D")
	cam.global_rotation_degrees = Vector3(0, -90, 0)

	for i in range(5):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		var global_path: String = ProjectSettings.globalize_path(SHOT_PATH)
		img.save_png(global_path)
		print("Screenshot saved to: ", global_path)

	sandbox.queue_free()
	quit(0)
