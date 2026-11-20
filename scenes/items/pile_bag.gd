class_name PileBag
extends RigidBody3D

## Lightweight closed luggage for the pile. The full scene with the lid, locks
## and mechanism audio is created only when the workbench docks the bag.

signal picked_up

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
## Full scene with the lid, locks and audio, spawned only at the workbench.
@export var live_scene: PackedScene

@export_group("LOD")
## Distance (in meters) where the high-poly GLB cross-fades into the low-poly pile mesh.
@export_range(0.5, 10.0, 0.1, "suffix:m") var lod_distance: float = 2.5
## Cross-fade transition margin for smooth dithering without popping.
@export_range(0.1, 2.0, 0.05, "suffix:m") var lod_fade_margin: float = 0.4
## Optional high-poly GLB model scene instantiated for close-up viewing (< lod_distance).
@export var high_poly_scene: PackedScene

@export_group("Pile")
## Bags within this radius wake up, and frozen pile decor unfreezes, when this bag is lifted.
@export_range(0.0, 4.0, 0.1, "suffix:m") var disturb_radius: float = 1.0

@export_group("Visuals")
## Material category used to pick harmonious colors from the palette.
@export var material_category: BaggagePalette.Category = BaggagePalette.Category.FABRIC
## Specific bag color. If left white (default), a distinct color is auto-assigned in _ready().
@export var bag_color: Color = Color.WHITE
## Minimum perceptual step distance from nearby pile bags.
@export_range(0.05, 0.40, 0.01) var min_color_step: float = BaggagePalette.DEFAULT_MIN_STEP

@export_group("Sticker")
## Whether this bag has a customizable sticker decal.
@export var has_sticker: bool = false
## Index of the sticker in the atlas (0..7). Set to -1 to randomize on ready.
@export_range(-1, 7, 1) var sticker_index: int = -1

@export_group("Tag")
## Whether this bag has a baggage tag. If unconfigured, resolved by tag_chance in _ready().
@export var has_tag: bool = true
## Chance of having a tag if not explicitly set (0.70 = 70% with tag, 30% mystery without tag).
@export_range(0.0, 1.0, 0.05) var tag_chance: float = 0.70
## Tag variant index (0..5). Set to -1 to randomize on ready.
@export_range(-1, 5, 1) var tag_index: int = -1
## Tag mount location: 0 = Lid, 1 = Handle, -1 = Random choice.
@export_range(-1, 1, 1) var tag_mount: int = -1

@onready var collision: CollisionShape3D = %CollisionShape3D
@onready var cloth_audio: AudioStreamPlayer3D = %ClothAudio
@onready var drop_audio: AudioStreamPlayer3D = %DropAudio
@onready var impact_audio: AudioStreamPlayer3D = %ImpactAudio
@onready var mesh_instance: MeshInstance3D = (%Mesh if has_node("%Mesh") else get_node_or_null("Mesh")) as MeshInstance3D
@onready var sticker_mesh: MeshInstance3D = (%Sticker if has_node("%Sticker") else get_node_or_null("Sticker")) as MeshInstance3D
@onready var tag_mesh: MeshInstance3D = (%BaggageTag if has_node("%BaggageTag") else get_node_or_null("BaggageTag")) as MeshInstance3D
@onready var tag_mount_lid: Marker3D = (%TagMountLid if has_node("%TagMountLid") else get_node_or_null("TagMountLid")) as Marker3D
@onready var tag_mount_handle: Marker3D = (%TagMountHandle if has_node("%TagMountHandle") else get_node_or_null("TagMountHandle")) as Marker3D
@onready var carry_pivot: Marker3D = (%CarryPivot if has_node("%CarryPivot") else get_node_or_null("CarryPivot")) as Marker3D

var _home: Node
var _pickup_tween: Tween
## True between a throw and the first impact the flight can report.
var _awaiting_impact: bool = false
## Always null on a pile bag; the workbench sets it on the spawned live scene.
var inspection_view: Marker3D


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_setup_lod()
	if bag_color == Color.WHITE:
		bag_color = _pick_pile_color()
	_apply_bag_color()
	if has_sticker:
		if sticker_index < 0:
			sticker_index = randi() % STICKER_NAMES.size()
		_apply_sticker()
		_update_display_name_with_sticker()
	if tag_index < 0:
		has_tag = (randf() < tag_chance)
		if has_tag:
			var r: float = randf()
			if r < 0.30:
				tag_index = 0
			elif r < 0.48:
				tag_index = 1
			elif r < 0.66:
				tag_index = 2
			elif r < 0.82:
				tag_index = 3
			elif r < 0.92:
				tag_index = 4
			else:
				tag_index = 5
	if tag_mount < 0:
		tag_mount = randi() % 2
	_apply_tag()


## Sets the baggage tag variant and optional mount (0=Lid, 1=Handle, -1=hide).
func set_tag(index: int, mount: int = -1) -> void:
	has_tag = (index >= 0)
	tag_index = index
	if mount >= 0:
		tag_mount = mount
	_apply_tag()


func _apply_tag() -> void:
	if not is_instance_valid(tag_mesh):
		return
	if not has_tag or tag_index < 0:
		tag_mesh.set_instance_shader_parameter("tag_visible", 0.0)
		tag_mesh.visible = false
		return
	tag_mesh.visible = true
	tag_mesh.set_instance_shader_parameter("tag_visible", 1.0)
	tag_mesh.set_instance_shader_parameter("tag_index", tag_index)
	if tag_mount == 1 and is_instance_valid(tag_mount_handle):
		tag_mesh.transform = tag_mount_handle.transform
	elif is_instance_valid(tag_mount_lid):
		tag_mesh.transform = tag_mount_lid.transform


