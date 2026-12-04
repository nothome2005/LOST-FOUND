class_name TechTreeConnectors
extends Control

## Draws orthogonal ink schematic arrows between TechTreeNode cards inside a stage.

const INK_DARK := Color(0.11, 0.086, 0.067, 1.0)
const INK_RED := Color(0.65, 0.18, 0.15, 1.0)
const INK_LOCKED := Color(0.25, 0.21, 0.17, 0.85)

var _edges: Array[Dictionary] = []
var _nodes_by_id: Dictionary[StringName, TechTreeNode] = {}


## Registers edges as pairs of { "from": StringName, "to": StringName } and node lookup.
func configure(edges: Array[Dictionary], nodes_by_id: Dictionary[StringName, TechTreeNode]) -> void:
	_edges = edges
	_nodes_by_id = nodes_by_id
	queue_redraw()


func _draw() -> void:
	if not is_visible_in_tree():
		return
	var stage_inv: Transform2D = get_global_transform().affine_inverse()
	for edge: Dictionary in _edges:
		var from_id: StringName = edge["from"]
		var to_id: StringName = edge["to"]
		var idx: int = int(edge.get("idx", 0))
		var parent_node: TechTreeNode = _nodes_by_id.get(from_id) as TechTreeNode
		var child_node: TechTreeNode = _nodes_by_id.get(to_id) as TechTreeNode
		if parent_node == null or child_node == null:
			continue

		var p_rect: Rect2 = stage_inv * parent_node.get_global_rect()
		var c_rect: Rect2 = stage_inv * child_node.get_global_rect()

		var y1_off: float = 8.0 if (from_id == &"turtle" and to_id == &"vacuum") else 0.0
		var y2_off: float = (-8.0 if idx == 0 else 8.0) if to_id == &"vacuum" else 0.0
		var start := Vector2(p_rect.end.x, p_rect.get_center().y + y1_off)
		var end_pt := Vector2(c_rect.position.x - 4.0, c_rect.get_center().y + y2_off)

		var points: PackedVector2Array = _route_edge(from_id, to_id, start, end_pt, stage_inv)
		var parent_st: StringName = parent_node.get_state_key()
		var child_st: StringName = child_node.get_state_key()
		var is_dismantled: bool = (parent_st == &"dismantled" or child_st == &"dismantled")
		var is_locked: bool = (parent_st != &"owned")

		var col: Color = INK_RED if is_dismantled else (INK_LOCKED if is_locked else INK_DARK)
		var width: float = 1.5 if is_locked else 2.1

		if is_locked or is_dismantled:
			_draw_dashed_polyline(points, col, width, 5.0, 3.5)
		else:
			draw_polyline(points, col, width, true)

		_draw_arrowhead(end_pt + Vector2(3.0, 0.0), col)


func _route_edge(from_id: StringName, to_id: StringName, start: Vector2, end_pt: Vector2, stage_inv: Transform2D) -> PackedVector2Array:
	if from_id == &"turtle" and to_id == &"vacuum":
		var drive2: TechTreeNode = _nodes_by_id.get(&"turtle_speed_2") as TechTreeNode
		var analyzer: TechTreeNode = _nodes_by_id.get(&"scanner") as TechTreeNode
		if drive2 != null and analyzer != null:
			var r1: Rect2 = stage_inv * drive2.get_global_rect()
			var r2: Rect2 = stage_inv * analyzer.get_global_rect()
			var gap_y: float = (r1.end.y + r2.position.y) * 0.5
			var lx1: float = start.x + 16.0
			var lx2: float = end_pt.x - 16.0
			return PackedVector2Array([start, Vector2(lx1, start.y), Vector2(lx1, gap_y), Vector2(lx2, gap_y), Vector2(lx2, end_pt.y), end_pt])
	elif from_id == &"conveyor" and to_id == &"vacuum":
		var scanner: TechTreeNode = _nodes_by_id.get(&"scanner") as TechTreeNode
		var motor: TechTreeNode = _nodes_by_id.get(&"fast_motor") as TechTreeNode
		if scanner != null and motor != null:
			var r1: Rect2 = stage_inv * scanner.get_global_rect()
			var r2: Rect2 = stage_inv * motor.get_global_rect()
			var gap_y: float = (r1.end.y + r2.position.y) * 0.5
			var lx1: float = start.x + 16.0
			var lx2: float = end_pt.x - 10.0
			return PackedVector2Array([start, Vector2(lx1, start.y), Vector2(lx1, gap_y), Vector2(lx2, gap_y), Vector2(lx2, end_pt.y), end_pt])
	elif from_id == &"opener" and to_id == &"confiscator":
		var laser: TechTreeNode = _nodes_by_id.get(&"laser_cutter") as TechTreeNode
		var hyd: TechTreeNode = _nodes_by_id.get(&"hydraulic_cutters") as TechTreeNode
		if laser != null and hyd != null:
			var r1: Rect2 = stage_inv * laser.get_global_rect()
			var r2: Rect2 = stage_inv * hyd.get_global_rect()
			var gap_y: float = (r1.end.y + r2.position.y) * 0.5
			var lx1: float = start.x + 16.0
			var lx2: float = end_pt.x - 14.0
			return PackedVector2Array([start, Vector2(lx1, start.y), Vector2(lx1, gap_y), Vector2(lx2, gap_y), Vector2(lx2, end_pt.y), end_pt])

	var mid_x: float = start.x + (end_pt.x - start.x) * 0.48
	return PackedVector2Array([start, Vector2(mid_x, start.y), Vector2(mid_x, end_pt.y), end_pt])


func _draw_dashed_polyline(points: PackedVector2Array, col: Color, width: float, dash: float, gap: float) -> void:
	for i: int in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var seg_vec: Vector2 = b - a
		var total: float = seg_vec.length()
		if total <= 0.01:
			continue
		var dir: Vector2 = seg_vec / total
		var d: float = 0.0
		while d < total:
			var p1: Vector2 = a + dir * d
			var p2: Vector2 = a + dir * minf(d + dash, total)
			draw_line(p1, p2, col, width, true)
			d += dash + gap


func _draw_arrowhead(tip: Vector2, col: Color) -> void:
	var tri := PackedVector2Array([
		tip,
		tip + Vector2(-7.0, -4.0),
		tip + Vector2(-7.0, 4.0)
	])
	draw_colored_polygon(tri, col)
