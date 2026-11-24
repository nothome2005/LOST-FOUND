extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load(SANDBOX_SCENE) as PackedScene
	var sandbox: Node3D = scene.instantiate() as Node3D
	sandbox.set("apply_upgrades", false)
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.set("ramp_open", true)
	aircraft_module.set("max_aircraft_baggage", 5000)
	root.add_child(sandbox)
	current_scene = sandbox
	await physics_frame
	await physics_frame

	var main: Node3D = sandbox.get_node("Main") as Node3D
	var aircraft: An225Mriya = main.get_node("Aircraft") as An225Mriya
	var volume: CargoVolume = aircraft.cargo_hold.get_node("CargoVolume") as CargoVolume
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	var carry_anchor: Marker3D = interaction.get("carry_anchor") as Marker3D
	var excavated: Array[Vector3i] = []
	volume.slot_excavated.connect(func(coord: Vector3i, _bag: RigidBody3D) -> void: excavated.append(coord))

	for depth: int in range(2):
		var coord: Vector3i = Vector3i(0, 3, depth)
		var slot: CargoVolume.SlotData = volume.get_slot(coord)
		var proxy: PileBag = slot.active_node as PileBag
		if proxy == null:
			_fail("No physical bag at %s." % coord)
			return
		var seed_before_pickup: int = proxy.shipment_seed
		var target: Vector3 = proxy.collision.global_position
		interaction.look_at_from_position(target - aircraft.global_basis.z * 1.4, target)
		interaction.force_raycast_update()
		if interaction.get_collider() != proxy:
			_fail("The player ray did not reach the expected bag at %s." % coord)
			return
		interaction.call("interact")
		var held: Suitcase = interaction.get("held_item") as Suitcase
		if held == null or held.get_parent() != carry_anchor or held.shipment_seed != seed_before_pickup:
			_fail("The player did not receive the original bag's interactive suitcase.")
			return
		for frame: int in range(3):
			await process_frame
		if is_instance_valid(proxy) or slot.active_node != null or slot.state != CargoVolume.SlotState.EXCAVATED or excavated.count(coord) != 1:
			_fail("The picked bag's cargo slot did not finish excavation exactly once.")
			return
		var behind: CargoVolume.SlotData = volume.get_slot(coord + Vector3i(0, 0, 1))
		if behind.state != CargoVolume.SlotState.ACTIVE_FRONT or not is_instance_valid(behind.active_node):
			_fail("The next bag behind %s was not exposed after hand pickup." % coord)
			return
		var carrier: CarryComponent = interaction.get("carry_component") as CarryComponent
		carrier.release_held_item()
		held.place(Transform3D(Basis.IDENTITY, Vector3(40, 0.25, 3)))
		await physics_frame

	sandbox.queue_free()
	await process_frame
	print("PASS: manual pickup from the 5000-bag aircraft hold exposes the next luggage slot")
	quit()


func _fail(message: String) -> void:
	printerr("FAIL: ", message)
	quit(1)
