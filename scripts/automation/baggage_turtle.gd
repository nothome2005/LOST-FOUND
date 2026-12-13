class_name BaggageTurtle
extends CharacterBody3D

## Navigates between collection points and unloads up to four real bags.

signal load_requested
signal unload_requested
signal route_failed

enum State { IDLE, GO_TO_PILE, LOAD_BAGS, GO_TO_DROP, UNLOAD, GO_TO_DOCK }

@export var load_spacing: float = 0.34
@export var base_speed: float = 1.6
@export var speed_tier_two: float = 2.6
@export var speed_tier_three: float = 4.0

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _agent: NavigationAgent3D = %NavigationAgent
@onready var _cargo: Marker3D = %Stack
@onready var _beacon_animation: AnimationPlayer = %BeaconAnimation
@onready var _scoop_animation: AnimationPlayer = %ScoopAnimation
@onready var _track_animation: AnimationPlayer = %TrackAnimation
@onready var _motor_audio: AudioStreamPlayer3D = %MotorAudio

var state: State = State.IDLE
var cargo: Array[BaggageBase] = []
var _stack_tweens: Dictionary = {}
var _dock_yaw: float = 0.0
var _stall_timer: float = 0.0
var _load_wait_timer: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _repather_tried: bool = false


func _ready() -> void:
	set_installed(false)


func set_installed(value: bool) -> void:
	visible = value
	collision_layer = 1 if value else 0
	set_physics_process(value)
	if value:
		if not _beacon_animation.is_playing():
			_beacon_animation.play(&"Idle")
		return
	_beacon_animation.stop()
	_halt_drive()
	_release_cargo_on_dismantle()
	state = State.IDLE


func _release_cargo_on_dismantle() -> void:
	_prune_cargo()
	for i: int in range(cargo.size()):
		var bag: BaggageBase = cargo[i]
		_kill_stack_tween(bag)
		var drop_pose: Transform3D = global_transform
		drop_pose.origin += Vector3(0.0, 0.1 + float(i) * 0.25, 0.0)
		bag.place(drop_pose)
		bag.remove_meta(&"automation_handled")
	cargo.clear()


func can_accept_dispatch() -> bool: return state == State.IDLE or state == State.GO_TO_DOCK
func deliver(destination: Vector3) -> void: _go_to(destination, State.GO_TO_DROP)
func capacity() -> int: return 4 if _economy.owns_equipment(&"turtle_capacity_3") else (2 if _economy.owns_equipment(&"turtle_capacity_2") else 1)


func dispatch(pile: Vector3) -> void:
	if can_accept_dispatch():
		_go_to(pile, State.GO_TO_PILE)


func return_to_dock(dock_position: Vector3, dock_yaw: float = 0.0) -> void:
	if state == State.IDLE and cargo.is_empty():
		_dock_yaw = dock_yaw
		_go_to(dock_position, State.GO_TO_DOCK)


