class_name FindItem
extends RigidBody3D

const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

## An interactive belonging found inside luggage or placed on surfaces.

signal picked_up
signal dropped

const MATERIAL_AUDIO: Dictionary = {
	"metal": ["res://resources/audio/latch_clicks.tres", 1.0, "res://resources/audio/bag_drops.tres", 1.35],
	"ceramic": ["res://resources/audio/latch_clicks.tres", 1.2, "res://resources/audio/bag_drops.tres", 1.15],
	"cloth": ["res://resources/audio/cloth_rustles.tres", 1.0, "res://resources/audio/cloth_swishes.tres", 1.0],
	"paper": ["res://resources/audio/cloth_rustles.tres", 1.4, "res://resources/audio/cloth_swishes.tres", 1.3],
	"plastic": ["res://resources/audio/cloth_swishes.tres", 1.0, "res://resources/audio/bag_drops.tres", 0.95],
}
const RARITY_LABELS: Dictionary[int, String] = {1: "✦ COMMON", 2: "✦✦ UNCOMMON", 3: "✦✦✦ RARE"}

@export var item_data: FindItemData

@onready var collision_shape: CollisionShape3D = %CollisionShape3D
@onready var grip_area: Area3D = %ItemGrip
@onready var grip_shape: CollisionShape3D = %GripCollisionShape
@onready var model_container: Node3D = %ModelContainer
@onready var drop_audio: AudioStreamPlayer3D = %DropAudio
@onready var pickup_audio: AudioStreamPlayer3D = %PickupAudio
@onready var liquid_slosh: LiquidSloshComponent = %LiquidSloshComponent

var item_id: StringName = &""
var display_name: String = "Item"
var source_baggage: Node
var _home: Node
var _pickup_tween: Tween
var _last_impact_time: int = 0


func _ready() -> void:
	add_to_group("find_item")
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)
	if item_data != null and item_id == &"":
		setup_item(item_data)


func _on_body_entered(_body: Node) -> void:
	var now: int = Time.get_ticks_msec()
	if not freeze and now - _last_impact_time >= 180 and (linear_velocity.length() > 0.25 or angular_velocity.length() > 0.5):
		_last_impact_time = now
		play_drop()


func setup_item(data: FindItemData) -> void:
	item_data = data
	item_id = data.id
	display_name = data.display_name
	if model_container == null: model_container = get_node_or_null("%ModelContainer") as Node3D
	if collision_shape == null: collision_shape = get_node_or_null("%CollisionShape3D") as CollisionShape3D
	if grip_shape == null: grip_shape = get_node_or_null("%GripCollisionShape") as CollisionShape3D
	if pickup_audio == null: pickup_audio = get_node_or_null("%PickupAudio") as AudioStreamPlayer3D
	if drop_audio == null: drop_audio = get_node_or_null("%DropAudio") as AudioStreamPlayer3D
	if liquid_slosh == null: liquid_slosh = get_node_or_null("%LiquidSloshComponent") as LiquidSloshComponent

	if model_container != null:
		for child: Node in model_container.get_children():
			child.queue_free()
		if not data.model_path.is_empty():
			var scene: PackedScene = load(data.model_path) as PackedScene
			var model: Node3D = scene.instantiate() as Node3D if scene != null else null
			if model != null:
				model.scale = Vector3.ONE * data.model_scale
				model_container.add_child(model)
				if liquid_slosh != null:
					liquid_slosh.bind_model(model, data)

	if collision_shape != null:
		var box := BoxShape3D.new()
		box.size = data.collision_size
		collision_shape.shape = box
		collision_shape.position = data.collision_center
	if grip_shape != null:
		var grip_box := BoxShape3D.new()
		grip_box.size = data.collision_size + Vector3(0.015, 0.015, 0.015)
		grip_shape.shape = grip_box
		grip_shape.position = data.collision_center

	var cfg: Array = MATERIAL_AUDIO.get(data.material_type, [])
	if not cfg.is_empty():
		if ResourceLoader.exists(cfg[0]):
			pickup_audio.stream = load(cfg[0]) as AudioStream
			pickup_audio.pitch_scale = cfg[1]
		if ResourceLoader.exists(cfg[2]):
			drop_audio.stream = load(cfg[2]) as AudioStream
			drop_audio.pitch_scale = cfg[3]


