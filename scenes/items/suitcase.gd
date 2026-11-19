extends RigidBody3D

signal picked_up

## Physics layer 6 "PileDecor" marks the frozen decorative layer of a pile.
const PILE_DECOR_LAYER: int = 6

@export var display_name: String = "Чемодан"
## The assembled body's locks and lid grip.
@export var opening: BaggageOpening
@export_group("Audio")
## Fabric rustle of a soft bag when it is picked up or set down; leave empty on hard cases.
@export var cloth_audio: AudioStreamPlayer3D
## Thud of the bag meeting the floor or the workbench when it is set down.
@export var drop_audio: AudioStreamPlayer3D
## Impact of the bag hitting the world after a throw.
@export var impact_audio: AudioStreamPlayer3D

@export_group("Pile")
## Bags within this radius wake up, and frozen pile decor unfreezes, when this bag is lifted.
@export_range(0.0, 4.0, 0.1, "suffix:m") var disturb_radius: float = 1.0

@onready var collision: CollisionShape3D = %CollisionShape3D

var _home: Node
var _pickup_tween: Tween
## True between a throw and the first impact the flight can report.
var _awaiting_impact: bool = false
## The workbench's inspection viewpoint while the item is docked.
var inspection_view: Marker3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	_disturb_pile()
	opening.set_at_workbench(false)
	inspection_view = null
	_home = get_parent()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(anchor)
	_pickup_tween = create_tween().set_parallel(true)
	_pickup_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "position", Vector3.ZERO, 0.18)
	_pickup_tween.tween_property(self, "rotation", Vector3.ZERO, 0.18)
	_play_cloth()
	picked_up.emit()

## Keeps the larger, open geometry from being carried with the closed collision shape.
func can_pick_up() -> bool:
	return opening.can_carry()

## Half-depth of the closed bag along the carry axis, used to keep it off the camera.
func get_carry_half_depth() -> float:
	var box: BoxShape3D = collision.shape as BoxShape3D
	if box == null:
		return 0.4
	return box.size.z * 0.5 + absf(collision.position.z)

## Exposes the case's current action to the interaction ray.
func get_opening_prompt() -> String:
	return opening.get_prompt()

func can_place(at: Transform3D) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = at * collision.transform
	query.collision_mask = 7
	query.exclude = [get_rid()]
	query.margin = 0.008
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func place(at: Transform3D) -> void:
	_set_down(at, false)

## Sends the bag flying from the carry anchor instead of placing it.
func throw(velocity: Vector3, spin: Vector3) -> void:
	_release_into_world()
	_awaiting_impact = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_velocity = velocity
	angular_velocity = spin

## Fixes the bag at the workbench slot while the player operates the locks.
func dock(slot: Marker3D, view: Marker3D) -> void:
	_set_down(slot.global_transform, true)
	inspection_view = view
	opening.set_at_workbench(true)

func _set_down(at: Transform3D, docked: bool) -> void:
	_release_into_world()
	global_transform = at
	freeze = docked
	_play_cloth()
	if drop_audio != null:
		drop_audio.play()

func _play_cloth() -> void:
	if cloth_audio != null:
		cloth_audio.play()

## Plays the landing strike once, on the first body the thrown bag meets.
func _on_body_entered(body: Node) -> void:
	if not _awaiting_impact or body.is_in_group(&"player"):
		return
	_awaiting_impact = false
	set_deferred("contact_monitor", false)
	if impact_audio != null:
		impact_audio.play()

## Returns the bag to its pile as a moving rigid body.
func _release_into_world() -> void:
	_awaiting_impact = false
	contact_monitor = false
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()
	if _home != null and get_parent() != _home:
		reparent(_home)
	collision_layer = 2
	collision_mask = 7
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

## Wakes stacked neighbours and releases frozen decor so the disturbed pile settles.
func _disturb_pile() -> void:
	var origin: Vector3 = global_position
	var radius_sq: float = disturb_radius * disturb_radius
	for node: Node in get_tree().get_nodes_in_group("luggage"):
		var body: RigidBody3D = node as RigidBody3D
		if body == null or body == self or body.global_position.distance_squared_to(origin) > radius_sq:
			continue
		if body.freeze:
			if not body.get_collision_layer_value(PILE_DECOR_LAYER):
				continue
			body.collision_layer = 2
			body.collision_mask = 7
			body.freeze = false
		body.sleeping = false
