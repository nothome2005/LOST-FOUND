extends SceneTree

func _initialize() -> void:
	var scene: Node = load("res://scenes/world/hangar.tscn").instantiate()
	var sun: DirectionalLight3D = scene.get_node("Lighting/Sun")
	var basis: Basis = sun.transform.basis
	print("sun_x=%s sun_y=%s sun_z=%s dir=%s" % [basis.x, basis.y, basis.z, -basis.z])
	quit()
