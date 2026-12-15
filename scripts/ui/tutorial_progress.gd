class_name TutorialProgress
extends RefCounted

## Tracks discovered, queued, completed, and seen tutorial steps (with editor replay support).

var queue: Array[StringName] = []
var encountered: Array[StringName] = []
var completed: Array[StringName] = []
var known_at_start: Array[StringName] = []

var _replaying_in_editor: bool = false
var _replay_seen: Array[StringName] = []


func configure(replaying_in_editor: bool) -> void:
	_replaying_in_editor = replaying_in_editor
	known_at_start.assign(seen_steps())


func seen_steps() -> Array[StringName]:
	return _replay_seen if _replaying_in_editor else Settings.seen_tutorial_steps


func mark_seen(step: StringName) -> void:
	if _replaying_in_editor:
		if not _replay_seen.has(step):
			_replay_seen.append(step)
	else:
		Settings.mark_tutorial_step_seen(step)


func is_seen(step: StringName) -> bool:
	return seen_steps().has(step)


func is_completed(step: StringName) -> bool:
	return completed.has(step)


func is_encountered(step: StringName) -> bool:
	return encountered.has(step)


func is_known_at_start(step: StringName) -> bool:
	return known_at_start.has(step)


func discover(step: StringName) -> bool:
	if encountered.has(step) or known_at_start.has(step):
		return false
	encountered.append(step)
	if is_seen(step):
		return false
	if completed.has(step) or not Settings.show_tutorial_hints:
		mark_seen(step)
		return false
	queue.append(step)
	return true


func complete(step: StringName) -> bool:
	if completed.has(step):
		return false
	completed.append(step)
	if queue.has(step):
		queue.erase(step)
		mark_seen(step)
	return true


func mark_encountered(step: StringName) -> void:
	if not encountered.has(step):
		encountered.append(step)


func flush_queue_as_seen() -> void:
	for step: StringName in queue:
		mark_seen(step)
	queue.clear()
