extends SceneTree

func _initialize() -> void:
	var glb: Node = (load("res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb") as PackedScene).instantiate()
	var mi: MeshInstance3D = glb.find_child("*BodyPaint*", true, false) as MeshInstance3D
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var uvs = arr[Mesh.ARRAY_TEX_UV]
	print("GLB BodyPaint has UV: ", uvs != null and uvs.size() > 0)
	glb.free()
	quit(0)
