extends SceneTree

const FindItem = preload("res://scenes/items/find_item.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _run() -> void:
	print("--- Running Baggage Prop Inspection Experience Tests ---")
	
	# Test 1: FindItem metadata, badges, and rarity tiers
	var alarm_data: FindItemData = FindItemRegistry.get_item_data(&"alarm_clock")
	_check(alarm_data != null, "Alarm clock data loaded")
	
	var item_scene: PackedScene = load("res://scenes/items/find_item.tscn")
	var item: FindItem = item_scene.instantiate() as FindItem
	item.setup_item(alarm_data)
	root.add_child(item)
	
	_check(item.display_name == "Будильник", "Item display name matches")
	_check(item.get_category() == "Электроника", "Item category matches")
	_check(item.get_rarity() == 2, "Item rarity matches")
	_check(item.get_base_value() == 45, "Item base value matches")
	_check(not item.get_description().is_empty(), "Item has flavor lore description")
	
	var badge: String = item.get_header_badge()
	_check(badge.contains("ЭЛЕКТРОНИКА"), "Badge contains category: %s" % badge)
	_check(badge.contains("✦✦"), "Badge contains rarity stars: %s" % badge)
	_check(badge.contains("45 КР."), "Badge contains value: %s" % badge)
	
	# Test 2: Surface rotation on workbench / inside bag
	item.global_position = Vector3(1.0, 0.9, 1.0)
	var initial_rot_y: float = item.global_rotation.y
	var c: Vector3 = alarm_data.collision_center
	var center_before: Vector3 = item.global_transform * c
	
	item.rotate_on_surface(deg_to_rad(45.0))
	var rot_after: float = item.global_rotation.y
	var center_after: Vector3 = item.global_transform * c
	
	_check(absf(wrapf(rot_after - initial_rot_y, -PI, PI) - deg_to_rad(45.0)) < 0.01,
		"Item rotated by exactly 45 degrees around Y")
	_check(center_before.distance_to(center_after) < 0.001,
		"Item center of mass remained stationary during rotation")
	
	item.queue_free()
	await _frames(2)
	
	# Test 3: HUD Dossier display verification
	var hud_scene: PackedScene = load("res://scenes/ui/hud.tscn")
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	root.add_child(hud)
	await _frames(2)
	
	var test_name: String = "[ ЭЛЕКТРОНИКА  ·  ✦✦ РЕДКИЙ  ·  45 КР. ]\nБудильник"
	var test_action: String = "Винтажный механический будильник с двумя колокольчиками.\n\nЗажать ЛКМ  ·  Переместить   ПКМ  ·  Повернуть   E  ·  Взять"
	hud.show_context(test_name, test_action, false)
	
	var badge_label: Label = hud.get_node("%ItemBadge") as Label
	var name_label: Label = hud.get_node("%ItemName") as Label
	var desc_label: Label = hud.get_node("%ItemDescription") as Label
	var act_label: Label = hud.get_node("%Action") as Label
	var focus_name: Label = hud.get_node("%FocusName") as Label
	var panel: PanelContainer = hud.get_node("%ContextPanel") as PanelContainer
	
	_check(panel.size_flags_horizontal == Control.SIZE_SHRINK_END, "ContextPanel is aligned to the right side of the screen")
	_check(badge_label.visible and badge_label.text.contains("✦✦"), "HUD ItemBadge displays rarity badge")
	_check(name_label.text == "Будильник", "HUD ItemName displays clean title")
	_check(desc_label.visible and desc_label.text.contains("Винтажный механический будильник"),
		"HUD ItemDescription displays lore text")
	_check(act_label.text.contains("ПКМ  ·  Повернуть"), "HUD Action displays workbench controls hint")
	_check(focus_name.text == "Будильник", "3D floating focus tag remains clean and compact")
	
	# Test with normal non-item context (e.g. luggage or door)
	hud.show_context("Чемодан", "F  ·  Осмотреть    E  ·  Взять", false)
	_check(not badge_label.visible, "ItemBadge is hidden for normal luggage")
	_check(not desc_label.visible, "ItemDescription is hidden for normal luggage")
	_check(name_label.text == "Чемодан", "ItemName is Чемодан")
	_check(act_label.text == "F  ·  Осмотреть    E  ·  Взять", "Action displays standard prompt")
	
	hud.queue_free()
	await _frames(2)
	
	# Test 4: Full in-game workbench inspection and rotation interaction
	var world_scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = world_scene.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(25)
	
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var hangar: Node3D = world.get_node("Hangar")
	var bench: StaticBody3D = hangar.get_node("%Workbench")
	
	# Carry bag to workbench
	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	
	# Place on workbench
	player.position = Vector3(0.2, 0.05, 0.6)
	camera.look_at(Vector3(2.65, 0.91, 0.3))
	await _frames(5)
	interaction.call("interact")
	await _frames(25)
	
	bag = bench.get("item") as RigidBody3D
	_check(bag != null, "Suitcase on workbench")
	var comp: BaggageCompartment = bag.call("get_compartment") as BaggageCompartment
	
	# Enter inspection view
	camera.look_at(bag.global_position + Vector3.UP * 0.12)
	var inspect_key: InputEventKey = InputEventKey.new()
	inspect_key.physical_keycode = KEY_F
	inspect_key.pressed = true
	player.call("_unhandled_input", inspect_key)
	await _frames(25)
	_check(player.call("is_inspecting"), "Entered workbench inspection view")
	
	# Unlock and open bag
	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	for lock: BaggageLock in opening.locks:
		lock._finish_release()
	opening._set_lid_progress(1.0)
	await _frames(10)
	
	var live_keys: Array = comp.live_items.keys()
	_check(live_keys.size() >= 1, "Suitcase opened with live props inside")
	var target_prop: FindItem = comp.live_items[live_keys[0]] as FindItem
	var item_screen_pos: Vector2 = camera.unproject_position(target_prop.global_position + Vector3.UP * 0.02)
	
	# Aim at the prop
	var motion_ev: InputEventMouseMotion = InputEventMouseMotion.new()
	motion_ev.position = item_screen_pos
	player.call("_unhandled_input", motion_ev)
	await _frames(3)
	
	_check(interaction.get_aimed_find_item() == target_prop, "Reticle successfully aimed at prop")
	
	# Test RMB rotation while hovering
	var prop_rot_before: float = target_prop.global_rotation.y
	var rmb_ev: InputEventMouseButton = InputEventMouseButton.new()
	rmb_ev.position = item_screen_pos
	rmb_ev.button_index = MOUSE_BUTTON_RIGHT
	rmb_ev.pressed = true
	player.call("_unhandled_input", rmb_ev)
	await _frames(3)
	
	var prop_rot_after: float = target_prop.global_rotation.y
	_check(absf(wrapf(prop_rot_after - prop_rot_before, -PI, PI) - deg_to_rad(45.0)) < 0.01,
		"RMB click rotated aimed prop by 45 degrees on workbench")
	
	# Grab prop with LMB
	var lmb_press: InputEventMouseButton = InputEventMouseButton.new()
	lmb_press.position = item_screen_pos
	lmb_press.button_index = MOUSE_BUTTON_LEFT
	lmb_press.pressed = true
	player.call("_unhandled_input", lmb_press)
	await _frames(3)
	_check(interaction.call("is_dragging_find_item"), "Prop is being dragged with LMB")
	
	# Test mouse wheel rotation while dragging
	var wheel_rot_before: float = target_prop.global_rotation.y
	var wheel_up: InputEventMouseButton = InputEventMouseButton.new()
	wheel_up.position = item_screen_pos
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	player.call("_unhandled_input", wheel_up)
	await _frames(3)
	
	var wheel_rot_after: float = target_prop.global_rotation.y
	_check(absf(wrapf(wheel_rot_after - wheel_rot_before, -PI, PI) - deg_to_rad(15.0)) < 0.01,
		"Mouse wheel rotated dragged prop by 15 degrees")
	
	# Release LMB
	var lmb_release: InputEventMouseButton = InputEventMouseButton.new()
	lmb_release.position = item_screen_pos
	lmb_release.button_index = MOUSE_BUTTON_LEFT
	lmb_release.pressed = false
	player.call("_unhandled_input", lmb_release)
	await _frames(5)
	_check(not interaction.call("is_dragging_find_item"), "Prop released cleanly")
	
	world.queue_free()
	await _frames(2)
	
	print("--- Baggage Prop Inspection Experience Tests Complete: %s (Failures: %d) ---" % [
		"PASS" if failures == 0 else "FAIL", failures
	])
	quit(0 if failures == 0 else 1)
