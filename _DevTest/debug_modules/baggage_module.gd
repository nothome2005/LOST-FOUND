extends Node

## Trims or expands the hangar pile before the real scene counts it on ready.

## Maximum luggage pieces left on the hangar floor; the beat fires on the penultimate one.
@export_range(2, 200, 1) var max_hangar_baggage: int = 3
## Removes the decorative pile so the hangar matches the trimmed luggage count.
@export var remove_decor: bool = true

## Number of luggage items currently instantiated in the hangar pile.
var current_hangar_count: int = 3

## Backwards compatibility aliases
var max_baggage: int:
	get:
		return max_hangar_baggage
	set(value):
		max_hangar_baggage = value

var keep_count: int:
	get:
		return max_hangar_baggage
	set(value):
		max_hangar_baggage = value


func prepare(main: Node) -> void:
	var pile: Node3D = main.get_node("Baggage")
	var luggage: Array[Node] = []
	for child: Node in pile.get_children():
		if child.is_in_group("luggage"):
			luggage.append(child)

	if luggage.size() > max_hangar_baggage:
		for index: int in range(max_hangar_baggage, luggage.size()):
			var bag: Node = luggage[index]
			pile.remove_child(bag)
			bag.queue_free()
		if remove_decor:
			var decor: Node3D = pile.get_node_or_null("PileDecor")
			if decor != null:
				pile.remove_child(decor)
				decor.queue_free()
		current_hangar_count = max_hangar_baggage
	elif luggage.size() < max_hangar_baggage:
		var needed: int = max_hangar_baggage - luggage.size()
		var template_count: int = luggage.size()
		if template_count > 0:
			for i: int in range(needed):
				var template: RigidBody3D = luggage[i % template_count] as RigidBody3D
				var clone: RigidBody3D = template.duplicate() as RigidBody3D
				var angle: float = float(i) * 2.39996
				var radius: float = 0.5 + 0.2 * float(i % 6)
				var offset: Vector3 = Vector3(cos(angle) * radius, 0.25 + 0.15 * float(i % 5), sin(angle) * radius)
				clone.position = template.position + offset
				pile.add_child(clone)
		current_hangar_count = max_hangar_baggage
	else:
		current_hangar_count = luggage.size()


func describe() -> String:
	return "Ангар: %d шт. (заспавнено %d из %d, прилёт на %d-м)" % [
		max_hangar_baggage, current_hangar_count, max_hangar_baggage, maxi(max_hangar_baggage - 1, 0)
	]
