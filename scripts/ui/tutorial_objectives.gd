class_name TutorialObjectives
extends Control

const TutorialKeycaps = preload("res://scripts/ui/tutorial_keycaps.gd")

## Projects tutorial targets and draws one spotlight over a live HUD control.

@onready var _waypoint: PanelContainer = %Waypoint
@onready var _waypoint_label: RichTextLabel = %WaypointLabel
@onready var _waypoint_direction: Node2D = %WaypointDirection
@onready var _anchor: PanelContainer = %InViewAnchor
@onready var _anchor_label: RichTextLabel = %AnchorLabel
@onready var _detail_frame: Panel = %DetailFrame
@onready var _spotlight: Panel = %Spotlight
@onready var _spotlight_caption: PanelContainer = %SpotlightCaption
@onready var _spotlight_label: RichTextLabel = %SpotlightLabel

## Displays a waypoint in the world or along the viewport edge.
func show_waypoint(camera: Camera3D, target: Node3D, caption: String, height: float) -> void:
	_project(_waypoint, _waypoint_label, camera, target, caption, height, true)
	_waypoint_direction.visible = _waypoint.visible


## Displays an anchor only while its target is in view.
func show_anchor(camera: Camera3D, target: Node3D, caption: String, height: float) -> void:
	_detail_frame.hide()
	_project(_anchor, _anchor_label, camera, target, caption, height, false)


## Frames a small world feature and places its control cue above it.
func show_focus(camera: Camera3D, target: Node3D, caption: String, height: float, radius: float) -> void:
	if not is_instance_valid(target) or camera == null:
		show_anchor(camera, null, "", 0.0)
		return
	show_anchor(camera, target, caption, height + radius)
	var center: Vector3 = target.global_position + Vector3.UP * height
	if not _anchor.visible or camera.is_position_behind(center):
		return
	var point: Vector2 = camera.unproject_position(center)
	var side: Vector2 = camera.unproject_position(center + camera.global_basis.x * radius)
	if not point.is_finite() or not side.is_finite():
		return
	var diameter: float = clampf(point.distance_to(side) * 2.0, 23.0, 115.0)
	_detail_frame.size = Vector2.ONE * diameter
	_detail_frame.position = point - _detail_frame.size * 0.5
	_detail_frame.show()


## Positions the pulsing frame over the target's current screen rectangle.
func show_spotlight(target: Control, caption: String) -> void:
	_spotlight.visible = is_instance_valid(target) and target.is_visible_in_tree()
	_spotlight_caption.visible = _spotlight.visible
	if not _spotlight.visible:
		return
	var target_rect: Rect2 = target.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, target.size)
	if not target_rect.is_finite():
		_spotlight.hide()
		_spotlight_caption.hide()
		return
	target_rect = target_rect.grow(3.0)
	_spotlight.position = target_rect.position
	_spotlight.size = target_rect.size
	_spotlight_label.text = TutorialKeycaps.format_plain_with_keys(caption, 16)
	_spotlight_caption.reset_size()
	var y: float = target_rect.end.y + 5.0
	if y + _spotlight_caption.size.y > size.y:
		y = target_rect.position.y - _spotlight_caption.size.y - 5.0
	_spotlight_caption.position = Vector2(
		clampf(target_rect.get_center().x - _spotlight_caption.size.x * 0.5, 8.0, size.x - _spotlight_caption.size.x - 8.0),
		y
	)


func _project(panel: PanelContainer, label: RichTextLabel, camera: Camera3D, target: Node3D, caption: String, height: float, edge: bool) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(target):
		panel.hide()
		return
	var world: Vector3 = target.global_position + Vector3.UP * height
	var local: Vector3 = camera.to_local(world)
	var center: Vector2 = size * 0.5
	var point: Vector2 = camera.unproject_position(world) if absf(local.z) > 0.01 else center + Vector2(local.x, -local.y) * 10000.0
	if not point.is_finite() or not local.is_finite():
		panel.hide()
		return
	var in_view: bool = local.z < 0.0 and Rect2(Vector2(20.0, 20.0), size - Vector2(40.0, 40.0)).has_point(point)
	if not in_view and not edge:
		panel.hide()
		return
	var direction: Vector2 = Vector2.DOWN
	var projected_target: Vector2 = point
	if in_view:
		var raw_caption: String = caption if edge else "▼ " + caption
		label.text = TutorialKeycaps.format_plain_with_keys(raw_caption, 18 if edge else 16)
		if edge:
			direction = Vector2.UP if point.y < 90.0 else Vector2.DOWN
			point -= direction * 50.0
	else:
		direction = Vector2(local.x, -local.y).normalized()
		if direction.is_zero_approx():
			direction = Vector2.RIGHT
		var raw_dist: String = "%s  ·  %d m" % [caption, roundi(camera.global_position.distance_to(world))]
		label.text = TutorialKeycaps.format_plain_with_keys(raw_dist, 18 if edge else 16)
		var radius: Vector2 = center - panel.get_combined_minimum_size() * 0.5 - Vector2(54.0, 54.0)
		var scale_to_edge: float = maxf(absf(direction.x) / maxf(radius.x, 1.0), absf(direction.y) / maxf(radius.y, 1.0))
		point = center + direction / scale_to_edge
	panel.reset_size()
	var vertical_anchor: float = 0.5
	if in_view:
		vertical_anchor = 0.0 if direction.y < 0.0 else 1.0
	panel.position = (point - panel.size * Vector2(0.5, vertical_anchor)).clamp(Vector2(8.0, 8.0), size - panel.size - Vector2(8.0, 8.0))
	panel.show()
	if edge:
		var offset: float = panel.size.dot(direction.abs()) * 0.5 + 25.0
		_waypoint_direction.position = projected_target - direction * 25.0 if in_view else panel.get_rect().get_center() + direction * offset
		_waypoint_direction.rotation = direction.angle()
