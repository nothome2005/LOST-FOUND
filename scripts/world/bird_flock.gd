class_name BirdFlock
extends Node3D

## Manages an object pool of ambient birds soaring high above the airfield,
## spawning them outside the player's view, flying through the yard and Mriya zones,
## and despawning them cleanly beyond the visible horizon.

# 1. Signals
signal bird_spawned(bird: AmbientBird)
signal bird_despawned(bird: AmbientBird)

# 2. Exported parameters
@export_group("Mode")
## If enabled, hides all 3D bird meshes and only runs surface shadow decals
## across the ground to minimize rendering cost.
@export var shadows_only: bool = false:
	set(value):
		shadows_only = value
		_apply_shadows_only()

@export_group("Airspace Zones")
## Center of the yard airspace (near hangar door & yard apron).
@export var yard_center: Vector3 = Vector3(10.0, 28.0, 4.0)

## Center of the Mriya airfield airspace (runway / apron area).
@export var mriya_center: Vector3 = Vector3(78.0, 32.0, 8.0)

## Minimum soaring altitude in meters.
@export_range(15.0, 60.0, 1.0, "suffix:m") var min_altitude: float = 24.0

## Maximum soaring altitude in meters.
@export_range(20.0, 80.0, 1.0, "suffix:m") var max_altitude: float = 40.0

@export_group("Pool & Spawning")
## Maximum number of birds actively flying at any given time.
@export_range(1, 8) var max_concurrent_birds: int = 4

## Interval between launching new birds into the airspace in seconds.
@export_range(0.5, 10.0, 0.5, "suffix:s") var spawn_interval: float = 2.5

## Flight speed range in m/s.
@export_range(4.0, 20.0, 0.5, "suffix:m/s") var min_speed: float = 7.5
@export_range(5.0, 25.0, 0.5, "suffix:m/s") var max_speed: float = 12.0

@export_group("Sun Projection")
## Automatically detects DirectionalLight3D in the world to calculate shadow projection ray.
@export var auto_detect_sun: bool = true

## Sun light direction vector used if auto-detect is disabled or no sun is found.
@export var manual_sun_direction: Vector3 = Vector3(-0.8478, -0.4706, -0.2445)

# 3. State variables
var _pool: Array[AmbientBird] = []
var _active_birds: Array[AmbientBird] = []
var _spawn_timer: float = 0.5
var _sun_dir: Vector3 = Vector3(-0.8478, -0.4706, -0.2445)

func _ready() -> void:
	_collect_birds()
	_resolve_sun_direction()
	_apply_shadows_only()
	
	# Initially deactivate all pooled birds
	for bird in _pool:
		bird.stop_flight()
		if not bird.flight_completed.is_connected(_on_bird_completed):
			bird.flight_completed.connect(_on_bird_completed.bind(bird))
	
	# Initial staggered launch so sky is populated
	_spawn_initial_birds()

func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval + randf_range(-0.4, 0.6)
		if _active_birds.size() < max_concurrent_birds:
			_launch_next_bird()

func _collect_birds() -> void:
	_pool.clear()
	for child in get_children():
		if child is AmbientBird:
			_pool.append(child as AmbientBird)

func _resolve_sun_direction() -> void:
	_sun_dir = manual_sun_direction.normalized()
	if auto_detect_sun:
		var lights: Array[Node] = get_tree().root.find_children("", "DirectionalLight3D", true, false)
		for l in lights:
			var dlight: DirectionalLight3D = l as DirectionalLight3D
			if dlight != null and dlight.visible and dlight.light_energy > 0.0:
				_sun_dir = -dlight.global_transform.basis.z.normalized()
				break
	
	for bird in _pool:
		bird.sun_direction = _sun_dir

func _apply_shadows_only() -> void:
	for bird in _pool:
		bird.shadows_only = shadows_only

func _spawn_initial_birds() -> void:
	var count_to_spawn: int = mini(max_concurrent_birds, _pool.size())
	for i in range(count_to_spawn):
		_launch_next_bird()

