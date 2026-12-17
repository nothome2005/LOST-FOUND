class_name BaggageBase
extends RigidBody3D

## Base class for luggage items (pile bags and live workbench suitcases).

const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")

signal picked_up

const STICKER_NAMES: Array[String] = ["Saturn", "Rocket", "UFO", "Satellite", "Duck", "Fragile", "Baggage Tag", "Hazardous Cargo"]
const TAG_NAMES: Array[String] = ["Flight Tag \"KBP\"", "Tag \"VIP\"", "Tag \"> 23 kg\"", "Tag \"Fragile\"", "Name Card", "Torn Tag"]
const PILE_DECOR_LAYER: int = 6
const PERSISTENT_META_KEYS: Array[StringName] = [
	&"scanner_cleared",
	&"scanner_hold",
	&"arm_cleared",
	&"conveyor_checked",
	&"manual_review",
	&"landing_picked",
]

@export var display_name: String = "Luggage"
@export var contents_data: BaggageContentsData
@export var shipment_seed: int = 0
@export_group("Audio")
@export var cloth_audio: AudioStreamPlayer3D
@export var drop_audio: AudioStreamPlayer3D
@export var impact_audio: AudioStreamPlayer3D
@export_group("Pile")
@export_range(0.0, 4.0, 0.1, "suffix:m") var disturb_radius: float = 1.0
@export_group("Visuals")
@export var bag_color: Color = Color.WHITE
@export_group("Sticker")
@export var has_sticker: bool = false
@export_range(-1, 7, 1) var sticker_index: int = -1
@export_group("Tag")
@export var has_tag: bool = true
@export_range(-1, 5, 1) var tag_index: int = -1
@export_range(-1, 1, 1) var tag_mount: int = -1

@onready var collision: CollisionShape3D = (%CollisionShape3D if has_node("%CollisionShape3D") else get_node_or_null("CollisionShape3D")) as CollisionShape3D
@onready var carry_pivot: Marker3D = (%CarryPivot if has_node("%CarryPivot") else get_node_or_null("CarryPivot")) as Marker3D

var _home: Node
var _pickup_tween: Tween
var _awaiting_impact: bool = false
var inspection_view: Marker3D


func _ready() -> void:
	if shipment_seed < 0:
		shipment_seed = maxi(randi(), 1)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if cloth_audio == null: cloth_audio = get_node_or_null("%ClothAudio") as AudioStreamPlayer3D
	if drop_audio == null: drop_audio = get_node_or_null("%DropAudio") as AudioStreamPlayer3D
	if impact_audio == null: impact_audio = get_node_or_null("%ImpactAudio") as AudioStreamPlayer3D
	var opening_node: Node = get("opening") as Node
	VisualStyleApplier.register_luggage_visual(opening_node if opening_node != null else self)


func set_tag(index: int, mount: int = -1) -> void:
	has_tag = index >= 0
	tag_index = index
	if mount >= 0:
		tag_mount = mount
	_apply_tag()


func _apply_tag() -> void: pass


func set_sticker(index: int) -> void:
	has_sticker = index >= 0
	sticker_index = index
	_apply_sticker()
	_update_display_name_with_sticker()


func _update_display_name_with_sticker() -> void:
	if sticker_index < 0 or sticker_index >= STICKER_NAMES.size():
		return
	var s_name: String = STICKER_NAMES[sticker_index]
	var open_q: int = display_name.find("«")
	var close_q: int = display_name.find("»")
	if open_q == -1:
		open_q = display_name.find("\"")
		close_q = display_name.rfind("\"")
	if open_q != -1 and close_q > open_q:
		display_name = display_name.substr(0, open_q + 1) + s_name + display_name.substr(close_q)
	elif not display_name.to_lower().contains("sticker"):
		display_name += " with \"%s\" sticker" % s_name


func _apply_sticker() -> void: pass


func set_bag_color(color: Color) -> void:
	bag_color = color
	_apply_bag_color()


func _apply_bag_color() -> void: pass


