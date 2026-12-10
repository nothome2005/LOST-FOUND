class_name ClaimsBoard
extends Node3D

## Interactive security service contraband claims board.
## Manages 1..4 dynamic sheets on the single board with PBR cork/steel materials,
## update beacon light, audio chime, and sheet pop-in tweens when directives rotate.

const SheetScene = preload("res://scenes/world/claims_board_sheet.tscn")
const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const UPDATE_CHIME: AudioStream = preload("res://assets/audio/automation/scanner_hold.wav")

const SHEET_TILTS_DEG: Array[float] = [-1.6, 0.9, -1.1, 1.4]
const BOARD_SURFACE_Y: float = 1.576
const BOARD_SURFACE_Z: float = -0.082

var _sheets: Array[ClaimsBoardSheet] = []
var _beacon_mat: StandardMaterial3D
var _beacon_light: OmniLight3D
var _beacon_tween: Tween
var _chime_player: AudioStreamPlayer3D
var _initialized_alert: bool = false


func _ready() -> void:
	add_to_group("claims_board")
	_apply_board_materials()
	_setup_update_beacon()
	_spawn_sheets()
	if get_node_or_null("/root/Directives") != null:
		var d_mgr: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
		if d_mgr != null:
			d_mgr.directive_received.connect(_on_directive_received)
			d_mgr.directive_completed.connect(_on_directive_changed)
	refresh_board(false)
	_initialized_alert = true


func _apply_board_materials() -> void:
	var model: Node = get_node_or_null("Model")
	if model == null:
		return

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.14, 0.165, 0.19, 1.0)
	steel_mat.metallic = 0.72
	steel_mat.roughness = 0.42

	var header_mat := StandardMaterial3D.new()
	header_mat.albedo_color = Color(0.11, 0.15, 0.19, 1.0)
	header_mat.metallic = 0.45
	header_mat.roughness = 0.36

	for i: int in range(1, 4):
		var slot_node: Node3D = model.find_child("Claim0%d" % i, true, false) as Node3D
		if slot_node != null:
			slot_node.visible = false

	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst: MeshInstance3D = child as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null:
			continue
		if "ClaimsBoard" in mesh_inst.name:
			for surf_idx: int in range(mesh_inst.mesh.get_surface_count()):
				var surf_mat: Material = mesh_inst.mesh.surface_get_material(surf_idx)
				var mat_name: String = surf_mat.resource_name if surf_mat != null else ""
				if mat_name == "Teal accent":
					mesh_inst.set_surface_override_material(surf_idx, header_mat)
				elif mat_name == "Powder-coated steel":
					mesh_inst.set_surface_override_material(surf_idx, steel_mat)


func _setup_update_beacon() -> void:
	var beacon_mesh := MeshInstance3D.new()
	beacon_mesh.name = "UpdateBeaconMesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.024
	cyl.height = 0.032
	beacon_mesh.mesh = cyl
	beacon_mesh.position = Vector3(0.58, 1.98, -0.055)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(0.28, 0.08, 0.06, 1.0)
	_beacon_mat.roughness = 0.25
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.35, 0.12, 1.0)
	_beacon_mat.emission_energy_multiplier = 0.0
	beacon_mesh.set_surface_override_material(0, _beacon_mat)
	add_child(beacon_mesh)

	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "UpdateBeaconLight"
	_beacon_light.position = Vector3(0.58, 2.02, -0.09)
	_beacon_light.light_color = Color(1.0, 0.42, 0.16, 1.0)
	_beacon_light.light_energy = 0.0
	_beacon_light.omni_range = 1.4
	_beacon_light.visible = false
	add_child(_beacon_light)

	_chime_player = AudioStreamPlayer3D.new()
	_chime_player.name = "UpdateChime"
	_chime_player.stream = UPDATE_CHIME
	_chime_player.volume_db = -4.0
	_chime_player.max_distance = 18.0
	_chime_player.position = Vector3(0.0, 1.8, -0.08)
	add_child(_chime_player)


