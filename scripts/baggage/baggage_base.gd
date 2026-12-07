class_name BaggageBase
extends RigidBody3D

## Base class for luggage items (both lightweight pile bags and live workbench suitcases).
## Encapsulates shared visual variations (color, stickers, tags), physics manipulation
## (pickup, carry pivot, placement, throw, impact audio), and pile disturbance.

const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")

signal picked_up

const STICKER_NAMES: Array[String] = [
	"Saturn",
	"Rocket",
	"UFO",
	"Satellite",
	"Duck",
	"Fragile",
	"Baggage Tag",
	"Hazardous Cargo",
]

const TAG_NAMES: Array[String] = [
	"Flight Tag \"KBP\"",
	"Tag \"VIP\"",
	"Tag \"> 23 kg\"",
	"Tag \"Fragile\"",
	"Name Card",
	"Torn Tag",
]

## Physics layer 6 "PileDecor" marks the frozen decorative layer of a pile.
const PILE_DECOR_LAYER: int = 6

@export var display_name: String = "Luggage"
## Persistent contents data preserved between pile, hands and workbench.
@export var contents_data: BaggageContentsData
## Zero preserves an authored training lock. Minus one rolls a shipment seed.
@export var shipment_seed: int = 0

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

@export_group("Visuals")
## Applied baggage color passed from the pile proxy or configured in inspector.
@export var bag_color: Color = Color.WHITE

@export_group("Sticker")
## Whether this baggage supports a sticker decal variation.
@export var has_sticker: bool = false
## Index of the sticker in the atlas (0..7). Set to -1 to randomize on ready.
@export_range(-1, 7, 1) var sticker_index: int = -1

@export_group("Tag")
## Whether this bag has a baggage tag.
@export var has_tag: bool = true
## Tag variant index (0..5). Set to -1 to hide.
@export_range(-1, 5, 1) var tag_index: int = -1
## Tag mount location: -1 = Randomize, 0 = Lid, 1 = Handle.
@export_range(-1, 1, 1) var tag_mount: int = -1

@onready var collision: CollisionShape3D = (%CollisionShape3D if has_node("%CollisionShape3D") else get_node_or_null("CollisionShape3D")) as CollisionShape3D
@onready var carry_pivot: Marker3D = (%CarryPivot if has_node("%CarryPivot") else get_node_or_null("CarryPivot")) as Marker3D

var _home: Node
var _pickup_tween: Tween
## True between a throw and the first impact the flight can report.
var _awaiting_impact: bool = false
## The workbench's inspection viewpoint while the item is docked.
var inspection_view: Marker3D


func _ready() -> void:
	if shipment_seed < 0:
		shipment_seed = maxi(randi(), 1)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_setup_audio_nodes()
	var opening_node: Node = get("opening") as Node
	VisualStyleApplier.register_luggage_visual(opening_node if opening_node != null else self)


func _setup_audio_nodes() -> void:
	if cloth_audio == null and has_node("%ClothAudio"):
		cloth_audio = get_node("%ClothAudio") as AudioStreamPlayer3D
	if drop_audio == null and has_node("%DropAudio"):
		drop_audio = get_node("%DropAudio") as AudioStreamPlayer3D
	if impact_audio == null and has_node("%ImpactAudio"):
		impact_audio = get_node("%ImpactAudio") as AudioStreamPlayer3D


## Sets the baggage tag variant and optional mount.
func set_tag(index: int, mount: int = -1) -> void:
	has_tag = (index >= 0)
	tag_index = index
	if mount >= 0:
		tag_mount = mount
	_apply_tag()


func _apply_tag() -> void:
	pass


## Sets the sticker decal variant index (0..7, or -1 to hide).
func set_sticker(index: int) -> void:
	has_sticker = (index >= 0)
	sticker_index = index
	_apply_sticker()
	_update_display_name_with_sticker()


func _apply_sticker() -> void:
	pass


