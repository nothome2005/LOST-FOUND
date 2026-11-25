extends AutomationStation

## An empty or scanner-cleared bag can be set on the rollers, dropped in, or pushed from the workbench.
signal archive_requested(luggage: Suitcase)

@onready var _rollers: Marker3D = %Rollers


func can_accept(candidate: RigidBody3D) -> bool:
	if not installed or not _is_archive_ready() or not (candidate is Suitcase) or candidate.has_meta(&"archive_in_transit"):
		return false
	var luggage: Suitcase = candidate as Suitcase
	return luggage.is_empty_for_archive() or luggage.is_cleared_by_scanner()


func _is_archive_ready() -> bool:
	var lift: ArchiveLiftSystem = get_tree().get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem
	return lift == null or lift.is_automatic_intake_ready()


func get_door_name() -> String:
	return "Archive Chute"


func get_door_prompt() -> String:
	if not _is_archive_ready():
		return "Archive shaft busy"
	var bench: Node = get_tree().get_first_node_in_group(&"workbench")
	var bench_bag: Suitcase = bench.get("item") as Suitcase if is_instance_valid(bench) else null
	if is_instance_valid(bench_bag):
		return "E  ·  Send workbench bag to archive" if can_accept(bench_bag) else "Empty or scan-clear the bag first"
	return "Drop empty or scan-cleared bag onto rollers"


func toggle_door() -> void:
	if not installed:
		return
	var bench: Node = get_tree().get_first_node_in_group(&"workbench")
	var bench_bag: Suitcase = bench.get("item") as Suitcase if is_instance_valid(bench) else null
	if not is_instance_valid(bench_bag):
		_economy.notification_posted.emit("ARCHIVE CHUTE", "Drop an empty or scanner-cleared bag onto the rollers.", false)
		return
	if not can_accept(bench_bag):
		var reason: String = "Archive shaft is busy." if not _is_archive_ready() else "Remove contents or scan clear before archiving."
		_economy.notification_posted.emit("ARCHIVE CHUTE", reason, false)
		return
	_archive(bench_bag)


## Explains the empty-bag requirement at the rollers.
func get_placement_prompt(candidate: RigidBody3D) -> String:
	if not _is_archive_ready():
		return "Archive shaft busy"
	return "E  ·  Send to the archive" if can_accept(candidate) else "Empty or scanned-clear bags only"


func place_item(candidate: RigidBody3D) -> bool:
	if not can_accept(candidate):
		return false
	_archive(candidate as Suitcase)
	return true


func _on_intake_body_entered(body: Node3D) -> void:
	if body is Suitcase and can_accept(body):
		_archive.call_deferred(body)


func _archive(luggage: Suitcase) -> void:
	if not is_instance_valid(luggage) or not can_accept(luggage):
		return
	luggage.set_meta(&"archive_in_transit", true)
	luggage.begin_automatic_transfer(_rollers)
	run_cycle()
	var slide: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	slide.tween_property(luggage, "global_transform", _rollers.global_transform, 0.22)
	await slide.finished
	if is_instance_valid(luggage) and not luggage.is_queued_for_deletion():
		archive_requested.emit(luggage)