## Copies appearance, manifest, seed, and workflow metadata to another representation of this bag.
func copy_persistent_state_to(target: BaggageBase) -> void:
	if target == null:
		return
	if is_in_group(&"tutorial_starter"):
		target.add_to_group(&"tutorial_starter")
	target.bag_color = bag_color
	target.has_sticker = has_sticker
	target.sticker_index = sticker_index
	target.has_tag = has_tag
	target.tag_index = tag_index
	target.tag_mount = tag_mount
	target.display_name = display_name
	target.disturb_radius = disturb_radius
	target.shipment_seed = shipment_seed
	if contents_data != null:
		target.contents_data = contents_data
	for key: StringName in PERSISTENT_META_KEYS:
		if has_meta(key):
			target.set_meta(key, get_meta(key))


## Resolves a safe world parent that never traps loose bags inside a CargoNodePool container.
func resolve_world_home(candidate: Node = null) -> Node:
	var target: Node = candidate if candidate != null else (_home if is_instance_valid(_home) else get_parent())
	var cursor: Node = target
	while is_instance_valid(cursor):
		if cursor is CargoNodePool:
			var volume: Node = cursor.get_parent()
			if is_instance_valid(volume) and volume is CargoVolume and is_instance_valid(volume.get_parent()):
				return volume.get_parent()
			return get_tree().current_scene if is_inside_tree() else null
		cursor = cursor.get_parent()
	if is_instance_valid(target) and target.is_inside_tree():
		return target
	return get_tree().current_scene if is_inside_tree() else null


func _suspend_physics() -> void:
	inspection_view = null
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	_disturb_pile()
	_home = resolve_world_home(get_parent())
	_suspend_physics()
	reparent(anchor)
	_pickup_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "position", -get_carry_pivot_offset(), 0.18)
	_pickup_tween.tween_property(self, "rotation", Vector3.ZERO, 0.18)
	play_cloth()
	picked_up.emit()


func cancel_pickup_tween() -> void:
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()


func can_pick_up() -> bool: return true
func get_opening_prompt() -> String: return "E  ·  Take"
func place(at: Transform3D) -> void: _set_down(at, false)
func dock(slot: Marker3D, _view: Marker3D) -> void: _set_down(slot.global_transform, true)


func begin_automatic_transfer(anchor: Node3D) -> void:
	cancel_pickup_tween()
	_suspend_physics()
	picked_up.emit()
	if get_tree().current_scene != null:
		_home = get_tree().current_scene
	if get_parent() != anchor:
		reparent(anchor, true)


func get_carry_pivot_offset() -> Vector3:
	var pivot: Marker3D = carry_pivot if carry_pivot != null else (get_node_or_null("%CarryPivot") as Marker3D if has_node("%CarryPivot") else get_node_or_null("CarryPivot") as Marker3D)
	if pivot != null:
		return pivot.position
	var col: CollisionShape3D = collision if collision != null else (get_node_or_null("%CollisionShape3D") as CollisionShape3D if has_node("%CollisionShape3D") else get_node_or_null("CollisionShape3D") as CollisionShape3D)
	return col.position if col != null else Vector3.ZERO


func get_carry_half_depth() -> float:
	if collision == null or not (collision.shape is BoxShape3D):
		return 0.4
	return (collision.shape as BoxShape3D).size.z * 0.5 + absf(collision.position.z)


func can_place(at: Transform3D) -> bool:
	if collision == null or collision.shape == null:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = at * collision.transform
	query.collision_mask = 7
	query.exclude = [get_rid()]
	query.margin = 0.008
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func throw(velocity: Vector3, spin: Vector3) -> void:
	_release_into_world()
	_awaiting_impact = true
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	linear_velocity = velocity
	angular_velocity = spin


func _set_down(at: Transform3D, docked: bool) -> void:
	_release_into_world()
	global_transform = at
	freeze = docked
	play_cloth()
	if drop_audio != null:
		drop_audio.play()


func play_cloth() -> void:
	if cloth_audio != null:
		cloth_audio.play()


func _on_body_entered(body: Node) -> void:
	if not _awaiting_impact or body.is_in_group(&"player"):
		return
	_awaiting_impact = false
	set_deferred(&"contact_monitor", false)
	set_deferred(&"continuous_cd", false)
	if impact_audio != null:
		impact_audio.play()


func _release_into_world() -> void:
	_awaiting_impact = false
	contact_monitor = false
	continuous_cd = false
	cancel_pickup_tween()
	_home = resolve_world_home(_home)
	if is_instance_valid(_home) and get_parent() != _home:
		reparent(_home)
	collision_layer = 2
	collision_mask = 7
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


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
