extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world

	var economy: DirectiveEconomy = world.get_node("/root/Directives") as DirectiveEconomy
	economy.set_equipment_available(true)
	economy.balance = 5000
	economy.purchase_equipment(&"uv_light")

	var player: CharacterBody3D = world.get_node("Player")
	var tools: InspectionTools = player.get_node("%InspectionTools") as InspectionTools
	var beam: SpotLight3D = tools.get_node("%UvBeam") as SpotLight3D

	# 1. Press slot 1 -> equips UV light and turns beam ON
	assert(tools.select_slot(0), "select_slot(0) must succeed")
	if tools.equipped != &"uv_light" or not beam.visible:
		printerr("FAIL: First slot 1 press must equip uv_light and turn beam ON")
		quit(1)
		return

	# 2. Press slot 1 again -> stows UV light and turns beam OFF
	assert(tools.select_slot(0), "second select_slot(0) must succeed")
	if tools.equipped != &"" or beam.visible:
		printerr("FAIL: Second slot 1 press must stow uv_light and turn beam OFF")
		quit(1)
		return

	# 3. toggle_uv() -> equips and turns ON; toggle_uv() again -> stows and turns OFF
	assert(tools.toggle_uv(), "toggle_uv() must succeed")
	if tools.equipped != &"uv_light" or not beam.visible:
		printerr("FAIL: toggle_uv() must equip uv_light and turn beam ON")
		quit(1)
		return
	assert(tools.toggle_uv(), "second toggle_uv() must succeed")
	if tools.equipped != &"" or beam.visible:
		printerr("FAIL: second toggle_uv() must stow uv_light and turn beam OFF")
		quit(1)
		return

	# 4. cycle_tool() -> equips uv_light with beam ON, then back to empty hand
	tools.cycle_tool()
	if tools.equipped != &"uv_light" or not beam.visible:
		printerr("FAIL: cycle_tool() onto uv_light must turn beam ON")
		quit(1)
		return
	tools.cycle_tool()
	if tools.equipped != &"" or beam.visible:
		printerr("FAIL: cycle_tool() off uv_light must stow and turn beam OFF")
		quit(1)
		return

	print("VERIFY UV TOOL TOGGLE PASSED")
	quit(0)
