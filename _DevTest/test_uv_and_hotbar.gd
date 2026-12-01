extends SceneTree

## Verifies UV global shader uniforms, phosphor fade, occlusion, aim reset,
## carrying pause, and the bottom HUD tool hotbar.

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SUITCASE_SCENE: String = "res://scenes/items/spinner_suitcase.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _read_uv_energy(tools: InspectionTools) -> float:
	return tools.get_uv_energy()


func _read_uv_dir(uv_beam: SpotLight3D) -> Vector3:
	return -uv_beam.global_basis.z


func _run() -> void:
	var directives: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	directives.owned_equipment.clear()
	directives.balance = 5000
	directives.set_equipment_available(false)

	var game: Node3D = (load(MAIN_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await physics_frame
	game.get_node("LandingSequence").emit_signal("sequence_finished")
	await process_frame

	var player: Node = game.get_node("%Player")
	var tools: InspectionTools = player.get_node("%InspectionTools") as InspectionTools
	var uv_beam: SpotLight3D = tools.get_node("%UvBeam") as SpotLight3D
	var hud: CanvasLayer = game.get_node("%HUD")
	var hotbar: PanelContainer = hud.get_node("%ToolHotbar") as PanelContainer
	var slots: HBoxContainer = hud.get_node("%ToolSlots") as HBoxContainer

	if not hotbar.visible:
		_fail("ToolHotbar should always be visible even when no tools are owned.", game)
		return
	for slot_name: String in ["SlotUvLight", "SlotSealCutters", "SlotMasterKey", "SlotDecoder"]:
		var slot_btn: Button = slots.get_node(slot_name) as Button
		if not slot_btn.visible or not slot_btn.disabled or (slot_btn.get_node("IconPad/Icon") as TextureRect).visible:
			_fail("Empty slot %s should be visible, disabled, and have its icon hidden." % slot_name, game)
			return

	directives.purchase_equipment(&"uv_light")
	directives.purchase_equipment(&"seal_cutters")
	await process_frame

	if not hotbar.visible:
		_fail("ToolHotbar should remain visible after purchasing tools.", game)
		return
	var uv_btn: Button = slots.get_node("SlotUvLight") as Button
	var cutters_btn: Button = slots.get_node("SlotSealCutters") as Button
	var key_btn: Button = slots.get_node("SlotMasterKey") as Button
	if not uv_btn.visible or uv_btn.disabled or not (uv_btn.get_node("IconPad/Icon") as TextureRect).visible:
		_fail("Purchased uv_light slot should be enabled with visible icon.", game)
		return
	if not cutters_btn.visible or cutters_btn.disabled or not (cutters_btn.get_node("IconPad/Icon") as TextureRect).visible:
		_fail("Purchased seal_cutters slot should be enabled with visible icon.", game)
		return
	if not key_btn.visible or not key_btn.disabled or (key_btn.get_node("IconPad/Icon") as TextureRect).visible:
		_fail("Unowned tool slot should remain visible, disabled, and without icon.", game)
		return

	if _read_uv_energy(tools) > 0.001:
		_fail("uv_beam_energy should start at 0.0.", game)
		return

	if not tools.toggle_uv():
		_fail("toggle_uv() failed after purchasing uv_light.", game)
		return
	for _i: int in range(15):
		await process_frame
	var energy_on: float = _read_uv_energy(tools)
	if not uv_beam.visible or energy_on < 0.8:
		_fail("UV beam did not ramp up global uv_beam_energy (got %.3f)." % energy_on, game)
		return
	var uv_slot: Button = slots.get_node("SlotUvLight") as Button
	if not uv_slot.text.is_empty() or not bool(uv_slot.get_meta(&"uv_lit", false)):
		_fail("UV slot should use icon-only button and mark uv_lit metadata while active.", game)
		return
	if uv_slot.get_theme_stylebox(&"normal") != hud.get("tool_slot_uv_on_style"):
		_fail("UV slot should apply tool_slot_uv_on_style while UV lamp is active.", game)
		return

	# Aiming & reset
	tools.aim_uv_at(tools.global_position + Vector3(0.4, -0.3, -1.0))
	if uv_beam.rotation.is_zero_approx():
		_fail("UV beam did not aim toward inspection point.", game)
		return
	var aimed_dir: Vector3 = _read_uv_dir(uv_beam)
	if aimed_dir.is_equal_approx(Vector3.FORWARD):
		_fail("Global uv_beam_dir did not update on aim_uv_at.", game)
		return
	tools.reset_uv_aim()
	if not uv_beam.rotation.is_zero_approx():
		_fail("UV beam did not reset rotation.", game)
		return

	# Carrying hides beam and fades energy
	tools.set_carrying(true)
	if uv_beam.visible:
		_fail("UV beam should hide when carrying luggage.", game)
		return
	if hotbar.modulate.a >= 0.99:
		_fail("ToolHotbar should dim while carrying luggage.", game)
		return
	tools.set_carrying(false)
	if not uv_beam.visible:
		_fail("UV beam should restore when no longer carrying.", game)
		return

	# Phosphor afterglow decay on toggle off
	tools.toggle_uv()
	if uv_beam.visible:
		_fail("UvBeam.visible should immediately become false on toggle off.", game)
		return
	await create_timer(0.05).timeout
	var energy_afterglow: float = _read_uv_energy(tools)
	if energy_afterglow <= 0.05:
		_fail("Expected phosphor afterglow > 0.05 right after toggle off, got %.3f." % energy_afterglow, game)
		return
	await create_timer(0.35).timeout
	var energy_off: float = _read_uv_energy(tools)
	if energy_off > 0.001:
		_fail("uv_beam_energy should reach 0.0 after decay, got %.3f." % energy_off, game)
		return

	# BaggagePuzzle UV occlusion check
	var bag: Suitcase = (load(SUITCASE_SCENE) as PackedScene).instantiate() as Suitcase
	bag.shipment_seed = 42
	game.add_child(bag)
	var puzzle: BaggagePuzzle = bag.get("puzzle") as BaggagePuzzle
	puzzle.set(&"_needs_uv", true)
	puzzle.set_physics_process(true)
	var ink: MeshInstance3D = puzzle.get_node("%Ink") as MeshInstance3D
	ink.visible = true
	var clue_node: Label3D = puzzle.get_node("%Clue") as Label3D
	bag.global_position = uv_beam.global_position + Vector3(0.0, -0.35, -0.8)

	tools.select_slot(0) # Equips and turns on UV lamp
	await create_timer(0.25).timeout
	var exposed: float = float(puzzle.get(&"_uv_exposure"))
	if exposed < 0.85:
		_fail("Unobstructed BaggagePuzzle _uv_exposure should rise near 1.0, got %.3f." % exposed, game)
		return

	# Place occluder on physics layer 1 between UvBeam and Clue
	var blocker: StaticBody3D = StaticBody3D.new()
	blocker.collision_layer = 1
	var blocker_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 0.1)
	blocker_shape.shape = box
	blocker.add_child(blocker_shape)
	game.add_child(blocker)
	blocker.global_position = (uv_beam.global_position + clue_node.global_position) * 0.5
	await create_timer(0.35).timeout
	var occluded: float = float(puzzle.get(&"_uv_exposure"))
	if occluded > 0.05:
		_fail("Occluded BaggagePuzzle _uv_exposure should fade near 0.0, got %.3f." % occluded, game)
		return
	blocker.queue_free()

	# Hotkey slot selection for second tool
	if not tools.select_slot(1):
		_fail("select_slot(1) failed for owned seal_cutters.", game)
		return
	if tools.equipped != &"seal_cutters":
		_fail("Expected seal_cutters equipped, got %s." % tools.equipped, game)
		return

	game.queue_free()
	await process_frame
	print("PASS: UV global shader uniforms, phosphor afterglow, occlusion, and HUD hotbar")
	quit(0)


func _fail(message: String, game: Node3D = null) -> bool:
	printerr("FAIL: ", message)
	if is_instance_valid(game):
		game.queue_free()
	quit(1)
	return false
