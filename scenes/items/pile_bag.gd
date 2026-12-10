class_name PileBag
extends BaggageBase

## Lightweight closed luggage for the pile. The full scene with the lid, locks
## and mechanism audio is created only when the workbench docks the bag.

## Full scene with the lid, locks and audio, spawned only at the workbench.
@export var live_scene: PackedScene

@export_group("Visuals")
## Material category used to pick harmonious colors from the palette.
@export var material_category: BaggagePalette.Category = BaggagePalette.Category.FABRIC
## Minimum perceptual step distance from nearby pile bags.
@export_range(0.05, 0.40, 0.01) var min_color_step: float = BaggagePalette.DEFAULT_MIN_STEP

@export_group("Tag")
## Chance of having a tag if not explicitly set (0.70 = 70% with tag, 30% mystery without tag).
@export_range(0.0, 1.0, 0.05) var tag_chance: float = 0.70
## Whether lid tags on this bag loop around a strap rather than adhering as flat stickers.
@export var lid_uses_loop_tag: bool = false
## Mesh assigned when the tag sits on the lid mount.
@export var lid_tag_mesh: Mesh = preload("res://resources/meshes/baggage/baggage_tag_flat.res")
## Mesh assigned when the tag hangs from the carry handle mount.
@export var handle_tag_mesh: Mesh = preload("res://resources/meshes/baggage/baggage_tag.res")

@onready var mesh_instance: MeshInstance3D = (%Mesh if has_node("%Mesh") else get_node_or_null("Mesh")) as MeshInstance3D
@onready var sticker_mesh: MeshInstance3D = (%Sticker if has_node("%Sticker") else get_node_or_null("Sticker")) as MeshInstance3D
@onready var tag_mesh: MeshInstance3D = (%BaggageTag if has_node("%BaggageTag") else get_node_or_null("BaggageTag")) as MeshInstance3D
@onready var tag_mount_lid: Marker3D = (%TagMountLid if has_node("%TagMountLid") else get_node_or_null("TagMountLid")) as Marker3D
@onready var tag_mount_handle: Marker3D = (%TagMountHandle if has_node("%TagMountHandle") else get_node_or_null("TagMountHandle")) as Marker3D


func _ready() -> void:
	super._ready()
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
			var max_roll: float = 0.82 if (tag_mount == 0 and not lid_uses_loop_tag) else 1.0
			r *= max_roll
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
		tag_mount = 1 if (not lid_uses_loop_tag and tag_index >= 4) else (randi() % 2)
	elif tag_mount != 1 and not lid_uses_loop_tag and tag_index >= 4:
		tag_mount = 1
	_apply_tag()


func _apply_tag() -> void:
	if not is_instance_valid(tag_mesh):
		return
	if not has_tag or tag_index < 0:
		tag_mesh.visible = false
		return
	if tag_mount != 1 and not lid_uses_loop_tag and tag_index >= 4:
		tag_mount = 1
	tag_mesh.visible = true
	tag_mesh.set_instance_shader_parameter("tag_index", tag_index)
	if tag_mount == 1 and is_instance_valid(tag_mount_handle):
		if handle_tag_mesh != null:
			tag_mesh.mesh = handle_tag_mesh
		tag_mesh.transform = tag_mount_handle.transform
	elif is_instance_valid(tag_mount_lid):
		if lid_tag_mesh != null:
			tag_mesh.mesh = lid_tag_mesh
		tag_mesh.transform = tag_mount_lid.transform


func _apply_sticker() -> void:
	if not is_instance_valid(sticker_mesh):
		return
	if not has_sticker or sticker_index < 0:
		sticker_mesh.set_instance_shader_parameter("sticker_visible", 0.0)
		return
	sticker_mesh.set_instance_shader_parameter("sticker_visible", 1.0)
	sticker_mesh.set_instance_shader_parameter("sticker_index", sticker_index)


func _apply_bag_color() -> void:
	if is_instance_valid(mesh_instance):
		mesh_instance.set_instance_shader_parameter("bag_color", bag_color)


## Selects a color from the category palette that does not clash with nearby bags.
func _pick_pile_color() -> Color:
	var existing: Array[Color] = []
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group("luggage"):
			if node == self:
				continue
			if node is BaggageBase:
				var other: BaggageBase = node as BaggageBase
				if other.bag_color != Color.WHITE and global_position.distance_squared_to(other.global_position) < 16.0:
					existing.append(other.bag_color)
	return BaggagePalette.get_distinct_color(material_category, existing, min_color_step)


## Builds the full interactive bag and hides this proxy. The caller owns the
## returned body and frees this pile bag after docking or picking it up.
func prepare_live() -> RigidBody3D:
	if live_scene == null:
		return null
	var live: RigidBody3D = live_scene.instantiate() as RigidBody3D
	if live == null:
		return null
	if is_in_group(&"tutorial_starter"):
		live.add_to_group(&"tutorial_starter")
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
	if contents_data != null and "contents_data" in live:
		live.set("contents_data", contents_data)
	if live is BaggageBase:
		(live as BaggageBase).shipment_seed = shipment_seed
	var parent: Node = _home if _home != null else get_parent()
	var pose: Transform3D = global_transform if is_inside_tree() else transform
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	if parent != null and parent.is_inside_tree():
		parent.add_child(live)
		live.global_transform = pose
		if "_home" in live:
			live.set("_home", parent)
	else:
		live.transform = pose
	return live
