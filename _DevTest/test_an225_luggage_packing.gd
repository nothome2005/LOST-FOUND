extends SceneTree

## Practical cargo capacity test for An-225 Mriya in Lost & Found.
## Tests packing mixed varieties of luggage inside the cargo hold and captures screenshots.

const BAG_SCENES: Array[Dictionary] = [
	{
		"type": "SpinnerSuitcase",
		"display": "Blue Suitcase",
		"scene": "res://scenes/items/spinner_suitcase_pile.tscn",
		"size": Vector3(0.44, 0.31, 0.74),
		"mass": 4.0,
		"category": BaggagePalette.Category.POLYMER,
	},
	{
		"type": "LeatherTrunk",
		"display": "Leather Travel Trunk",
		"scene": "res://scenes/items/leather_trunk_pile.tscn",
		"size": Vector3(0.67, 0.30, 0.51),
		"mass": 5.5,
		"category": BaggagePalette.Category.LEATHER,
	},
	{
		"type": "MetalCase",
		"display": "Case with \"Saturn\" Sticker",
		"scene": "res://scenes/items/metal_case_pile.tscn",
		"size": Vector3(0.55, 0.20, 0.44),
		"mass": 3.5,
		"category": BaggagePalette.Category.METAL,
	},
	{
		"type": "DuckBag",
		"display": "Pink Duck Duffel Bag",
		"scene": "res://scenes/items/duck_bag_pile.tscn",
		"size": Vector3(0.51, 0.22, 0.42),
		"mass": 1.8,
		"category": BaggagePalette.Category.FABRIC,
	},
	{
		"type": "TravelDuffel",
		"display": "Green Travel Duffel",
		"scene": "res://scenes/items/travel_duffel_pile.tscn",
		"size": Vector3(0.65, 0.38, 0.42),
		"mass": 2.2,
		"category": BaggagePalette.Category.FABRIC,
	},
]

# Cargo hold internal clearance limits (local aircraft coordinates):
# X: width from -1.95 to +1.95 (width = 3.90 m)
# Y: height from 5.02 to 9.10 (height = 4.08 m)
# Z: length from -24.50 to -2.30 (length = 22.20 m)
const HOLD_X_MIN: float = -1.95
const HOLD_X_MAX: float = 1.95
const HOLD_Y_MIN: float = 5.02
const HOLD_Y_MAX: float = 9.10
const HOLD_Z_MIN: float = -24.50
const HOLD_Z_MAX: float = -2.30

# Maximum instances to assign unique shader colors to prevent buffer overflow
const MAX_COLOR_OVERRIDES: int = 400

var camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var packed_world: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed_world.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(20)

	var hud: Node = world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false

	var aircraft: An225Mriya = world.get_node("Aircraft")
	aircraft.reveal()
	aircraft.open_ramp()
	var anim: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
	anim.seek(anim.current_animation_length, true)
	await _frames(10)

	# Hide default showcase bags
	var default_bags: Node3D = aircraft.get_node_or_null("CargoHoldBags")
	if default_bags != null:
		default_bags.visible = false

	# Container for test luggage
	var cargo_container: Node3D = Node3D.new()
	cargo_container.name = "TestCargoBags"
	aircraft.add_child(cargo_container)

	# Preload packed scenes
	var preloaded_scenes: Array[PackedScene] = []
	for spec: Dictionary in BAG_SCENES:
		preloaded_scenes.append(load(spec["scene"]) as PackedScene)

	print("==================================================================")
	print("AN-225 MRIYA CARGO HOLD CAPACITY TEST (PRACTICAL EXPERIMENT)")
	print("==================================================================")
	var hold_w: float = HOLD_X_MAX - HOLD_X_MIN
	var hold_h: float = HOLD_Y_MAX - HOLD_Y_MIN
	var hold_l: float = HOLD_Z_MAX - HOLD_Z_MIN
	var hold_vol: float = hold_w * hold_h * hold_l
	print("Hold internal clearance: %.2f x %.2f x %.2f m" % [hold_w, hold_h, hold_l])
	print("Hold geometric volume: %.2f m3" % hold_vol)
	print("------------------------------------------------------------------")

	# --- EXPERIMENT 1: Single floor layer calculation ---
	_calculate_floor_capacity()

	# --- EXPERIMENT 2: 3D Capacity with aisle calculation ---
	_calculate_aisle_3d_capacity()

	# --- EXPERIMENT 3: Full 3D Multi-layer Packing in Engine ---
	var total_count: int = 0
	var type_counts: Dictionary = {}
	var total_mass: float = 0.0
	var total_volume: float = 0.0

	for spec: Dictionary in BAG_SCENES:
		type_counts[spec["type"]] = 0

	var cur_z: float = HOLD_Z_MIN
	var section_idx: int = 0
	var colored_count: int = 0

	while cur_z < HOLD_Z_MAX:
		var bag_idx: int = section_idx % BAG_SCENES.size()
		var spec: Dictionary = BAG_SCENES[bag_idx]
		var bag_scene: PackedScene = preloaded_scenes[bag_idx]
		var size: Vector3 = spec["size"]

		if cur_z + size.z > HOLD_Z_MAX:
			break

		var cols_x: int = int(hold_w / size.x)
		var rows_y: int = int(hold_h / size.y)
		var step_x: float = hold_w / float(cols_x)
		var step_y: float = size.y

		for row: int in range(rows_y):
			var cur_y: float = HOLD_Y_MIN + float(row) * step_y
			if cur_y + size.y > HOLD_Y_MAX:
				break

			for col: int in range(cols_x):
				var cur_x: float = HOLD_X_MIN + float(col) * step_x + size.x * 0.5
				var bag: RigidBody3D = bag_scene.instantiate() as RigidBody3D

				# Freeze for performance
				bag.freeze = true
				bag.collision_layer = 0
				bag.collision_mask = 0

				# Tint visible bags near ramp and top/edges without overflowing buffer
				if colored_count < MAX_COLOR_OVERRIDES and (cur_z < HOLD_Z_MIN + 3.0 or row >= rows_y - 1 or col == 0 or col == cols_x - 1):
					var cat: BaggagePalette.Category = spec["category"]
					var pal: Array[Color]
					match cat:
						BaggagePalette.Category.POLYMER:
							pal = BaggagePalette.PALETTE_POLYMER
						BaggagePalette.Category.LEATHER:
							pal = BaggagePalette.PALETTE_LEATHER
						BaggagePalette.Category.METAL:
							pal = BaggagePalette.PALETTE_METAL
						_:
							pal = BaggagePalette.PALETTE_FABRIC
					var chosen_color: Color = pal[(colored_count + col + row) % pal.size()]
					colored_count += 1
					if bag is PileBag:
						(bag as PileBag).bag_color = chosen_color

				bag.position = Vector3(cur_x, cur_y, cur_z + size.z * 0.5)
				cargo_container.add_child(bag)

				total_count += 1
				type_counts[spec["type"]] += 1
				total_mass += spec["mass"]
				total_volume += size.x * size.y * size.z

		cur_z += size.z
		section_idx += 1

	print("EXPERIMENT 3 (PRACTICAL FULL 3D PACKING TO CEILING IN ENGINE):")
	print("  Total suitcases packed into An-225: %d" % total_count)
	for spec: Dictionary in BAG_SCENES:
		var tname: String = spec["type"]
		var dname: String = spec["display"]
		print("    - %s (%s): %d pcs" % [dname, tname, type_counts[tname]])
	print("  Total cargo volume: %.2f m3 (%.1f%% of hold clearance)" % [total_volume, (total_volume / hold_vol) * 100.0])
	print("  Total empty luggage mass: %.1f kg (%.2f tonnes)" % [total_mass, total_mass / 1000.0])
	print("  Estimated full luggage mass (@ 20 kg/bag): %.1f tonnes" % [(total_count * 20.0) / 1000.0])
	print("------------------------------------------------------------------")

	# Wait for rendering to register all instances
	await _frames(25)

	# Setup camera for captures
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 2000.0
	world.add_child(camera)

	# 1. View from ramp looking into cargo hold
	await _shot(Vector3(53.5, 5.6, 8.0), Vector3(72.0, 6.5, 8.0), "an225_hold_packed_ramp")

	# 2. View from cockpit bulkhead looking back to ramp
	await _shot(Vector3(75.5, 6.8, 8.0), Vector3(54.0, 6.0, 8.0), "an225_hold_packed_front")

	# 3. Close up on colored stacks
	await _shot(Vector3(58.0, 6.2, 7.0), Vector3(64.0, 6.5, 8.2), "an225_hold_packed_close")

	# 4. Wide apron view of the open ramp packed with luggage
	await _shot(Vector3(38.0, 3.5, 14.0), Vector3(56.0, 5.5, 8.0), "an225_hold_packed_exterior")

	print("ALL SCREENSHOTS CAPTURED SUCCESSFULLY!")
	print("==================================================================")
	quit(0)


func _calculate_floor_capacity() -> void:
	var hold_w: float = HOLD_X_MAX - HOLD_X_MIN
	var full_count: int = 0
	var aisle_count: int = 0
	var z: float = HOLD_Z_MIN
	var s_idx: int = 0

	while z < HOLD_Z_MAX:
		var spec: Dictionary = BAG_SCENES[s_idx % BAG_SCENES.size()]
		var size: Vector3 = spec["size"]
		if z + size.z > HOLD_Z_MAX:
			break
		var nx_full: int = int(hold_w / size.x)
		full_count += nx_full

		# Aisle width = 1.0 m in middle (1.45 m on left, 1.45 m on right)
		var nx_left: int = int(1.45 / size.x)
		var nx_right: int = int(1.45 / size.x)
		aisle_count += (nx_left + nx_right)

		z += size.z
		s_idx += 1

	print("EXPERIMENT 1 (SINGLE FLOOR LAYER):")
	print("  - Full floor fill (1 layer): %d suitcases" % full_count)
	print("  - With 1m player aisle (1 layer): %d suitcases" % aisle_count)
	print("------------------------------------------------------------------")


func _calculate_aisle_3d_capacity() -> void:
	var hold_h: float = HOLD_Y_MAX - HOLD_Y_MIN
	var total_aisle_3d: int = 0
	var z: float = HOLD_Z_MIN
	var s_idx: int = 0

	while z < HOLD_Z_MAX:
		var spec: Dictionary = BAG_SCENES[s_idx % BAG_SCENES.size()]
		var size: Vector3 = spec["size"]
		if z + size.z > HOLD_Z_MAX:
			break
		var nx_side: int = int(1.45 / size.x)
		var ny: int = int(hold_h / size.y)
		total_aisle_3d += (nx_side * 2) * ny
		z += size.z
		s_idx += 1

	print("EXPERIMENT 2 (3D STACKING WITH 1.0M CENTRAL AISLE):")
	print("  - High stack loading with player aisle: %d suitcases" % total_aisle_3d)
	print("------------------------------------------------------------------")


func _shot(position: Vector3, target: Vector3, name: String) -> void:
	camera.position = position
	camera.look_at(target)
	camera.make_current()
	await _frames(6)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + name + ".png")
	print("CAPTURE: ", name)
