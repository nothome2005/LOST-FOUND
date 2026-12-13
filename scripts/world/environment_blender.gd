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

@export_group("Exterior")
## Spatial parent for the optional lighting scene supplied by the current style.
@export var exterior_light_anchor: Node3D
## Equirectangular cover textures in menu order, starting with Cirrus.
@export var cloud_covers: Array[Texture2D]
## Amount of blue removed from the sky gradient in the Overcast preset.
@export_range(0.0, 1.0, 0.05) var overcast_desaturation: float = 0.85

@export_group("Sun Shadows")
## Primary directional sun light whose shadow cascades adapt between interior and airfield.
@export var sun_light: DirectionalLight3D
## Window shafts authored for the daytime sun.
@export var daytime_window_rays: Node3D
## Optional interior spot lights that cast shadows when Enhanced Lighting is enabled.
@export var enhanced_shadow_lights: Array[SpotLight3D] = []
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
	&"ssao_radius", &"ssao_intensity", &"ssao_power", &"ssao_detail", &"ssao_light_affect",
	&"ssil_radius", &"ssil_intensity",
	&"glow_intensity", &"glow_bloom", &"glow_hdr_threshold",
	&"fog_light_color", &"fog_density", &"fog_light_energy", &"fog_sun_scatter", &"fog_aerial_perspective", &"fog_sky_affect",
]
const WINDOW_GLAZING_MAT: ShaderMaterial = preload("res://resources/materials/world/hangar_glazing.tres")

@onready var interior_zone: Area3D = %InteriorZone

var _daytime_environment: Environment
var _default_interior_environment: Environment
var _default_window_daylight: Color
var _target_window_daylight: Color
var _daytime_sun_visible: bool
var _settings: GameSettings
var _exterior: Environment
var _exterior_light_scene: PackedScene
var _exterior_lights: Node
var _interior_values: Dictionary[StringName, Variant] = {}
var _blend: float = 0.0
var _tween: Tween


func _ready() -> void:
	assert(interior_environment != null, "Interior environment must be assigned!")
	_daytime_environment = environment
	_default_interior_environment = interior_environment
	_default_window_daylight = WINDOW_GLAZING_MAT.get_shader_parameter(&"daylight") as Color
	_target_window_daylight = _default_window_daylight
	_daytime_sun_visible = sun_light != null and sun_light.visible
	_cache_interior_values()
	_settings = get_node_or_null("/root/Settings") as GameSettings
	if _settings != null:
		_settings.visual_style_changed.connect(_on_visual_style_changed)
		_settings.cloud_style_changed.connect(_on_cloud_style_changed)
		_settings.enhanced_lighting_changed.connect(_on_enhanced_lighting_changed)
	_on_visual_style_changed(_settings.visual_style_id if _settings != null else &"original")
	_on_enhanced_lighting_changed(_settings.enhanced_lighting if _settings != null else false)
	_snap_to_player.call_deferred()


## Changes the exterior and optional interior environment while preserving the indoor blend.
func _on_visual_style_changed(style_id: StringName) -> void:
	var preset: VisualStylePreset = _settings.get_visual_style_preset(style_id) if _settings != null else null
	var next_environment: Environment = _daytime_environment
	var next_interior: Environment = _default_interior_environment
	var next_lighting: PackedScene
	var next_daylight: Color = _default_window_daylight
	if preset != null:
		if preset.exterior_environment != null:
			next_environment = preset.exterior_environment
		if preset.interior_environment != null:
			next_interior = preset.interior_environment
		next_lighting = preset.exterior_lighting
		if preset.window_daylight_override.a > 0.0:
			next_daylight = preset.window_daylight_override

	_target_window_daylight = next_daylight
	_set_exterior_lights(next_lighting)

	var interior_changed_env: bool = next_interior != interior_environment
	if interior_changed_env:
		interior_environment = next_interior
		_cache_interior_values()

	if next_environment != _exterior:
		_exterior = next_environment
		environment = _exterior.duplicate() as Environment
		if _settings != null:
			_on_cloud_style_changed(_settings.cloud_style)
			_on_enhanced_lighting_changed(_settings.enhanced_lighting)
		_sync_glow_profile()
		_apply(_blend)
	elif interior_changed_env:
		_sync_glow_profile()
		_apply(_blend)


func _sync_glow_profile() -> void:
	if environment == null or interior_environment == null:
		return
	environment.glow_blend_mode = interior_environment.glow_blend_mode
	for level: int in range(7):
		environment.set_glow_level(level, interior_environment.get_glow_level(level))


## Toggles optional SSIL and hero interior light shadows without changing the default look.
func _on_enhanced_lighting_changed(enabled: bool) -> void:
	if environment != null:
		environment.ssil_enabled = enabled
	for light: SpotLight3D in enhanced_shadow_lights:
		if light != null:
			light.shadow_enabled = enabled


## Swaps the background on selection or when a visual style supplies a different sky.
func _on_cloud_style_changed(style: int) -> void:
	var base_sky: Sky = _exterior.sky
	var cover_index: int = style - 1
	if (cover_index < 0 or cover_index >= cloud_covers.size() or cloud_covers[cover_index] == null
			or base_sky == null):
		environment.sky = base_sky
		return
	var cover: Texture2D = cloud_covers[cover_index]
	var base_material: Material = base_sky.sky_material
	var cloud_material: Material
	if base_material is ProceduralSkyMaterial:
		var procedural: ProceduralSkyMaterial = base_material.duplicate() as ProceduralSkyMaterial
		procedural.sky_cover = cover
		if style == GameSettings.CloudStyle.OVERCAST:
			var top_color: Color = procedural.sky_top_color
			var luminance: float = top_color.get_luminance()
			procedural.sky_top_color = top_color.lerp(Color(luminance, luminance, luminance), overcast_desaturation)
		cloud_material = procedural
	elif base_material is ShaderMaterial and base_material.get_shader_parameter(&"clouds_enabled") is bool:
		var shader_material: ShaderMaterial = base_material.duplicate() as ShaderMaterial
		shader_material.set_shader_parameter(&"cloud_cover", cover)
		shader_material.set_shader_parameter(&"clouds_enabled", true)
		cloud_material = shader_material
	else:
		environment.sky = base_sky
		return
	var cloud_sky: Sky = base_sky.duplicate() as Sky
	cloud_sky.sky_material = cloud_material
	cloud_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.sky = cloud_sky


## Swaps authored light rigs and restores the scene's original sun visibility on reset.
func _set_exterior_lights(next_lighting: PackedScene) -> void:
	if next_lighting == _exterior_light_scene or exterior_light_anchor == null:
		return
	if _exterior_lights != null:
		exterior_light_anchor.remove_child(_exterior_lights)
		_exterior_lights.queue_free()
		_exterior_lights = null
	_exterior_light_scene = next_lighting
	if next_lighting != null:
		_exterior_lights = next_lighting.instantiate()
		exterior_light_anchor.add_child(_exterior_lights)
	if sun_light != null:
		sun_light.visible = _exterior_lights == null and _daytime_sun_visible
	if daytime_window_rays != null:
		daytime_window_rays.visible = _exterior_lights == null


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
	WINDOW_GLAZING_MAT.set_shader_parameter(&"daylight", _default_window_daylight.lerp(_target_window_daylight, blend))
