extends Node

const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const OUT_PATH: String = "res://_DevTest/screenshots/paper_context_hud.png"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.36, 0.27, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var hud := HUD_SCENE.instantiate()
	add_child(hud)

	await get_tree().process_frame
	await get_tree().process_frame

	hud.call(
		"show_context",
		"[ TRAVEL GEAR  ·  ✦ COMMON  ·  25 CR ]\nOrange Soda Bottle",
		"Ribbed glass bottle of fizzy sweet orange soda with a spiral twist. Bright citrus bubbles fizz inside.\n\nRMB / Scroll  ·  Rotate   LMB  ·  Place   Esc  ·  Exit",
		false
	)
	hud.call("show_inspection", true)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var ctx: PanelContainer = hud.get_node("%ContextPanel") as PanelContainer
	print("ContextPanel visible=", ctx.visible, " size=", ctx.size, " pos=", ctx.global_position)

	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		var abs_path: String = ProjectSettings.globalize_path(OUT_PATH)
		img.save_png(abs_path)
		print("Saved screenshot to: ", abs_path)
	else:
		push_error("Failed to capture viewport image")

	get_tree().quit(0)
