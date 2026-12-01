class_name GuideCharacterPreview
extends Node2D

## Layered 2K skeletal 2D guide character rig for radio calls and promo previews.

enum IdleExpression {
	CLOSED_SMILE,
	BIG_SMILE,
	SMIRK,
}

enum MouthShape {
	CLOSED,
	SMILE,
	SMIRK,
	MID,
	OPEN,
}

@export_group("Animation")
## Whether the guide is actively speaking (triggers lip-sync and livelier gestures).
@export var is_talking: bool = false:
	set(value):
		if is_talking == value:
			return
		is_talking = value
		if is_node_ready():
			_update_talking_state()

## Default mouth expression used while idle or between spoken phrases.
@export var idle_expression: IdleExpression = IdleExpression.CLOSED_SMILE:
	set(value):
		idle_expression = value
		if is_node_ready() and not is_talking:
			_apply_idle_mouth()

## Multiplier for chest & shoulder breathing amplitude.
@export_range(0.0, 2.5, 0.05) var breath_intensity: float = 1.0
## Multiplier for hair strand breeze sway.
@export_range(0.0, 2.5, 0.05) var hair_breeze_intensity: float = 1.0
## Base breathing cycles per second.
@export_range(0.15, 0.8, 0.01) var breath_frequency: float = 0.34

@onready var waist_bone: Bone2D = %Waist
@onready var chest_bone: Bone2D = %Chest
@onready var shoulder_r_bone: Bone2D = %ShoulderR
@onready var elbow_r_bone: Bone2D = %ElbowR
@onready var hand_r_bone: Bone2D = %HandR
@onready var shoulder_l_bone: Bone2D = %ShoulderL
@onready var elbow_l_bone: Bone2D = %ElbowL
@onready var neck_bone: Bone2D = %Neck
@onready var head_bone: Bone2D = %Head
@onready var badge_pivot: Node2D = %BadgePivot
@onready var head_sprite: Sprite2D = %HeadSprite
@onready var eyes_blink: Sprite2D = %EyesBlink
@onready var mouth_closed: Sprite2D = %MouthClosed
@onready var mouth_smile: Sprite2D = %MouthSmile
@onready var mouth_smirk: Sprite2D = %MouthSmirk
@onready var mouth_mid: Sprite2D = %MouthMid
@onready var mouth_open: Sprite2D = %MouthOpen
@onready var blink_timer: Timer = %BlinkTimer
@onready var blink_hold_timer: Timer = %BlinkHoldTimer
@onready var lipsync_timer: Timer = %LipSyncTimer

const TALK_SEQUENCE: Array[MouthShape] = [
	MouthShape.MID,
	MouthShape.OPEN,
	MouthShape.MID,
	MouthShape.CLOSED,
	MouthShape.OPEN,
	MouthShape.MID,
	MouthShape.SMILE,
	MouthShape.OPEN,
]

var _elapsed: float = 0.0
var _talk_step: int = 0
var _talk_energy: float = 0.0
var _hair_mat: ShaderMaterial

var _waist_rest_rot: float
var _chest_rest_pos: Vector2
var _shoulder_r_rest_pos: Vector2
var _shoulder_l_rest_pos: Vector2
var _neck_rest_pos: Vector2
var _head_rest_pos: Vector2


func _ready() -> void:
	_hair_mat = head_sprite.material as ShaderMaterial
	_waist_rest_rot = waist_bone.rotation
	_chest_rest_pos = chest_bone.position
	_shoulder_r_rest_pos = shoulder_r_bone.position
	_shoulder_l_rest_pos = shoulder_l_bone.position
	_neck_rest_pos = neck_bone.position
	_head_rest_pos = head_bone.position

	blink_timer.timeout.connect(_on_blink_timer_timeout)
	blink_hold_timer.timeout.connect(_on_blink_hold_timeout)
	lipsync_timer.timeout.connect(_on_lipsync_timer_timeout)
	_schedule_next_blink()
	_update_talking_state()


