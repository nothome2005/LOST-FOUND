class_name EnvironmentBlender
extends WorldEnvironment

## Crossfades the world environment between the exterior airfield setup
## and the warm hangar interior while the player moves through the zone.

## Reports whether the player has crossed into the hangar interior.
signal interior_changed(inside: bool)

@export_group("Interior")
## Environment that reproduces the warehouse interior look.
@export var interior_environment: Environment
## Fade time between the exterior and interior environments.
@export_range(0.1, 5.0, 0.1, "suffix:s") var transition_duration: float = 1.2

@export_group("Sun Shadows")
## Primary directional sun light whose shadow cascades adapt between interior and airfield.
@export var sun_light: DirectionalLight3D
## Tight shadow range inside the hangar for higher texel density and fewer outdoor shadow casters.
@export_range(10.0, 60.0, 1.0, "suffix:m") var interior_shadow_distance: float = 28.0
## Cascade split fractions inside the hangar.
@export var interior_shadow_splits: Vector3 = Vector3(0.28, 0.55, 0.80)
## Full shadow range outdoors on the airfield.
@export_range(40.0, 200.0, 1.0, "suffix:m") var exterior_shadow_distance: float = 110.0
## Cascade split fractions outdoors on the airfield.
@export var exterior_shadow_splits: Vector3 = Vector3(0.06, 0.18, 0.46)

const BLENDED_PROPERTIES: Array[StringName] = [
	&"ambient_light_color", &"ambient_light_energy", &"ambient_light_sky_contribution",
	&"tonemap_exposure", &"tonemap_agx_white", &"tonemap_agx_contrast",
	&"ssao_radius", &"ssao_intensity", &"ssao_detail", &"ssao_light_affect",
	&"ssil_radius", &"ssil_intensity",
	&"glow_intensity", &"glow_bloom", &"glow_hdr_threshold",
	&"fog_density", &"fog_sun_scatter", &"fog_aerial_perspective", &"fog_sky_affect",
	&"volumetric_fog_density", &"volumetric_fog_albedo", &"volumetric_fog_anisotropy",
	&"volumetric_fog_length",
]
const INTERIOR_FOG_OFF: Array[StringName] = [
	&"fog_density", &"fog_sun_scatter", &"fog_aerial_perspective", &"fog_sky_affect",
]

@onready var interior_zone: Area3D = %InteriorZone

var _exterior: Environment
var _interior_values: Dictionary[StringName, Variant] = {}
var _blend: float = 0.0
var _tween: Tween


func _ready() -> void:
	assert(interior_environment != null, "Interior environment must be assigned!")
	_exterior = environment
	environment = _exterior.duplicate()
	_cache_interior_values()
	_snap_to_player.call_deferred()


func _on_interior_zone_body_entered(_body: Node3D) -> void:
	interior_changed.emit(true)
	_fade_to(1.0)


func _on_interior_zone_body_exited(_body: Node3D) -> void:
	interior_changed.emit(false)
	_fade_to(0.0)


func _snap_to_player() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	var inside: bool = player == null or interior_zone.overlaps_body(player)
	_apply(1.0 if inside else 0.0)
	interior_changed.emit(inside)


func _cache_interior_values() -> void:
	for property: StringName in BLENDED_PROPERTIES:
		_interior_values[property] = interior_environment.get(property)
	for property: StringName in INTERIOR_FOG_OFF:
		_interior_values[property] = 0.0


func _fade_to(target: float) -> void:
	if is_equal_approx(_blend, target):
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_apply, _blend, target, transition_duration)


func _apply(blend: float) -> void:
	_blend = blend
	environment.fog_enabled = true
	for property: StringName in BLENDED_PROPERTIES:
		var from_value: Variant = _exterior.get(property)
		var to_value: Variant = _interior_values[property]
		if from_value is Color:
			environment.set(property, (from_value as Color).lerp(to_value as Color, blend))
		else:
			environment.set(property, lerpf(float(from_value), float(to_value), blend))
	if sun_light != null:
		sun_light.directional_shadow_max_distance = lerpf(exterior_shadow_distance, interior_shadow_distance, blend)
		sun_light.directional_shadow_split_1 = lerpf(exterior_shadow_splits.x, interior_shadow_splits.x, blend)
		sun_light.directional_shadow_split_2 = lerpf(exterior_shadow_splits.y, interior_shadow_splits.y, blend)
		sun_light.directional_shadow_split_3 = lerpf(exterior_shadow_splits.z, interior_shadow_splits.z, blend)
