class_name BaggageTurtle
extends CharacterBody3D

## Navigates between collection points and unloads up to four real bags.
signal load_requested()
signal unload_requested()
signal route_failed()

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


## Enables movement and collision for the purchased carrier.
func set_installed(value: bool) -> void:
	visible = value
	collision_layer = 1 if value else 0
	set_physics_process(value)
	if value:
		if not _beacon_animation.is_playing():
			_beacon_animation.play(&"Idle")
	else:
		_beacon_animation.stop()
		_track_animation.pause()
		_motor_audio.stop()
		_release_cargo_on_dismantle()
		state = State.IDLE


func _release_cargo_on_dismantle() -> void:
	_prune_cargo()
	for index: int in range(cargo.size()):
		var bag: BaggageBase = cargo[index]
		_kill_stack_tween(bag)
		var drop_pose: Transform3D = global_transform
		drop_pose.origin += Vector3(0.0, 0.1 + float(index) * 0.25, 0.0)
		bag.place(drop_pose)
		bag.remove_meta(&"automation_handled")
	cargo.clear()


## Returns whether the carrier is ready for a new collection dispatch.
func can_accept_dispatch() -> bool:
	return state == State.IDLE or state == State.GO_TO_DOCK


## Starts a collection route through the scene's navigation region.
func dispatch(pile: Vector3) -> void:
	if not can_accept_dispatch():
		return
	_go_to(pile, State.GO_TO_PILE)


## Runs the return leg after loading the stack.
func deliver(destination: Vector3) -> void:
	_go_to(destination, State.GO_TO_DROP)


## Parks the carrier back at its charging station when no bags are queued.
func return_to_dock(dock_position: Vector3, dock_yaw: float = 0.0) -> void:
	if state != State.IDLE or not cargo.is_empty():
		return
	_dock_yaw = dock_yaw
	_go_to(dock_position, State.GO_TO_DOCK)


## Capacity can be upgraded independently of drive speed and purchase order.
func capacity() -> int:
	if _economy.owns_equipment(&"turtle_capacity_3"):
		return 4
	return 2 if _economy.owns_equipment(&"turtle_capacity_2") else 1


