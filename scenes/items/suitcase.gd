class_name Suitcase
extends BaggageBase

## Live interactive suitcase equipped with opening mechanisms (zippers/locks/latches)
## and an internal BaggageCompartment for items on the workbench.

const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

## The assembled body's locks and lid grip.
@export var opening: BaggageOpening
## Manages packing and physical items inside this baggage.
@export var compartment: BaggageCompartment


func _ready() -> void:
	super._ready()
	_init_compartment()
	if bag_color != Color.WHITE:
		_apply_bag_color()
	if has_sticker:
		if sticker_index < 0:
			sticker_index = randi() % STICKER_NAMES.size()
		_apply_sticker()
		_update_display_name_with_sticker()
	_apply_tag()


func _apply_tag() -> void:
	if opening != null:
		opening.set_tag(tag_index if has_tag else -1, tag_mount)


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


func can_pick_up() -> bool:
	return opening.can_carry() if opening != null else true


func get_opening_prompt() -> String:
	return opening.get_prompt() if opening != null else "E  ·  Take"


func pick_up(anchor: Node3D) -> void:
	if not can_pick_up():
		return
	if compartment != null:
		compartment.on_undocked()
		contents_data = compartment.contents_data
	if opening != null:
		opening.set_at_workbench(false)
	super.pick_up(anchor)


func dock(slot: Marker3D, view: Marker3D) -> void:
	_set_down(slot.global_transform, true)
	inspection_view = view
	if opening != null:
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
	if "duck" in lower_name:
		kind = "duck_bag"
	elif "duffel" in lower_name:
		kind = "travel_duffel"
	elif "metal" in lower_name or "case" in lower_name:
		kind = "metal_case"
	elif "leather" in lower_name or "trunk" in lower_name:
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
	if compartment == null:
		_init_compartment()
	return compartment


func is_point_inside_compartment(global_pos: Vector3) -> bool:
	return compartment != null and opening != null and opening.is_lid_open() and compartment.is_point_inside(global_pos)
