extends SceneTree

const ITEM_SCENES: Array[PackedScene] = [
	preload("res://scenes/items/spinner_suitcase.tscn"),
	preload("res://scenes/items/duck_bag.tscn"),
	preload("res://scenes/items/travel_duffel.tscn"),
	preload("res://scenes/items/leather_trunk.tscn"),
	preload("res://scenes/items/metal_case.tscn"),
]
const PILE_SCENES: Array[PackedScene] = [
	preload("res://scenes/items/spinner_suitcase_pile.tscn"),
	preload("res://scenes/items/duck_bag_pile.tscn"),
	preload("res://scenes/items/travel_duffel_pile.tscn"),
	preload("res://scenes/items/leather_trunk_pile.tscn"),
	preload("res://scenes/items/metal_case_pile.tscn"),
]
const ZIPPER_BAG_TRIANGLE_BUDGETS: Array[int] = [10000, 8000, 5000]
const STRESS_COUNT: int = 200
const SAMPLE_FRAMES: int = 180

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


## Visibility must include ancestors even before the scene enters the tree.
func _shown_by_default(node: Node) -> bool:
	while node != null:
		if node is Node3D and not (node as Node3D).visible:
			return false
		node = node.get_parent()
	return true


## Report all geometry separately from what the closed bag draws by default.
func _run() -> void:
	for index: int in range(ZIPPER_BAG_TRIANGLE_BUDGETS.size()):
		var item: Node = ITEM_SCENES[index].instantiate()
		var triangle_count: int = 0
		var total: int = 0
		var shadow_teeth: int = 0
		for child: Node in item.find_children("*", "MeshInstance3D", true, false):
			var geometry: MeshInstance3D = child as MeshInstance3D
			var shown: bool = _shown_by_default(geometry)
			var mesh: Mesh = geometry.mesh
			for surface: int in range(mesh.get_surface_count()):
				var arrays: Array = mesh.surface_get_arrays(surface)
				var indices: Variant = arrays[Mesh.ARRAY_INDEX]
				var count: int = arrays[Mesh.ARRAY_VERTEX].size() if indices == null else indices.size()
				total += count / 3
				if shown:
					triangle_count += count / 3
			if child.name.match("Zipper*Row") and geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadow_teeth += 1
		var budget: int = ZIPPER_BAG_TRIANGLE_BUDGETS[index]
		print("%s total=%d hidden=%d" % [item.name, total, total - triangle_count])
		if triangle_count > budget:
			_failures += 1
			printerr("FAIL: %s has %d triangles (budget %d)" % [item.name, triangle_count, budget])
		else:
			print("PASS: %s has %d triangles (budget %d)" % [item.name, triangle_count, budget])
		if shadow_teeth > 0:
			_failures += 1
			printerr("FAIL: %s submits %d zipper rows to the shadow maps" % [item.name, shadow_teeth])
		item.free()

	if "--profile" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _profile()
	quit(0 if _failures == 0 else 1)


## Measures comparable GPU times with physics paused and a fixed camera and resolution.
func _profile() -> void:
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if change_scene_to_file("res://scenes/world/main.tscn") != OK:
		_failures += 1
		printerr("FAIL: Could not load the hangar for GPU profiling")
		return
	await scene_changed
	var player: Node3D = current_scene.get_node("%Player")
	var camera: Camera3D = root.get_camera_3d()
	var baggage: Node3D = current_scene.get_node("Baggage")
	var hud: CanvasLayer = current_scene.get_node("%HUD")
	hud.hide()
	if "--live" in OS.get_cmdline_user_args():
		_swap_to_live(baggage)
		await physics_frame
	paused = true
	player.position = Vector3(0.35, 1.15, 5.55)
	camera.look_at(Vector3(-0.8, 0.65, -0.9))
	await _sample("hangar")

	var stress: Array[RigidBody3D] = []
	for index: int in range(STRESS_COUNT):
		var item: RigidBody3D = ITEM_SCENES[index % ITEM_SCENES.size()].instantiate()
		_place_stress(item, index)
		stress.append(item)
		baggage.add_child(item)
	await _sample("hangar + %d live bags" % STRESS_COUNT)
	for item: RigidBody3D in stress:
		item.queue_free()
	stress.clear()
	await physics_frame
	await physics_frame
	for index: int in range(STRESS_COUNT):
		var item: RigidBody3D = PILE_SCENES[index % PILE_SCENES.size()].instantiate()
		_place_stress(item, index)
		baggage.add_child(item)
	await _sample("hangar + %d pile bags" % STRESS_COUNT)


## Restores every pile proxy to its full live scene, preserving name and pose,
## so the hangar sample can be compared against the pre-optimization baseline.
func _swap_to_live(baggage: Node3D) -> void:
	var proxies: Array[RigidBody3D] = []
	for node: Node in baggage.find_children("*", "RigidBody3D", true, false):
		proxies.append(node as RigidBody3D)
	for proxy: RigidBody3D in proxies:
		var live_scene: PackedScene = proxy.get("live_scene") as PackedScene
		if live_scene == null:
			continue
		var live: RigidBody3D = live_scene.instantiate() as RigidBody3D
		var pose: Transform3D = proxy.global_transform
		var layer: int = proxy.collision_layer
		var mask: int = proxy.collision_mask
		var frozen: bool = proxy.freeze
		var proxy_name: StringName = proxy.name
		proxy.name = StringName(str(proxy_name) + "_proxy")
		proxy.get_parent().add_child(live)
		live.name = proxy_name
		live.global_transform = pose
		live.collision_layer = layer
		live.collision_mask = mask
		live.freeze = frozen
		proxy.queue_free()


## Stacks the stress batch in two frozen layers inside the hangar.
func _place_stress(item: RigidBody3D, index: int) -> void:
	item.freeze = true
	var level: int = index / 100
	var row: int = (index % 100) / 10
	var column: int = index % 10
	item.position = Vector3(-2.9 + column * 0.64, 0.04 + level * 0.42, 1.8 - row * 0.7)


## Reports median and 95th percentile frame GPU time, draw calls and triangles.
func _sample(label: String) -> void:
	for frame: int in range(90):
		await RenderingServer.frame_post_draw
	var gpu_ms: Array[float] = []
	for frame: int in range(SAMPLE_FRAMES):
		await RenderingServer.frame_post_draw
		gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	gpu_ms.sort()
	var visible: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var shadow: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var draws: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var shadow_draws: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("%s: GPU %.2f ms median, %.2f ms p95, %d+%d draw calls, %d visible + %d shadow primitives" % [
		label, gpu_ms[SAMPLE_FRAMES / 2], gpu_ms[SAMPLE_FRAMES * 95 / 100], draws, shadow_draws, visible, shadow,
	])
