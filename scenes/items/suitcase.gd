class_name Suitcase
extends BaggageBase

## Live interactive suitcase equipped with opening mechanisms (zippers/locks/latches)
## and an internal BaggageCompartment for items on the workbench.

const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

## The assembled body's locks and lid grip.
@export var opening: BaggageOpening
## Manages packing and physical items inside this baggage.
@export var compartment: BaggageCompartment
## Provides one physical clue and optional hardware for this shipment.
@export var puzzle: BaggagePuzzle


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
	var base: String = opening.get_prompt() if opening != null else "E  ·  Take"
	if has_meta(&"scanner_hold"):
		return base + "  [SCANNER: HOLD]"
	if is_cleared_by_scanner():
		return base + "  [SCANNER: CLEAR]"
	if has_meta(&"scanner_cleared"):
		return base + "  [RE-SCAN NEEDED]"
	if is_cleared_by_arm():
		return base + "  [ARM: CLEAR]"
	if has_meta(&"arm_cleared"):
		return base + "  [RE-CHECK NEEDED]"
	if has_meta(&"conveyor_checked"):
		return base + "  " + get_conveyor_summary()
	return base


## Stamps a basic weight/hardware readout when a case crosses the base conveyor.
func mark_conveyor_checked() -> void:
	set_meta(&"conveyor_checked", true)


## Returns a short non-contraband hardware & item-count badge for conveyor-staged cases.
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
			if lock == null or lock.is_released():
				continue
			if lock.attachment == BaggageLock.Attachment.PADLOCK:
				hardware = "PADLOCK"
				break
			if lock.attachment == BaggageLock.Attachment.SEAL:
				hardware = "SEAL"
				break
	if hardware.is_empty():
		return "[%s]" % item_label
	return "[%s · %s]" % [item_label, hardware]


## Records the analyzer's directive check for later prompt and archive checks.
func mark_scanner_result(inspected: bool) -> void:
	if inspected:
		remove_meta(&"scanner_cleared")
		set_meta(&"scanner_hold", true)
	else:
		remove_meta(&"scanner_hold")
		set_meta(&"scanner_cleared", true)


## Records that the standalone Magnetic Confiscator Arm verified zero prohibited items remain.
func mark_arm_cleared() -> void:
	remove_meta(&"scanner_hold")
	set_meta(&"arm_cleared", true)


## Returns whether the analyzer cleared this bag with no active directive contraband inside.
func is_cleared_by_scanner() -> bool:
	if not has_meta(&"scanner_cleared") or has_meta(&"scanner_hold") or requires_manual_review():
		return false
	var directives: Node = get_node_or_null("/root/Directives")
	if directives != null:
		for record: BaggageSlotRecord in get_manifest().get_active_records():
			if directives.call("is_item_prohibited", record.item_id):
				return false
	return true


## Returns whether the confiscator arm cleared this bag with no active directive contraband inside.
func is_cleared_by_arm() -> bool:
	if not has_meta(&"arm_cleared") or requires_manual_review():
		return false
	var directives: Node = get_node_or_null("/root/Directives")
	if directives != null:
		for record: BaggageSlotRecord in get_manifest().get_active_records():
			if directives.call("is_item_prohibited", record.item_id):
				return false
	return true


## Unified check for archive credit eligibility (empty, scanner-cleared, or arm-cleared).
func is_archivable_for_credit() -> bool:
	return is_empty_for_archive() or is_cleared_by_scanner() or is_cleared_by_arm()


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


## Seats a shipment in the machine fixture and disables manual lock interaction.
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
	var kind: String = "spinner_suitcase"
	var lower_name: String = (name + " " + display_name).to_lower()
	if "duck" in lower_name:
		kind = "duck_bag"
	elif "duffel" in lower_name:
		kind = "travel_duffel"
	elif "metal" in lower_name:
		kind = "metal_case"
	elif "leather" in lower_name or "trunk" in lower_name:
		kind = "leather_trunk"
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


## Returns a rare shipment payload that overrides one normal baggage find.
func get_special_find() -> StringName:
	return puzzle.special_find if puzzle != null else &""


## Returns the contents without physically opening the baggage.
func get_manifest() -> BaggageContentsData:
	contents_data = get_compartment().ensure_manifest()
	return contents_data


## Undiscovered protected shipments are diverted to manual inspection; once seen, automation handles them.
func requires_manual_review() -> bool:
	if puzzle != null and puzzle.requires_review:
		return true
	var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	for record: BaggageSlotRecord in get_manifest().get_active_records():
		if FindItemRegistry.get_item_data(record.item_id).protected_shipment:
			if economy == null or not economy.is_item_discovered(record.item_id):
				return true
	return false


## Loose uninspected bags are never accepted by the bench chute.
func is_empty_for_archive() -> bool:
	var data: BaggageContentsData = get_compartment().contents_data
	return data != null and data.is_generated and data.get_active_records().is_empty()


func is_point_inside_compartment(global_pos: Vector3) -> bool:
	return compartment != null and opening != null and opening.is_lid_open() and compartment.is_point_inside(global_pos)
