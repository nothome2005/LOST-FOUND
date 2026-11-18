extends Node

## Trims the hangar pile before the real scene counts it on ready.

## Luggage pieces left on the hangar floor; the beat fires on the penultimate one.
@export_range(2, 33, 1) var keep_count: int = 3
## Removes the decorative pile so the hangar matches the trimmed luggage count.
@export var remove_decor: bool = true


func prepare(main: Node) -> void:
	var pile: Node3D = main.get_node("Baggage")
	var luggage: Array[Node] = []
	for child: Node in pile.get_children():
		if child.is_in_group("luggage"):
			luggage.append(child)
	if luggage.size() <= keep_count:
		return
	for index: int in range(keep_count, luggage.size()):
		var bag: Node = luggage[index]
		pile.remove_child(bag)
		bag.queue_free()
	if remove_decor:
		var decor: Node3D = pile.get_node("PileDecor")
		pile.remove_child(decor)
		decor.queue_free()


func describe() -> String:
	return "Склад: %d шт., прилёт на %d-м" % [keep_count, maxi(keep_count - 1, 0)]
