class_name RedButton
extends Node3D

## Настенная промышленная кнопка для запуска спуска архивной клети.
## Интегрируется с системой взаимодействия игрока через группу "door" и коллизию "door_leaf".

# 1. Сигналы
signal activated

# 2. Экспортируемые параметры
@export_group("Prompts")
## Название объекта в HUD
@export var button_name: String = "Кнопка спуска архива"
## Подсказка в режиме ожидания
@export var prompt_idle: String = "E  ·  Запустить"
## Подсказка во время работы лифта
@export var prompt_busy: String = "Архив в движении"

@export_group("Audio")
## Звук нажатия на кнопку
@export var click_audio: AudioStreamPlayer3D

# 3. @onready-ссылки на ноды
@onready var animation_player: AnimationPlayer = %AnimationPlayer
@onready var indicator_light: OmniLight3D = %IndicatorLight

# 4. Переменные состояния
var is_busy: bool = false


func _ready() -> void:
	add_to_group("door")
	_update_indicator()


## Возвращает отображаемое имя для HUD взаимодействия.
func get_door_name() -> String:
	return button_name


## Возвращает подсказку к действию для HUD взаимодействия.
func get_door_prompt() -> String:
	if is_busy:
		return prompt_busy
	return prompt_idle


## Вызывается системой взаимодействия игрока при нажатии клавиши действия.
func toggle_door() -> void:
	interact()


## Запускает нажатие кнопки и оповещает слушателей.
func interact() -> void:
	if is_busy:
		return
	if click_audio != null:
		click_audio.play()
	if animation_player != null and animation_player.has_animation(&"press"):
		animation_player.play(&"press")
	activated.emit()


## Устанавливает статус занятости кнопки (пока лифт выполняет цикл).
func set_busy(busy: bool) -> void:
	is_busy = busy
	_update_indicator()


func _update_indicator() -> void:
	if indicator_light != null:
		# Зеленый в ожидании, красно-оранжевый во время движения
		indicator_light.light_color = Color(0.95, 0.2, 0.1) if is_busy else Color(0.2, 0.95, 0.3)
