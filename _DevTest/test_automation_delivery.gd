extends SceneTree

## Exercises purchases and transport in the normal gameplay scene.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var main: Node3D = scene.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	await physics_frame
	main.get_node("LandingSequence").emit_signal("sequence_finished")
	var line: Node = get_first_node_in_group(&"sorting_conveyor")
	if line == null:
		printerr("The gameplay scene has no conveyor feed.")
		quit(1)
		return
	var directives: Node = root.get_node("Directives")
	directives.set("balance", 3000)
	if not directives.call("purchase_equipment", &"conveyor"):
		printerr("The base conveyor could not be purchased.")
		quit(1)
		return
	if not directives.call("purchase_equipment", &"fast_motor"):
		printerr("The conveyor motor could not be purchased independently.")
		quit(1)
		return
	var bag: RigidBody3D = main.get_node("Baggage/StarterCase") as RigidBody3D
	if not line.call("place_item", bag):
		printerr("The line did not accept a normal pile suitcase.")
		quit(1)
		return
	await create_timer(4.0).timeout
	var held: RigidBody3D = line.get("bag") as RigidBody3D
	if held != null or is_instance_valid(main.get_node("Hangar/Equipment/Workbench").get("item")):
		printerr("A standalone conveyor should unload to IntakeTray without teleporting to the workbench.")
		quit(1)
		return
	if not await _check_analyzer(main, line, directives) or not _check_appliances(main, directives):
		quit(1)
		return
	print("PASS: gameplay conveyor delivery")
	main.queue_free()
	await process_frame
	quit()


func _check_analyzer(main: Node3D, line: Node, directives: Node) -> bool:
	directives.call("purchase_equipment", &"scanner")
	var scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var shipment: Suitcase = scene.instantiate() as Suitcase
	shipment.contents_data = BaggageContentsData.new()
	shipment.contents_data.is_generated = true
	shipment.contents_data.awaiting_first_open = true
	shipment.contents_data.add_or_update_record(&"wristwatch", Transform3D.IDENTITY)
	main.add_child(shipment)
	if not line.call("place_item", shipment):
		printerr("The analyzer could not receive a shipment.")
		return false
	await create_timer(1.15).timeout
	var operation: Node = main.get_node("SortingOperation")
	var indicator: MeshInstance3D = operation.get_node("Analyzer/Model/HoldIndicator") as MeshInstance3D
	if not operation.get_node("HoldLamp").visible or operation.get_node("PassLamp").visible or indicator.material_override == null:
		printerr("The independent analyzer did not flag the directive hit on its red lamp.")
		return false
	await create_timer(1.65).timeout
	return true


func _check_appliances(main: Node3D, directives: Node) -> bool:
	for id: StringName in [&"cassette_set", &"tape_player", &"coffee_maker", &"desk_fan"]:
		if not directives.call("purchase_equipment", id):
			printerr("Could not purchase %s." % id)
			return false
	var operation: Node = main.get_node("SortingOperation")
	var sound: AudioStreamPlayer3D = operation.get_node("CassetteAudio") as AudioStreamPlayer3D
	operation.get_node("TapeDeck").call("toggle_door")
	if not sound.playing:
		printerr("The tape deck did not start the base cassette.")
		return false
	var first: AudioStream = sound.stream
	operation.get_node("CassetteSet").call("toggle_door")
	if not sound.playing or sound.stream == first:
		printerr("The additional cassette could not be played.")
		return false
	operation.get_node("CoffeeMaker").call("toggle_door")
	var player: Node = main.get_node("Player")
	var timer: Timer = player.get_node("CoffeeTimer") as Timer
	if not is_equal_approx(player.get("_coffee_multiplier"), 1.3) or timer.wait_time != 180.0 or timer.is_stopped():
		printerr("The coffee maker did not apply a 3-minute walk-speed boost.")
		return false
	return operation.get_node("DeskFan").visible
