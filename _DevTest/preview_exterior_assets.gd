extends SceneTree

const ASSETS: Dictionary = {
	"chainlink_fence": "res://assets/3d/environment/chainlink_fence/chainlink_fence.glb",
	"chainlink_gate": "res://assets/3d/environment/chainlink_gate/chainlink_gate.glb",
	"baggage_tug": "res://assets/3d/props/baggage_tug/baggage_tug.glb",
	"floodlight_mast": "res://assets/3d/environment/floodlight_mast/floodlight_mast.glb",
	"airliner": "res://assets/3d/environment/airliner/airliner.glb",
	"control_tower": "res://assets/3d/environment/control_tower/control_tower.glb",
	"background_hangar": "res://assets/3d/environment/background_hangar/background_hangar.glb",
	"taxiway_sign": "res://assets/3d/environment/taxiway_sign/taxiway_sign.glb",
	"wooden_bench": "res://assets/3d/props/wooden_bench/wooden_bench.glb",
	"hangar_vent_fan": "res://assets/3d/environment/hangar_vent_fan/hangar_vent_fan.glb",
	"hangar_trim": "res://assets/3d/environment/hangar_trim/hangar_trim.glb",
	"hangar_roof_ladder": "res://assets/3d/environment/hangar_roof_ladder/hangar_roof_ladder.glb",
	"hangar_rolling_door": "res://assets/3d/environment/hangar_rolling_door/hangar_rolling_door.glb",
	"hangar_door": "res://assets/3d/environment/hangar_door/hangar_door.glb",
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 640)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_add_light(world)
	_add_ground(world)
	var camera := Camera3D.new()
	camera.fov = 60.0
	world.add_child(camera)
	camera.make_current()
	for asset_name: String in ASSETS:
		var scene: PackedScene = load(ASSETS[asset_name])
		var instance: Node3D = scene.instantiate()
		world.add_child(instance)
		await process_frame
		var bounds: AABB = _bounds(instance)
		var center: Vector3 = bounds.get_center()
		var radius: float = maxf(bounds.size.length() * 0.5, 0.5)
		var direction := Vector3(1.0, 0.55, 1.0).normalized()
		camera.position = center + direction * radius * 2.3
		camera.look_at(center)
		await _capture("asset_" + asset_name)
		instance.queue_free()
	print("ASSET PREVIEW COMPLETE")
	quit()


func _bounds(node: Node) -> AABB:
	var combined := AABB()
	var first := true
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = child
		var box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		combined = box if first else combined.merge(box)
		first = false
	return combined


func _add_light(world: Node3D) -> void:
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color(0.74, 0.83, 0.92)
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color(0.72, 0.78, 0.86)
	sky.ambient_light_energy = 0.65
	var environment_node := WorldEnvironment.new()
	environment_node.environment = sky
	world.add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 42, 0)
	sun.light_energy = 2.6
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	world.add_child(sun)


func _add_ground(world: Node3D) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	ground.mesh = plane
	ground.position.y = -0.002
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.58, 0.5)
	mat.roughness = 0.92
	ground.material_override = mat
	world.add_child(ground)


func _capture(filename: String) -> void:
	for index: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
