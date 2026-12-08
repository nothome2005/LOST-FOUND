class_name AutomationStation
extends StaticBody3D

## Activates an authored installation when the equipment order clears.
signal operated(product_id: StringName)

@export var product_id: StringName
@export var prompt_action: String = "E  ·  Operate"
@export var required_equipment: StringName
@export var hold_sound: AudioStream
@export var active_effect: GPUParticles3D
@export var loop_audio_when_installed: bool = false

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _animation: AnimationPlayer = %MachineAnimation
@onready var _audio: AudioStreamPlayer3D = %MachineAudio

var installed: bool
var _cycle_sound: AudioStream


func _ready() -> void:
	_cycle_sound = _audio.stream
	_economy.equipment_purchased.connect(_on_equipment_purchased)
	_economy.equipment_availability_changed.connect(_refresh_installation)
	_refresh_installation()


func _on_equipment_purchased(_id: StringName) -> void:
	_refresh_installation()


func _refresh_installation() -> void:
	var available: bool = _economy.is_equipment_active(product_id)
	available = available and (required_equipment.is_empty() or _economy.is_equipment_active(required_equipment))
	installed = available
	visible = installed
	collision_layer = 1 if installed else 0
	if installed and _animation.has_animation(&"Idle") and not _animation.is_playing():
		_animation.play(&"Idle")
	if loop_audio_when_installed and _audio != null and _audio.stream != null:
		if installed and not _audio.playing:
			_audio.pitch_scale = randf_range(0.95, 1.05)
			_audio.play(randf_range(0.0, 2.0))
		elif not installed and _audio.playing:
			_audio.stop()


## Integrates with the established scenery interaction and HUD prompts.
func get_door_name() -> String:
	return DirectiveEconomy.EQUIPMENT_CATALOG.find_product(product_id).display_name


func get_door_prompt() -> String:
	if product_id == &"opener":
		var bench_auto: Node = get_tree().get_first_node_in_group(&"bench_automation")
		if bench_auto != null and bench_auto.has_method(&"get_manual_opener_prompt"):
			return String(bench_auto.call(&"get_manual_opener_prompt"))
	return prompt_action


func toggle_door() -> void:
	if installed:
		if product_id == &"coffee_maker":
			run_cycle()
		operated.emit(product_id)


## Plays the station's authored motion and its positional effect.
func run_cycle(clip: StringName = &"Cycle") -> void:
	if _animation.has_animation(clip):
		_animation.play(clip)
	if active_effect != null:
		active_effect.restart()
	_audio.stream = hold_sound if clip == &"Hold" and hold_sound != null else _cycle_sound
	if _audio.stream != null:
		_audio.pitch_scale = randf_range(0.9, 1.1)
		_audio.play()
