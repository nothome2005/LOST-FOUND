class_name Suitcase
extends BaggageBase

## Live interactive suitcase equipped with opening mechanisms and an internal BaggageCompartment.

const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

@export var opening: BaggageOpening
@export var compartment: BaggageCompartment
@export var puzzle: BaggagePuzzle
## Path to the lightweight pile proxy scene (stored as path to avoid cyclic PackedScene links).
@export_file("*.tscn") var pile_scene_path: String = ""

var _cached_pile_scene: PackedScene


func _ready() -> void:
	super._ready()
	_init_compartment()
	if puzzle != null and opening != null and get_tree().get_first_node_in_group(&"sorting_operation") != null:
		puzzle.configure(opening, shipment_seed)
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
		var show_sticker: bool = has_sticker and sticker_index >= 0
		mi.set_instance_shader_parameter(&"sticker_visible", 1.0 if show_sticker else 0.0)
		if show_sticker:
			mi.set_instance_shader_parameter(&"sticker_index", sticker_index)


func _apply_bag_color() -> void:
	for node: Node in find_children("*Paint*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null:
			continue
		mi.set_instance_shader_parameter(&"bag_color", bag_color)
		for s: int in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat: Material = mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var dup: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
				dup.albedo_color = bag_color
				mi.set_surface_override_material(s, dup)


func can_pick_up() -> bool: return opening.can_carry() if opening != null else true
func mark_conveyor_checked() -> void: set_meta(&"conveyor_checked", true)
func is_archivable_for_credit() -> bool: return is_empty_for_archive() or is_cleared_by_scanner() or is_cleared_by_arm()
func get_special_find() -> StringName: return puzzle.special_find if puzzle != null else &""


func get_opening_prompt() -> String:
	var base: String = opening.get_prompt() if opening != null else "E  ·  Take"
	if has_meta(&"scanner_hold"): return base + "  [SCANNER: HOLD]"
	if is_cleared_by_scanner(): return base + "  [SCANNER: CLEAR]"
	if has_meta(&"scanner_cleared"): return base + "  [RE-SCAN NEEDED]"
	if is_cleared_by_arm(): return base + "  [ARM: CLEAR]"
	if has_meta(&"arm_cleared"): return base + "  [RE-CHECK NEEDED]"
	return (base + "  " + get_conveyor_summary()) if has_meta(&"conveyor_checked") else base


func get_conveyor_summary() -> String:
	if is_empty_for_archive():
		return "[EMPTY · ARCHIVE READY]"
	var item_count: int = get_manifest().get_active_records().size()
	var item_label: String = "%d ITEM" % item_count if item_count == 1 else "%d ITEMS" % item_count
	var hardware: String = ""
	if get_compartment().bag_kind == "metal_case":
		hardware = "METAL"
	elif opening != null and opening.needs_laser():
		hardware = "DIAL"
	elif opening != null:
		for lock: BaggageLock in opening.locks:
			if lock != null and not lock.is_released():
				if lock.attachment == BaggageLock.Attachment.PADLOCK:
					hardware = "PADLOCK"; break
				if lock.attachment == BaggageLock.Attachment.SEAL:
					hardware = "SEAL"; break
	return "[%s]" % item_label if hardware.is_empty() else "[%s · %s]" % [item_label, hardware]


func mark_scanner_result(inspected: bool) -> void:
	remove_meta(&"scanner_cleared" if inspected else &"scanner_hold")
	set_meta(&"scanner_hold" if inspected else &"scanner_cleared", true)


func mark_arm_cleared() -> void:
	remove_meta(&"scanner_hold")
	set_meta(&"arm_cleared", true)


func _has_no_prohibited_items() -> bool:
	var directives: Node = get_node_or_null("/root/Directives")
	if directives != null:
		for record: BaggageSlotRecord in get_manifest().get_active_records():
			if directives.call("is_item_prohibited", record.item_id):
				return false
	return true


func is_cleared_by_scanner() -> bool:
	return has_meta(&"scanner_cleared") and not has_meta(&"scanner_hold") and not requires_manual_review() and _has_no_prohibited_items()


func is_cleared_by_arm() -> bool:
	return has_meta(&"arm_cleared") and not requires_manual_review() and _has_no_prohibited_items()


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
	_prepare_docked_baggage(true)


func dock_automatically(slot: Marker3D) -> void:
	begin_automatic_transfer(slot)
	global_transform = slot.global_transform
	_prepare_docked_baggage(false)


func _prepare_docked_baggage(allow_player: bool) -> void:
	if opening != null:
		opening.set_at_workbench(true, allow_player)
	if compartment != null:
		if contents_data != null:
			compartment.contents_data = contents_data
		compartment.on_docked(allow_player)
		if opening != null and opening.is_lid_open():
			compartment.on_lid_first_opened()


func _init_compartment() -> void:
	if compartment == null:
		compartment = find_child("BaggageCompartment", true, false) as BaggageCompartment
	if compartment == null:
		compartment = BaggageCompartment.new()
		compartment.name = "BaggageCompartment"
		add_child(compartment)
	var lower_name: String = (name + " " + display_name).to_lower()
	var kind: String = "duck_bag" if "duck" in lower_name else ("travel_duffel" if "duffel" in lower_name else ("metal_case" if "metal" in lower_name else ("leather_trunk" if ("leather" in lower_name or "trunk" in lower_name) else "spinner_suitcase")))
	if not compartment.use_scene_bounds or compartment.bag_kind != kind:
		compartment.set_bag_kind(kind)
	if contents_data != null:
		compartment.contents_data = contents_data
	if opening != null and not opening.opened.is_connected(_on_opening_opened):
		opening.opened.connect(_on_opening_opened)


func _on_opening_opened() -> void:
	if compartment != null:
		compartment.on_lid_first_opened()
	if inspection_view != null:
		var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
		if economy != null:
			for record: BaggageSlotRecord in get_manifest().get_active_records():
				economy.record_item_discovered(record.item_id)


func get_compartment() -> BaggageCompartment:
	if compartment == null:
		_init_compartment()
	return compartment


func get_manifest() -> BaggageContentsData:
	contents_data = get_compartment().ensure_manifest()
	return contents_data


func requires_manual_review() -> bool:
	if puzzle != null and puzzle.requires_review:
		return true
	var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	for record: BaggageSlotRecord in get_manifest().get_active_records():
		if FindItemRegistry.get_item_data(record.item_id).protected_shipment and (economy == null or not economy.is_item_discovered(record.item_id)):
			return true
	return false


func is_empty_for_archive() -> bool:
	var data: BaggageContentsData = get_compartment().contents_data
	return data != null and data.is_generated and data.get_active_records().is_empty()


func is_point_inside_compartment(global_pos: Vector3) -> bool:
	return compartment != null and opening != null and opening.is_lid_open() and compartment.is_point_inside(global_pos)


## Reports whether this live suitcase can be safely simplified back into a lightweight PileBag.
func can_demote_to_pile() -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not visible or collision_layer == 0:
		return false
	if freeze or inspection_view != null or not can_pick_up():
		return false
	if is_in_group(&"tutorial_starter") or has_meta(&"automation_handled") or has_meta(&"archive_in_transit"):
		return false
	if _is_inside_cart_hierarchy():
		return false
	if opening != null and opening.has_modified_locks():
		return false
	return resolve_pile_scene() != null


func _is_inside_cart_hierarchy() -> bool:
	var cursor: Node = get_parent()
	while is_instance_valid(cursor):
		if cursor.is_in_group(&"luggage_cart") or cursor.is_in_group(&"push_cart"):
			return true
		cursor = cursor.get_parent()
	return false


## Resolves the matching lightweight PileBag scene for this suitcase variant.
func resolve_pile_scene() -> PackedScene:
	if _cached_pile_scene != null:
		return _cached_pile_scene
	var path: String = pile_scene_path
	if path.is_empty() and not scene_file_path.is_empty() and scene_file_path.ends_with(".tscn"):
		path = scene_file_path.replace(".tscn", "_pile.tscn")
	if not path.is_empty() and ResourceLoader.exists(path):
		_cached_pile_scene = load(path) as PackedScene
	return _cached_pile_scene


## Replaces this full suitcase with its lightweight PileBag proxy while preserving physics and state.
func demote_to_pile() -> PileBag:
	if not can_demote_to_pile():
		return null
	var target_scene: PackedScene = resolve_pile_scene()
	if target_scene == null:
		return null
	if compartment != null and compartment.contents_data != null:
		contents_data = compartment.contents_data
	var pile: PileBag = target_scene.instantiate() as PileBag
	if pile == null:
		return null
	pile.skip_randomization = true
	copy_persistent_state_to(pile)
	var parent: Node = resolve_world_home()
	var pose: Transform3D = global_transform
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	if parent != null and parent.is_inside_tree():
		parent.add_child(pile)
		pile.global_transform = pose
		pile._home = parent
	else:
		pile.transform = pose
	pile.freeze = false
	pile.linear_velocity = Vector3.ZERO
	pile.angular_velocity = Vector3.ZERO
	pile.sleeping = false
	queue_free()
	return pile
