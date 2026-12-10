class_name SceneTransitionCanvas
extends CanvasLayer

## Carries the menu's fade across the scene swap and reveals the rendered world.

## Number of game frames to render at full opacity.
@export_range(1, 30) var covered_frames: int = 4
## Time to fade from black once the first game frames have rendered.
@export_range(0.1, 2.0, 0.05, "suffix:s") var reveal_duration: float = 0.65
## Full-viewport rectangle supplied by the menu scene.
@export var fade_rect: ColorRect


## Holds this overlay in the root viewport while SceneTree replaces the menu.
func change_to_scene(scene: PackedScene) -> Error:
	if scene == null:
		return ERR_INVALID_DATA
	var tree: SceneTree = get_tree()
	var menu: Node = get_parent()
	reparent(tree.root)
	var error: Error = tree.change_scene_to_packed(scene)
	if error != OK:
		reparent(menu)
		return error
	_reveal_world()
	return OK


## Lets the new camera and rendering effects draw under the opaque rectangle.
func _reveal_world() -> void:
	var tree: SceneTree = get_tree()
	await tree.scene_changed
	if tree.current_scene.has_method(&"start_arrival_intro"):
		tree.current_scene.start_arrival_intro()
	for frame: int in covered_frames:
		if DisplayServer.get_name() == "headless":
			await tree.process_frame
		else:
			await RenderingServer.frame_post_draw
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(fade_rect, "modulate:a", 0.0, reveal_duration)
	tween.tween_callback(queue_free)