func get_category() -> String: return item_data.category if item_data != null else "Personal Effects"
func get_description() -> String: return item_data.description if item_data != null else ""
func get_rarity() -> int: return item_data.rarity if item_data != null else 1
func get_base_value() -> int: return item_data.base_value if item_data != null else 15
func get_header_badge() -> String: return "[ %s  ·  %s  ·  %d CR ]" % [get_category().to_upper(), RARITY_LABELS.get(get_rarity(), "✦ ITEM"), get_base_value()]
func get_bottom_offset_in_basis(b: Basis) -> float: return get_half_extents_in_basis(b).y
func can_pick_up() -> bool: return true
func can_place(_at: Transform3D) -> bool: return true


func rotate_on_surface(angle_rad: float) -> void:
	var c: Vector3 = item_data.collision_center if item_data != null else Vector3.ZERO
	var center_world: Vector3 = global_transform * c
	global_basis = (Basis(Vector3.UP, angle_rad) * global_basis).orthonormalized()
	global_position += center_world - global_transform * c
	play_pickup()


func get_half_extents_in_basis(b: Basis) -> Vector3:
	var hs: Vector3 = (item_data.collision_size if item_data != null else Vector3(0.1, 0.1, 0.1)) * 0.5
	return Vector3(
		absf(b.x.x) * hs.x + absf(b.y.x) * hs.y + absf(b.z.x) * hs.z,
		absf(b.x.y) * hs.x + absf(b.y.y) * hs.y + absf(b.z.y) * hs.z,
		absf(b.x.z) * hs.x + absf(b.y.z) * hs.y + absf(b.z.z) * hs.z
	)


func play_pickup() -> void:
	if pickup_audio != null and pickup_audio.stream != null:
		pickup_audio.play()


func play_drop() -> void:
	if drop_audio != null and drop_audio.stream != null:
		drop_audio.play()


func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	var p: Node = get_parent()
	if p != anchor and not (p is BaggageCompartment) and not p.is_in_group("intake_bin_contents"):
		_home = p
	freeze = true
	scale = Vector3.ONE
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reparent(anchor)
	cancel_pickup_tween()
	_pickup_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_property(self, "position", -get_carry_pivot_offset(), 0.16)
	_pickup_tween.tween_property(self, "rotation", Vector3.ZERO, 0.16)
	_notify_removed_from_source_baggage()
	play_pickup()
	picked_up.emit()
	if item_data != null and item_data.id != &"":
		var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
		if economy != null:
			economy.record_item_discovered(item_data.id)
			economy.register_extracted_find(self)


func cancel_pickup_tween() -> void:
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()


func get_carry_pivot_offset() -> Vector3:
	if item_data != null:
		return item_data.collision_center
	return collision_shape.position if collision_shape != null else Vector3.ZERO


func get_carry_half_depth() -> float:
	if collision_shape != null and collision_shape.shape is BoxShape3D:
		return (collision_shape.shape as BoxShape3D).size.z * 0.5 + absf(collision_shape.position.z)
	return 0.06


func _get_world_parent() -> Node:
	if is_instance_valid(_home) and not (_home is BaggageCompartment) and _home.is_inside_tree():
		return _home
	if is_instance_valid(source_baggage) and source_baggage.get_parent() != null:
		return source_baggage.get_parent()
	var current: Node = get_tree().current_scene if get_tree() != null else null
	return current if current != null else get_parent()


func _notify_removed_from_source_baggage() -> void:
	if is_instance_valid(source_baggage) and source_baggage.has_method("get_compartment"):
		var comp: Variant = source_baggage.call("get_compartment")
		if comp != null and comp.get("contents_data") != null:
			comp.contents_data.set_removed(item_id, true)
			comp.live_items.erase(item_id)
			if comp.has_signal("item_taken_out"):
				comp.item_taken_out.emit(self)
			if comp.has_signal("contents_changed"):
				comp.contents_changed.emit()


func is_surface_pose_clear(pose: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision_shape.shape
	query.transform = pose * collision_shape.transform
	query.collision_mask = 2
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _release_to_world(frozen: bool, velocity: Vector3, spin: Vector3) -> void:
	cancel_pickup_tween()
	var world_parent: Node = _get_world_parent()
	if world_parent != null and get_parent() != world_parent:
		reparent(world_parent)
	scale = Vector3.ONE
	freeze = frozen
	collision_layer = 2
	collision_mask = 7
	linear_velocity = velocity
	angular_velocity = spin
	_notify_removed_from_source_baggage()
	var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if economy != null:
		economy.register_extracted_find(self)


func place(at: Transform3D) -> void:
	_release_to_world(true, Vector3.ZERO, Vector3.ZERO)
	global_transform = at
	play_drop()
	dropped.emit()


func throw(velocity: Vector3, spin: Vector3) -> void:
	_release_to_world(false, velocity, spin)