func _spawn_sheets() -> void:
	if not _sheets.is_empty():
		return
	for i: int in range(4):
		var sheet: ClaimsBoardSheet = SheetScene.instantiate() as ClaimsBoardSheet
		add_child(sheet)
		sheet.position = Vector3(0.0, BOARD_SURFACE_Y, BOARD_SURFACE_Z)
		var tilt: float = SHEET_TILTS_DEG[i % SHEET_TILTS_DEG.size()]
		sheet.rotation_degrees = Vector3(0.0, 180.0, tilt)
		sheet.visible = false
		_sheets.append(sheet)


func refresh_board(play_alert: bool = false) -> void:
	if _sheets.is_empty():
		_spawn_sheets()
	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if d_mgr == null:
		return
	var entries: Array[ContrabandEntry] = d_mgr.get_board_entries(4)
	var count: int = mini(entries.size(), _sheets.size())
	var x_positions: Array[float] = _compute_slot_x_positions(count)
	var sheet_scale: float = 1.30 if count == 1 else (1.16 if count == 2 else (1.04 if count == 3 else 0.94))

	for i: int in range(_sheets.size()):
		var sheet: ClaimsBoardSheet = _sheets[i]
		if i < count:
			sheet.position = Vector3(x_positions[i], BOARD_SURFACE_Y, BOARD_SURFACE_Z)
			sheet.scale = Vector3.ONE * sheet_scale
			sheet.setup_entry(entries[i])
			if play_alert and is_inside_tree():
				_animate_sheet_update(sheet, sheet_scale, float(i) * 0.08)
		else:
			sheet.visible = false


## Returns the painted portrait of the first active board entry.
func get_tutorial_portrait() -> Marker3D:
	for sheet: ClaimsBoardSheet in _sheets:
		if sheet.visible and sheet.current_entry != null:
			return sheet.tutorial_portrait
	return null


func _compute_slot_x_positions(count: int) -> Array[float]:
	match count:
		1:
			return [0.0]
		2:
			return [-0.25, 0.25]
		3:
			return [-0.38, 0.0, 0.38]
		_:
			return [-0.435, -0.145, 0.145, 0.435]


func _animate_sheet_update(sheet: ClaimsBoardSheet, target_scale: float, delay: float) -> void:
	sheet.scale = Vector3.ONE * (target_scale * 0.78)
	var t: Tween = create_tween()
	t.tween_interval(delay)
	t.tween_property(sheet, "scale", Vector3.ONE * target_scale, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _trigger_update_alert() -> void:
	if _chime_player != null and is_inside_tree():
		_chime_player.play()
	if _beacon_mat == null or _beacon_light == null:
		return
	if _beacon_tween != null and _beacon_tween.is_valid():
		_beacon_tween.kill()
	_beacon_light.visible = true
	_beacon_tween = create_tween()
	for _pulse: int in range(6):
		_beacon_tween.tween_property(_beacon_mat, "emission_energy_multiplier", 4.5, 0.22)
		_beacon_tween.parallel().tween_property(_beacon_light, "light_energy", 1.4, 0.22)
		_beacon_tween.tween_property(_beacon_mat, "emission_energy_multiplier", 0.3, 0.28)
		_beacon_tween.parallel().tween_property(_beacon_light, "light_energy", 0.1, 0.28)
	_beacon_tween.tween_property(_beacon_mat, "emission_energy_multiplier", 0.0, 0.25)
	_beacon_tween.parallel().tween_property(_beacon_light, "light_energy", 0.0, 0.25)
	_beacon_tween.tween_callback(func() -> void: _beacon_light.visible = false)


func _on_directive_received(_dir = null) -> void:
	refresh_board(_initialized_alert)
	if _initialized_alert:
		_trigger_update_alert()


func _on_directive_changed(_arg1 = null, _arg2 = null) -> void:
	refresh_board(false)
