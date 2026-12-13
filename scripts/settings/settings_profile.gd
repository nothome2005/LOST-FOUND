class_name SettingsProfile
extends Resource

## Editable defaults and selectable values for the settings menu.

@export_group("Audio")
## Default level of the Master bus, 0..1.
@export_range(0.0, 1.0, 0.01) var master_volume: float = 1.0
## Default level of the Music bus, 0..1.
@export_range(0.0, 1.0, 0.01) var music_volume: float = 0.8
## Default level of the SFX bus, 0..1.
@export_range(0.0, 1.0, 0.01) var effects_volume: float = 1.0
## Default level of the Ambience bus, 0..1.
@export_range(0.0, 1.0, 0.01) var ambience_volume: float = 0.9

@export_group("Frame Rate")
## Frame caps offered in the menu; 0 stands for unlimited.
@export var frame_rate_options: Array[int] = [30, 60, 90, 120, 144, 165, 240, 0]
## Frame cap applied on first launch.
@export var default_frame_rate: int = 120
## Vertical sync state applied on first launch.
@export var default_vsync: bool = true
## Window mode applied on first launch.
@export var default_fullscreen: bool = true

@export_group("Visual Style")
## Default post-process visual style preset ID applied on first launch.
@export var default_visual_style: StringName = &"original"
## Optional enhanced lighting (SSIL + interior spot shadows), off by default for maximum FPS.
@export var default_enhanced_lighting: bool = false

@export_group("Secrets")
## Configured secret Easter-egg event definitions.
@export var secret_events: Array[Dictionary] = []
