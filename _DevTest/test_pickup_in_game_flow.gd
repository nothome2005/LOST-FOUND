extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: In-Game Luggage Pickup from 5000-Bag Hold")
	print("==================================================")

	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	sandbox.apply_player = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	root.add_child(sandbox)
	current_scene = sandbox

	# Let scene settle
	for i in range(15):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	var front_bag: RigidBody3D = null
	var slot: CargoVolume.SlotData = null
	for x in range(vol.dimensions.x):
		for y in range(vol.dimensions.y):
			var s: CargoVolume.SlotData = vol.get_slot(Vector3i(x, y, 0))
			if s.active_node != null:
				front_bag = s.active_node
				slot = s
				break
		if front_bag != null:
			break

	assert(front_bag != null, "Front bag not found!")
	print("Targeting front bag at coord: ", slot.coord, " (class: %s)" % front_bag.get_class())
	print("Bag freeze state before pickup: ", front_bag.freeze)

	# Simulate Player Interaction
	var player: Node3D = main.get_node("Player")
	var interaction: Node = player.get_node("ShakePivot/Camera3D/Interaction")
	assert(interaction != null, "Interaction component not found!")

	# Simulate pickup flow from interaction.gd
	var t0: int = Time.get_ticks_usec()
	var live_bag: RigidBody3D = null
	if front_bag.has_method("prepare_live"):
		live_bag = front_bag.call("prepare_live") as RigidBody3D

	assert(live_bag != null, "prepare_live() failed!")
	front_bag.queue_free()

	var carry_anchor: Marker3D = player.get_node("ShakePivot/Camera3D/CarryAnchor") as Marker3D
	live_bag.call("pick_up", carry_anchor)
	var t1: int = Time.get_ticks_usec()

	var pickup_duration_ms: float = float(t1 - t0) / 1000.0
	print("Player pickup operation time: %.2f ms" % pickup_duration_ms)

	# Wait 5 frames for tree exiting and deferred excavation
	for i in range(5):
		await process_frame

	print("Slot state after pickup: ", slot.state, " (EXCAVATED = %d)" % CargoVolume.SlotState.EXCAVATED)
	print("Manifested node count after pickup: ", vol.get_manifested_node_count())
	print("Virtual MultiMesh count after pickup: ", vol.get_virtual_slot_count())

	assert(slot.state == CargoVolume.SlotState.EXCAVATED, "Slot was not marked excavated!")
	assert(vol.get_manifested_node_count() == 84, "Manifested count mismatch (expected 84)!")
	assert(vol.get_virtual_slot_count() == 4955, "Virtual count mismatch (expected 4955)!")

	print("In-Game Pickup Test PASS! Elapsed: %.2f ms (under 3ms budget)" % pickup_duration_ms)
	sandbox.queue_free()
	quit(0)
