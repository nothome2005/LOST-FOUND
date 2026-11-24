extends SceneTree

## Operates the real attachment nodes and tests the decoder's delay.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var attachments_scene: PackedScene = load("res://scenes/baggage/locks/inspection_attachments.tscn") as PackedScene
	var attachments: Node3D = attachments_scene.instantiate() as Node3D
	root.add_child(attachments)
	var padlock: BaggageLock = attachments.get_node("Padlock") as BaggageLock
	var key: BaggageLock = attachments.get_node("Key") as BaggageLock
	var seal: BaggageLock = attachments.get_node("Seal") as BaggageLock
	padlock.set_available(true)
	key.set_available(true)
	seal.set_available(true)
	padlock.operate(padlock.targets[0])
	if padlock.is_released():
		_fail("A padlock opened before its key was found.")
		return
	key.released.connect(padlock.accept_found_key)
	key.operate(key.targets[0])
	padlock.operate(padlock.targets[0])
	if not padlock.is_released():
		_fail("The baggage key could not open the padlock.")
		return
	if seal.apply_inspection_tool(&"master_key", seal.targets[0]):
		_fail("The master key opened a plastic seal.")
		return
	if not seal.apply_inspection_tool(&"seal_cutters", seal.targets[0]) or not seal.is_released():
		_fail("The seal cutters did not release the plastic seal.")
		return
	var combination_scene: PackedScene = load("res://scenes/baggage/locks/combination_lock.tscn") as PackedScene
	var dial_lock: BaggageLock = combination_scene.instantiate() as BaggageLock
	root.add_child(dial_lock)
	dial_lock.wear_combination_digits()
	var worn: int = 0
	for i: int in range(dial_lock.dials.size()):
		for child: Node in dial_lock.dials[i].get_children():
			var marking: MeshInstance3D = child as MeshInstance3D
			if marking != null:
				for surface: int in range(marking.mesh.get_surface_count()):
					if marking.get_surface_override_material(surface) == dial_lock.dial_wear_material and marking.get_instance_shader_parameter(&"worn_digit") == float(i + 1):
						worn += 1
	if worn != 3:
		_fail("Patina did not mark the three actual combination digits.")
		return
	dial_lock.set_available(true)
	if not dial_lock.apply_inspection_tool(&"decoder", dial_lock.targets[0]):
		_fail("The decoder did not start on a combination lock.")
		return
	await create_timer(1.24).timeout
	if dial_lock.is_released():
		_fail("The decoder bypassed its 1.5-second delay.")
		return
	await create_timer(0.4).timeout
	if not dial_lock.is_released():
		_fail("The decoder did not release the dial lock.")
		return
	print("PASS: baggage key, seal cutters and timed dial decoder")
	attachments.queue_free()
	dial_lock.queue_free()
	await process_frame
	quit()


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
