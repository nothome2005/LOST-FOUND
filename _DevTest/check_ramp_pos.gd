extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true

	root.add_child(sandbox)
	current_scene = sandbox

	for i in range(5):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var ramp_col: Node3D = aircraft.get_node("RampCollision")

	print("Aircraft global_transform: ", aircraft.global_transform)
	print("RampCollision global_position: ", ramp_col.global_position)

	var ramp_door: Node3D = aircraft.get_node_or_null("%RampDoor")
	if ramp_door != null:
		print("RampDoor global_position: ", ramp_door.global_position)

	sandbox.queue_free()
	quit(0)
