extends SceneTree

func _initialize() -> void:
	var found := false
	for prop in ClassDB.class_get_property_list("WorldEnvironment"):
		print("WE: ", prop.name)
		if String(prop.name) == "priority":
			found = true
	print("HAS_PRIORITY=", found)
	for prop in ClassDB.class_get_property_list("Camera3D"):
		if "environment" in String(prop.name):
			print("CAM: ", prop.name)
	quit()
