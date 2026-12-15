class_name FindItemRegistry
extends RefCounted

const FindItemData = preload("res://scripts/resources/find_item_data.gd")

## Static registry providing item definitions and procedural generation for baggage contents.

const TRES_PATH_PATTERN: String = "res://resources/finds/%s.tres"

const ALL_ITEM_IDS: Array[StringName] = [
	&"alarm_clock", &"ceramic_cat", &"cola_bottle", &"compass", &"flashlight",
	&"folded_scarf", &"gold_bar", &"grass_block", &"headphones", &"lime_soda_bottle", &"moon_lamp",
	&"orange_soda_bottle", &"pocket_notebook",
	&"postcard_set", &"ski_gloves", &"sunglasses", &"terminal_souvenir",
	&"toilet_paper", &"toiletry_pouch", &"toy_duck", &"toy_train", &"travel_camera",
	&"travel_mug", &"travel_umbrella", &"water_bottle", &"wristwatch",
]

const SECRET_ITEM_IDS: Array[StringName] = [
	&"crowbar", &"companion_cube", &"portal_device",
	&"pip_wrist", &"anomaly_detector", &"nuka_flask",
	&"stalker_bolt", &"pocket_ball", &"retro_cartridge",
]

const THEMATIC_POOLS: Dictionary = {
	"duck_bag": [&"toy_duck", &"sunglasses", &"toiletry_pouch", &"toilet_paper", &"folded_scarf", &"grass_block", &"cola_bottle", &"orange_soda_bottle"],
	"travel_duffel": [&"ski_gloves", &"terminal_souvenir", &"water_bottle", &"travel_umbrella", &"toilet_paper", &"grass_block", &"lime_soda_bottle"],
	"metal_case": [&"toy_train", &"ski_gloves", &"compass", &"pocket_notebook", &"gold_bar"],
	"leather_trunk": [&"moon_lamp", &"ceramic_cat", &"alarm_clock", &"postcard_set", &"gold_bar", &"orange_soda_bottle"],
	"spinner_suitcase": [&"travel_camera", &"headphones", &"travel_mug", &"wristwatch", &"cola_bottle", &"lime_soda_bottle", &"orange_soda_bottle"],
}

const DEFAULT_POOL: Array[StringName] = [&"sunglasses", &"water_bottle", &"cola_bottle", &"lime_soda_bottle", &"orange_soda_bottle", &"travel_mug", &"pocket_notebook", &"toilet_paper", &"grass_block"]

static var _cache: Dictionary[StringName, FindItemData] = {}

static func get_all_item_ids(include_disabled: bool = false) -> Array[StringName]:
	var ids: Array[StringName] = []
	var seen: Dictionary = {}
	for id: StringName in ALL_ITEM_IDS:
		seen[id] = true
		if include_disabled or get_item_data(id).enabled:
			ids.append(id)
	var dir: DirAccess = DirAccess.open("res://resources/finds")
	if dir != null:
		for file_name: String in dir.get_files():
			if not file_name.ends_with(".tres"):
				continue
			var id: StringName = StringName(file_name.get_basename())
			if seen.has(id) or SECRET_ITEM_IDS.has(id):
				continue
			var data: FindItemData = get_item_data(id)
			if data.protected_shipment:
				continue
			seen[id] = true
			if include_disabled or data.enabled:
				ids.append(id)
	return ids

static func get_item_data(item_id: StringName) -> FindItemData:
	if _cache.has(item_id):
		return _cache[item_id]
	var path: String = TRES_PATH_PATTERN % String(item_id)
	if ResourceLoader.exists(path):
		var res: FindItemData = load(path) as FindItemData
		if res != null:
			_cache[item_id] = res
			return res
	var fallback: FindItemData = FindItemData.new()
	fallback.id = item_id
	fallback.display_name = "Item"
	fallback.collision_size = Vector3(0.1, 0.1, 0.1)
	_cache[item_id] = fallback
	return fallback

## Generates a thematic and balanced list of 1 to 4 items for a bag.
static func pick_items_for_bag(bag_kind: String, count: int = -1) -> Array[FindItemData]:
	if count < 1 or count > 4:
		var roll: float = randf()
		if roll < 0.15:
			count = 1
		elif roll < 0.65:
			count = 2
		elif roll < 0.90:
			count = 3
		else:
			count = 4

	var preferred_pool: Array = THEMATIC_POOLS.get(bag_kind, DEFAULT_POOL).duplicate()
	var all_ids: Array[StringName] = get_all_item_ids()
	var selected: Array[FindItemData] = []
	var chosen_ids: Dictionary = {}

	# Roll configured secret crossover events from Settings
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var settings: GameSettings = (main_loop as SceneTree).root.get_node_or_null("Settings") as GameSettings
		if settings != null:
			var rolled_secrets: Array[StringName] = settings.roll_secret_item_ids()
			rolled_secrets.shuffle()
			for secret_id: StringName in rolled_secrets:
				if selected.size() >= count:
					break
				if not chosen_ids.has(secret_id):
					var secret_data: FindItemData = get_item_data(secret_id)
					if secret_data.enabled:
						chosen_ids[secret_id] = true
						selected.append(secret_data)

	# Guarantee at least 1-2 items from the thematic pool
	var theme_picks: int = mini(count, preferred_pool.size())
	preferred_pool.shuffle()
	for i: int in range(theme_picks):
		var id: StringName = preferred_pool[i]
		if not chosen_ids.has(id):
			var item_data: FindItemData = get_item_data(id)
			if item_data.enabled:
				chosen_ids[id] = true
				selected.append(item_data)
		if selected.size() >= count:
			break

	# Fill remaining slots from the general pool
	all_ids.shuffle()
	for id: StringName in all_ids:
		if selected.size() >= count:
			break
		if not chosen_ids.has(id):
			chosen_ids[id] = true
			selected.append(get_item_data(id))

	return selected
