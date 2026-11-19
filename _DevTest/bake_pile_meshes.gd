extends SceneTree

## Bakes the closed outer shell of every baggage GLB into a two-surface,
## vertex-coloured mesh for the lightweight pile variant.
##
## Run: godot --headless --path . --script res://_DevTest/bake_pile_meshes.gd

const BAG_NAMES: Array[String] = [
	"duck_bag",
	"leather_trunk",
	"metal_case",
	"spinner_suitcase",
	"travel_duffel",
]
## Subtrees that are only visible once the lid is open, or dynamic modular props.
const SKIPPED_SUBTREES: Array[String] = ["Interior", "PackingDivider", "SoftLip", "BaggageTag"]
const METAL_THRESHOLD: float = 0.3

const FABRIC_MATERIAL: Material = preload("res://resources/materials/baggage/pile_fabric.tres")
const METAL_MATERIAL: Material = preload("res://resources/materials/baggage/pile_metal.tres")

var _failures: int = 0
var _color_cache: Dictionary = {}


## Accumulates one vertex-colour surface for a material family.
class SurfaceGroup:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	## Appends one mesh surface transformed into the baggage root space.
	func append_surface(mesh: Mesh, surface: int, to_root: Transform3D, color: Color) -> void:
		var arrays: Array = mesh.surface_get_arrays(surface)
		var source_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var source_normals: PackedVector3Array = PackedVector3Array()
		if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			source_normals = arrays[Mesh.ARRAY_NORMAL]
		var source_indices: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
			source_indices = arrays[Mesh.ARRAY_INDEX]

		var base: int = vertices.size()
		var normal_basis: Basis = to_root.basis.inverse().transposed()
		var has_normals: bool = source_normals.size() == source_vertices.size()
		for index: int in range(source_vertices.size()):
			vertices.append(to_root * source_vertices[index])
			normals.append((normal_basis * source_normals[index]).normalized() if has_normals else Vector3.UP)
			colors.append(color)

		var flip: bool = to_root.basis.determinant() < 0.0
		if source_indices.is_empty():
			for index: int in range(0, source_vertices.size(), 3):
				_append_triangle(base + index, base + index + 1, base + index + 2, flip)
		else:
			for index: int in range(0, source_indices.size(), 3):
				_append_triangle(base + source_indices[index], base + source_indices[index + 1],
						base + source_indices[index + 2], flip)

	## Keeps the original winding unless the node transform mirrors the mesh.
	func _append_triangle(a: int, b: int, c: int, flip: bool) -> void:
		indices.append(a)
		indices.append(c if flip else b)
		indices.append(b if flip else c)

	## Number of triangles in the merged surface.
	func triangle_count() -> int:
		return indices.size() / 3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for bag: String in BAG_NAMES:
		_bake(bag)
	print("PILE MESH BAKE: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)


func _bake(bag: String) -> void:
	var source_path: String = "res://assets/3d/baggage/%s/%s.glb" % [bag, bag]
	var packed: PackedScene = load(source_path) as PackedScene
	if packed == null:
		_fail("Missing " + source_path)
		return
	var instance: Node3D = packed.instantiate() as Node3D
	root.add_child(instance)
	var to_root: Transform3D = instance.global_transform.affine_inverse()
	var fabric: SurfaceGroup = SurfaceGroup.new()
	var metal: SurfaceGroup = SurfaceGroup.new()
	## Zipper teeth are split out so the pile scene can exclude them from shadow maps.
	var teeth: SurfaceGroup = SurfaceGroup.new()
	var source_surfaces: int = 0
	var skipped_surfaces: int = 0

	for node: Node in instance.find_children("*", "MeshInstance3D", true, false):
		var geometry: MeshInstance3D = node as MeshInstance3D
		if geometry.mesh == null:
			continue
		if _is_open_only(geometry, instance):
			skipped_surfaces += geometry.mesh.get_surface_count()
			continue
		var surface_transform: Transform3D = to_root * geometry.global_transform
		var is_teeth: bool = String(geometry.name).match("Zipper*Row")
		var is_paint: bool = String(geometry.name).match("*Paint*")
		for surface: int in range(geometry.mesh.get_surface_count()):
			var material: BaseMaterial3D = geometry.get_active_material(surface) as BaseMaterial3D
			var color: Color
			if is_paint:
				# Paintable shell: white with alpha = 1.0 (mask for instance uniform bag_color tinting)
				color = Color(1.0, 1.0, 1.0, 1.0)
			else:
				# Unpainted trim / hardware / lining: base vertex color with alpha = 0.0 (un-tinted)
				var base: Color = _base_color(material)
				color = Color(base.r, base.g, base.b, 0.0)
			var is_metal: bool = material != null and material.metallic > METAL_THRESHOLD
			var group: SurfaceGroup = teeth if is_teeth else (metal if is_metal else fabric)
			group.append_surface(geometry.mesh, surface, surface_transform, color)
			source_surfaces += 1

	var merged: ArrayMesh = ArrayMesh.new()
	_add_surface(merged, fabric, FABRIC_MATERIAL)
	_add_surface(merged, metal, METAL_MATERIAL)
	if merged.get_surface_count() == 0:
		_fail("%s produced no closed geometry" % bag)
		instance.free()
		return

	var output_path: String = "res://resources/meshes/pile/%s_pile.res" % bag
	var error: int = ResourceSaver.save(merged, output_path)
	if error != OK:
		_fail("Could not save %s (error %d)" % [output_path, error])
		instance.free()
		return
	if not teeth.vertices.is_empty():
		var teeth_mesh: ArrayMesh = ArrayMesh.new()
		_add_surface(teeth_mesh, teeth, METAL_MATERIAL)
		var teeth_path: String = "res://resources/meshes/pile/%s_pile_teeth.res" % bag
		if ResourceSaver.save(teeth_mesh, teeth_path) != OK:
			_fail("Could not save %s" % teeth_path)
	print("%s: %d source surfaces -> %d merged (%d fabric, %d metal, %d teeth), %d skipped, %d shell triangles"
			% [bag, source_surfaces, merged.get_surface_count(), fabric.triangle_count(),
			metal.triangle_count(), teeth.triangle_count(), skipped_surfaces,
			fabric.triangle_count() + metal.triangle_count()])
	instance.free()


func _add_surface(merged: ArrayMesh, group: SurfaceGroup, material: Material) -> void:
	if group.vertices.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = group.vertices
	arrays[Mesh.ARRAY_NORMAL] = group.normals
	arrays[Mesh.ARRAY_COLOR] = group.colors
	arrays[Mesh.ARRAY_INDEX] = group.indices
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	merged.surface_set_material(merged.get_surface_count() - 1, material)


## The interior, dividers and pocket lips are hidden while the bag is closed.
func _is_open_only(node: Node, root_node: Node) -> bool:
	var current: Node = node
	while current != null and current != root_node:
		if SKIPPED_SUBTREES.has(String(current.name)):
			return true
		current = current.get_parent()
	return false


## Representative closed-shell colour: the tint times the mean albedo texel, so
## painted metals whose colour lives only in the texture keep their hue.
func _base_color(material: BaseMaterial3D) -> Color:
	if material == null:
		return Color.WHITE
	if _color_cache.has(material):
		return _color_cache[material]
	var color: Color = material.albedo_color
	if material.albedo_texture != null:
		var image: Image = material.albedo_texture.get_image()
		if image != null:
			if image.is_compressed():
				image.decompress()
			image.resize(32, 32)
			var sum: Vector3 = Vector3.ZERO
			for y: int in range(32):
				for x: int in range(32):
					# Vertex colours are linear; the imported albedo is sRGB.
					var texel: Color = image.get_pixel(x, y).srgb_to_linear()
					sum += Vector3(texel.r, texel.g, texel.b)
			sum /= 1024.0
			color *= Color(sum.x, sum.y, sum.z)
	_color_cache[material] = color
	print("  color %s: %s" % [material.resource_path.get_file(), color])
	return color


func _fail(message: String) -> void:
	_failures += 1
	printerr("FAIL: " + message)
