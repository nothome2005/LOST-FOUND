extends HBoxContainer

## Binds the authored moon controls to the active Cyanotype sky.

const SKY_SHADER: Shader = preload("res://resources/world/cyanotype_night_sky.gdshader")
const IMAGE_PARAMETER: StringName = &"moon_image"
const DIAMETER_PARAMETER: StringName = &"moon_diameter_degrees"

@onready var image_option: OptionButton = %MoonImage
@onready var diameter_input: SpinBox = %MoonDiameter

var sky_material: ShaderMaterial


## Exposes the active sky material to the tuner's preset and save actions.
func bind_environment(environment: Environment) -> void:
	sky_material = null
	if environment != null and environment.sky != null:
		var candidate: ShaderMaterial = environment.sky.sky_material as ShaderMaterial
		if candidate != null and candidate.shader == SKY_SHADER:
			sky_material = candidate


## Updates the controls after a preset is selected or restored.
func sync_values() -> void:
	visible = sky_material != null
	if sky_material != null:
		image_option.select(int(_read_parameter(IMAGE_PARAMETER)))
		diameter_input.set_value_no_signal(float(_read_parameter(DIAMETER_PARAMETER)))


func _read_parameter(parameter: StringName) -> Variant:
	var value: Variant = sky_material.get_shader_parameter(parameter)
	if value == null:
		value = RenderingServer.shader_get_parameter_default(sky_material.shader.get_rid(), parameter)
	return value


func _on_moon_image_selected(index: int) -> void:
	if sky_material != null:
		sky_material.set_shader_parameter(IMAGE_PARAMETER, index)


func _on_moon_diameter_changed(value: float) -> void:
	if sky_material != null:
		sky_material.set_shader_parameter(DIAMETER_PARAMETER, value)
