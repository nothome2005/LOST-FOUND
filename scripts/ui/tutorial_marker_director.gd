class_name TutorialMarkerDirector
extends Node

## Computes HUD spotlights, 3D world waypoints, bench detail focus markers, and board gaze checks.

const BOARD_MARKER_HEIGHT: float = 1.6
const TOOL_CAPTIONS: Dictionary[StringName, String] = {
	&"uv_light": "UV LAMP [1] / [V]",
	&"seal_cutters": "SEAL CUTTERS [2] / [Q]",
	&"lockpick": "LOCKPICK [3] / [Q]",
	&"decoder": "DIAL DECODER [4] / [Q]",
}


func update_all(ctx: Dictionary) -> void:
	var markers: TutorialObjectives = ctx["markers"] as TutorialObjectives
	var notebook: TutorialNotebook = ctx["notebook"] as TutorialNotebook
	var camera: Camera3D = ctx["camera"] as Camera3D
	var tool: StringName = ctx["tool"]
	markers.caption_right_edge = notebook.get_visible_dock_left()
	_update_detail_marker(ctx, markers, camera, tool)
	_update_world_marker(ctx, markers, camera)
	_update_trail_beacons(ctx, markers, camera)
	_update_hud_spotlight(ctx, markers, tool)


func update_board_focus(camera: Camera3D, board: ClaimsBoard, board_timer: Timer) -> void:
	if camera == null:
		board_timer.stop()
		return
	var board_offset: Vector3 = board.global_position + Vector3.UP * BOARD_MARKER_HEIGHT - camera.global_position
	var gaze: Vector3 = -camera.global_basis.z
	var alignment: float = gaze.dot(board_offset.normalized())
	var portrait: Marker3D = board.get_tutorial_portrait()
	if portrait != null:
		alignment = maxf(alignment, gaze.dot(camera.global_position.direction_to(portrait.global_position)))
	if board_offset.length_squared() > 16.0 or alignment < 0.97:
		board_timer.stop()
	elif board_timer.is_stopped():
		board_timer.start()


func _update_hud_spotlight(ctx: Dictionary, markers: TutorialObjectives, tool: StringName) -> void:
	var hud: CanvasLayer = ctx["hud"] as CanvasLayer
	var target: Control
	var caption: String
	if hud.is_tech_tree_open():
		var ordered_tool: StringName = ctx["dossier_ordered_tool"]
		var shopping_tool: StringName = ctx["shopping_tool"]
		if ordered_tool != &"":
			target = hud.get_tutorial_target(&"close_dossier")
			caption = "INSTALLED · CLOSE [TAB]"
		elif shopping_tool != &"" and not Directives.owns_equipment(shopping_tool):
			var selected: StringName = hud.get_dossier_browse_product(false)
			var rec: StringName = shopping_tool if selected == &"" else selected
			target = hud.get_tutorial_target(rec)
			caption = _shop_caption(hud, rec, target)
	elif ctx["active_step"] == &"jit_fines_and_streaks":
		target = hud.get_tutorial_target(&"balance")
		caption = ctx["fine_caption"]
	elif tool != &"":
		if not Directives.owns_equipment(tool):
			target = hud.get_tutorial_target(&"dossier")
			caption = _shop_caption(hud, tool, null)
		elif Directives.is_equipment_active(tool) and hud.get_equipped_tool() != tool:
			target = hud.get_tutorial_target(tool)
			caption = TOOL_CAPTIONS.get(tool, "")
	markers.show_spotlight(target, caption, hud.is_tech_tree_open())


func _shop_caption(hud: CanvasLayer, tool: StringName, target: Control) -> String:
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
	var label: String = "UV LAMP" if tool == &"uv_light" else product.display_name.to_upper()
	if not hud.is_tech_tree_open():
		return "[TAB] %s · %d CR · HAVE %d CR" % [label, product.price, Directives.balance] if Directives.balance < product.price else "[TAB] BUY %s · %d CR" % [label, product.price]
	if target == hud.get_tutorial_target(&"catalog"): return "OPEN TOOLS & AMENITIES FOR %s" % label
	if hud.is_tutorial_order_target(target): return "CLICK INSTALL · %d CR" % product.price
	if hud.is_tutorial_requirement_target(target): return "REQUIREMENTS FOR %s" % label
	if Directives.owns_equipment(tool): return "INSTALLED · CHOOSE ANOTHER CARD"
	return "%s · NEED %d MORE CR" % [label, product.price - Directives.balance] if Directives.balance < product.price else "CLICK %s · %d CR" % [label, product.price]