## Sets the sticker decal variant index (0..7, or -1 to hide).
func set_sticker(index: int) -> void:
	has_sticker = (index >= 0)
	sticker_index = index
	_apply_sticker()
	_update_display_name_with_sticker()


func _apply_sticker() -> void:
	if not is_instance_valid(sticker_mesh):
		return
	if not has_sticker or sticker_index < 0:
		sticker_mesh.set_instance_shader_parameter("sticker_visible", 0.0)
		return
	sticker_mesh.set_instance_shader_parameter("sticker_visible", 1.0)
	sticker_mesh.set_instance_shader_parameter("sticker_index", sticker_index)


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


## Applies the current color to the shell mesh via instance uniform and high-poly materials.
func set_bag_color(color: Color) -> void:
	bag_color = color
	_apply_bag_color()


func _apply_bag_color() -> void:
	if is_instance_valid(mesh_instance):
		mesh_instance.set_instance_shader_parameter("bag_color", bag_color)
	var high_model: Node = get_node_or_null("HighPolyModel")
	if high_model != null:
		for node: Node in high_model.find_children("*Paint*", "MeshInstance3D", true, false):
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


## Configures native Godot 4 Visibility Range LOD between high-poly GLB and low-poly pile mesh.
func _setup_lod() -> void:
	if high_poly_scene == null and not has_node("HighPolyModel"):
		return

	# Configure low-poly meshes: visible from lod_distance to 25.0m
	if is_instance_valid(mesh_instance):
		mesh_instance.visibility_range_begin = lod_distance
		mesh_instance.visibility_range_begin_margin = lod_fade_margin
		mesh_instance.visibility_range_end = 25.0
		mesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	var teeth: Node = get_node_or_null("Teeth")
	if teeth is GeometryInstance3D:
		var gi: GeometryInstance3D = teeth as GeometryInstance3D
		gi.visibility_range_begin = lod_distance
		gi.visibility_range_begin_margin = lod_fade_margin
		gi.visibility_range_end = 25.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	# Check or instantiate HighPolyModel
	var high_model: Node3D = get_node_or_null("HighPolyModel") as Node3D
	if high_model == null and high_poly_scene != null:
		high_model = high_poly_scene.instantiate() as Node3D
		if high_model != null:
			high_model.name = "HighPolyModel"
			add_child(high_model)

	if high_model != null:
		# Hide internal subtrees that are only visible when open or have dynamic replacements
		for interior: Node in high_model.find_children("Interior*", "Node3D", true, false):
			(interior as Node3D).visible = false
		for div: Node in high_model.find_children("PackingDivider*", "Node3D", true, false):
			(div as Node3D).visible = false
		for lip: Node in high_model.find_children("SoftLip*", "Node3D", true, false):
			(lip as Node3D).visible = false
		for old_tag: Node in high_model.find_children("BaggageTag*", "Node3D", true, false):
			(old_tag as Node3D).visible = false

		# Disable any idle AnimationPlayers inside the GLB
		for anim: Node in high_model.find_children("*", "AnimationPlayer", true, false):
			var ap: AnimationPlayer = anim as AnimationPlayer
			ap.stop()
			ap.set_process_mode(Node.PROCESS_MODE_DISABLED)

		# Set high-poly geometry to be visible from 0.0 to lod_distance
		for child: Node in high_model.find_children("*", "GeometryInstance3D", true, false):
			var gi: GeometryInstance3D = child as GeometryInstance3D
			gi.visibility_range_begin = 0.0
			gi.visibility_range_end = lod_distance
			gi.visibility_range_end_margin = lod_fade_margin
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Selects a color from the category palette that does not clash with nearby bags.
func _pick_pile_color() -> Color:
	var existing: Array[Color] = []
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group("luggage"):
			if node == self:
				continue
			if node is PileBag:
				var other: PileBag = node as PileBag
				if other.bag_color != Color.WHITE and global_position.distance_squared_to(other.global_position) < 16.0:
					existing.append(other.bag_color)
	return BaggagePalette.get_distinct_color(material_category, existing, min_color_step)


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


## A closed pile bag has no mechanism to hold back the carry.
func can_pick_up() -> bool:
	return true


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


## The pile bag has no locks yet, so the reticle only offers the pickup.
func get_opening_prompt() -> String:
	return "E  ·  Взять"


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


## Builds the full interactive bag and hides this proxy. The caller owns the
## returned body and frees this pile bag after docking or picking it up.
func prepare_live() -> RigidBody3D:
	if live_scene == null:
		return null
	var live: RigidBody3D = live_scene.instantiate() as RigidBody3D
	if live == null:
		return null
	if live.has_method("set_bag_color"):
		live.call("set_bag_color", bag_color)
	if has_sticker and live.has_method("set_sticker"):
		live.call("set_sticker", sticker_index)
	if "display_name" in live:
		live.display_name = display_name
	if live.has_method("set_tag"):
		live.call("set_tag", tag_index if has_tag else -1, tag_mount)
	if "disturb_radius" in live:
		live.disturb_radius = disturb_radius
	var parent: Node = _home if _home != null else get_parent()
	var pose: Transform3D = global_transform
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	if parent != null:
		parent.add_child(live)
		live.global_transform = pose
		if "_home" in live:
			live.set("_home", parent)
	else:
		live.transform = transform
	return live


## Pile bags never hold the inspection view; the workbench swaps them first.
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


## Returns the bag to the pile as a moving rigid body.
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
