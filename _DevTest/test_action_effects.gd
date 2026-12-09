extends SceneTree

## Exercises the gameplay events that trigger the short world-space effects.
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var button: RedButton = preload("res://scenes/world/red_button.tscn").instantiate()
	root.add_child(button)
	var ripple: CPUParticles3D = button.get_node_or_null("PressRipple")
	button.set_locked_by_cage(true)
	button.interact()
	_check(ripple != null and not ripple.emitting, "Locked button stays quiet")
	button.set_locked_by_cage(false)
	button.interact()
	_check(ripple != null and ripple.emitting, "Accepted press sends a ripple")

	var lock: BaggageLock = preload("res://scenes/baggage/locks/toggle_latch.tscn").instantiate()
	root.add_child(lock)
	var sparks: CPUParticles3D = lock.get_node_or_null("ReleaseSparks")
	_check(sparks != null and not sparks.emitting, "Latch stays quiet before release")
	lock.set_available(true)
	lock.operate(lock.targets[0])
	await lock.released
	_check(sparks != null and sparks.emitting, "Opening the latch emits sparks")

	var tube: SortingTube = preload("res://scenes/items/sorting_tube.tscn").instantiate()
	root.add_child(tube)
	var stamp: CPUParticles3D = tube.get_node_or_null("VerdictStamp")
	await _sort(tube, &"ceramic_cat")
	_check(stamp != null and stamp.emitting, "Correct sort shows a stamp")
	var first_mesh: Mesh = stamp.mesh if stamp != null else null
	await _sort(tube, &"wristwatch")
	_check(stamp != null and stamp.emitting and stamp.mesh != first_mesh, "Next verdict replaces the previous mark")
	await create_timer(1.3).timeout
	for effect: CPUParticles3D in [stamp, ripple, sparks]:
		_check(effect != null and not effect.emitting, "Effects end on their own")
	print("Action effect failures: ", _failures)
	quit(1 if _failures else 0)


## Sends the registry item through the real suction and verdict path.
func _sort(tube: SortingTube, id: StringName) -> void:
	var item: FindItem = preload("res://scenes/items/find_item.tscn").instantiate()
	root.add_child(item)
	item.setup_item(FindItemRegistry.get_item_data(id))
	if tube.suck_item(item):
		await tube.item_sorted
	else:
		_check(false, "Tube accepts the test item")


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", description)