func _update_world_marker(ctx: Dictionary, markers: TutorialObjectives, camera: Camera3D) -> void:
	var hud: CanvasLayer = ctx["hud"] as CanvasLayer
	var player: CharacterBody3D = ctx["player"] as CharacterBody3D
	var guided_case: RigidBody3D = _valid_guided_case(ctx)
	var progress: TutorialProgress = ctx["progress"] as TutorialProgress
	var flags: Dictionary = ctx["flags"]
	var target: Node3D
	var caption: String
	var height: float = 0.8
	var hands_available: bool = not is_instance_valid(player.interaction.held_item) or player.interaction.held_item == guided_case
	var banner_active: bool = hud.has_method(&"is_mission_banner_active") and bool(hud.call(&"is_mission_banner_active"))
	if not hud.is_tech_tree_open() and not banner_active:
		if flags.get(&"go_outside_active", false):
			var door: HangarDoor = ctx.get("exit_door") as HangarDoor
			var outside_wp: Node3D = ctx.get("outside_waypoint") as Node3D
			var gate_wp: Node3D = ctx.get("gate_waypoint") as Node3D
			var aircraft: An225Mriya = ctx.get("aircraft") as An225Mriya
			var px: float = player.global_position.x
			if is_instance_valid(door) and not door.is_open and px < 4.5:
				target = door
				caption = "OPEN EXIT DOOR [E]"
				height = 1.3
			elif is_instance_valid(outside_wp) and px < 11.5:
				target = outside_wp
				caption = "FOLLOW BEACONS OUTSIDE"
				height = 0.25
			elif is_instance_valid(gate_wp) and px < 22.0:
				target = gate_wp
				caption = "THROUGH THE GATE"
				height = 0.25
			elif is_instance_valid(aircraft) and is_instance_valid(aircraft.ramp_foot):
				target = aircraft.ramp_foot if px < 39.5 else aircraft.cargo_exit
				caption = "BOARD AN-225 RAMP" if px < 39.5 else "SORT 5,000 BAGS FROM HOLD"
				height = 0.65 if px < 39.5 else 0.35
		elif ctx["needs_board_review"]:
			target = ctx["board"]; caption = "READ SECURITY BOARD"; height = BOARD_MARKER_HEIGHT
		elif ctx["start_ready"] and hands_available and not player.is_inspecting() and is_instance_valid(guided_case) and not flags.get(&"bag_docked", false) and not flags.get(&"bag_in_cage", false) and not flags.get(&"lift_used", false) and not progress.is_known_at_start(&"directives_and_tubes"):
			var carrying: bool = player.interaction.held_item == guided_case
			target = ctx["workbench"] if carrying else guided_case
			caption = "DROP ON BENCH [E]" if carrying else "GRAB BLUE CASE [E]"
		elif ctx["needs_manual_review"]:
			target = ctx["workbench"]; caption = "SUMMON FLAGGED CASE [E]" if ctx["can_summon_bag"] else "INSPECT SUSPECT CASE [F]"
		elif ctx["has_secret_in_hand"]:
			target = ctx["shelf"]; caption = "SHOW OFF ON SHELF [E]"
		elif flags.get(&"archive_ready", false) and hands_available and not flags.get(&"lift_used", false) and is_instance_valid(guided_case) and (progress.is_completed(&"directives_and_tubes") or progress.is_known_at_start(&"directives_and_tubes")):
			if flags.get(&"bag_in_cage", false):
				target = ctx["lift_button"]; caption = "LAUNCH [E] (OR ADD MORE BAGS)"; height = 0.18
			elif player.interaction.held_item == guided_case:
				target = (ctx["archive"] as ArchiveLiftSystem).archive_cage; caption = "TOSS IN CAGE [RMB] (1+ BAGS)"; height = 1.0
			elif not player.is_inspecting():
				target = guided_case
				var luggage: Suitcase = guided_case as Suitcase
				caption = "INSPECT [F]" if luggage != null and luggage.opening.get_lid_progress() > 0.0 else "GRAB CASE [E]"
		elif ctx["can_summon_bag"] and not progress.is_completed(&"jit_automation") and not progress.is_known_at_start(&"jit_automation"):
			target = ctx["workbench"]; caption = "SUMMON NEXT BAG [E]"
	markers.show_waypoint(camera, null if markers.has_detail_marker() else target, caption, height)


