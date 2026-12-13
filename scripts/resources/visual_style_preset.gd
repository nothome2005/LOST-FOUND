class_name VisualStylePreset
extends Resource

## Defines a selectable post-processing visual style preset.

@export_group("Identity")
## Unique preset identifier stored in user settings.
@export var id: StringName = &"original"
## Name shown in Graphics settings and HUD switch toast.
@export var display_name: String = "Original (Default)"
## Short description of the visual look.
@export_multiline var description: String = ""

@export_group("Rendering")
## Post-process ShaderMaterial applied to WarehouseStyle. Leave null to disable the style pass (Raw PBR).
@export var material: Material
## Enables the stencil mask overlay on luggage meshes for luggage-only outline presets.
@export var requires_luggage_stencil: bool = false

@export_group("World Environment")
## Optional replacement for the hangar interior environment (null keeps the default hangar look).
@export var interior_environment: Environment
## Optional HDR daylight color override for hangar window glazing (alpha 0 keeps the default).
@export var window_daylight_override: Color = Color(0.0, 0.0, 0.0, 0.0)
## Replaces the airfield environment, including the sky seen from the hangar.
@export var exterior_environment: Environment
## Scene with a replacement for the daytime sun and any additional airfield lights.
@export var exterior_lighting: PackedScene
