extends SceneTree

## Verifies that TerminalPC is a non-functional prop whose interaction triggers
## the hero's English speech line on the HUD without opening any PC OS UI.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _check(cond: bool, msg: String) -> void:
	if not cond:
		printerr("FAIL: " + msg)
		_failures += 1


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(6)

	var hangar: Node3D = world.get_node("Hangar")
	var pc: TerminalPC = hangar.get_node("Equipment/TerminalPC") as TerminalPC
	_check(pc != null, "TerminalPC not found in Hangar/Equipment")
	_check(pc.get_node_or_null("TerminalPCUI") == null, "TerminalPCUI must be removed from TerminalPC")

	var hud: CanvasLayer = world.get_node("HUD")
	var speech_panel: PanelContainer = hud.get_node("%SpeechPanel") as PanelContainer
	var speech_label: Label = hud.get_node("%SpeechLabel") as Label
	_check(speech_panel != null and speech_label != null, "HUD SpeechPanel/SpeechLabel must exist")
	_check(not speech_panel.visible, "SpeechPanel must start hidden")

	pc.interact()
	await _wait_frames(4)
	_check(speech_panel.visible, "SpeechPanel must become visible after pc.interact()")
	_check("not a hacker" in speech_label.text.to_lower(), "SpeechLabel must contain hacker line")

	if _failures > 0:
		printerr("FAILED: %d check(s)" % _failures)
		quit(1)
		return
	print("PASS: verify_terminal_pc")
	quit(0)