func load_bag(bag: BaggageBase, delay: float = 0.0) -> bool:
	_prune_cargo()
	if cargo.size() >= capacity() or not is_instance_valid(bag):
		return false
	_kill_stack_tween(bag)
	var stack_y: float = _compute_next_stack_y(bag)
	bag.begin_automatic_transfer(_cargo)
	var start_pos: Vector3 = bag.position
	var start_rot: Vector3 = bag.rotation
	var target_pos := Vector3(randf_range(-0.02, 0.02), stack_y, randf_range(-0.02, 0.02))
	var target_rot := Vector3(0.0, randf_range(-0.09, 0.09), 0.0)
	var horiz: float = Vector2(start_pos.x - target_pos.x, start_pos.z - target_pos.z).length()
	var arc_h: float = clampf(0.45 + horiz * 0.28, 0.55, 1.45)
	var dur: float = clampf(0.38 + horiz * 0.06, 0.40, 0.58)
	var flip_dir: float = -1.0 if randi() % 2 == 0 else 1.0
	var flip_x: bool = randi() % 2 == 0
	var tw: Tween = create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_scoop_animation):
			_scoop_animation.play(&"Load"))
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(bag):
			return
		var pos: Vector3 = start_pos.lerp(target_pos, t)
		pos.y += sin(t * PI) * arc_h
		bag.position = pos
		var spin_t: float = clampf(t / 0.88, 0.0, 1.0)
		var spin_a: float = spin_t * TAU * flip_dir
		var wobble: float = sin(t * PI * 3.0) * 0.14 * (1.0 - t)
		var rot: Vector3 = start_rot.lerp(target_rot, spin_t)
		rot.x += spin_a if flip_x else wobble
		rot.z += wobble if flip_x else spin_a
		bag.rotation = rot
		if t < 0.88:
			var s: float = sin((t / 0.88) * PI) * 0.08
			bag.scale = Vector3(1.0 - s * 0.5, 1.0 + s, 1.0 - s * 0.5)
		else:
			bag.scale = Vector3.ONE.lerp(Vector3(1.10, 0.84, 1.10), (t - 0.88) / 0.12),
		0.0, 1.0, dur)
	tw.tween_property(bag, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_stack_tweens[bag.get_instance_id()] = tw
	_load_wait_timer = maxf(_load_wait_timer, delay + dur * 0.85)
	cargo.append(bag)
	return true


func _compute_next_stack_y(bag: BaggageBase) -> float:
	var top_y: float = 0.0
	for existing: BaggageBase in cargo:
		var eb: Vector2 = _get_bag_vertical_bounds(existing)
		top_y += maxf(0.08, eb.y - eb.x - 0.006)
	return top_y - _get_bag_vertical_bounds(bag).x


func _get_bag_vertical_bounds(bag: BaggageBase) -> Vector2:
	var col: CollisionShape3D = bag.collision
	if col == null:
		col = (bag.get_node_or_null("%CollisionShape3D") if bag.has_node("%CollisionShape3D") else bag.get_node_or_null("CollisionShape3D")) as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var half_h: float = (col.shape as BoxShape3D).size.y * 0.5
		return Vector2(col.position.y - half_h, col.position.y + half_h)
	return Vector2(0.0, load_spacing)


func top_bag() -> BaggageBase:
	_prune_cargo()
	return cargo.back() if not cargo.is_empty() else null


func finish_unload() -> void:
	_prune_cargo()
	if not cargo.is_empty():
		_kill_stack_tween(cargo.pop_back())
	if cargo.is_empty():
		state = State.IDLE


func _kill_stack_tween(bag: BaggageBase) -> void:
	if bag == null:
		return
	var id: int = bag.get_instance_id()
	if _stack_tweens.has(id):
		var tw: Tween = _stack_tweens[id] as Tween
		if tw != null and tw.is_running():
			tw.kill()
		_stack_tweens.erase(id)
	if is_instance_valid(bag):
		bag.scale = Vector3.ONE


func _prune_cargo() -> void:
	cargo = cargo.filter(func(item: BaggageBase) -> bool: return is_instance_valid(item) and not item.is_queued_for_deletion())


func _go_to(target: Vector3, next_state: State) -> void:
	state = next_state
	_stall_timer = 0.0
	_repather_tried = false
	_last_position = global_position
	_agent.target_desired_distance = 0.25 if next_state == State.GO_TO_DOCK else 0.59
	_agent.target_position = target


func _halt_drive() -> void:
	_track_animation.pause()
	_motor_audio.stop()
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if state not in [State.GO_TO_PILE, State.GO_TO_DROP, State.GO_TO_DOCK]:
		return
	if _load_wait_timer > 0.0:
		_load_wait_timer = maxf(0.0, _load_wait_timer - delta)
		_halt_drive()
		return
	var waypoint: Vector3 = _agent.get_next_path_position()
	if _agent.is_navigation_finished():
		_halt_drive()
		if state == State.GO_TO_PILE:
			state = State.LOAD_BAGS
			load_requested.emit()
		elif state == State.GO_TO_DROP:
			state = State.UNLOAD
			unload_requested.emit()
		else:
			rotation.y = _dock_yaw
			state = State.IDLE
		return
	var dir: Vector3 = waypoint - global_position
	dir.y = 0.0
	var dir_len_sq: float = dir.length_squared()
	var speed: float = speed_tier_three if _economy.owns_equipment(&"turtle_speed_3") else (speed_tier_two if _economy.owns_equipment(&"turtle_speed_2") else base_speed)
	velocity = (dir / sqrt(dir_len_sq) if dir_len_sq > 0.0001 else Vector3.ZERO) * speed
	velocity.y = -3.0 if not is_on_floor() else 0.0
	if dir_len_sq > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 7.0 * delta))
	move_and_slide()
	var ground_speed: float = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	_track_animation.speed_scale = maxf(0.25, ground_speed / base_speed)
	if ground_speed > 0.05:
		if not _track_animation.is_playing():
			_track_animation.play(&"Drive")
		_motor_audio.pitch_scale = clampf(0.85 + 0.18 * (ground_speed / base_speed), 0.85, 1.35)
		if not _motor_audio.playing:
			_motor_audio.play(randf_range(0.0, 2.5))
	else:
		_track_animation.pause()
		_motor_audio.stop()
	if Vector2(global_position.x - _last_position.x, global_position.z - _last_position.z).length() > 0.12:
		_last_position = global_position
		_stall_timer = 0.0
		_repather_tried = false
	else:
		_stall_timer += delta
		if _stall_timer >= 2.0 and not _repather_tried:
			_repather_tried = true
			_agent.target_position = _agent.target_position
		elif _stall_timer >= 4.0:
			_stall_timer = 0.0
			_repather_tried = false
			if state == State.GO_TO_DROP:
				_agent.target_position = _agent.target_position
			else:
				var failed_pickup: bool = state == State.GO_TO_PILE
				_halt_drive()
				state = State.IDLE
				if failed_pickup:
					route_failed.emit()
