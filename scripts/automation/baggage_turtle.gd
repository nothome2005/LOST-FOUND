class_name BaggageTurtle
extends CharacterBody3D

## Navigates between collection points and unloads up to four real bags.
signal load_requested()
signal unload_requested()

enum State { IDLE, GO_TO_PILE, LOAD_BAGS, GO_TO_DROP, UNLOAD }

@export var load_spacing: float = 0.34
@export var base_speed: float = 1.5
@export var speed_tier_two: float = 3.0
@export var speed_tier_three: float = 4.8

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _agent: NavigationAgent3D = %NavigationAgent
@onready var _cargo: Marker3D = %Stack
@onready var _scoop_animation: AnimationPlayer = %ScoopAnimation
@onready var _track_animation: AnimationPlayer = %TrackAnimation

var state: State = State.IDLE
var cargo: Array[BaggageBase] = []


func _ready() -> void:
	set_installed(false)


## Enables movement and collision for the purchased carrier.
func set_installed(value: bool) -> void:
	visible = value
	collision_layer = 1 if value else 0
	set_physics_process(value)


## Starts a collection route through the scene's navigation region.
func dispatch(pile: Vector3) -> void:
	if state != State.IDLE:
		return
	_go_to(pile, State.GO_TO_PILE)


## Runs the return leg after loading the stack.
func deliver(destination: Vector3) -> void:
	_go_to(destination, State.GO_TO_DROP)


## Capacity can be upgraded independently of drive speed and purchase order.
func capacity() -> int:
	if _economy.owns_equipment(&"turtle_capacity_3"):
		return 4
	return 2 if _economy.owns_equipment(&"turtle_capacity_2") else 1


## Moves a bag onto the next tier of the shell.
func load_bag(bag: BaggageBase) -> bool:
	if cargo.size() >= capacity():
		return false
	bag.begin_automatic_transfer(_cargo)
	_scoop_animation.play(&"Load")
	var stacking: Tween = create_tween()
	stacking.tween_property(bag, "transform", Transform3D(Basis.IDENTITY, Vector3.UP * cargo.size() * load_spacing), 0.30).set_trans(Tween.TRANS_SINE)
	cargo.append(bag)
	return true


## Returns the topmost case without shifting the rest of the stack.
func top_bag() -> BaggageBase:
	return cargo.back() if not cargo.is_empty() else null


func finish_unload() -> void:
	if not cargo.is_empty():
		cargo.pop_back()
	if cargo.is_empty():
		state = State.IDLE


func _go_to(target: Vector3, next_state: State) -> void:
	state = next_state
	_agent.target_position = target


func _physics_process(delta: float) -> void:
	if state != State.GO_TO_PILE and state != State.GO_TO_DROP:
		return
	var waypoint: Vector3 = _agent.get_next_path_position()
	if _agent.is_navigation_finished():
		_track_animation.pause()
		if state == State.GO_TO_PILE:
			state = State.LOAD_BAGS
			load_requested.emit()
		else:
			state = State.UNLOAD
			unload_requested.emit()
		return
	var direction: Vector3 = waypoint - global_position
	direction.y = 0.0
	direction = direction.normalized()
	var speed: float = base_speed
	if _economy.owns_equipment(&"turtle_speed_3"):
		speed = speed_tier_three
	elif _economy.owns_equipment(&"turtle_speed_2"):
		speed = speed_tier_two
	velocity = direction * speed
	velocity.y = -3.0 if not is_on_floor() else 0.0
	if direction.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, 7.0 * delta))
	move_and_slide()
	var traveled: Vector3 = get_real_velocity()
	var ground_speed: float = Vector2(traveled.x, traveled.z).length()
	_track_animation.speed_scale = ground_speed / base_speed
	if not _track_animation.is_playing():
		_track_animation.play(&"Drive")