## Moves a bag onto the next tier of the shell with a playful parabolic arc.
func load_bag(bag: BaggageBase, delay: float = 0.0) -> bool:
	_prune_cargo()
	if cargo.size() >= capacity() or not is_instance_valid(bag):
		return false
	_kill_stack_tween(bag)
	var stack_y: float = _compute_next_stack_y(bag)
	bag.begin_automatic_transfer(_cargo)
	var start_pos: Vector3 = bag.position
	var start_rot: Vector3 = bag.rotation
	var target_pos: Vector3 = Vector3(randf_range(-0.02, 0.02), stack_y, randf_range(-0.02, 0.02))
	var target_rot: Vector3 = Vector3(0.0, randf_range(-0.09, 0.09), 0.0)
	var horiz_dist: float = Vector2(start_pos.x - target_pos.x, start_pos.z - target_pos.z).length()
	var arc_height: float = clampf(0.45 + horiz_dist * 0.28, 0.55, 1.45)
	var flight_duration: float = clampf(0.38 + horiz_dist * 0.06, 0.40, 0.58)
	var flip_dir: float = -1.0 if randi() % 2 == 0 else 1.0
	var flip_x: bool = randi() % 2 == 0
	var stacking: Tween = create_tween()
	if delay > 0.0:
		stacking.tween_interval(delay)
	stacking.tween_callback(func() -> void:
		if is_instance_valid(_scoop_animation):
			_scoop_animation.play(&"Load")
	)
	stacking.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(bag):
				return
			var pos: Vector3 = start_pos.lerp(target_pos, t)
			pos.y += sin(t * PI) * arc_height
			bag.position = pos
			var spin_t: float = clampf(t / 0.88, 0.0, 1.0)
			var spin_angle: float = spin_t * TAU * flip_dir
			var wobble: float = sin(t * PI * 3.0) * 0.14 * (1.0 - t)
			var rot: Vector3 = Vector3(
				lerpf(start_rot.x, target_rot.x, spin_t),
				lerpf(start_rot.y, target_rot.y, spin_t),
				lerpf(start_rot.z, target_rot.z, spin_t)
			)
			if flip_x:
				rot.x += spin_angle
				rot.z += wobble
			else:
				rot.z += spin_angle
				rot.x += wobble
			bag.rotation = rot
			if t < 0.88:
				var stretch: float = sin((t / 0.88) * PI) * 0.08
				bag.scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)
			else:
				var squash_t: float = (t - 0.88) / 0.12
				bag.scale = Vector3.ONE.lerp(Vector3(1.10, 0.84, 1.10), squash_t),
		0.0,
		1.0,
		flight_duration
	)
	stacking.tween_property(bag, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_stack_tweens[bag.get_instance_id()] = stacking
	_load_wait_timer = maxf(_load_wait_timer, delay + flight_duration * 0.85)
	cargo.append(bag)
	return true


func _compute_next_stack_y(bag: BaggageBase) -> float:
	var current_top: float = 0.0
	for existing: BaggageBase in cargo:
		var eb: Vector2 = _get_bag_vertical_bounds(existing)
		current_top += maxf(0.08, eb.y - eb.x - 0.006)
	var bounds: Vector2 = _get_bag_vertical_bounds(bag)
	return current_top - bounds.x


func _get_bag_vertical_bounds(bag: BaggageBase) -> Vector2:
	var col: CollisionShape3D = bag.collision
	if col == null:
		col = bag.get_node_or_null("%CollisionShape3D") as CollisionShape3D
	if col == null:
		col = bag.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var box: BoxShape3D = col.shape as BoxShape3D
		var half_h: float = box.size.y * 0.5
		return Vector2(col.position.y - half_h, col.position.y + half_h)
	return Vector2(0.0, load_spacing)


## Returns the topmost valid case without shifting the rest of the stack.
func top_bag() -> BaggageBase:
	_prune_cargo()
	return cargo.back() if not cargo.is_empty() else null


func finish_unload() -> void:
	_prune_cargo()
	if not cargo.is_empty():
		var released: BaggageBase = cargo.pop_back()
		_kill_stack_tween(released)
	if cargo.is_empty():
		state = State.IDLE


func _kill_stack_tween(bag: BaggageBase) -> void:
	if bag == null:
		return
	var id: int = bag.get_instance_id()
	if _stack_tweens.has(id):
		var tween: Tween = _stack_tweens[id] as Tween
		if tween != null and tween.is_running():
			tween.kill()
		_stack_tweens.erase(id)
	if is_instance_valid(bag):
		bag.scale = Vector3.ONE


func _prune_cargo() -> void:
	var valid_cargo: Array[BaggageBase] = []
	for item: BaggageBase in cargo:
		if is_instance_valid(item) and not item.is_queued_for_deletion():
			valid_cargo.append(item)
	cargo = valid_cargo


func _go_to(target: Vector3, next_state: State) -> void:
	state = next_state
	_stall_timer = 0.0
	_repather_tried = false
	_last_position = global_position
	_agent.target_desired_distance = 0.25 if next_state == State.GO_TO_DOCK else 0.59
	_agent.target_position = target


func _physics_process(delta: float) -> void:
	if state != State.GO_TO_PILE and state != State.GO_TO_DROP and state != State.GO_TO_DOCK:
		return
	if _load_wait_timer > 0.0:
		_load_wait_timer = maxf(0.0, _load_wait_timer - delta)
		_track_animation.pause()
		_motor_audio.stop()
		velocity = Vector3.ZERO
		return
	var waypoint: Vector3 = _agent.get_next_path_position()
	if _agent.is_navigation_finished():
		_track_animation.pause()
		_motor_audio.stop()
		velocity = Vector3.ZERO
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
	var direction: Vector3 = waypoint - global_position
	direction.y = 0.0
	var dir_len_sq: float = direction.length_squared()
	direction = direction / sqrt(dir_len_sq) if dir_len_sq > 0.0001 else Vector3.ZERO
	var speed: float = base_speed
	if _economy.owns_equipment(&"turtle_speed_3"):
		speed = speed_tier_three
	elif _economy.owns_equipment(&"turtle_speed_2"):
		speed = speed_tier_two
	velocity = direction * speed
	velocity.y = -3.0 if not is_on_floor() else 0.0
	if dir_len_sq > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, 7.0 * delta))
	move_and_slide()
	var traveled: Vector3 = get_real_velocity()
	var ground_speed: float = Vector2(traveled.x, traveled.z).length()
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
				_track_animation.pause()
				_motor_audio.stop()
				velocity = Vector3.ZERO
				state = State.IDLE
				if failed_pickup:
					route_failed.emit()
