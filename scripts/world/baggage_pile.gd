@tool
class_name BaggagePile
extends Node3D

## Controls how many starting bags remain active in the hangar pile.

@export_group("Balance")
## Number of interactive bags kept at shift start (minimum 2 for LandingSequence).
@export_range(2, 33, 1) var starting_bag_count: int = 33:
	set(value):
		starting_bag_count = maxi(value, 2)
		if is_inside_tree():
			_apply_bag_count()


func _ready() -> void:
	_apply_bag_count()


func _apply_bag_count() -> void:
	var bags: Array[Node3D] = _collect_ordered_bags()
	var keep_count: int = mini(starting_bag_count, bags.size())
	var is_editor: bool = Engine.is_editor_hint()
	var max_kept_y: float = 0.0

	for i: int in range(bags.size()):
		var bag: Node3D = bags[i]
		var should_keep: bool = i < keep_count
		if should_keep:
			max_kept_y = maxf(max_kept_y, bag.position.y)
		if is_editor:
			bag.visible = should_keep
		elif should_keep:
			bag.visible = true
		else:
			remove_child(bag)
			bag.queue_free()

	_apply_decor_count(keep_count, bags.size(), max_kept_y, is_editor)


func _apply_decor_count(keep_count: int, total_bags: int, max_kept_y: float, is_editor: bool) -> void:
	var decor_root: Node = get_node_or_null("PileDecor")
	if decor_root == null:
		return
	var decor_nodes: Array[Node3D] = []
	for child: Node in decor_root.get_children():
		if child is Node3D:
			decor_nodes.append(child as Node3D)
	decor_nodes.sort_custom(_compare_height)

	var ratio: float = 0.0
	if total_bags > 2:
		ratio = clampf(float(keep_count - 2) / float(total_bags - 2), 0.0, 1.0)
	var keep_decor: int = roundi(float(decor_nodes.size()) * ratio)
	var full_pile: bool = keep_count >= total_bags

	for i: int in range(decor_nodes.size()):
		var decor: Node3D = decor_nodes[i]
		var should_keep: bool = i < keep_decor and (full_pile or decor.position.y <= max_kept_y)
		if is_editor:
			decor.visible = should_keep
		elif should_keep:
			decor.visible = true
		else:
			decor_root.remove_child(decor)
			decor.queue_free()


func _collect_ordered_bags() -> Array[Node3D]:
	var starter: Array[Node3D] = []
	var others: Array[Node3D] = []
	for child: Node in get_children():
		if not child.is_in_group(&"luggage") or not (child is Node3D):
			continue
		var bag: Node3D = child as Node3D
		if bag.is_in_group(&"tutorial_starter"):
			starter.append(bag)
		else:
			others.append(bag)
	others.sort_custom(_compare_height)
	starter.append_array(others)
	return starter


func _compare_height(a: Node3D, b: Node3D) -> bool:
	return a.position.y < b.position.y
