extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"
const SHOT_DIR: String = "res://_DevTest/screenshots/"


func _initialize() -> void:
	_run.call_deferred()


func _parse_tag() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			return arg.substr(6)
	return "before"


func _count_visible_meshes(world: Node) -> int:
	var count: int = 0
	for n: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null:
			count += 1
	return count


func _measure(label: String, sample_frames: int = 30, warmup: int = 10) -> Dictionary:
	var vp_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	for _i: int in range(warmup):
		await RenderingServer.frame_post_draw

	var gpu_samples: Array[float] = []
	var cpu_samples: Array[float] = []
	var proc_sum: float = 0.0
	var phys_sum: float = 0.0
	var vis_dc: int = 0
	var shd_dc: int = 0
	var vis_prims: int = 0
	var shd_prims: int = 0
	var vis_objs: int = 0

	var t0: int = Time.get_ticks_usec()
	for _i: int in range(sample_frames):
		await RenderingServer.frame_post_draw
		gpu_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		vis_dc = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		shd_dc = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		vis_prims = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		shd_prims = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		vis_objs = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	var t1: int = Time.get_ticks_usec()

	gpu_samples.sort()
	cpu_samples.sort()
	var total_ms: float = float(t1 - t0) / 1000.0 / float(sample_frames)
	var fps: float = 1000.0 / maxf(total_ms, 0.001)
	var gpu_med: float = gpu_samples[sample_frames / 2]
	var cpu_med: float = cpu_samples[sample_frames / 2]
	var proc_avg: float = proc_sum / float(sample_frames)
	var phys_avg: float = phys_sum / float(sample_frames)

	print("%-34s | FPS=%6.1f | frame=%5.2fms | GPU=%5.2fms | RS_CPU=%4.2fms | proc=%4.2f | phys=%4.2f | DC=%4d+%4d | prims=%7d+%7d | objs=%4d" % [
		label, fps, total_ms, gpu_med, cpu_med, proc_avg, phys_avg, vis_dc, shd_dc, vis_prims, shd_prims, vis_objs
	])
	return {
		"label": label,
		"fps": fps,
		"total_ms": total_ms,
		"gpu_ms": gpu_med,
		"rs_cpu_ms": cpu_med,
		"vis_dc": vis_dc,
		"shd_dc": shd_dc,
		"vis_prims": vis_prims,
		"shd_prims": shd_prims,
	}


