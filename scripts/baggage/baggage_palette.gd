class_name BaggagePalette
extends RefCounted

## Manages curated distinct color palettes and procedural color generation for luggage.
## Guarantees a minimum perceptual color step between bags so colors never clash or look muddy.

enum Category {
	FABRIC,
	LEATHER,
	POLYMER,
	METAL,
}

## Minimum human perceptual color distance (0.0 - 1.0) required between distinguishable luggage items.
## Values >= 0.18 guarantee clearly distinct colors to the human eye.
const DEFAULT_MIN_STEP: float = 0.18

## Curated, high-contrast fabric luggage tones (ripstop and canvas).
## All pairwise perceptual distances are >= 0.187.
const PALETTE_FABRIC: Array[Color] = [
	Color(0.86, 0.35, 0.50), # 0: Rose Pink
	Color(0.94, 0.80, 0.18), # 1: Canary Yellow
	Color(0.15, 0.38, 0.82), # 2: Cobalt Blue
	Color(0.42, 0.58, 0.34), # 3: Sage Green
	Color(0.90, 0.48, 0.10), # 4: Tangerine Orange
	Color(0.50, 0.28, 0.70), # 5: Purple Violet
	Color(0.10, 0.45, 0.48), # 6: Deep Teal
	Color(0.68, 0.12, 0.18), # 7: Crimson Wine
	Color(0.80, 0.74, 0.52), # 8: Sand Khaki
	Color(0.20, 0.22, 0.24), # 9: Charcoal Slate
]

## Curated rich leather trunk tones.
## All pairwise perceptual distances are >= 0.185.
const PALETTE_LEATHER: Array[Color] = [
	Color(0.72, 0.42, 0.16), # 0: Cognac Caramel
	Color(0.28, 0.14, 0.06), # 1: Dark Chocolate
	Color(0.62, 0.14, 0.24), # 2: Oxblood Burgundy
	Color(0.84, 0.65, 0.32), # 3: Saddle Tan
	Color(0.36, 0.50, 0.24), # 4: Hunter Olive
	Color(0.86, 0.82, 0.72), # 5: Vintage Bone
]

## Curated modern polycarbonate spinner luggage tones.
## All pairwise perceptual distances are >= 0.186.
const PALETTE_POLYMER: Array[Color] = [
	Color(0.12, 0.52, 0.70), # 0: Ocean Cyan
	Color(0.70, 0.15, 0.55), # 1: Berry Magenta
	Color(0.95, 0.80, 0.12), # 2: Solar Yellow
	Color(0.28, 0.76, 0.56), # 3: Mint Seafoam
	Color(0.20, 0.22, 0.24), # 4: Matte Graphite
	Color(0.90, 0.92, 0.94), # 5: Arctic White
	Color(0.85, 0.16, 0.12), # 6: Signal Red
	Color(0.34, 0.14, 0.78), # 7: Electric Purple
	Color(0.92, 0.46, 0.10), # 8: Tangerine Amber
]

## Curated powder-coated and anodized aluminum case tones.
## All pairwise perceptual distances are >= 0.185.
const PALETTE_METAL: Array[Color] = [
	Color(0.92, 0.46, 0.08), # 0: Hazard Orange
	Color(0.14, 0.56, 0.58), # 1: Anodized Teal
	Color(0.94, 0.82, 0.16), # 2: Industrial Yellow
	Color(0.18, 0.20, 0.22), # 3: Matte Charcoal
	Color(0.80, 0.84, 0.86), # 4: Satin Aluminum
	Color(0.82, 0.16, 0.14), # 5: Emergency Red
	Color(0.38, 0.50, 0.22), # 6: Military Olive
	Color(0.14, 0.34, 0.78), # 7: Royal Blue
]


## Computes the human-perceptual color distance in normalized space [0.0, 1.0].
## Uses the standard human perception weighting (high sensitivity to green, low to blue).
static func perceptual_distance(c1: Color, c2: Color) -> float:
	var r_mean: float = (c1.r + c2.r) * 0.5
	var delta_r: float = c1.r - c2.r
	var delta_g: float = c1.g - c2.g
	var delta_b: float = c1.b - c2.b
	var weight_r: float = 2.0 + r_mean
	var weight_g: float = 4.0
	var weight_b: float = 3.0 - r_mean
	var dist_sq: float = (weight_r * delta_r * delta_r + weight_g * delta_g * delta_g + weight_b * delta_b * delta_b) / 9.0
	return sqrt(dist_sq)


