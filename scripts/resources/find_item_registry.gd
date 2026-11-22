class_name FindItemRegistry
extends RefCounted

const FindItemData = preload("res://scripts/resources/find_item_data.gd")

## Static registry providing item definitions and procedural generation for baggage contents.

static var _cache: Dictionary[StringName, FindItemData] = {}

static func get_all_item_ids() -> Array[StringName]:
	return [
		&"alarm_clock", &"ceramic_cat", &"compass", &"flashlight",
		&"folded_scarf", &"headphones", &"moon_lamp", &"pocket_notebook",
		&"postcard_set", &"ski_gloves", &"sunglasses", &"terminal_souvenir",
		&"toiletry_pouch", &"toy_duck", &"toy_train", &"travel_camera",
		&"travel_mug", &"travel_umbrella", &"water_bottle", &"wristwatch",
	]

static func get_item_data(item_id: StringName) -> FindItemData:
	if _cache.has(item_id):
		return _cache[item_id]
	var data: FindItemData = _build_item_data(item_id)
	if data != null:
		_cache[item_id] = data
	return data

static func _build_item_data(item_id: StringName) -> FindItemData:
	var d: FindItemData = FindItemData.new()
	d.id = item_id
	d.model_path = "res://assets/3d/finds/%s/%s.glb" % [String(item_id), String(item_id)]
	match item_id:
		&"alarm_clock":
			d.display_name = "Будильник"
			d.category = "Электроника"
			d.description = "Винтажный механический будильник с двумя медными колокольчиками. Стрелки показывают 06:15."
			d.rarity = 2
			d.base_value = 45
			d.collision_center = Vector3(0.0, 0.0632, -0.0015)
			d.collision_size = Vector3(0.1102, 0.1263, 0.0490)
			d.natural_rotation_deg = Vector3(-90.0, 0.0, 0.0) # Lying face-up for clear inspection
			d.material_type = "metal"
		&"ceramic_cat":
			d.display_name = "Керамический кот"
			d.category = "Сувениры"
			d.description = "Расписанная вручную фигурка сонной кошки. На донышке полустёртый ценник сувенирной лавки."
			d.rarity = 2
			d.base_value = 50
			d.collision_center = Vector3(0.0119, 0.0553, 0.0040)
			d.collision_size = Vector3(0.0858, 0.1106, 0.0960)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "ceramic"
		&"compass":
			d.display_name = "Компас"
			d.category = "Дорожные принадлежности"
			d.description = "Латунный карманный компас на цепочке. Стрелка мгновенно находит север."
			d.rarity = 2
			d.base_value = 40
			d.collision_center = Vector3(0.0, 0.0117, 0.0076)
			d.collision_size = Vector3(0.0720, 0.0235, 0.0871)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "metal"
		&"flashlight":
			d.display_name = "Фонарик"
			d.category = "Электроника"
			d.description = "Надёжный авиационный фонарь в прочном алюминиевом корпусе с рифлёной рукоятью."
			d.rarity = 2
			d.base_value = 45
			d.collision_center = Vector3(0.0, 0.0270, 0.0035)
			d.collision_size = Vector3(0.0540, 0.0540, 0.1390)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "metal"
		&"folded_scarf":
			d.display_name = "Шарф"
			d.category = "Одежда и аксессуары"
			d.description = "Мягкий шерстяной шарф согревающей расцветки. Аккуратно сложен стопкой."
			d.rarity = 1
			d.base_value = 20
			d.collision_center = Vector3(0.0, 0.0252, -0.0046)
			d.collision_size = Vector3(0.1527, 0.0505, 0.1571)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "cloth"
		&"headphones":
			d.display_name = "Наушники"
			d.category = "Электроника"
			d.description = "Складные мониторные наушники с толстым кабелем. Амбушюры потёрты от долгих поездок."
			d.rarity = 2
			d.base_value = 65
			d.collision_center = Vector3(0.0, 0.0230, 0.0105)
			d.collision_size = Vector3(0.1829, 0.0460, 0.1540)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "metal"
		&"moon_lamp":
			d.display_name = "Лампа-луна"
			d.category = "Сувениры"
			d.description = "Беспроводной светильник с рельефом лунных кратеров. Слегка светится в полумраке."
			d.rarity = 3
			d.base_value = 140
			d.collision_center = Vector3(0.0, 0.0755, 0.0)
			d.collision_size = Vector3(0.1260, 0.1510, 0.1260)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "ceramic"
		&"pocket_notebook":
			d.display_name = "Карманный блокнот"
			d.category = "Дорожные принадлежности"
			d.description = "Записная книжка в плотной обложке со списком багажных бирок и времени вылета."
			d.rarity = 1
			d.base_value = 15
			d.collision_center = Vector3(-0.0012, 0.0123, -0.0055)
			d.collision_size = Vector3(0.1095, 0.0255, 0.1630)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "paper"
		&"postcard_set":
			d.display_name = "Набор открыток"
			d.category = "Сувениры"
			d.description = "Комплект открыток с ретро-аэропортами. На одной надпись: «До встречи в терминале B»."
			d.rarity = 1
			d.base_value = 12
			d.collision_center = Vector3(0.0, 0.0023, 0.0)
			d.collision_size = Vector3(0.1330, 0.0045, 0.0890)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "paper"
		&"ski_gloves":
			d.display_name = "Лыжные перчатки"
			d.category = "Одежда и аксессуары"
			d.description = "Плотные мембранные перчатки с ветрозащитными манжетами и карабином."
			d.rarity = 1
			d.base_value = 25
			d.collision_center = Vector3(0.0, 0.0247, 0.0078)
			d.collision_size = Vector3(0.1235, 0.0495, 0.1325)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "cloth"
		&"sunglasses":
			d.display_name = "Солнцезащитные очки"
			d.category = "Одежда и аксессуары"
			d.description = "Поляризационные каплевидные очки в золотистой оправе. Стёкла идеально чистые."
			d.rarity = 1
			d.base_value = 20
			d.collision_center = Vector3(0.0003, 0.0104, -0.0037)
			d.collision_size = Vector3(0.1394, 0.0205, 0.0525)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "plastic"
		&"terminal_souvenir":
			d.display_name = "Сувенир терминала"
			d.category = "Сувениры"
			d.description = "Тяжёлый стеклянный куб с объёмной лазерной гравировкой взлетающего лайнера."
			d.rarity = 2
			d.base_value = 55
			d.collision_center = Vector3(0.0, 0.0602, 0.0)
			d.collision_size = Vector3(0.0900, 0.1205, 0.0900)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "ceramic"
		&"toiletry_pouch":
			d.display_name = "Косметичка"
			d.category = "Дорожные принадлежности"
			d.description = "Компактный брезентовый несессер со множеством отделений на молнии."
			d.rarity = 2
			d.base_value = 45
			d.collision_center = Vector3(0.0127, 0.0445, 0.0)
			d.collision_size = Vector3(0.1945, 0.0890, 0.0970)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "cloth"
		&"toy_duck":
			d.display_name = "Резиновая уточка"
			d.category = "Игрушки"
			d.description = "Яркая уточка в пилотской фуражке. При нажатии издаёт едва слышный писк."
			d.rarity = 2
			d.base_value = 60
			d.collision_center = Vector3(0.0, 0.0455, -0.0052)
			d.collision_size = Vector3(0.0990, 0.0910, 0.1625)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "plastic"
		&"toy_train":
			d.display_name = "Игрушечный поезд"
			d.category = "Игрушки"
			d.description = "Литой металлический вагончик экспресса. Колёса плавно вращаются на осях."
			d.rarity = 3
			d.base_value = 160
			d.collision_center = Vector3(0.0, 0.0530, -0.0020)
			d.collision_size = Vector3(0.0840, 0.1060, 0.1560)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "metal"
		&"travel_camera":
			d.display_name = "Фотоаппарат"
			d.category = "Электроника"
			d.description = "Плёночная зеркалка 80-х годов. На корпусе царапина от ремешка, внутри ещё осталась плёнка."
			d.rarity = 3
			d.base_value = 180
			d.collision_center = Vector3(0.0, 0.0417, -0.0175)
			d.collision_size = Vector3(0.1430, 0.0835, 0.0800)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "metal"
		&"travel_mug":
			d.display_name = "Термокружка"
			d.category = "Дорожные принадлежности"
			d.description = "Нержавеющая термокружка с герметичной крышкой и наклейкой транзитной зоны."
			d.rarity = 1
			d.base_value = 22
			d.collision_center = Vector3(0.0, 0.0685, 0.0)
			d.collision_size = Vector3(0.0860, 0.1370, 0.0860)
			d.natural_rotation_deg = Vector3(90.0, 0.0, 0.0) # Lying horizontally
			d.material_type = "metal"
		&"travel_umbrella":
			d.display_name = "Дорожный зонт"
			d.category = "Дорожные принадлежности"
			d.description = "Складной штормовой зонт с прорезиненной ручкой и кнопкой полуавтомата."
			d.rarity = 1
			d.base_value = 25
			d.collision_center = Vector3(0.0035, 0.0280, -0.0069)
			d.collision_size = Vector3(0.0730, 0.0660, 0.2579)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "plastic"
		&"water_bottle":
			d.display_name = "Бутылка для воды"
			d.category = "Дорожные принадлежности"
			d.description = "Спортивная фляга из анодированного алюминия со шкалой объёма и карабином."
			d.rarity = 1
			d.base_value = 15
			d.collision_center = Vector3(0.0, 0.1097, 0.0)
			d.collision_size = Vector3(0.0720, 0.2195, 0.0720)
			d.natural_rotation_deg = Vector3(90.0, 0.0, 0.0) # Lying flat along cavity
			d.material_type = "metal"
		&"wristwatch":
			d.display_name = "Наручные часы"
			d.category = "Одежда и аксессуары"
			d.description = "Швейцарский хронограф на кожаном ремешке. Секундная стрелка методично отсчитывает время."
			d.rarity = 3
			d.base_value = 120
			d.collision_center = Vector3(0.0030, 0.0105, -0.0029)
			d.collision_size = Vector3(0.0640, 0.0210, 0.2008)
			d.natural_rotation_deg = Vector3.ZERO
			d.material_type = "metal"
		_:
			d.display_name = "Находка"
			d.collision_size = Vector3(0.1, 0.1, 0.1)
	return d