func _launch_next_bird() -> void:
	var available_bird: AmbientBird = null
	for bird in _pool:
		if not bird.is_active:
			available_bird = bird
			break
	
	if available_bird == null:
		return
	
	var route: Array[Vector3] = _generate_flight_route()
	var speed: float = randf_range(min_speed, max_speed)
	
	_active_birds.append(available_bird)
	available_bird.sun_direction = _sun_dir
	available_bird.shadows_only = shadows_only
	available_bird.launch_flight(route, speed)
	bird_spawned.emit(available_bird)

func _on_bird_completed(bird: AmbientBird) -> void:
	_active_birds.erase(bird)
	bird_despawned.emit(bird)

func _generate_flight_route() -> Array[Vector3]:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var cam_pos: Vector3 = cam.global_position if cam != null else Vector3(0.0, 1.7, 4.5)
	
	var alt: float = randf_range(min_altitude, max_altitude)
	var route_type: int = randi() % 4
	var waypoints: Array[Vector3] = []
	
	var start_pt: Vector3 = _pick_offscreen_point(cam_pos, alt, true)
	var exit_pt: Vector3 = _pick_offscreen_point(cam_pos, alt + randf_range(-3.0, 4.0), false)
	waypoints.append(start_pt)
	
	match route_type:
		0:
			# Route 0: Yard sector traverse
			var y_mid: Vector3 = yard_center + Vector3(randf_range(-8.0, 8.0), randf_range(-2.0, 4.0), randf_range(-6.0, 8.0))
			y_mid.y = alt
			waypoints.append(y_mid)
		1:
			# Route 1: Mriya airfield sector traverse
			var m_mid: Vector3 = mriya_center + Vector3(randf_range(-14.0, 16.0), randf_range(-3.0, 5.0), randf_range(-15.0, 15.0))
			m_mid.y = alt
			waypoints.append(m_mid)
		2:
			# Route 2: Airfield transit between Yard and Mriya
			var wp1: Vector3 = yard_center + Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-5.0, 5.0))
			var wp2: Vector3 = Vector3(45.0, alt, 6.0 + randf_range(-6.0, 6.0))
			var wp3: Vector3 = mriya_center + Vector3(randf_range(-8.0, 8.0), 0.0, randf_range(-8.0, 8.0))
			wp1.y = alt
			wp3.y = alt + randf_range(-2.0, 3.0)
			if start_pt.x < exit_pt.x:
				waypoints.append_array([wp1, wp2, wp3])
			else:
				waypoints.append_array([wp3, wp2, wp1])
		3:
			# Route 3: Thermal soaring circle over Yard or Mriya
			var hub: Vector3 = yard_center if randf() < 0.5 else mriya_center
			var radius: float = randf_range(16.0, 28.0)
			var base_ang: float = randf_range(0.0, TAU)
			var clockwise_dir: float = 1.0 if randf() < 0.5 else -1.0
			for step in range(5):
				var ang: float = base_ang + float(step) * 1.35 * clockwise_dir
				var circle_pt: Vector3 = hub + Vector3(cos(ang) * radius, randf_range(-1.0, 2.0), sin(ang) * radius)
				circle_pt.y = alt + float(step) * 0.8
				waypoints.append(circle_pt)
	
	waypoints.append(exit_pt)
	return waypoints

func _pick_offscreen_point(cam_pos: Vector3, altitude: float, is_spawn: bool) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	
	# Perimeter anchors around the airfield map
	var anchors: Array[Vector3] = [
		Vector3(-55.0, altitude, randf_range(-40.0, 40.0)),  # West (behind hangar)
		Vector3(155.0, altitude, randf_range(-60.0, 60.0)),  # East (beyond runway)
		Vector3(randf_range(-20.0, 110.0), altitude, -85.0), # North
		Vector3(randf_range(-20.0, 110.0), altitude, 85.0)   # South
	]
	
	anchors.shuffle()
	
	if cam != null and is_instance_valid(cam):
		for pt in anchors:
			# Best candidate: behind camera or out of view frustum
			if cam.is_position_behind(pt) or not cam.is_position_in_frustum(pt):
				return pt
			if pt.distance_to(cam_pos) > 80.0:
				return pt
	
	# Default: pick anchor furthest from camera
	var best_pt: Vector3 = anchors[0]
	var max_d: float = -1.0
	for pt in anchors:
		var d: float = pt.distance_to(cam_pos)
		if d > max_d:
			max_d = d
			best_pt = pt
	return best_pt
