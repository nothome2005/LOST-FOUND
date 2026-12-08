extends SceneTree

## Audits hangar interior geometry, prop AABBs (floating/clipping), light-to-fixture
## alignment, and captures multi-angle screenshots into _DevTest/screenshots/.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = main_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await _settle(12)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	await _settle(10)

	var hangar: Node3D = game.get_node("Hangar") as Node3D
	_audit_aabbs(hangar)
	_audit_lights(hangar)

	root.size = Vector2i(1440, 810)
	var cam := Camera3D.new()
	cam.fov = 68.0
	game.add_child(cam)
	cam.make_current()

	var prefix: String = "before"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--prefix="):
			prefix = arg.trim_prefix("--prefix=")

	await _shot(cam, prefix + "_01_overview", Vector3(0.0, 1.75, 4.75), Vector3(0.0, 1.25, -4.5))
	await _shot(cam, prefix + "_02_workbench_desk", Vector3(-0.35, 1.70, 2.35), Vector3(3.15, 1.15, 0.35))
	await _shot(cam, prefix + "_03_terminal_corner", Vector3(0.75, 1.65, 3.65), Vector3(3.45, 1.35, 1.85))
	await _shot(cam, prefix + "_04_ne_storage_corner", Vector3(0.65, 1.65, -2.55), Vector3(3.10, 0.85, -5.35))
	await _shot(cam, prefix + "_05_nw_archive_corner", Vector3(0.85, 1.85, -1.65), Vector3(-2.45, 0.95, -4.75))
	await _shot(cam, prefix + "_06_sw_carts_shelf", Vector3(0.35, 1.65, 1.85), Vector3(-2.95, 1.05, 4.75))
	await _shot(cam, prefix + "_07_south_rack_claims", Vector3(-0.85, 1.65, 1.65), Vector3(0.95, 1.25, 5.55))
	await _shot(cam, prefix + "_08_ceiling_lamps", Vector3(-1.85, 1.65, 4.25), Vector3(1.65, 3.35, -1.25))

	print("HANGAR AUDIT COMPLETE (" + prefix + ")")
	game.queue_free()
	await _settle(3)
	quit()


func _audit_aabbs(hangar: Node3D) -> void:
	print("\n=== PROP AABB AUDIT ===")
	var items: Array[Dictionary] = []
	for group_name: String in ["Equipment", "SetDressing"]:
		var container: Node = hangar.get_node_or_null(group_name)
		if container == null:
			continue
		for child: Node in container.get_children():
			if not (child is Node3D):
				continue
			var n3: Node3D = child as Node3D
			if not n3.visible:
				continue
			var aabb: AABB = _world_aabb(n3)
			if aabb.size.length_squared() < 0.00001:
				continue
			items.append({"name": group_name + "/" + n3.name, "node": n3, "aabb": aabb})
			var min_p: Vector3 = aabb.position
			var max_p: Vector3 = aabb.end
			print("  %-36s pos=(%.2f, %.2f, %.2f)  Y=[%.3f..%.3f]  X=[%.2f..%.2f]  Z=[%.2f..%.2f]" % [
				group_name + "/" + n3.name,
				n3.global_position.x, n3.global_position.y, n3.global_position.z,
				min_p.y, max_p.y, min_p.x, max_p.x, min_p.z, max_p.z
			])

	print("\n=== PAIRWISE AABB OVERLAPS (> 3cm in all axes) ===")
	for i: int in range(items.size()):
		for j: int in range(i + 1, items.size()):
			var a: AABB = items[i]["aabb"]
			var b: AABB = items[j]["aabb"]
			if a.intersects(b):
				var inter: AABB = a.intersection(b)
				if inter.size.x > 0.03 and inter.size.y > 0.03 and inter.size.z > 0.03:
					print("  OVERLAP: %s  <-->  %s  depth=(%.3f, %.3f, %.3f)" % [
						items[i]["name"], items[j]["name"], inter.size.x, inter.size.y, inter.size.z
					])


func _audit_lights(hangar: Node3D) -> void:
	print("\n=== LIGHT vs FIXTURE AUDIT ===")
	var pairs: Array[Array] = [
		["Lighting/BayLightRear", "SetDressing/BayLampRear"],
		["Lighting/BayLightFront", "SetDressing/BayLampFront"],
		["Lighting/WorkbenchTaskLight", "SetDressing/WorkbenchLamp"],
		["Lighting/DeskPendantLight", "SetDressing/DeskPendantLamp"],
		["Lighting/WorkbenchDeskLampLight", "SetDressing/WorkbenchDeskLamp"],
		["Lighting/IncomingShelfLampLight", "SetDressing/IncomingShelfLamp"],
	]
	for pair: Array in pairs:
		var light: Node3D = hangar.get_node_or_null(pair[0]) as Node3D
		var fix: Node3D = hangar.get_node_or_null(pair[1]) as Node3D
		if light == null or fix == null:
			continue
		var aabb: AABB = _world_aabb(fix)
		print("  %-26s light=(%.2f, %.2f, %.2f)  fixture_Y=[%.2f..%.2f]  center=(%.2f, %.2f, %.2f)" % [
			light.name,
			light.global_position.x, light.global_position.y, light.global_position.z,
			aabb.position.y, aabb.end.y,
			aabb.get_center().x, aabb.get_center().y, aabb.get_center().z
		])


func _world_aabb(node: Node3D) -> AABB:
	var has_box: bool = false
	var combined := AABB()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var local_aabb: AABB = mi.get_aabb()
				var corners: Array[Vector3] = [
					Vector3(local_aabb.position.x, local_aabb.position.y, local_aabb.position.z),
					Vector3(local_aabb.end.x, local_aabb.position.y, local_aabb.position.z),
					Vector3(local_aabb.position.x, local_aabb.end.y, local_aabb.position.z),
					Vector3(local_aabb.end.x, local_aabb.end.y, local_aabb.position.z),
					Vector3(local_aabb.position.x, local_aabb.position.y, local_aabb.end.z),
					Vector3(local_aabb.end.x, local_aabb.position.y, local_aabb.end.z),
					Vector3(local_aabb.position.x, local_aabb.end.y, local_aabb.end.z),
					Vector3(local_aabb.end.x, local_aabb.end.y, local_aabb.end.z),
				]
				for c: Vector3 in corners:
					var wc: Vector3 = mi.global_transform * c
					if not has_box:
						combined = AABB(wc, Vector3.ZERO)
						has_box = true
					else:
						combined = combined.expand(wc)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return combined


func _shot(cam: Camera3D, shot_name: String, pos: Vector3, target: Vector3) -> void:
	cam.position = pos
	cam.look_at(target)
	await _settle(8)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("res://_DevTest/screenshots/" + shot_name + ".png")
	print("SAVED: " + shot_name)


func _settle(count: int) -> void:
	for _i: int in range(count):
		await physics_frame
		await process_frame
