extends CanvasLayer

signal resume_requested
signal quit_requested

@export_group("Inspection Cursor")
## Native cursor images keyed by the workbench interaction state.
@export var inspection_cursors: Dictionary[StringName, Texture2D]
## Pixel where the glove makes contact or the neutral ring is centered.
@export var inspection_cursor_hotspot: Vector2 = Vector2(16, 16)

@onready var context_panel: PanelContainer = %ContextPanel
@onready var item_name_label: Label = %ItemName
@onready var action_label: Label = %Action
@onready var carry_status: Label = %CarryStatus
@onready var crosshair: Label = %Crosshair
@onready var pause_overlay: ColorRect = %PauseOverlay
@onready var resume_button: Button = %ResumeButton
@onready var focus_tag: PanelContainer = %FocusTag
@onready var focus_name_label: Label = %FocusName
@onready var focus_action_label: Label = %FocusAction

## Tracks whether this HUD has installed a native cursor.
var _inspection_cursor_active: bool = false
## World-space luggage the floating prompt is attached to.
var _focus_target: Node3D
## Height of the focused item's visual bounds above its origin.
var _focus_height: float = 0.4
## Whether the interaction context has text to display.
var _context_active: bool = false

func show_context(item_name: String, action: String, carrying: bool) -> void:
	_context_active = not item_name.is_empty()
	context_panel.visible = _context_active
	item_name_label.text = item_name
	action_label.text = action
	focus_name_label.text = item_name
	focus_action_label.text = action
	focus_tag.reset_size()
	carry_status.text = "БАГАЖ В РУКАХ" if carrying else "РУКИ СВОБОДНЫ"
	crosshair.text = "○" if not item_name.is_empty() else "·"

## Attaches the floating prompt to the luggage selected by the interaction ray.
func show_focus_target(target: Node3D) -> void:
	_focus_target = target
	_focus_height = _visual_height(target)

## Keeps the floating prompt on the aimed item and hides the bottom panel duplicate.
func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var tagged: bool = _context_active and is_instance_valid(_focus_target) and camera != null
	if tagged:
		var anchor: Vector3 = _focus_target.global_position + Vector3.UP * _focus_height * 0.45
		tagged = not camera.is_position_behind(anchor)
		if tagged:
			focus_tag.reset_size()
			var view: Vector2 = get_viewport().get_visible_rect().size
			var size: Vector2 = focus_tag.size
			var point: Vector2 = camera.unproject_position(anchor) + Vector2(-size.x * 0.5, 12.0)
			point.x = clampf(point.x, 12.0, view.x - size.x - 12.0)
			point.y = clampf(point.y, 12.0, view.y - size.y - 12.0)
			focus_tag.position = point
	focus_tag.visible = tagged
	context_panel.visible = _context_active and not tagged

## Measures the item's visual bounds once so the tag sits on its body.
func _visual_height(target: Node3D) -> float:
	if target == null:
		return 0.4
	var bounds: AABB
	var measured: bool = false
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		var mesh_bounds: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = mesh_bounds if not measured else bounds.merge(mesh_bounds)
		measured = true
	if not measured:
		return 0.4
	return clampf(bounds.end.y - target.global_position.y, 0.12, 1.4)

func show_pause(value: bool) -> void:
	pause_overlay.visible = value
	if value:
		resume_button.grab_focus()

## Hides the walking reticle while the player uses the pointer at the workbench.
func show_inspection(active: bool) -> void:
	crosshair.visible = not active

## Applies the cursor selected by the workbench ray, or restores the system arrow.
func show_inspection_cursor(cursor: StringName) -> void:
	var texture: Texture2D = inspection_cursors.get(cursor)
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, inspection_cursor_hotspot)
	_inspection_cursor_active = texture != null

## Restores the system cursor if the HUD is removed during inspection.
func _exit_tree() -> void:
	if _inspection_cursor_active:
		Input.set_custom_mouse_cursor(null)

func _on_resume_pressed() -> void:
	resume_requested.emit()

func _on_quit_pressed() -> void:
	quit_requested.emit()
