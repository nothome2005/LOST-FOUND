extends SceneTree

## Rasterizes each bottle's source SVG label in src/ to a crisp PNG for Blender UV baking.

const LABELS: Array[String] = [
	"res://assets/3d/finds/cola_bottle/src/cola_bottle_label.svg",
	"res://assets/3d/finds/lime_soda_bottle/src/lime_soda_bottle_label.svg",
	"res://assets/3d/finds/orange_soda_bottle/src/orange_soda_bottle_label.svg",
	"res://assets/3d/finds/nuka_flask/src/nuka_flask_label.svg",
	"res://assets/3d/finds/water_bottle/src/water_bottle_label.svg",
]


func _initialize() -> void:
	for svg_res: String in LABELS:
		var abs_svg: String = ProjectSettings.globalize_path(svg_res)
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(abs_svg)
		if bytes.is_empty():
			push_error("Failed to read SVG: %s" % abs_svg)
			quit(1)
			return
		var img: Image = Image.new()
		var err: Error = img.load_svg_from_buffer(bytes, 1.0)
		if err != OK:
			push_error("Failed to rasterize SVG %s: err=%d" % [abs_svg, err])
			quit(1)
			return
		var abs_png: String = abs_svg.get_basename() + ".png"
		var save_err: Error = img.save_png(abs_png)
		if save_err != OK:
			push_error("Failed to save PNG %s: err=%d" % [abs_png, save_err])
			quit(1)
			return
		print("Rasterized %s (%dx%d)" % [abs_png, img.get_width(), img.get_height()])
	quit(0)