## Generates a thematic and balanced list of 1 to 4 items for a bag.
static func pick_items_for_bag(bag_kind: String, count: int = -1) -> Array[FindItemData]:
	if count < 1 or count > 4:
		# GDD 5.4: 1 to 4 items. Typical bag has 2 or 3 items.
		var roll: float = randf()
		if roll < 0.15:
			count = 1
		elif roll < 0.65:
			count = 2
		elif roll < 0.90:
			count = 3
		else:
			count = 4

	var preferred_pool: Array[StringName] = []
	match bag_kind:
		"duck_bag":
			preferred_pool = [&"toy_duck", &"sunglasses", &"toiletry_pouch", &"folded_scarf"]
		"travel_duffel":
			preferred_pool = [&"ski_gloves", &"terminal_souvenir", &"water_bottle", &"travel_umbrella"]
		"metal_case":
			preferred_pool = [&"toy_train", &"ski_gloves", &"compass", &"pocket_notebook"]
		"leather_trunk":
			preferred_pool = [&"moon_lamp", &"ceramic_cat", &"alarm_clock", &"postcard_set"]
		"spinner_suitcase":
			preferred_pool = [&"travel_camera", &"headphones", &"travel_mug", &"wristwatch"]
		_:
			preferred_pool = [&"sunglasses", &"water_bottle", &"travel_mug", &"pocket_notebook"]

	var all_ids: Array[StringName] = get_all_item_ids()
	var selected: Array[FindItemData] = []
	var chosen_ids: Dictionary = {}

	# Guarantee at least 1-2 items from the thematic pool
	var theme_picks: int = mini(count, preferred_pool.size())
	preferred_pool.shuffle()
	for i: int in range(theme_picks):
		var id: StringName = preferred_pool[i]
		if not chosen_ids.has(id):
			chosen_ids[id] = true
			selected.append(get_item_data(id))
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
