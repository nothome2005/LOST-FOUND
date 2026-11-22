@tool
extends SceneTree

const MATERIALS: Array[String] = [
	"res://resources/materials/world/archive_hatch_steel.tres",
	"res://resources/materials/world/archive_machined_steel.tres",
	"res://resources/materials/world/archive_hazard_stripes.tres",
	"res://resources/materials/world/archive_crane_paint.tres",
	"res://resources/materials/world/archive_crane_cable.tres",
	"res://resources/materials/world/archive_crane_enamel.tres",
	"res://resources/materials/world/archive_crane_cast_iron.tres",
	"res://resources/materials/world/red_button_housing.tres",
	"res://resources/materials/world/red_button_cap.tres",
	"res://resources/materials/world/red_button_lamp.tres",
]
const MODEL_MATERIALS: Dictionary = {
	"res://assets/3d/archive/archive_crane/archive_crane.glb": [
		"archive_crane_cable", "archive_crane_cast_iron", "archive_crane_enamel", "archive_machined_steel",
	],
	"res://assets/3d/archive/archive_hatch/archive_hatch.glb": [
		"archive_crane_paint", "archive_hatch_steel", "archive_hazard_stripes", "archive_machined_steel",
	],
	"res://assets/3d/equipment/red_button/red_button.glb": [
		"archive_crane_paint", "archive_machined_steel", "red_button_cap", "red_button_housing", "red_button_lamp",
	],
}

func _init() -> void:
	print("--- Verifying Archive Materials in Godot Engine ---")
	var failed: int = 0

	for path in MATERIALS:
		var mat: Resource = load(path)
		if mat == null:
			printerr("FAIL: Could not load ", path)
			failed += 1
			continue

		if not mat is StandardMaterial3D:
			printerr("FAIL: Not StandardMaterial3D: ", path)
			failed += 1
			continue

		var std: StandardMaterial3D = mat as StandardMaterial3D
		if std.albedo_texture == null:
			printerr("FAIL: albedo_texture is null in ", path)
			failed += 1
		if std.metallic_texture == null:
			printerr("FAIL: metallic_texture is null in ", path)
			failed += 1
		if std.roughness_texture == null:
			printerr("FAIL: roughness_texture is null in ", path)
			failed += 1
		if std.normal_texture == null:
			printerr("FAIL: normal_texture is null in ", path)
			failed += 1
		if std.ao_texture == null:
			printerr("FAIL: ao_texture is null in ", path)
			failed += 1

		if "lamp" in path:
			if not std.emission_enabled or std.emission_texture == null:
				printerr("FAIL: lamp emission not configured in ", path)
				failed += 1

		print("PASS: Verified ", path.get_file(), " (", std.resource_name, ")")

	for path: String in MODEL_MATERIALS:
		var bound: Dictionary[String, bool] = {}
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			printerr("FAIL: Could not load archive model ", path)
			failed += 1
			continue
		var model: Node = scene.instantiate()
		for child: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = child as MeshInstance3D
			for surface: int in range(mesh.mesh.get_surface_count()):
				var material: Material = mesh.get_active_material(surface)
				if material != null:
					bound[material.resource_path] = true
				if path.get_file() == "archive_crane.glb" and (material == null or not MATERIALS.has(material.resource_path)):
					printerr("FAIL: Crane surface has no external Material Maker material: ", mesh.name, " surface ", surface)
					failed += 1
		model.free()
		for material_name: String in MODEL_MATERIALS[path]:
			var material_path: String = "res://resources/materials/world/%s.tres" % material_name
			if not bound.has(material_path):
				printerr("FAIL: ", path.get_file(), " has no surface using ", material_name)
				failed += 1

	if failed == 0:
		print("SUCCESS: All archive materials verified successfully!")
	else:
		printerr("FAILED with ", failed, " errors")

	quit(failed)
