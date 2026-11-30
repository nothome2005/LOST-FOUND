class_name TerminalPC
extends StaticBody3D

## Interactive shift management and directive terminal PC in the hangar.
## Integrates with interaction system via door/door_leaf interface and updates
## the diegetic 3D CRT monitor screen on economy state changes.

const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")

@export var prompt_name: String = "Shift Supervisor Workstation"
@export var prompt_action: String = "E  ·  Log into System"
@export var screen_material: ShaderMaterial

@onready var ui: TerminalPCUI = %TerminalPCUI
@onready var screen_viewport: SubViewport = %ScreenViewport
@onready var screen_balance_label: Label = %ScreenBalanceLabel
@onready var screen_directive_title: Label = %ScreenDirectiveTitle
@onready var screen_targets_label: Label = %ScreenTargetsLabel
@onready var screen_status_label: Label = %ScreenStatusLabel


func _ready() -> void:
	add_to_group("door")
	add_to_group("door_leaf")
	for child: Node in find_children("*", "CollisionShape3D", true, false):
		child.add_to_group("door_leaf")
	if ui != null:
		ui.closed.connect(_on_ui_closed)
	_setup_screen_material()
	_connect_economy()
	_refresh_screen()


func _setup_screen_material() -> void:
	var mon_mesh: MeshInstance3D = find_child("MonitorMesh", true, false) as MeshInstance3D
	if mon_mesh == null or mon_mesh.mesh == null:
		return
	if screen_material != null:
		if screen_viewport != null:
			screen_material.set_shader_parameter(&"screen_texture", screen_viewport.get_texture())
		mon_mesh.set_surface_override_material(0, screen_material)


func _connect_economy() -> void:
	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if d_mgr == null:
		return
	d_mgr.balance_changed.connect(_on_economy_changed)
	d_mgr.item_confiscated.connect(_on_economy_changed)
	d_mgr.directive_completed.connect(_on_economy_changed)
	d_mgr.directive_received.connect(_on_economy_changed)
	d_mgr.equipment_availability_changed.connect(_on_economy_changed)
	d_mgr.equipment_purchased.connect(_on_economy_changed)
	d_mgr.luggage_archived.connect(_on_economy_changed)


func _on_economy_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	_refresh_screen()


func _refresh_screen() -> void:
	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if d_mgr != null:
		screen_balance_label.text = "%d CR" % d_mgr.balance
		if d_mgr.active_directives.is_empty():
			screen_directive_title.text = "ALL CIRCULARS CLEARED"
			screen_targets_label.text = "> STANDBY FOR INBOUND CARGO\n> CHECK REQUISITION CATALOG"
		else:
			var active_dir: ContrabandDirectiveData = d_mgr.active_directives[0]
			screen_directive_title.text = "%s · %s" % [active_dir.code_name, active_dir.subject]
			var lines: PackedStringArray = []
			for entry: ContrabandEntry in active_dir.entries:
				var state_tag: String = "DONE" if entry.is_fulfilled else entry.get_progress_string()
				lines.append("> %s [%s]" % [entry.display_name.to_upper(), state_tag])
			screen_targets_label.text = "\n".join(lines)
		var shop_state: String = "SHOP: OPEN" if d_mgr.equipment_available else "SHOP: STANDBY"
		screen_status_label.text = "[E] ACCESS  ·  %s  ·  ARCH: %d" % [shop_state, d_mgr.archived_luggage]
	if screen_viewport != null:
		screen_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Display name shown in HUD.
func get_door_name() -> String:
	return prompt_name


## Action prompt in HUD.
func get_door_prompt() -> String:
	return prompt_action


## Called on interact key press.
func toggle_door() -> void:
	interact()


func interact() -> void:
	if ui != null:
		ui.open()


func _on_ui_closed() -> void:
	_refresh_screen()