func _update_trail_beacons(ctx: Dictionary, markers: TutorialObjectives, camera: Camera3D) -> void:
	var hud: CanvasLayer = ctx["hud"] as CanvasLayer
	var flags: Dictionary = ctx["flags"]
	var banner_active: bool = hud.has_method(&"is_mission_banner_active") and bool(hud.call(&"is_mission_banner_active"))
	if hud.is_tech_tree_open() or ctx["blocked"] or banner_active or not flags.get(&"go_outside_active", false):
		markers.show_trail_beacons(camera, [])
		return
	var player: CharacterBody3D = ctx["player"] as CharacterBody3D
	var door: HangarDoor = ctx.get("exit_door") as HangarDoor
	var outside_wp: Node3D = ctx.get("outside_waypoint") as Node3D
	var gate_wp: Node3D = ctx.get("gate_waypoint") as Node3D
	var aircraft: An225Mriya = ctx.get("aircraft") as An225Mriya
	var px: float = player.global_position.x
	var trail: Array[Vector3] = []
	if is_instance_valid(door) and px < 5.0:
		trail.append(door.global_position + Vector3(0.0, 1.35, 0.0))
	if is_instance_valid(outside_wp) and px < 11.5:
		trail.append(outside_wp.global_position)
	if is_instance_valid(gate_wp) and px < 22.0:
		trail.append(gate_wp.global_position)
	if is_instance_valid(aircraft):
		if is_instance_valid(aircraft.ramp_foot) and px < 40.0:
			trail.append(aircraft.ramp_foot.global_position + Vector3(0.0, 0.4, 0.0))
		if is_instance_valid(aircraft.cargo_exit):
			trail.append(aircraft.cargo_exit.global_position)
	markers.show_trail_beacons(camera, trail)