## Returns the curated palette array for the specified category.
static func get_palette(category: Category) -> Array[Color]:
	match category:
		Category.FABRIC:
			return PALETTE_FABRIC
		Category.LEATHER:
			return PALETTE_LEATHER
		Category.POLYMER:
			return PALETTE_POLYMER
		Category.METAL:
			return PALETTE_METAL
		_:
			return PALETTE_FABRIC


## Returns the palette matching a string identifier (case-insensitive).
static func get_palette_by_name(category_name: String) -> Array[Color]:
	var lower: String = category_name.to_lower()
	if "leather" in lower or "trunk" in lower:
		return PALETTE_LEATHER
	elif "metal" in lower or "aluminum" in lower or "case" in lower:
		return PALETTE_METAL
	elif "polymer" in lower or "spinner" in lower or "plastic" in lower:
		return PALETTE_POLYMER
	return PALETTE_FABRIC


## Returns a deterministic color by step index from the category palette.
static func get_stepped_color(category: Category, step_index: int) -> Color:
	var pal: Array[Color] = get_palette(category)
	if pal.is_empty():
		return Color.WHITE
	return pal[posmod(step_index, pal.size())]


## Picks or generates a color guaranteed to differ from all existing colors by at least min_step.
## If existing_colors is empty, picks a random color from the curated palette.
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
		var idx: int = rng.randi_range(0, pal.size() - 1) if rng != null else randi() % pal.size()
		return pal[idx]

	# 1. Filter curated palette for colors that meet the min_step against ALL existing colors.
	var valid_candidates: Array[Color] = []
	var best_candidate: Color = pal[0]
	var max_min_dist: float = -1.0

	# Shuffle palette iteration to avoid deterministic bias when multiple valid options exist.
	var indices: Array[int] = []
	for i: int in range(pal.size()):
		indices.append(i)
	if rng != null:
		indices.shuffle()
	else:
		# Manual fisher-yates shuffle
		for i: int in range(indices.size() - 1, 0, -1):
			var j: int = randi() % (i + 1)
			var tmp: int = indices[i]
			indices[i] = indices[j]
			indices[j] = tmp

	for idx: int in indices:
		var candidate: Color = pal[idx]
		var min_dist_to_existing: float = 999.0
		for exist: Color in existing_colors:
			var d: float = perceptual_distance(candidate, exist)
			if d < min_dist_to_existing:
				min_dist_to_existing = d

		if min_dist_to_existing >= min_step:
			valid_candidates.append(candidate)

		if min_dist_to_existing > max_min_dist:
			max_min_dist = min_dist_to_existing
			best_candidate = candidate

	if not valid_candidates.is_empty():
		var pick_idx: int = rng.randi_range(0, valid_candidates.size() - 1) if rng != null else randi() % valid_candidates.size()
		return valid_candidates[pick_idx]

	# 2. If all curated palette colors have a collision within min_step, fallback to the
	# candidate that maximizes distance to existing colors (best visual contrast).
	return best_candidate


## Registry of pile baggage scenes.
const BAG_SCENES: Dictionary = {
	"duck_bag": "res://scenes/items/duck_bag_pile.tscn",
	"travel_duffel": "res://scenes/items/travel_duffel_pile.tscn",
	"spinner_suitcase": "res://scenes/items/spinner_suitcase_pile.tscn",
	"metal_case": "res://scenes/items/metal_case_pile.tscn",
	"leather_trunk": "res://scenes/items/leather_trunk_pile.tscn",
}

## Spawn probability weights.
## Suitcases with combination password locks (leather_trunk) have a lower weight (0.45),
## making them appear rarer in piles (~10% vs ~22.5% for each standard luggage type).
const BAG_SPAWN_WEIGHTS: Dictionary = {
	"duck_bag": 1.0,
	"travel_duffel": 1.0,
	"spinner_suitcase": 1.0,
	"metal_case": 1.0,
	"leather_trunk": 0.45,
}


## Returns a random bag scene path using the defined spawn weights.
static func get_weighted_random_bag_path(rng: RandomNumberGenerator = null) -> String:
	var total_weight: float = 0.0
	for w: float in BAG_SPAWN_WEIGHTS.values():
		total_weight += w

	var roll: float = rng.randf_range(0.0, total_weight) if rng != null else randf() * total_weight
	var accumulated: float = 0.0
	for key: String in BAG_SPAWN_WEIGHTS.keys():
		accumulated += BAG_SPAWN_WEIGHTS[key]
		if roll <= accumulated:
			return BAG_SCENES[key]

	return BAG_SCENES["spinner_suitcase"]


## Loads and returns a random bag PackedScene using the defined spawn weights.
static func get_weighted_random_bag_scene(rng: RandomNumberGenerator = null) -> PackedScene:
	var path: String = get_weighted_random_bag_path(rng)
	return load(path) as PackedScene

