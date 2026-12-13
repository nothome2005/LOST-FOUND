extends SceneTree

const BAGS: Array[String] = ["duck_bag", "metal_case", "spinner_suitcase", "travel_duffel"]

var failures: int = 0
var _cursor: StringName = &""
var _prompt_name: String = ""
var _prompt_action: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: " + msg)
	else:
		failures += 1
		printerr("FAIL: " + msg)


func _frames(n: int) -> void:
	for _i: int in range(n):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var directives: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	directives.owned_equipment.clear()
	directives.balance = 5000
	directives.set_equipment_available(false)

	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _frames(15)
	world.get_node("LandingSequence").emit_signal("sequence_finished")
	await process_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	var tools: InspectionTools = player.get_node("%InspectionTools") as InspectionTools
	var bench: StaticBody3D = world.get_node("Hangar/%Workbench") as StaticBody3D
	var grip: Node3D = tools.get_node("%ToolGrip") as Node3D

	interaction.connect("inspection_cursor_changed", func(c: StringName) -> void: _cursor = c)
	interaction.connect("context_changed", func(n: String, a: String, _car: bool) -> void:
		_prompt_name = n
		_prompt_action = a
	)

	var padlock_seed: int = 0
	var seal_seed: int = 0
	for s: int in range(1, 200):
		var probe: Suitcase = (load("res://scenes/items/metal_case.tscn") as PackedScene).instantiate() as Suitcase
		probe.shipment_seed = s
		world.add_child(probe)
		if probe.puzzle.get_node("%Padlock").visible and padlock_seed == 0:
			padlock_seed = s
		if probe.puzzle.get_node("%Seal").visible and seal_seed == 0:
			seal_seed = s
		probe.queue_free()
		await process_frame
		if padlock_seed != 0 and seal_seed != 0:
			break
	_check(padlock_seed > 0 and seal_seed > 0, "Found test seeds for padlock (%d) and seal (%d)" % [padlock_seed, seal_seed])

	# 1. Test Padlock without owning lockpick on duck_bag
	var bag1: Suitcase = (load("res://scenes/items/duck_bag.tscn") as PackedScene).instantiate() as Suitcase
	bag1.shipment_seed = padlock_seed
	world.add_child(bag1)
	bench.call("place_item", bag1)
	await _frames(4)
	_enter_inspection(player, camera, bag1)
	await _frames(24)
	_check(player.call("is_inspecting"), "Entered workbench inspection on duck_bag")

	var pad1: BaggageLock = bag1.puzzle.get_node("%Padlock") as BaggageLock
	var zip1: BaggageLock = bag1.opening.locks[0]
	_check(zip1.is_blocked(), "ZipperPull is blocked while Padlock is locked")
	_check(not zip1.can_operate(zip1.targets[0]), "Blocked ZipperPull cannot be operated")

	var pad1_pt: Vector2 = camera.unproject_position(pad1.targets[0].global_position)
	_move_pointer(player, pad1_pt)
	_check(_cursor == &"latch" and _prompt_name == "Padlock", "Hovering Padlock detects it and shows latch cursor (got cursor=%s, name=%s)" % [_cursor, _prompt_name])
	_click(player, pad1_pt, true)
	_click(player, pad1_pt, false)
	await _frames(4)
	_check(not pad1.is_released(), "Clicking Padlock without Lockpick keeps it locked")

	_exit_inspection(player)
	await _frames(22)
	bag1.pick_up(bench)
	bag1.queue_free()
	await _frames(2)

	# 2. Test Lockpick tool + DbD skill check on metal_case Padlock
	directives.purchase_equipment(&"lockpick")
	directives.purchase_equipment(&"seal_cutters")
	var bag2: Suitcase = (load("res://scenes/items/metal_case.tscn") as PackedScene).instantiate() as Suitcase
	bag2.shipment_seed = padlock_seed
	world.add_child(bag2)
	bench.call("place_item", bag2)
	await _frames(4)
	_enter_inspection(player, camera, bag2)
	await _frames(24)

	var pad2: BaggageLock = bag2.puzzle.get_node("%Padlock") as BaggageLock
	var zip2: BaggageLock = bag2.opening.locks[0]
	var pad2_pt: Vector2 = camera.unproject_position(pad2.targets[0].global_position)
	_move_pointer(player, pad2_pt)
	_check("Lockpick" in _prompt_action, "Padlock shows Lockpick equip hint (got '%s')" % _prompt_action)

	tools.select_slot(2) # lockpick
	await _frames(8)
	_check(tools.equipped == &"lockpick", "Lockpick equipped")
	_check("Pick padlock" in _prompt_action, "Context prompt updates immediately on tool equip (got '%s')" % _prompt_action)
	_check(not camera.is_position_behind(grip.global_position) and camera.is_position_in_frustum(grip.global_position), "Lockpick grip is inside inspection camera frustum")

	var skill_check: LockpickSkillCheck = root.get_tree().get_first_node_in_group(&"lockpick_skill_check") as LockpickSkillCheck
	_check(skill_check != null, "LockpickSkillCheck HUD overlay exists")

	# Click Padlock to start skill check, hit check 1, then miss on check 2
	_click(player, pad2_pt, true)
	_click(player, pad2_pt, false)
	await _frames(2)
	_check(skill_check.is_active(), "Skill check opens on clicking Padlock with Lockpick")
	_check(skill_check._total_checks >= 2 and skill_check._total_checks <= 5, "Skill check count is between 2 and 5 inclusive (got %d)" % skill_check._total_checks)
	skill_check._needle_deg = skill_check._zone_start_deg + skill_check._current_zone_span_deg * 0.5
	skill_check.attempt_hit()
	await _frames(2)
	_check(skill_check.is_active() and not pad2.is_released(), "Hitting 1/%d keeps skill check active and Padlock locked" % skill_check._total_checks)
	await _frames(20)
	skill_check._needle_deg = skill_check._zone_start_deg + 180.0
	skill_check.attempt_hit()
	await _frames(20)
	_check(not pad2.is_released() and not skill_check.is_active(), "Missing subsequent check keeps Padlock locked and closes overlay")

	# Click Padlock again and pass all 2..5 checks
	_click(player, pad2_pt, true)
	_click(player, pad2_pt, false)
	await _frames(2)
	_check(skill_check.is_active(), "Skill check opens on retry")
	var total_checks: int = skill_check._total_checks
	_check(total_checks >= 2 and total_checks <= 5, "Retry skill check count is between 2 and 5 inclusive (got %d)" % total_checks)
	for i: int in range(total_checks):
		skill_check._needle_deg = skill_check._zone_start_deg + skill_check._current_zone_span_deg * 0.5
		skill_check.attempt_hit()
		if i < total_checks - 1:
			await _frames(20)
			_check(skill_check.is_active() and not pad2.is_released(), "Check %d/%d succeeded, continuing to next check" % [i + 1, total_checks])
	await _frames(36)
	_check(pad2.is_released(), "Passing all %d skill checks unlocks Padlock" % total_checks)
	_check(not zip2.is_blocked() and zip2.can_operate(zip2.targets[0]), "ZipperPull unblocks immediately when Padlock releases")

	_exit_inspection(player)
	await _frames(22)
	bag2.pick_up(bench)
	bag2.queue_free()
	await _frames(2)

	# 3. Test Seal Cutters tool on spinner_suitcase Security Seal + ToolGrip framing screenshot
	var bag3: Suitcase = (load("res://scenes/items/spinner_suitcase.tscn") as PackedScene).instantiate() as Suitcase
	bag3.shipment_seed = seal_seed
	world.add_child(bag3)
	bench.call("place_item", bag3)
	await _frames(4)
	_enter_inspection(player, camera, bag3)
	await _frames(24)

	var seal3: BaggageLock = bag3.puzzle.get_node("%Seal") as BaggageLock
	var zip3: BaggageLock = bag3.opening.locks[0]
	_check(zip3.is_blocked(), "ZipperPull is blocked while Security Seal is intact")
	var seal3_pt: Vector2 = camera.unproject_position(seal3.targets[0].global_position)
	_move_pointer(player, seal3_pt)
	_check(_cursor == &"latch" and _prompt_name == "Security Seal", "Hovering Security Seal detects it (got cursor=%s, name=%s)" % [_cursor, _prompt_name])

	tools.select_slot(1) # seal_cutters
	await _frames(8)
	_check(tools.equipped == &"seal_cutters", "Seal Cutters equipped")
	_check("Cut security seal" in _prompt_action, "Seal prompt updates immediately to Cut security seal (got '%s')" % _prompt_action)
	_check(camera.is_position_in_frustum(grip.global_position), "SealCutters grip is inside inspection camera frustum")

	_click(player, seal3_pt, true)
	_click(player, seal3_pt, false)
	await _frames(24)
	_check(seal3.is_released(), "Seal Cutters cut the Security Seal")
	_check(not zip3.is_blocked() and zip3.can_operate(zip3.targets[0]), "ZipperPull unblocks immediately after Security Seal is cut")

	_exit_inspection(player)
	await _frames(22)
	bag3.pick_up(bench)
	bag3.queue_free()
	await _frames(2)

	# 4. Test travel_duffel seal + duck_bag / metal_case target reachability
	var bag4: Suitcase = (load("res://scenes/items/travel_duffel.tscn") as PackedScene).instantiate() as Suitcase
	bag4.shipment_seed = seal_seed
	world.add_child(bag4)
	bench.call("place_item", bag4)
	await _frames(4)
	_enter_inspection(player, camera, bag4)
	await _frames(24)
	var seal4: BaggageLock = bag4.puzzle.get_node("%Seal") as BaggageLock
	var seal4_pt: Vector2 = camera.unproject_position(seal4.targets[0].global_position)
	_move_pointer(player, seal4_pt)
	_check(_cursor == &"latch" and _prompt_name == "Security Seal", "TravelDuffel Security Seal is reachable in inspection view")
	_click(player, seal4_pt, true)
	_click(player, seal4_pt, false)
	await _frames(24)
	_check(seal4.is_released(), "TravelDuffel Security Seal cuts cleanly")
	_exit_inspection(player)
	await _frames(22)
	bag4.pick_up(bench)
	bag4.queue_free()
	await _frames(2)

	world.queue_free()
	await process_frame
	print("PADLOCK & SEAL TESTS: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _enter_inspection(player: CharacterBody3D, camera: Camera3D, bag: RigidBody3D) -> void:
	player.position = Vector3(1.5, 0.05, 0.0)
	player.rotation = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3.UP * 0.12)
	var inspect := InputEventKey.new()
	inspect.physical_keycode = KEY_F
	inspect.pressed = true
	player.call("_unhandled_input", inspect)


func _exit_inspection(player: CharacterBody3D) -> void:
	var leave := InputEventKey.new()
	leave.physical_keycode = KEY_ESCAPE
	leave.pressed = true
	player.call("_unhandled_input", leave)


func _move_pointer(player: CharacterBody3D, pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.relative = Vector2.ZERO
	player.call("_unhandled_input", ev)


func _click(player: CharacterBody3D, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	player.call("_unhandled_input", ev)
