extends SceneTree

const LIVE: Array[PackedScene] = [
	preload("res://scenes/items/spinner_suitcase.tscn"),
	preload("res://scenes/items/duck_bag.tscn"),
	preload("res://scenes/items/travel_duffel.tscn"),
	preload("res://scenes/items/leather_trunk.tscn"),
	preload("res://scenes/items/metal_case.tscn"),
]
const PILE: Array[PackedScene] = [
	preload("res://scenes/items/spinner_suitcase_pile.tscn"),
	preload("res://scenes/items/duck_bag_pile.tscn"),
	preload("res://scenes/items/travel_duffel_pile.tscn"),
	preload("res://scenes/items/leather_trunk_pile.tscn"),
	preload("res://scenes/items/metal_case_pile.tscn"),
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for index: int in range(LIVE.size()):
		print("=== %s ===" % LIVE[index].resource_path.get_file())
		_report(LIVE[index].instantiate(), "LIVE")
		_report(PILE[index].instantiate(), "PILE")
	quit(0)


func _report(item: Node, label: String) -> void:
	var total: int = 0
	var shadow: int = 0
	var rows: Array[String] = []
	for child: Node in item.find_children("*", "MeshInstance3D", true, false):
		var geometry: MeshInstance3D = child as MeshInstance3D
		if geometry.mesh == null:
			continue
		var tris: int = 0
		for surface: int in range(geometry.mesh.get_surface_count()):
			var indices: PackedInt32Array = geometry.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			tris += indices.size() / 3
		total += tris
		var casts: bool = geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if casts:
			shadow += tris
		if String(child.name).begins_with("Zipper") or String(child.name).contains("Row"):
			rows.append("%s cast=%d tris=%d" % [child.name, geometry.cast_shadow, tris])
	print("  %s: %d tris total, %d shadow-casting; zipper rows: %s" % [label, total, shadow, rows])
	item.free()