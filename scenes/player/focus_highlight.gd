extends Node

## Applies the interaction glow to every mesh of the luggage under the reticle.

## Overlay material drawn on top of the aimed item's surfaces.
@export var highlight_material: Material

var _meshes: Array[MeshInstance3D] = []


## Swaps the glow to the newly aimed luggage and clears the previous one.
func set_focus(target: Node3D) -> void:
	_clear()
	if target == null:
		return
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		mesh.material_overlay = highlight_material
		_meshes.append(mesh)


func _clear() -> void:
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = VisualStyleApplier.get_idle_luggage_overlay(mesh)
	_meshes.clear()
