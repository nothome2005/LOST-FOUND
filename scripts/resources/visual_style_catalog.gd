class_name VisualStyleCatalog
extends Resource

## Ordered catalog of selectable visual style presets.

## Ordered list of selectable visual style presets.
@export var presets: Array[VisualStylePreset] = []


## Returns the first preset in the catalog, or null if empty.
func get_default_preset() -> VisualStylePreset:
	if presets.is_empty():
		return null
	return presets[0]


## Finds a preset by its identifier, falling back to the default preset.
func get_preset(style_id: StringName) -> VisualStylePreset:
	for preset: VisualStylePreset in presets:
		if preset != null and preset.id == style_id:
			return preset
	return get_default_preset()


## Returns the catalog index for the given identifier, or 0 if not found.
func get_index_by_id(style_id: StringName) -> int:
	for index: int in range(presets.size()):
		var preset: VisualStylePreset = presets[index]
		if preset != null and preset.id == style_id:
			return index
	return 0
