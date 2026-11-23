class_name ClaimsBoard
extends Node3D

## Interactive security service contraband claims board.
## Manages sheets on the board, displaying active prohibited items from directives.
## Supports both mobile ClaimsBoard (Claim01..03) and wall-mounted NoticeBoard (Paper01..03).

const SheetScene = preload("res://scenes/world/claims_board_sheet.tscn")
const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")

var _sheets: Array[ClaimsBoardSheet] = []

func _ready() -> void:
	add_to_group("claims_board")
	_spawn_sheets()
	if Engine.has_singleton(&"Directives") or get_node_or_null("/root/Directives") != null:
		var d_mgr = get_node("/root/Directives")
		d_mgr.item_confiscated.connect(_on_item_confiscated)
		d_mgr.directive_received.connect(_on_directive_changed)
		d_mgr.directive_completed.connect(_on_directive_changed)
	refresh_board()

func _spawn_sheets() -> void:
	if not _sheets.is_empty():
		return
	var model: Node = get_node_or_null("Model")
	if model == null:
		model = self

	var is_notice_board: bool = model.find_child("Paper01", true, false) != null
	var slot_names: Array[String] = []
	if is_notice_board:
		slot_names.assign(["Paper01", "Paper02", "Paper03"])
	else:
		slot_names.assign(["Claim01", "Claim02", "Claim03"])

	for s_name in slot_names:
		var slot_node: Node3D = model.find_child(s_name, true, false) as Node3D
		if slot_node != null:
			var sheet: ClaimsBoardSheet = SheetScene.instantiate() as ClaimsBoardSheet
			slot_node.add_child(sheet)
			if is_notice_board:
				sheet.position = Vector3(0, 0, -0.016)
				sheet.rotation_degrees = Vector3(0, 180, 0)
				sheet.scale = Vector3(0.75, 0.74, 1.0)
			else:
				sheet.position = Vector3(0, 0, -0.022)
				sheet.rotation_degrees = Vector3(0, 180, 0)
				sheet.scale = Vector3.ONE
			_sheets.append(sheet)

func refresh_board() -> void:
	if _sheets.is_empty():
		_spawn_sheets()
	var d_mgr = get_node_or_null("/root/Directives")
	if d_mgr == null:
		return
	var entries: Array[ContrabandEntry] = d_mgr.get_board_entries(3)
	for i in range(_sheets.size()):
		if i < entries.size():
			_sheets[i].setup_entry(entries[i])
		else:
			_sheets[i].visible = false

func _on_item_confiscated(_item_id: StringName, _reward: int, _name: String, _prog: String) -> void:
	refresh_board()

func _on_directive_changed(_arg1 = null, _arg2 = null) -> void:
	refresh_board()
