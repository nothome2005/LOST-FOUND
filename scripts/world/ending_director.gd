class_name EndingDirector
extends Node3D

## Coordinates Ending 1 (Manifest Cleared — 5,000 bags) and Ending 2 (Stowaway Flight — 5-minute cockpit escape),
## transitioning cleanly into each standalone ending scene under res://scenes/endings/.

@export_group("Scene Links")
@export var aircraft: An225Mriya
@export var player: CharacterBody3D
@export var player_interaction: Node
@export var hud: CanvasLayer
@export var tutorial_ui: CanvasLayer
@export var takeoff_audio: AudioStreamPlayer

@export_group("Ending Scenes & Timing")
@export_file("*.tscn") var manifest_cleared_scene_path: String = "res://scenes/endings/manifest_cleared_ending.tscn"
@export_file("*.tscn") var stowaway_scene_path: String = "res://scenes/endings/stowaway_flight_ending.tscn"
@export_range(0.0, 5.0, 0.1, "suffix:s") var hold_cleared_delay: float = 1.4

@onready var _fade_rect: ColorRect = %EndingFadeRect
@onready var _delay_timer: Timer = %EndingDelayTimer
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
@onready var _settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings

var _shift_elapsed: float = 0.0
var _ending_active: bool = false
var _fade_tween: Tween


func _ready() -> void:
	if _fade_rect != null:
		_fade_rect.visible = false
		_fade_rect.modulate.a = 0.0


func _process(delta: float) -> void:
	if not _ending_active and not get_tree().paused:
		_shift_elapsed += delta


func is_running() -> bool:
	return _ending_active


## Triggered when all 5,000 cargo slots inside the AN-225 have been emptied.
func trigger_manifest_cleared() -> void:
	if _ending_active:
		return
	_ending_active = true
	_record_ending(&"manifest_cleared")
	if _directives != null:
		_directives.capture_shift_stats(_shift_elapsed)
	if _delay_timer != null and hold_cleared_delay > 0.0:
		_delay_timer.start(hold_cleared_delay)
	else:
		_begin_manifest_cleared_transition()


## Triggered when the player boards the cockpit bulkhead within 5 minutes of arrival.
func trigger_stowaway_flight() -> void:
	if _ending_active:
		return
	_ending_active = true
	_record_ending(&"stowaway_flight")
	_lock_gameplay_for_ending()
	if is_instance_valid(aircraft):
		aircraft.close_ramp()
	_play_engine_spool()
	_fade_to_black(1.75, func() -> void: get_tree().change_scene_to_file(stowaway_scene_path))


func _on_ending_delay_timeout() -> void:
	_begin_manifest_cleared_transition()


func _begin_manifest_cleared_transition() -> void:
	_lock_gameplay_for_ending()
	if is_instance_valid(aircraft):
		aircraft.close_ramp()
	_fade_to_black(1.1, func() -> void: get_tree().change_scene_to_file(manifest_cleared_scene_path))


func _play_engine_spool() -> void:
	if takeoff_audio == null:
		return
	takeoff_audio.volume_db = -26.0
	takeoff_audio.pitch_scale = 0.85
	takeoff_audio.play()
	var sfx_tw: Tween = create_tween().set_parallel(true)
	sfx_tw.tween_property(takeoff_audio, "volume_db", -4.0, 1.8)
	sfx_tw.tween_property(takeoff_audio, "pitch_scale", 1.12, 1.8)


func _lock_gameplay_for_ending() -> void:
	get_tree().paused = false
	if is_instance_valid(player_interaction) and player_interaction.has_method(&"drop_held_item"):
		player_interaction.call(&"drop_held_item")
	if is_instance_valid(player):
		if player.has_method(&"set_terminal_open"):
			player.call(&"set_terminal_open", true)
		player.set_physics_process(false)
		player.velocity = Vector3.ZERO
	_set_ui_hidden(true)


func _set_ui_hidden(hidden: bool) -> void:
	if is_instance_valid(hud):
		if hud.has_method(&"set_cinematic_hidden"):
			hud.call(&"set_cinematic_hidden", hidden)
		else:
			hud.visible = not hidden
	if is_instance_valid(tutorial_ui):
		if tutorial_ui.has_method(&"set_cinematic_hidden"):
			tutorial_ui.call(&"set_cinematic_hidden", hidden)
		else:
			tutorial_ui.visible = not hidden


func _record_ending(ending_id: StringName) -> void:
	if _directives != null:
		_directives.record_ending_reached(ending_id)
	if _settings != null:
		_settings.mark_ending_unlocked(ending_id)


func _fade_to_black(duration: float, on_done: Callable) -> void:
	if _fade_rect == null:
		on_done.call()
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.visible = true
	_fade_rect.modulate.a = 0.0
	_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_fade_rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_callback(on_done)