func _update_display_name_with_sticker() -> void:
	if sticker_index < 0 or sticker_index >= STICKER_NAMES.size():
		return
	var s_name: String = STICKER_NAMES[sticker_index]
	var open_quote: int = display_name.find("«")
	var close_quote: int = display_name.find("»")
	if open_quote == -1:
		open_quote = display_name.find("\"")
		close_quote = display_name.rfind("\"")
	if open_quote != -1 and close_quote != -1 and close_quote > open_quote:
		display_name = display_name.substr(0, open_quote + 1) + s_name + display_name.substr(close_quote)
	elif not display_name.to_lower().contains("sticker"):
		display_name += " with \"%s\" sticker" % s_name


## Applies the given color to the baggage shell.
func set_bag_color(color: Color) -> void:
	bag_color = color
	_apply_bag_color()


func _apply_bag_color() -> void:
	pass


func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	_disturb_pile()
	inspection_view = null
	_home = get_parent()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(anchor)
	var pivot_offset: Vector3 = get_carry_pivot_offset()
	_pickup_tween = create_tween().set_parallel(true)
	_pickup_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "position", -pivot_offset, 0.18)
	_pickup_tween.tween_property(self, "rotation", Vector3.ZERO, 0.18)
	_play_cloth()
	picked_up.emit()


## Stops the pickup tween if the player immediately interacts or rotates the bag.
func cancel_pickup_tween() -> void:
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()


func can_pick_up() -> bool:
	return true


## Takes a bag out of physics while its machine is transporting it.
func begin_automatic_transfer(anchor: Node3D) -> void:
	cancel_pickup_tween()
	inspection_view = null
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	picked_up.emit()
	if get_tree().current_scene != null:
		_home = get_tree().current_scene
	if get_parent() != anchor:
		reparent(anchor, true)


## Center point around which the luggage rotates and centers when carried.
func get_carry_pivot_offset() -> Vector3:
	var pivot: Marker3D = carry_pivot
	if pivot == null and has_node("%CarryPivot"):
		pivot = get_node("%CarryPivot") as Marker3D
	elif pivot == null and has_node("CarryPivot"):
		pivot = get_node("CarryPivot") as Marker3D
	if pivot != null:
		return pivot.position
	var col: CollisionShape3D = collision
	if col == null and has_node("%CollisionShape3D"):
		col = get_node("%CollisionShape3D") as CollisionShape3D
	elif col == null and has_node("CollisionShape3D"):
		col = get_node("CollisionShape3D") as CollisionShape3D
	if col != null:
		return col.position
	return Vector3.ZERO


## Half-depth of the closed bag along the carry axis, used to keep it off the camera.
func get_carry_half_depth() -> float:
	if collision == null:
		return 0.4
	var box: BoxShape3D = collision.shape as BoxShape3D
	if box == null:
		return 0.4
	return box.size.z * 0.5 + absf(collision.position.z)


func get_opening_prompt() -> String:
	return "E  ·  Take"


func can_place(at: Transform3D) -> bool:
	if collision == null or collision.shape == null:
		return true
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
	continuous_cd = true
	linear_velocity = velocity
	angular_velocity = spin


func dock(slot: Marker3D, _view: Marker3D) -> void:
	_set_down(slot.global_transform, true)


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


## Tactile fabric rustle when manipulated in hands or reset.
func play_cloth() -> void:
	_play_cloth()


## Plays the landing strike once, on the first body the thrown bag meets.
func _on_body_entered(body: Node) -> void:
	if not _awaiting_impact or body.is_in_group(&"player"):
		return
	_awaiting_impact = false
	set_deferred("contact_monitor", false)
	set_deferred("continuous_cd", false)
	if impact_audio != null:
		impact_audio.play()


## Returns the bag to its pile as a moving rigid body.
func _release_into_world() -> void:
	_awaiting_impact = false
	contact_monitor = false
	continuous_cd = false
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
