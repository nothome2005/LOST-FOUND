class_name LiquidSloshComponent
extends Node

## Drives real-time gravity-aligned sloshing liquid wobble on glass bottle FindItems.
## Activates _process only when the bound model contains a BottleLiquid mesh with a ShaderMaterial.

@export_group("Slosh Physics")
## Natural spring frequency of the liquid slosh oscillation (rad/s).
@export_range(4.0, 30.0, 0.5) var spring_stiffness: float = 16.0
## Damping factor controlling how quickly the slosh settles.
@export_range(0.5, 12.0, 0.1) var damping: float = 3.2
## Sensitivity to linear movement acceleration.
@export_range(0.0, 1.5, 0.02) var linear_impulse_scale: float = 0.24
## Sensitivity to rotational velocity when tilting/inspecting the bottle.
@export_range(0.0, 1.0, 0.02) var angular_impulse_scale: float = 0.18
## Maximum slosh plane tilt slope.
@export_range(0.1, 0.8, 0.02) var max_wobble: float = 0.42

var _liquid_shader: ShaderMaterial
var _tracked_body: Node3D
var _fizz_audio: AudioStreamPlayer3D
var _player: Node
var _workbench: Node3D
var _prev_pos: Vector3 = Vector3.ZERO
var _prev_vel: Vector3 = Vector3.ZERO
var _prev_up: Vector3 = Vector3.UP
var _wobble: Vector2 = Vector2.ZERO
var _wobble_vel: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_process(false)
	_fizz_audio = get_parent().get_node_or_null("%FizzAudio") as AudioStreamPlayer3D
	if _fizz_audio != null:
		_fizz_audio.pitch_scale = randf_range(0.96, 1.04)


## Binds liquid and glass material overrides onto a newly instantiated find model.
func bind_model(model_root: Node3D, data: FindItemData) -> void:
	_liquid_shader = null
	_wobble = Vector2.ZERO
	_wobble_vel = Vector2.ZERO
	if _fizz_audio != null and _fizz_audio.playing:
		_fizz_audio.stop()
	set_process(false)

	if model_root == null or data == null:
		return

	if data.glass_material != null:
		var glass_mesh: MeshInstance3D = model_root.find_child("BottleGlass", true, false) as MeshInstance3D
		if glass_mesh != null:
			glass_mesh.material_override = data.glass_material

	if data.liquid_material != null:
		var liquid_mesh: MeshInstance3D = model_root.find_child("BottleLiquid", true, false) as MeshInstance3D
		if liquid_mesh != null:
			var unique_mat: Material = data.liquid_material.duplicate() as Material
			liquid_mesh.material_override = unique_mat
			if unique_mat is ShaderMaterial:
				_liquid_shader = unique_mat as ShaderMaterial
				_tracked_body = get_parent() as Node3D
				if _tracked_body != null and _tracked_body.is_inside_tree():
					_prev_pos = _tracked_body.global_position
					_prev_up = _tracked_body.global_basis.y
				_prev_vel = Vector3.ZERO
				set_process(true)


func _process(delta: float) -> void:
	if _liquid_shader == null or _tracked_body == null or not _tracked_body.is_inside_tree():
		set_process(false)
		return
	if delta <= 0.0001:
		return

	var dt: float = minf(delta, 0.05)
	var cur_pos: Vector3 = _tracked_body.global_position
	var cur_up: Vector3 = _tracked_body.global_basis.y

	var vel: Vector3 = (cur_pos - _prev_pos) / dt
	var accel: Vector3 = (vel - _prev_vel) / dt
	var up_vel: Vector3 = (cur_up - _prev_up) / dt

	_prev_pos = cur_pos
	_prev_vel = vel
	_prev_up = cur_up

	# Excite horizontal world-space slosh plane from linear acceleration & tilt velocity
	var impulse_x: float = clampf(-accel.x * linear_impulse_scale + up_vel.x * angular_impulse_scale, -1.2, 1.2)
	var impulse_z: float = clampf(-accel.z * linear_impulse_scale + up_vel.z * angular_impulse_scale, -1.2, 1.2)
	_wobble_vel.x += impulse_x * 6.0 * dt
	_wobble_vel.y += impulse_z * 6.0 * dt

	# Damped harmonic spring integration
	var spring_acc: Vector2 = -_wobble * (spring_stiffness * spring_stiffness) - _wobble_vel * (damping * 2.0)
	_wobble_vel += spring_acc * dt
	_wobble += _wobble_vel * dt

	var mag: float = _wobble.length()
	if mag > max_wobble:
		_wobble = (_wobble / mag) * max_wobble
		_wobble_vel *= 0.6

	_liquid_shader.set_shader_parameter(&"wobble", _wobble)
	_update_fizz_audio()


func _update_fizz_audio() -> void:
	if _fizz_audio == null or _fizz_audio.stream == null or _tracked_body == null:
		return
	var should_play: bool = _is_held_by_player() or _is_at_inspected_workbench()
	if should_play:
		if not _fizz_audio.playing:
			_fizz_audio.play(randf_range(0.10, 1.15))
	elif _fizz_audio.playing:
		_fizz_audio.stop()


func _is_held_by_player() -> bool:
	var parent: Node = _tracked_body.get_parent()
	return parent != null and parent.name == &"CarryAnchor"


func _is_at_inspected_workbench() -> bool:
	if not is_inside_tree():
		return false
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player")
	if _player == null or not _player.has_method(&"is_inspecting") or not bool(_player.call(&"is_inspecting")):
		return false
	var inspected: Node = _player.get(&"_inspection_item") as Node
	if is_instance_valid(inspected) and (inspected.is_ancestor_of(_tracked_body) or _tracked_body.get(&"source_baggage") == inspected):
		return true
	if not is_instance_valid(_workbench):
		_workbench = get_tree().get_first_node_in_group(&"workbench") as Node3D
	if _workbench != null:
		return _workbench.global_position.distance_squared_to(_tracked_body.global_position) <= 2.25
	return false
