class_name CombinationDials
extends RefCounted

## Manages unwrapped dial detent steps, turn tweens, combination matching, and wear shading.

var steps: Vector3i = Vector3i.ZERO
var _tweens: Array[Tween] = []


func configure(dial_count: int) -> void:
	_tweens.resize(dial_count)


func current_digits() -> Vector3i:
	return Vector3i(steps.x % 10, steps.y % 10, steps.z % 10)


func advance(owner_node: Node, dials: Array[Node3D], index: int, duration: float, on_click: Callable) -> Tween:
	steps[index] += 1
	if _tweens[index] != null:
		_tweens[index].kill()
	var turn: Tween = owner_node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	turn.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tweens[index] = turn
	turn.tween_property(dials[index], "rotation:x", steps[index] * TAU / 10.0, duration)
	turn.finished.connect(on_click)
	return turn


func snap_to(dials: Array[Node3D], combination: Vector3i) -> void:
	for i: int in range(dials.size()):
		if _tweens[i] != null:
			_tweens[i].kill()
		dials[i].rotation.x = combination[i] * TAU / 10.0
	steps = combination


func reset(dials: Array[Node3D]) -> void:
	steps = Vector3i.ZERO
	for turn: Tween in _tweens:
		if turn != null:
			turn.kill()
	_tweens.fill(null)
	for dial: Node3D in dials:
		dial.rotation.x = 0.0


static func apply_wear(dials: Array[Node3D], combination: Vector3i, wear_material: Material) -> void:
	if wear_material == null:
		return
	for i: int in range(dials.size()):
		for child: Node in dials[i].get_children():
			var marking: MeshInstance3D = child as MeshInstance3D
			if marking == null or marking.mesh == null:
				continue
			for surface: int in range(marking.mesh.get_surface_count()):
				var finish: Material = marking.mesh.surface_get_material(surface)
				if finish != null and finish.resource_name == "Ivory dial markings":
					marking.set_surface_override_material(surface, wear_material)
					marking.set_instance_shader_parameter(&"worn_digit", float(combination[i]))
