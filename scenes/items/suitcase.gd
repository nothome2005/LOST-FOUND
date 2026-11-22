extends RigidBody3D

signal picked_up

const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")
const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")

const STICKER_NAMES: Array[String] = [
	"Сатурн",
	"Ракета",
	"НЛО",
	"Спутник",
	"Уточка",
	"Хрупкое",
	"Багажная бирка",
	"Опасный груз",
]

const TAG_NAMES: Array[String] = [
	"Авиационная бирка «KBP»",
	"Бирка «VIP»",
	"Бирка «> 23 кг»",
	"Бирка «Хрупкое»",
	"Именная карточка",
	"Оторванная бирка",
]

## Physics layer 6 "PileDecor" marks the frozen decorative layer of a pile.
const PILE_DECOR_LAYER: int = 6

@export var display_name: String = "Чемодан"
## The assembled body's locks and lid grip.
@export var opening: BaggageOpening
## Manages packing and physical items inside this baggage.
@export var compartment: BaggageCompartment
## Persistent contents data preserved between pile, hands and workbench.
@export var contents_data: BaggageContentsData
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
## Tag mount location: 0 = Lid, 1 = Handle.
@export_range(-1, 1, 1) var tag_mount: int = 0

@onready var collision: CollisionShape3D = %CollisionShape3D
@onready var carry_pivot: Marker3D = (%CarryPivot if has_node("%CarryPivot") else get_node_or_null("CarryPivot")) as Marker3D

var _home: Node
var _pickup_tween: Tween
## True between a throw and the first impact the flight can report.
var _awaiting_impact: bool = false
## The workbench's inspection viewpoint while the item is docked.
var inspection_view: Marker3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_init_compartment()
	if bag_color != Color.WHITE:
		_apply_bag_color()
	if has_sticker:
		if sticker_index < 0:
			sticker_index = randi() % STICKER_NAMES.size()
		_apply_sticker()
		_update_display_name_with_sticker()
	_apply_tag()


## Sets the baggage tag variant and optional mount on the workbench suitcase.
func set_tag(index: int, mount: int = -1) -> void:
	has_tag = (index >= 0)
	tag_index = index
	if mount >= 0:
		tag_mount = mount
	_apply_tag()


func _apply_tag() -> void:
	if opening != null:
		opening.set_tag(tag_index if has_tag else -1, tag_mount)


## Sets the sticker decal variant index (0..7, or -1 to hide).
func set_sticker(index: int) -> void:
	has_sticker = (index >= 0)
	sticker_index = index
	_apply_sticker()
	_update_display_name_with_sticker()


func _apply_sticker() -> void:
	for node: Node in find_children("*Sticker*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null:
			continue
		if not has_sticker or sticker_index < 0:
			mi.set_instance_shader_parameter("sticker_visible", 0.0)
		else:
			mi.set_instance_shader_parameter("sticker_visible", 1.0)
			mi.set_instance_shader_parameter("sticker_index", sticker_index)


func _update_display_name_with_sticker() -> void:
	if sticker_index < 0 or sticker_index >= STICKER_NAMES.size():
		return
	var s_name: String = STICKER_NAMES[sticker_index]
	var open_quote: int = display_name.find("«")
	var close_quote: int = display_name.find("»")
	if open_quote != -1 and close_quote != -1 and close_quote > open_quote:
		display_name = display_name.substr(0, open_quote + 1) + s_name + display_name.substr(close_quote)
	elif not display_name.contains("наклейк"):
		display_name += " с наклейкой «%s»" % s_name


## Applies the given color to the suitcase shell parts.
func set_bag_color(color: Color) -> void:
	bag_color = color
	_apply_bag_color()


func _apply_bag_color() -> void:
	for node: Node in find_children("*Paint*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null:
			continue
		mi.set_instance_shader_parameter("bag_color", bag_color)
		var surface_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for s: int in range(surface_count):
			var mat: Material = mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var dup: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
				dup.albedo_color = bag_color
				mi.set_surface_override_material(s, dup)

func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	if compartment != null:
		compartment.on_undocked()
		contents_data = compartment.contents_data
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

## Keeps the larger, open geometry from being carried with the closed collision shape.
func can_pick_up() -> bool:
	return opening.can_carry()

## Center point around which the luggage rotates and centers when carried.
func get_carry_pivot_offset() -> Vector3:
	var pivot: Marker3D = carry_pivot
	if pivot == null and has_node("CarryPivot"):
		pivot = get_node("CarryPivot") as Marker3D
	if pivot != null:
		return pivot.position
	var col: CollisionShape3D = collision
	if col == null and has_node("CollisionShape3D"):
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
	continuous_cd = true
	linear_velocity = velocity
	angular_velocity = spin

## Fixes the bag at the workbench slot while the player operates the locks.
func dock(slot: Marker3D, view: Marker3D) -> void:
	_set_down(slot.global_transform, true)
	inspection_view = view
	opening.set_at_workbench(true)
	if compartment != null:
		if contents_data != null:
			compartment.contents_data = contents_data
		compartment.on_docked()
		if opening != null and opening.is_lid_open():
			compartment.on_lid_first_opened()


func _init_compartment() -> void:
	if compartment == null:
		compartment = find_child("BaggageCompartment", true, false) as BaggageCompartment
	if compartment == null:
		compartment = BaggageCompartment.new()
		compartment.name = "BaggageCompartment"
		add_child(compartment)
	var kind: String = "spinner_suitcase"
	var lower_name: String = (name + " " + display_name).to_lower()
	if "duck" in lower_name or "уточк" in lower_name:
		kind = "duck_bag"
	elif "duffel" in lower_name or "дорожн" in lower_name or "тканев" in lower_name:
		kind = "travel_duffel"
	elif "metal" in lower_name or "металлический" in lower_name:
		kind = "metal_case"
	elif "leather" in lower_name or "кожан" in lower_name or "кофр" in lower_name:
		kind = "leather_trunk"
	compartment.set_bag_kind(kind)
	if contents_data != null:
		compartment.contents_data = contents_data
	if opening != null and not opening.opened.is_connected(_on_opening_opened):
		opening.opened.connect(_on_opening_opened)


func _on_opening_opened() -> void:
	if compartment != null:
		compartment.on_lid_first_opened()


func get_compartment() -> BaggageCompartment:
	return compartment


func is_point_inside_compartment(global_pos: Vector3) -> bool:
	return compartment != null and opening != null and opening.is_lid_open() and compartment.is_point_inside(global_pos)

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
