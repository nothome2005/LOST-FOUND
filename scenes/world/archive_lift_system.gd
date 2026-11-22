class_name ArchiveLiftSystem
extends Node3D

## Автоматизированная система спуска архивной клети в шахту.
## Включает раздвижной люк, опускающуюся клеть, подъемный кран и очистку архивированного багажа.

# 1. Сигналы
signal cycle_started
signal luggage_archived(count: int)
signal cycle_completed

# 2. Экспортируемые параметры
@export_group("Components")
## Кнопка запуска на стене (если привязана)
@export var trigger_button: RedButton
## Напольный люк шахты
@export var hatch: ArchiveHatch

@export_group("Audio")
## Звук работы лебедки крана / движения тросов
@export var motor_audio: AudioStreamPlayer3D
## Звук утилизации/архивации багажа внизу шахты
@export var archive_audio: AudioStreamPlayer3D

# 3. @onready-ссылки на ноды
@onready var animation_player: AnimationPlayer = %AnimationPlayer
@onready var archive_cage: AnimatableBody3D = %ArchiveCage
@onready var luggage_detector: Area3D = %LuggageDetector
@onready var cables: Node3D = %Cables

# 4. Переменные состояния
var is_active: bool = false
var _descending_luggage: Array[RigidBody3D] = []


func _ready() -> void:
	if trigger_button != null:
		trigger_button.activated.connect(start_cycle)
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)


## Запускает полный автоматический цикл спуска, архивации и подъема.
func start_cycle() -> void:
	if is_active:
		return
	for body: Node3D in luggage_detector.get_overlapping_bodies():
		if body.is_in_group(&"player"):
			return
	is_active = true
	_descending_luggage.clear()
	
	if trigger_button != null:
		trigger_button.set_busy(true)
	
	cycle_started.emit()
	
	if animation_player != null:
		animation_player.play(&"lift_cycle")


## Вызывается AnimationPlayer при старте спуска клети.
func _on_descent_started() -> void:
	_descending_luggage.clear()
	if luggage_detector != null:
		for body: Node3D in luggage_detector.get_overlapping_bodies():
			if _is_archivable(body):
				var rigid: RigidBody3D = body as RigidBody3D
				rigid.sleeping = false
				_descending_luggage.append(rigid)
	if motor_audio != null:
		motor_audio.play()


## Вызывается AnimationPlayer при достижении дна шахты для очистки багажа.
func _archive_contents() -> void:
	var count: int = 0
	var to_archive: Array[Node3D] = []
	
	# Сбор из детектора клети
	if luggage_detector != null:
		var bodies: Array[Node3D] = luggage_detector.get_overlapping_bodies()
		for body: Node3D in bodies:
			if _is_archivable(body) and not to_archive.has(body):
				to_archive.append(body)
	
	# Сбор из отслеживаемых при спуске
	for item: RigidBody3D in _descending_luggage:
		if is_instance_valid(item) and not to_archive.has(item):
			to_archive.append(item)
	
	for body: Node3D in to_archive:
		count += 1
		body.queue_free()
	
	_descending_luggage.clear()
	
	if count > 0 and archive_audio != null:
		archive_audio.play()
	
	luggage_archived.emit(count)


## Проверяет, является ли объект багажом/предметом для архивации (не игрок).
func _is_archivable(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node.is_in_group("player") or node is CharacterBody3D:
		return false
	if node == archive_cage or node.is_ancestor_of(archive_cage):
		return false
	return node is RigidBody3D and (node.is_in_group(&"luggage") or node.is_in_group(&"find_item"))


## Вызывается AnimationPlayer при старте подъема клети.
func _on_ascent_started() -> void:
	if motor_audio != null:
		motor_audio.play()


## Вызывается анимацией для подачи команды закрытия люка.
func _request_close_hatch() -> void:
	if hatch != null:
		hatch.close_hatch()


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"lift_cycle":
		is_active = false
		if motor_audio != null and motor_audio.playing:
			motor_audio.stop()
		if trigger_button != null:
			trigger_button.set_busy(false)
		cycle_completed.emit()
