class_name ArchiveLiftSystem
extends Node3D

## Автоматизированная система спуска архивной клети в шахту.
## Включает раздвижной люк, опускающуюся клеть, подъемный кран и очистку архивированного багажа.

const MOTOR_FADE_S: float = 0.12
const MOTOR_FADE_DB: float = -30.0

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
@onready var entrance_barrier: AnimatableBody3D = get_node_or_null("%EntranceBarrier") as AnimatableBody3D

# 4. Переменные состояния
var is_active: bool = false
var _descending_luggage: Array[RigidBody3D] = []
var _motor_volume_db: float = -4.0
var _motor_tween: Tween = null


func _ready() -> void:
	if trigger_button != null:
		trigger_button.activated.connect(start_cycle)
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)
	if motor_audio != null:
		_motor_volume_db = motor_audio.volume_db
	if luggage_detector != null:
		luggage_detector.body_entered.connect(_on_luggage_detector_body_changed)
		luggage_detector.body_exited.connect(_on_luggage_detector_body_changed)
	_set_shaft_barrier(false)
	_update_player_in_cage()


func _physics_process(_delta: float) -> void:
	if not is_active:
		_update_player_in_cage()


## Запускает полный автоматический цикл спуска, архивации и подъема.
func start_cycle() -> void:
	if is_active or has_player_in_cage():
		return
	is_active = true
	_descending_luggage.clear()
	
	if trigger_button != null:
		trigger_button.set_busy(true)
	
	_set_shaft_barrier(true)
	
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
	_play_motor()


## Вызывается AnimationPlayer, когда клеть встала на дно шахты.
func _on_descent_finished() -> void:
	_stop_motor()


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
	_play_motor()


## Вызывается AnimationPlayer, когда клеть вернулась на уровень загрузки.
func _on_ascent_finished() -> void:
	_stop_motor()


## Запускает петлю двигателя лебедки с коротким нарастанием громкости.
func _play_motor() -> void:
	if motor_audio == null:
		return
	_kill_motor_tween()
	motor_audio.volume_db = _motor_volume_db + MOTOR_FADE_DB
	motor_audio.play()
	_motor_tween = create_tween()
	_motor_tween.tween_property(motor_audio, "volume_db", _motor_volume_db, MOTOR_FADE_S)


## Плавно гасит двигатель, чтобы петля не обрывалась щелчком.
func _stop_motor() -> void:
	if motor_audio == null or not motor_audio.playing:
		return
	_kill_motor_tween()
	motor_audio.volume_db = _motor_volume_db
	_motor_tween = create_tween()
	_motor_tween.tween_property(motor_audio, "volume_db", _motor_volume_db + MOTOR_FADE_DB, MOTOR_FADE_S)
	_motor_tween.tween_callback(motor_audio.stop)


func _kill_motor_tween() -> void:
	if _motor_tween != null and _motor_tween.is_valid():
		_motor_tween.kill()
	_motor_tween = null


## Вызывается анимацией для подачи команды закрытия люка.
func _request_close_hatch() -> void:
	if hatch != null:
		hatch.close_hatch()


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"lift_cycle":
		is_active = false
		_set_shaft_barrier(false)
		_stop_motor()
		if trigger_button != null:
			trigger_button.set_busy(false)
		_update_player_in_cage()
		cycle_completed.emit()


## Управляет защитным коллайдером шахты на уровне пола при движении клети.
func _set_shaft_barrier(closed: bool) -> void:
	if entrance_barrier != null:
		var col: CollisionShape3D = entrance_barrier.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.disabled = not closed


## Проверяет, находится ли игрок внутри клети.
func has_player_in_cage() -> bool:
	if luggage_detector == null:
		return false
	for body: Node3D in luggage_detector.get_overlapping_bodies():
		if body.is_in_group(&"player"):
			return true
	return false


func _on_luggage_detector_body_changed(_body: Node3D) -> void:
	_update_player_in_cage()


## Синхронизирует блокировку кнопки с присутствием игрока в клети.
func _update_player_in_cage() -> void:
	var in_cage: bool = has_player_in_cage()
	if trigger_button != null:
		trigger_button.set_locked_by_cage(in_cage)
