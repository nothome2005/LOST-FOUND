extends AutomationStation

## An empty bag can be set on the rollers or pushed into the intake area.
signal archive_requested(luggage: Suitcase)

@onready var _rollers: Marker3D = %Rollers


func can_accept(candidate: RigidBody3D) -> bool:
	return installed and candidate is Suitcase and (candidate as Suitcase).is_empty_for_archive() and not candidate.has_meta(&"archive_in_transit")


## Explains the empty-bag requirement at the rollers.
func get_placement_prompt(candidate: RigidBody3D) -> String:
	return "E  ·  Send to the archive" if can_accept(candidate) else "Empty checked bags only"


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
	var slide: Tween = create_tween()
	slide.tween_property(luggage, "global_transform", _rollers.global_transform, 0.22)
	slide.tween_property(luggage, "global_position", _rollers.global_position + Vector3.DOWN * 0.82, 0.29)
	await slide.finished
	archive_requested.emit(luggage)
