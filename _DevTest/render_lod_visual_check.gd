extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_CLOSEUP: String = "res://_DevTest/screenshots/lod_closeup_highpoly.png"
const SHOT_DISTANT: String = "res://_DevTest/screenshots/lod_distant_overview.png"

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

	for i in range(10):
		await process_frame

	var player: Node3D = main.get_node("Player")
	var cam: Camera3D = player.get_node("ShakePivot/Camera3D")

	# 1. Close-up: position player 1.5m directly in front of the luggage pile
	# Cargo volume front edge is around Z = -23.5 in aircraft hold or X = 51.5 in world coordinates
	# Let's align player right at the baggage front face (1.5m away)
	player.global_position = Vector3(51.8, 5.4, 7.8)
	cam.global_rotation_degrees = Vector3(-10, -90, 0)

	for i in range(10):
		await process_frame

	var img_close: Image = root.get_texture().get_image()
	if img_close != null:
		var path_close: String = ProjectSettings.globalize_path(SHOT_CLOSEUP)
		img_close.save_png(path_close)
		print("Saved closeup to: ", path_close)

	# 2. Distant overview: position player on ramp (6m away) looking into the cargo hold
	player.global_position = Vector3(56.0, 5.05, 8.0)
	cam.global_rotation_degrees = Vector3(0, -90, 0)

	for i in range(10):
		await process_frame

	var img_dist: Image = root.get_texture().get_image()
	if img_dist != null:
		var path_dist: String = ProjectSettings.globalize_path(SHOT_DISTANT)
		img_dist.save_png(path_dist)
		print("Saved distant overview to: ", path_dist)

	sandbox.queue_free()
	quit(0)
