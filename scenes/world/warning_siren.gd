class_name WarningSiren
extends Node3D

## Wall-mounted industrial horn & caged red strobe beacon activated during airside lockdown.

@export_group("Alarm Pulse")
## Peak point-light energy cast into the hangar at the crest of each strobe flash.
@export_range(1.0, 32.0, 0.5) var peak_light_energy: float = 16.0
## Peak emissive brightness of the ribbed red Fresnel dome during each flash.
@export_range(1.0, 20.0, 0.5) var peak_emission_energy: float = 5.5
## Subtle resting lens emission when the siren is idle.
@export_range(0.0, 2.0, 0.05) var idle_emission_energy: float = 0.15
## Seconds per complete strobe flash cycle.
@export_range(0.3, 2.0, 0.02, "suffix:s") var cycle_duration: float = 0.72

@onready var _beacon_light: OmniLight3D = %BeaconLight
@onready var _model: Node3D = %Model

var _dome_material: StandardMaterial3D
var _pulse_tween: Tween


func _ready() -> void:
	_bind_dome_material()
	stop_alarm()


## Starts pulsing both the 3D red Fresnel lens glow and hangar point light.
func start_alarm(duration_sec: float) -> void:
	stop_alarm()
	if is_instance_valid(_beacon_light):
		_beacon_light.visible = true
	var cycles: int = maxi(int(floor(maxf(duration_sec, cycle_duration) / cycle_duration)), 2)
	var rest: float = maxf(cycle_duration - 0.44, 0.05)
	_pulse_tween = create_tween().set_loops(cycles)
	_pulse_tween.tween_method(set_intensity, 0.08, 1.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_method(set_intensity, 1.0, 0.05, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pulse_tween.tween_interval(rest)


## Immediately silences the strobe visual and restores resting lens gloss.
func stop_alarm() -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
	set_intensity(0.0)
	if is_instance_valid(_beacon_light):
		_beacon_light.visible = false


## Drives point light and dome lens emission synchronously in [0.0, 1.0].
func set_intensity(level: float) -> void:
	var clamped: float = clampf(level, 0.0, 1.0)
	if is_instance_valid(_beacon_light):
		_beacon_light.light_energy = peak_light_energy * clamped
	if _dome_material != null:
		_dome_material.emission_energy_multiplier = lerpf(idle_emission_energy, peak_emission_energy, clamped)


## True while the warning strobe light is actively energized.
func is_alarm_active() -> bool:
	return is_instance_valid(_beacon_light) and _beacon_light.visible


func _bind_dome_material() -> void:
	var dome_mesh: MeshInstance3D = _find_mesh_by_prefix(_model, "BeaconDome")
	if dome_mesh == null or dome_mesh.mesh == null or dome_mesh.mesh.get_surface_count() == 0:
		return
	var base: Material = dome_mesh.get_active_material(0)
	if base is StandardMaterial3D:
		var mat: StandardMaterial3D = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.14, 0.08, 1.0)
		mat.emission_energy_multiplier = idle_emission_energy
		dome_mesh.material_override = mat
		_dome_material = mat


func _find_mesh_by_prefix(node: Node, prefix: String) -> MeshInstance3D:
	if not is_instance_valid(node):
		return null
	if node is MeshInstance3D and node.name.begins_with(prefix):
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_mesh_by_prefix(child, prefix)
		if found != null:
			return found
	return null
