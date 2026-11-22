class_name ArchiveHatch
extends Node3D

## Напольный люк шахты спуска архива.
## Управляет раздвижными створками и звуковыми эффектами при открытии/закрытии.

# 1. Сигналы
signal opened
signal closed

# 2. Экспортируемые параметры
@export_group("Audio")
## Звук движения створок люка
@export var slide_audio: AudioStreamPlayer3D
## Звук смыкания/блокировки створок люка
@export var latch_audio: AudioStreamPlayer3D

# 3. @onready-ссылки на ноды
@onready var animation_player: AnimationPlayer = %AnimationPlayer

# 4. Переменные состояния
var is_open: bool = false


func _ready() -> void:
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)


## Возвращает текущее состояние люка.
func is_hatch_open() -> bool:
	return is_open


## Плавно открывает створки люка.
func open_hatch() -> void:
	if is_open or (animation_player != null and animation_player.is_playing()):
		return
	is_open = true
	if slide_audio != null:
		slide_audio.play()
	if animation_player != null:
		animation_player.play(&"open")


## Плавно закрывает створки люка.
func close_hatch() -> void:
	if not is_open or (animation_player != null and animation_player.is_playing()):
		return
	is_open = false
	if slide_audio != null:
		slide_audio.play()
	if animation_player != null:
		animation_player.play(&"close")


func _on_animation_finished(anim_name: StringName) -> void:
	if slide_audio != null and slide_audio.playing:
		slide_audio.stop()
	if anim_name == &"open":
		opened.emit()
	elif anim_name == &"close":
		if latch_audio != null:
			latch_audio.play()
		closed.emit()
