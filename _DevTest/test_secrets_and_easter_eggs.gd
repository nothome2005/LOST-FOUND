extends SceneTree

const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemScene = preload("res://scenes/items/find_item.tscn")
const MainMenuScene = preload("res://scenes/ui/main_menu.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("\n=== START TEST: Secrets & Easter Eggs ===")

	# 1. Verify all 9 Easter-egg FindItemData resources and GLB models load
	for id: StringName in FindItemRegistry.SECRET_ITEM_IDS:
		var data: FindItemData = FindItemRegistry.get_item_data(id)
		assert(data != null and data.id == id, "Secret FindItemData must load for %s" % id)
		assert(ResourceLoader.exists(data.model_path), "GLB must exist for %s: %s" % [id, data.model_path])
		var item: FindItem = FindItemScene.instantiate() as FindItem
		root.add_child(item)
		item.setup_item(data)
		assert(item.model_container.get_child_count() > 0, "Model must instantiate for %s" % id)
		item.queue_free()
	print("[OK] All 9 Easter-egg FindItemData + GLB models loaded and instantiated")

	# 2. Verify Settings secret event chances & toggle
	var settings: GameSettings = root.get_node_or_null("Settings") as GameSettings
	assert(settings != null, "Settings autoload must exist")
	var prev_enabled: bool = settings.is_secrets_enabled()
	settings.set_secrets_enabled(false)
	assert(settings.roll_secret_item_ids().is_empty(), "Disabled secrets must roll 0 items")
	settings.set_secrets_enabled(true)
	for def: Dictionary in settings.get_secret_event_definitions():
		settings.set_secret_chance(def["id"] as StringName, 1.0)
	var rolled: Array[StringName] = settings.roll_secret_item_ids()
	assert(rolled.size() == 4, "100% chance on all 4 item events should roll 4 items")
	var picked: Array[FindItemData] = FindItemRegistry.pick_items_for_bag("metal_case", 3)
	var has_secret: bool = false
	for p: FindItemData in picked:
		if FindItemRegistry.SECRET_ITEM_IDS.has(p.id):
			has_secret = true
	assert(has_secret, "pick_items_for_bag must include secret items when rolled")
	# Restore defaults
	for def: Dictionary in settings.get_secret_event_definitions():
		settings.set_secret_chance(def["id"] as StringName, float(def["default_chance"]))
	settings.set_secrets_enabled(prev_enabled)
	print("[OK] Secret event chances & FindItemRegistry integration verified")

	# 3. Verify MainMenu 3D UnlockSecretsButton & SecretsLayer UI
	var menu: MainMenu = MainMenuScene.instantiate() as MainMenu
	root.add_child(menu)
	await process_frame
	assert(menu.unlock_secrets_3d != null, "UnlockSecretsButton 3D node must exist in MainMenu")
	assert(menu.secrets_layer != null and menu.secrets_list != null, "SecretsLayer UI must exist")
	assert(menu.secrets_list.get_child_count() == 5, "SecretsList must have 5 event rows")
	menu._on_secrets_opened()
	assert(menu.secrets_layer.visible, "SecretsLayer must open")
	menu._on_secrets_closed()
	assert(not menu.secrets_layer.visible, "SecretsLayer must close")
	menu.queue_free()
	await process_frame
	print("[OK] MainMenu 3D UnlockSecretsButton and SecretsLayer UI verified")

	print("=== ALL SECRETS & EASTER EGG TESTS PASSED! ===")
	quit(0)
