class_name BaggageOpening
extends Node3D

## Coordinates the locks and lets the player scrub the lid's movement.
@export_group("Opening")
## Imported animation player containing the case's Open clip.
@export var lid_animation: AnimationPlayer
## Aim region attached to the moving edge of the lid.
@export var lid_grip: Area3D
## Every mechanism that must release before the lid can move.
@export var locks: Array[BaggageLock]
## Fraction of the viewport height the player drags to lift the lid fully.
@export_range(0.1, 0.6, 0.01) var lid_drag_distance: float = 0.28
## Physics layer used by the baggage mechanism ray.
@export_flags_3d_physics var interaction_layer: int = 8

var _at_workbench: bool = false
var _unlocked: bool = false
var _grabbed: bool = false
var _resetting_locks: bool = false
var _lifted_during_grip: bool = false
var _lid_progress: float = 0.0
var _clip_length: float = 0.0


func _ready() -> void:
	lid_animation.assigned_animation = &"Open"
	_clip_length = lid_animation.get_animation(&"Open").length


## Restricts lock and lid interaction to the workbench.
func set_at_workbench(value: bool) -> void:
	_at_workbench = value
	_update_targets()


## The body uses a collision shape sized for the closed case.
func can_carry() -> bool:
	if _grabbed or _resetting_locks or _lid_progress > 0.0:
		return false
	for lock: BaggageLock in locks:
		if lock.is_releasing():
			return false
	return true


## Returns the hint for aiming at the case body.
func get_prompt() -> String:
	if _resetting_locks:
		return "Замки закрываются"
	if _at_workbench:
		if _unlocked:
			return get_grip_prompt()
		return "ЛКМ по замку  ·  E взять"
	return "E  ·  Взять"


## Returns whether the aimed lid grip is currently available.
func can_grab_lid(target: Area3D) -> bool:
	return target == lid_grip and _at_workbench and _unlocked and not _resetting_locks


## Describes the action available at the lid edge.
func get_grip_prompt() -> String:
	if _lid_progress == 0.0:
		return "Крышка  ·  Удерживайте ЛКМ и потяните вверх"
	if _lid_progress == 1.0:
		return "Крышка  ·  Удерживайте ЛКМ и потяните вниз"
	return "Крышка  ·  Удерживайте ЛКМ и потяните"


## Attaches the mouse to the lid without moving it.
func begin_lid_drag(target: Area3D) -> bool:
	if _grabbed or not can_grab_lid(target):
		return false
	_grabbed = true
	_lifted_during_grip = _lid_progress > 0.0
	return true


## Moves the lid only while the player supplies vertical mouse motion.
func drag_lid(motion: Vector2, camera: Camera3D) -> void:
	if not _grabbed or is_zero_approx(motion.y):
		return
	var travel: float = camera.get_viewport().get_visible_rect().size.y * lid_drag_distance
	_lid_progress = clampf(_lid_progress - motion.y / maxf(travel, 1.0), 0.0, 1.0)
	_lifted_during_grip = _lifted_during_grip or _lid_progress > 0.0
	lid_animation.seek(_lid_progress * _clip_length, true)


## Keeps the current pose and resets the locks only after the lid is fully shut.
func end_lid_drag() -> void:
	_grabbed = false
	if not _lifted_during_grip or _lid_progress > 0.0:
		return
	_unlocked = false
	_resetting_locks = true
	_update_targets()
	for lock: BaggageLock in locks:
		await lock.reset_lock()
	_resetting_locks = false
	_update_targets()


## Shows how far the held lid has moved.
func get_drag_prompt() -> String:
	return "Вверх / вниз  ·  %d%%" % roundi(_lid_progress * 100.0)


func _on_lock_released() -> void:
	if not _at_workbench:
		return
	for lock: BaggageLock in locks:
		if not lock.is_released():
			return
	_unlocked = true
	_update_targets()


func _update_targets() -> void:
	for lock: BaggageLock in locks:
		lock.set_available(_at_workbench and not _unlocked and not _resetting_locks)
	lid_grip.set_deferred("collision_layer", interaction_layer if can_grab_lid(lid_grip) else 0)
