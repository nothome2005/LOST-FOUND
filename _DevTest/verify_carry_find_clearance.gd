extends SceneTree

## Verifies that a carried FindItem stops in front of a suitcase instead of clipping into it,
## and that DisplayShelf scales placed items up and restores scale=1.0 on pickup.

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"
const FIND_ITEM_SCENE_PATH: String = "res://scenes/items/find_item.tscn"
const SUITCASE_SCENE_PATH: String = "res://scenes/items/spinner_suitcase.tscn"
const DisplayShelf = preload("res://scenes/world/display_shelf.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world

	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var carry_anchor: Marker3D = player.get_node("%CarryAnchor")
	var shelf: DisplayShelf = world.get_node("Hangar/Equipment/DisplayShelf") as DisplayShelf

	# 1. Test DisplayShelf scale and restore on pickup
	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH)
	var item: FindItem = item_scene.instantiate() as FindItem
	item.item_data = FindItemRegistry.get_item_data(&"travel_camera")
	world.add_child(item)

	var trans: Transform3D = shelf.get_placement_for(item, shelf.global_position)
	assert(shelf.place_item(item, trans), "Shelf should accept FindItem")
	assert(item.scale.x > 1.5, "Shelf item should be scaled up for display, got %s" % [item.scale])

	interaction.pick_up_direct(item)
	assert(item.scale.is_equal_approx(Vector3.ONE), "Picked up item must restore 1:1 scale, got %s" % [item.scale])

	# 2. Test CarryComponent clearance against a suitcase directly in front of the player
	var suitcase_scene: PackedScene = load(SUITCASE_SCENE_PATH)
	var suitcase: RigidBody3D = suitcase_scene.instantiate() as RigidBody3D
	world.add_child(suitcase)
	suitcase.freeze = true
	var forward: Vector3 = -camera.global_transform.basis.z.normalized()
	# Place suitcase directly in the path of FIND_REST_TARGET at 0.30m in front of the camera
	suitcase.global_position = camera.global_position + camera.global_transform.basis * Vector3(0.12, -0.24, -0.30)

	await physics_frame
	await physics_frame

	interaction.carry_component.update_carry_position()
	var anchor_dist: float = (carry_anchor.global_position - camera.global_position).dot(forward)
	print("Carry anchor distance with suitcase at 0.30m: %.3fm (anchor local: %s)" % [anchor_dist, carry_anchor.position])
	assert(anchor_dist < 0.30, "Held FindItem must stop in front of suitcase (< 0.30m), got %.3fm" % anchor_dist)

	print("VERIFY CARRY & SHELF PASSED")
	quit(0)