func _process(delta: float) -> void:
	_elapsed += delta
	_talk_energy = move_toward(_talk_energy, 1.0 if is_talking else 0.0, delta * 5.0)

	# Asymmetric natural breath curve (inhale -> slight hold -> relaxed exhale)
	var raw_wave: float = sin(_elapsed * TAU * breath_frequency) * 0.5 + 0.5
	var breath: float = pow(raw_wave, 1.35) * breath_intensity
	var talk_wave_slow: float = sin(_elapsed * 3.1) * _talk_energy
	var talk_wave_fast: float = sin(_elapsed * 6.4) * _talk_energy

	# 1. Spine / Waist subtle weight shift
	waist_bone.rotation = _waist_rest_rot + sin(_elapsed * 0.9) * 0.008 + talk_wave_slow * 0.011

	# 2. Chest ribcage breathing (lifts & expands gently)
	chest_bone.position = _chest_rest_pos + Vector2(0.0, -breath * 6.5)
	chest_bone.scale = Vector2(1.0 + breath * 0.018, 1.0 + breath * 0.014)

	# 3. Shoulders & Arms (breathe + expressive talking arm/hand gesture)
	shoulder_r_bone.position = _shoulder_r_rest_pos + Vector2(0.0, -breath * 3.5)
	shoulder_r_bone.rotation = -breath * 0.014 + talk_wave_slow * 0.022
	elbow_r_bone.rotation = sin(_elapsed * 1.4) * 0.016 - talk_wave_fast * 0.028
	hand_r_bone.rotation = sin(_elapsed * 1.4 - 0.5) * 0.018 + talk_wave_fast * 0.032

	shoulder_l_bone.position = _shoulder_l_rest_pos + Vector2(0.0, -breath * 3.5)
	shoulder_l_bone.rotation = breath * 0.014 - talk_wave_slow * 0.018
	elbow_l_bone.rotation = -breath * 0.018 + talk_wave_slow * 0.024

	# 4. Neck & Head (nodding, tilting, counter-bob synced to RemoteTransform2D -> HeadGroup)
	neck_bone.position = _neck_rest_pos + Vector2(0.0, breath * 2.5)
	neck_bone.rotation = sin(_elapsed * 1.05) * 0.014 + talk_wave_slow * 0.022
	head_bone.position = _head_rest_pos + Vector2(0.0, -breath * 1.5 + sin(_elapsed * 8.2) * 2.4 * _talk_energy)
	head_bone.rotation = sin(_elapsed * 1.35 - 0.4) * 0.015 + sin(_elapsed * 4.6) * 0.026 * _talk_energy

	# 5. Swinging lanyard ID badge
	badge_pivot.rotation = sin(_elapsed * 1.7) * 0.038 + sin(_elapsed * 5.1) * 0.030 * _talk_energy

	if _hair_mat != null:
		_hair_mat.set_shader_parameter(&"anim_time", _elapsed)
		_hair_mat.set_shader_parameter(&"hair_wind_amp", hair_breeze_intensity)


## Triggers an immediate natural eye blink.
func trigger_blink() -> void:
	eyes_blink.visible = true
	blink_hold_timer.start(randf_range(0.09, 0.13))


func _update_talking_state() -> void:
	if is_talking:
		_talk_step = 0
		_set_mouth(MouthShape.MID)
		lipsync_timer.start(0.11)
	else:
		lipsync_timer.stop()
		_apply_idle_mouth()


func _apply_idle_mouth() -> void:
	match idle_expression:
		IdleExpression.CLOSED_SMILE:
			_set_mouth(MouthShape.CLOSED)
		IdleExpression.BIG_SMILE:
			_set_mouth(MouthShape.SMILE)
		IdleExpression.SMIRK:
			_set_mouth(MouthShape.SMIRK)


func _set_mouth(shape: MouthShape) -> void:
	mouth_closed.visible = (shape == MouthShape.CLOSED)
	mouth_smile.visible = (shape == MouthShape.SMILE)
	mouth_smirk.visible = (shape == MouthShape.SMIRK)
	mouth_mid.visible = (shape == MouthShape.MID)
	mouth_open.visible = (shape == MouthShape.OPEN)


func _on_blink_timer_timeout() -> void:
	trigger_blink()
	_schedule_next_blink()


func _on_blink_hold_timeout() -> void:
	eyes_blink.visible = false


func _on_lipsync_timer_timeout() -> void:
	if not is_talking:
		return
	_talk_step = (_talk_step + 1) % TALK_SEQUENCE.size()
	var shape: MouthShape = TALK_SEQUENCE[_talk_step]
	if randf() < 0.25:
		shape = [MouthShape.MID, MouthShape.OPEN, MouthShape.CLOSED][randi() % 3]
	_set_mouth(shape)
	lipsync_timer.start(randf_range(0.085, 0.155))


func _schedule_next_blink() -> void:
	blink_timer.start(randf_range(2.2, 4.8))