func _update_detail_marker(ctx: Dictionary, markers: TutorialObjectives, camera: Camera3D, tool: StringName) -> void:
	markers.show_anchor(camera, null, "", 0.0)
	if ctx["blocked"] or camera == null:
		return
	var board: ClaimsBoard = ctx["board"] as ClaimsBoard
	if ctx["needs_board_review"]:
		markers.show_focus(camera, board.get_tutorial_portrait(), "WANTED! MATCH THIS", 0.0, 0.11); return
	var workbench: Node3D = ctx["workbench"] as Node3D
	var guided_case: RigidBody3D = _valid_guided_case(ctx)
	var progress: TutorialProgress = ctx["progress"] as TutorialProgress
	if guided_case != null and workbench.get("item") == guided_case and progress.is_encountered(&"directives_and_tubes") and not progress.is_completed(&"directives_and_tubes"):
		_show_sorting_focus(ctx, markers, camera); return
	var player: CharacterBody3D = ctx["player"] as CharacterBody3D
	var current: Suitcase = workbench.get("item") as Suitcase
	if not is_instance_valid(current) or not player.is_inspecting(current):
		return
	var flags: Dictionary = ctx["flags"]
	var luggage: Suitcase = guided_case as Suitcase if is_instance_valid(guided_case) else null
	if luggage != null and workbench.get("item") == luggage and flags.get(&"archive_ready", false) and not flags.get(&"lift_used", false):
		if luggage.opening.get_lid_progress() > 0.0:
			markers.show_focus(camera, luggage.opening.lid_grip, "DRAG IT SHUT [LMB]", 0.0, 0.075)
		else:
			markers.show_focus(camera, luggage, "EXIT BENCH VIEW [F]", 0.15, 0.12)
		return
	var bench_hints: TutorialBenchHints = ctx["bench_hints"] as TutorialBenchHints
	if tool == &"uv_light" and Directives.is_equipment_active(tool):
		var clue: Node3D = bench_hints.get_tool_focus(tool)
		if clue != null:
			markers.show_focus(camera, clue, "SHINE UV ON CLUE [V]", 0.03, 0.08); return
	if tool in [&"seal_cutters", &"lockpick"]:
		if Directives.is_equipment_active(tool):
			markers.show_focus(camera, bench_hints.get_tool_focus(tool), "CUT SEAL [LMB]" if tool == &"seal_cutters" else "PICK LOCK [LMB]", 0.03, 0.065)
		return
	var dial: Node3D = bench_hints.get_active_dial_target()
	if dial != null:
		if tool != &"uv_light":
			markers.show_focus(camera, dial, "USE DECODER [LMB]" if tool == &"decoder" else "SPIN DIALS [LMB]", 0.015, 0.12)
		return
	var lock: BaggageLock = bench_hints.get_active_lock()
	var active_step: StringName = ctx["active_step"]
	var teaching_starter: bool = current == guided_case and not flags.get(&"archive_ready", false) and not progress.is_known_at_start(&"directives_and_tubes")
	if lock != null and lock.slider != null and (active_step == &"unzip_case" or teaching_starter):
		markers.show_focus(camera, lock.slider, "DRAG ZIPPER [LMB]", 0.0, 0.025)
	elif lock == null and (active_step == &"open_case" or teaching_starter):
		markers.show_focus(camera, current.opening.lid_grip, "LIFT THE LID [LMB]", 0.0, 0.075)
	else:
		markers.show_focus(camera, bench_hints.get_active_latch_target(), "RELEASE LATCH [LMB]", 0.0, 0.045)


func _show_sorting_focus(ctx: Dictionary, markers: TutorialObjectives, camera: Camera3D) -> void:
	var player: CharacterBody3D = ctx["player"] as CharacterBody3D
	var guided_case: RigidBody3D = _valid_guided_case(ctx)
	var red_tube: SortingTube = ctx["red_tube"] as SortingTube
	var green_tube: SortingTube = ctx["green_tube"] as SortingTube
	var find: FindItem = player.interaction.get_active_find() as FindItem
	if is_instance_valid(find) and find.source_baggage == guided_case:
		var banned: bool = Directives.is_item_prohibited(find.item_id)
		var tube: SortingTube = red_tube if banned else green_tube
		markers.show_focus(camera, tube.get_intake_target(), ("BANNED! RED TUBE  " if banned else "SAFE! GREEN TUBE  ") + String(ctx["sorting_progress"]), 0.0, 0.13)
	elif player.is_inspecting():
		var flags: Dictionary = ctx["flags"]
		var workbench: Node3D = ctx["workbench"] as Node3D
		if flags.get(&"archive_ready", false) and is_instance_valid(guided_case) and workbench.get("item") == guided_case:
			markers.show_focus(camera, (guided_case as Suitcase).opening.lid_grip, "DRAG LID SHUT [LMB]", 0.0, 0.075); return
		var bench_hints: TutorialBenchHints = ctx["bench_hints"] as TutorialBenchHints
		var board_match_timer: Timer = ctx["board_match_timer"] as Timer
		var match_item: FindItem = bench_hints.get_board_match()
		if not board_match_timer.is_stopped() and is_instance_valid(match_item):
			markers.show_focus(camera, match_item, "BUSTED! ON THE BOARD", 0.05, 0.07)
		else:
			var target: SortingTube = green_tube if bool(ctx["banned_quota_met"]) else red_tube
			markers.show_anchor(camera, target.get_intake_target(), String(ctx["sorting_progress"]), 0.08)


func _valid_guided_case(ctx: Dictionary) -> RigidBody3D:
	var raw: Variant = ctx.get("guided_case")
	return raw as RigidBody3D if is_instance_valid(raw) else null
