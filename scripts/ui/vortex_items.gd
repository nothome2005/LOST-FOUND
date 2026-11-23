class_name VortexItemsController
extends Node3D

## Animates the existing 3D models placed around the tunnel axis in the scene.

## Angular speed of the debris around the tunnel axis.
@export_range(0.05, 2.0, 0.01, "suffix:rad/s") var orbit_speed: float = 0.34
## Maximum inward and outward variation of the orbit radius.
@export_range(0.0, 0.5, 0.01) var radial_drift: float = 0.16
## Fraction of each item's starting depth available for travel along the tunnel.
@export_range(0.0, 0.35, 0.01) var depth_drift: float = 0.15
## How quickly the props turn on their own axes while orbiting.
@export_range(0.0, 2.0, 0.01) var tumble_speed: float = 1.0

## Multiplier animated by the menu's transition.
var speed_multiplier: float = 1.0

class OrbitItem:
	var model: Node3D
	var radius: float
	var angle: float
	var depth: float
	var rate: float
	var phase: float
	var tumble: Vector3

var _items: Array[OrbitItem] = []
var _elapsed: float = 0.0


func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 27
	for child: Node in get_children():
		var model: Node3D = child as Node3D
		if model == null:
			continue
		var offset: Vector2 = Vector2(model.position.x, model.position.y)
		var item: OrbitItem = OrbitItem.new()
		item.model = model
		item.radius = offset.length()
		item.angle = offset.angle()
		item.depth = model.position.z
		item.rate = orbit_speed * rng.randf_range(0.9, 1.1) * lerpf(1.1, 0.9, smoothstep(0.4, 3.5, item.radius))
		item.phase = rng.randf_range(0.0, TAU)
		item.tumble = Vector3(
			rng.randf_range(-0.75, 0.75),
			rng.randf_range(-0.95, 0.95),
			rng.randf_range(-0.6, 0.6)
		)
		_items.append(item)


func _process(delta: float) -> void:
	var step: float = delta * speed_multiplier
	_elapsed += step
	for item: OrbitItem in _items:
		var wobble: float = sin(_elapsed * 0.72 + item.phase) - sin(item.phase)
		var surge: float = sin(_elapsed * 0.44 + item.phase * 1.7) - sin(item.phase * 1.7)
		var angle: float = item.angle + _elapsed * item.rate + wobble * radial_drift * 0.5
		var radius: float = item.radius * (1.0 + wobble * radial_drift * 0.5)
		var depth: float = item.depth * (1.0 + surge * depth_drift * 0.5)
		item.model.position = Vector3(cos(angle) * radius, sin(angle) * radius, depth)
		var tumble: Vector3 = item.tumble * tumble_speed * (0.82 + 0.18 * cos(_elapsed * 1.15 + item.phase))
		item.model.rotation += tumble * step