func _capture(cam: Camera3D, pos: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = pos
	cam.look_at(target, Vector3.UP)
	for _i: int in range(6):
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SAVED SHOT: " + path)


func _run() -> void:
	var tag: String = _parse_tag()
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world

	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 800))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var cam: Camera3D = player.get_node("%Camera3D") as Camera3D
	world.get_node("%HUD").visible = false
	player.set_physics_process(false)
	player.set_process(false)

	player.global_position = Vector3(0.0, 0.05, 4.8)
	cam.global_position = Vector3(0.0, 1.55, 4.8)
	cam.look_at(Vector3(-0.3, 0.9, -2.5), Vector3.UP)

	await create_timer(0.6).timeout
	print("\n=== HANGAR PERF PROFILE (tag=%s, viewport=%s) ===" % [tag, str(root.size)])
	print("Visible MeshInstance3D (no upgrades): %d" % _count_visible_meshes(world))
	await _measure("Baseline (no upgrades)", 30, 10)

	# Enable ALL upgrades + open aircraft so full automation is active
	var economy: DirectiveEconomy = world.get_node("/root/Directives") as DirectiveEconomy
	economy.set_equipment_available(true)
	economy.balance = 999999
	for prod in DirectiveEconomy.EQUIPMENT_CATALOG.products:
		economy.purchase_equipment(prod.id)

	var sorting_op: Node = world.get_node("%SortingOperation")
	var aircraft: An225Mriya = world.get_node("Aircraft") as An225Mriya
	aircraft.reveal()
	aircraft.cargo_accessible = true
	sorting_op.call("_on_aircraft_unloaded")

	await create_timer(2.0).timeout
	print("Visible MeshInstance3D (ALL upgrades): %d" % _count_visible_meshes(world))
	await _measure("ALL UPGRADES (overview)", 30, 12)

	# Capture comparison screenshots
	await _capture(cam, Vector3(0.0, 1.55, 4.8), Vector3(-0.3, 0.9, -2.5), SHOT_DIR + "perf_%s_overview.png" % tag)
	await _capture(cam, Vector3(0.3, 1.65, -0.3), Vector3(-2.0, 0.85, -1.2), SHOT_DIR + "perf_%s_analyzer_shadows.png" % tag)
	await _capture(cam, Vector3(-0.2, 1.45, 1.8), Vector3(2.6, 0.85, 0.2), SHOT_DIR + "perf_%s_workbench_shadows.png" % tag)

	# Restore overview for ablation table
	cam.global_position = Vector3(0.0, 1.55, 4.8)
	cam.look_at(Vector3(-0.3, 0.9, -2.5), Vector3.UP)

	var ws: MeshInstance3D = world.get_node("%WarehouseStyle") as MeshInstance3D
	var env_node: WorldEnvironment = world.get_node("Hangar/WorldEnvironment") as WorldEnvironment
	var env: Environment = env_node.environment
	var bay_front: SpotLight3D = world.get_node("Hangar/Lighting/BayLightFront") as SpotLight3D
	var sun: DirectionalLight3D = world.get_node("Hangar/Lighting/Sun") as DirectionalLight3D
	var lmgi: LightmapGI = world.get_node("Hangar/LightmapGI") as LightmapGI
	var yard: Node3D = world.get_node("Yard") as Node3D

	print("\n--- ABLATION (ALL UPGRADES ON, toggling one feature at a time) ---")
	await _measure("Ref: ALL ON", 25, 8)

	ws.visible = false
	await _measure("Off: WarehouseStyle", 25, 8)
	ws.visible = true

	var orig_vfog: bool = env.volumetric_fog_enabled
	env.volumetric_fog_enabled = false
	await _measure("Off: VolumetricFog", 25, 8)
	env.volumetric_fog_enabled = orig_vfog

	var orig_ssao: bool = env.ssao_enabled
	env.ssao_enabled = false
	await _measure("Off: SSAO", 25, 8)
	env.ssao_enabled = orig_ssao

	var orig_bay_sh: bool = bay_front.shadow_enabled
	bay_front.shadow_enabled = false
	await _measure("Off: BayLightFront shadow", 25, 8)
	bay_front.shadow_enabled = orig_bay_sh

	var orig_sun_sh: bool = sun.shadow_enabled
	sun.shadow_enabled = false
	await _measure("Off: Sun shadow", 25, 8)
	sun.shadow_enabled = orig_sun_sh

	var orig_lmgi: bool = lmgi.visible
	lmgi.visible = not orig_lmgi
	await _measure("Toggle LightmapGI (now=%s)" % str(lmgi.visible), 25, 8)
	lmgi.visible = orig_lmgi

	sorting_op.visible = false
	await _measure("Off: SortingOperation visible", 25, 8)
	sorting_op.visible = true

	yard.visible = false
	await _measure("Off: Yard visible", 25, 8)
	yard.visible = true

	aircraft.visible = false
	await _measure("Off: Aircraft visible", 25, 8)
	aircraft.visible = true

	print("\n--- RENDERING SETTINGS ---")
	for key: String in [
		"rendering/lights_and_shadows/contact_shadow/enabled",
		"rendering/lights_and_shadows/multi_bounce_occlusion/enabled",
		"rendering/lights_and_shadows/directional_shadow/size",
		"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality",
		"rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality",
		"rendering/lights_and_shadows/tighter_shadow_caster_culling",
		"rendering/anti_aliasing/quality/screen_space_aa",
	]:
		print("%-70s = %s" % [key, str(ProjectSettings.get_setting(key, "<unset>"))])
	print("Sun shadow: max_dist=%.1f splits=(%.3f,%.3f,%.3f) ang=%.2f bias=%.3f nbias=%.2f blur=%.2f" % [
		sun.directional_shadow_max_distance, sun.directional_shadow_split_1, sun.directional_shadow_split_2, sun.directional_shadow_split_3,
		sun.light_angular_distance, sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_blur
	])
	print("BayLightFront: shadow=%s angle=%.1f size=%.2f" % [str(bay_front.shadow_enabled), bay_front.spot_angle, bay_front.light_size])
	print("LightmapGI visible=%s" % str(lmgi.visible))

	world.queue_free()
	quit(0)
