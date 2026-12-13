class_name BaggagePalette
extends RefCounted

## Curated distinct color palettes and weighted spawn tables for luggage.
## Data lives in resources/baggage/baggage_palette.tres.

enum Category {
	FABRIC,
	LEATHER,
	POLYMER,
	METAL,
}

const DEFAULT_MIN_STEP: float = 0.18
const DATA = preload("res://resources/baggage/baggage_palette.tres")


## Computes the human-perceptual color distance in normalized space [0.0, 1.0].
static func perceptual_distance(c1: Color, c2: Color) -> float:
	var r_mean: float = (c1.r + c2.r) * 0.5
	var dr: float = c1.r - c2.r
	var dg: float = c1.g - c2.g
	var db: float = c1.b - c2.b
	return sqrt(((2.0 + r_mean) * dr * dr + 4.0 * dg * dg + (3.0 - r_mean) * db * db) / 9.0)


## Returns the curated palette array for the specified category.
static func get_palette(category: Category) -> Array[Color]:
	match category:
		Category.LEATHER:
			return DATA.leather
		Category.POLYMER:
			return DATA.polymer
		Category.METAL:
			return DATA.metal
		_:
			return DATA.fabric


## Returns the palette matching a string identifier (case-insensitive).
static func get_palette_by_name(category_name: String) -> Array[Color]:
	var lower: String = category_name.to_lower()
	if "leather" in lower or "trunk" in lower:
		return DATA.leather
	if "metal" in lower or "aluminum" in lower or "case" in lower:
		return DATA.metal
	if "polymer" in lower or "spinner" in lower or "plastic" in lower:
		return DATA.polymer
	return DATA.fabric


## Returns a deterministic color by step index from the category palette.
static func get_stepped_color(category: Category, step_index: int) -> Color:
	var pal: Array[Color] = get_palette(category)
	return Color.WHITE if pal.is_empty() else pal[posmod(step_index, pal.size())]


## Picks a color guaranteed to differ from existing_colors by at least min_step.
static func get_distinct_color(
	category: Category,
	existing_colors: Array[Color] = [],
	min_step: float = DEFAULT_MIN_STEP,
	rng: RandomNumberGenerator = null
) -> Color:
	var pal: Array[Color] = get_palette(category)
	if pal.is_empty():
		return Color.WHITE
	if existing_colors.is_empty():
		return pal[rng.randi_range(0, pal.size() - 1) if rng != null else randi() % pal.size()]

	var indices: Array[int] = []
	indices.assign(range(pal.size()))
	indices.shuffle()

	var valid: Array[Color] = []
	var best: Color = pal[0]
	var max_min_dist: float = -1.0
	for idx: int in indices:
		var candidate: Color = pal[idx]
		var min_dist: float = INF
		for exist: Color in existing_colors:
			min_dist = minf(min_dist, perceptual_distance(candidate, exist))
		if min_dist >= min_step:
			valid.append(candidate)
		if min_dist > max_min_dist:
			max_min_dist = min_dist
			best = candidate

	if not valid.is_empty():
		return valid[rng.randi_range(0, valid.size() - 1) if rng != null else randi() % valid.size()]
	return best


## Returns a random bag scene path using the defined spawn weights.
static func get_weighted_random_bag_path(rng: RandomNumberGenerator = null) -> String:
	var total_weight: float = 0.0
	for w: float in DATA.bag_spawn_weights.values():
		total_weight += w
	var roll: float = rng.randf_range(0.0, total_weight) if rng != null else randf() * total_weight
	var acc: float = 0.0
	for key: String in DATA.bag_spawn_weights.keys():
		acc += float(DATA.bag_spawn_weights[key])
		if roll <= acc:
			return String(DATA.bag_scenes[key])
	return String(DATA.bag_scenes["spinner_suitcase"])


## Loads and returns a random bag PackedScene using the defined spawn weights.
static func get_weighted_random_bag_scene(rng: RandomNumberGenerator = null) -> PackedScene:
	return load(get_weighted_random_bag_path(rng)) as PackedScene
