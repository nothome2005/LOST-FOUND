extends SceneTree

const ICON_NAMES: Array[String] = [
	"turtle", "turtle_capacity_2", "turtle_capacity_3", "turtle_speed_2", "turtle_speed_3", "vacuum",
	"conveyor", "scanner", "flipper", "fast_motor", "opener", "laser_cutter",
	"hydraulic_cutters", "confiscator", "chute", "uv_light", "seal_cutters", "lockpick",
	"decoder", "tape_player", "cassette_set", "coffee_maker", "desk_fan", "padlock"
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1440, 1000)

	var bg := ColorRect.new()
	bg.color = Color(0.95, 0.91, 0.82, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override(&"margin_left", 24)
	pad.add_theme_constant_override(&"margin_top", 20)
	pad.add_theme_constant_override(&"margin_right", 24)
	pad.add_theme_constant_override(&"margin_bottom", 20)
	bg.add_child(pad)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_child(grid)

	var cell_style := StyleBoxFlat.new()
	cell_style.bg_color = Color(0.975, 0.945, 0.875, 1.0)
	cell_style.border_color = Color(0.32, 0.25, 0.18, 0.55)
	cell_style.set_border_width_all(1)
	cell_style.set_corner_radius_all(4)
	cell_style.set_content_margin_all(10)

	var thumb_style := StyleBoxFlat.new()
	thumb_style.bg_color = Color(0.945, 0.902, 0.796, 1.0)
	thumb_style.border_color = Color(0.32, 0.25, 0.18, 0.65)
	thumb_style.set_border_width_all(1)
	thumb_style.set_corner_radius_all(3)
	thumb_style.set_content_margin_all(4)

	for icon_name: String in ICON_NAMES:
		var path: String = "res://assets/textures/ui/tech_tree/icons/icon_%s.svg" % icon_name
		var tex: Texture2D = load(path) as Texture2D
		assert(tex != null, "Failed to load icon texture: %s" % path)

		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override(&"panel", cell_style)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override(&"separation", 8)
		panel.add_child(vb)

		var title := Label.new()
		title.text = icon_name
		title.add_theme_color_override(&"font_color", Color(0.11, 0.086, 0.067, 1.0))
		title.add_theme_font_size_override(&"font_size", 14)
		vb.add_child(title)

		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override(&"separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_child(row)

		var is_padlock: bool = (icon_name == "padlock")
		var large := TextureRect.new()
		large.texture = tex
		large.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		large.custom_minimum_size = Vector2(88, 88) if is_padlock else Vector2(140, 88)
		large.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		large.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		large.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(large)

		var thumb_box := PanelContainer.new()
		thumb_box.add_theme_stylebox_override(&"panel", thumb_style)
		thumb_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(thumb_box)

		var small := TextureRect.new()
		small.texture = tex
		small.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		small.custom_minimum_size = Vector2(32, 32) if is_padlock else Vector2(54, 32)
		small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb_box.add_child(small)

	for i: int in range(8):
		await process_frame

	var img: Image = root.get_texture().get_image()
	assert(img != null, "Viewport image capture failed (must run without --headless)!")
	var out_path: String = ProjectSettings.globalize_path("res://_DevTest/screenshots/tech_tree_icons_sheet.png")
	img.save_png(out_path)
	print("ICON_CONTACT_SHEET_SAVED: " + out_path)
	bg.queue_free()
	await process_frame
	quit.call_deferred(0)
