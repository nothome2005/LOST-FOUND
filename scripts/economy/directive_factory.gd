class_name DirectiveFactory
extends RefCounted

## Builds starter, arrival, and secret contraband directives from templates and item pools.

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")

const SECRET_POOL: Array[Array] = [
	[&"crowbar", "Red Crowbar", 95],
	[&"portal_device", "Mini Portal Device", 130],
	[&"companion_cube", "Weighted Mini-Cube", 110],
	[&"nuka_flask", "Nuka Quantum Flask", 85],
	[&"anomaly_detector", "Echo Detector", 100],
	[&"pip_wrist", "Pip-Wrist Computer", 115],
	[&"pocket_ball", "Pocket Ball Container", 90],
]


static func create_starter_directive() -> ContrabandDirectiveData:
	var d: ContrabandDirectiveData = ContrabandDirectiveData.new()
	d.id = &"dir_starter_security"
	d.code_name = "CIRCULAR #04-SEC"
	d.sender = "Aviation Security Service"
	d.subject = "Notice: Undeclared Contraband"
	d.date_str = "Shift 1 — Terminal North"
	d.memo_text = "Attention Sorting Shift Officer!\n\nIntelligence reports undeclared contraband items present within the incoming luggage intake.\n\nConduct luggage inspection on the workbench, confiscate the identified items, and deposit them into the sorting intake bin for secured storage.\nA service bonus is awarded for each recovered item."
	d.completion_bonus = 120
	var e1: ContrabandEntry = ContrabandEntry.new()
	e1.item_id = &"wristwatch"
	e1.display_name = "Wristwatch"
	e1.target_count = 1
	e1.reward_per_unit = 45
	d.entries.append(e1)
	d.time_remaining = d.duration_seconds
	return d


static func create_arrival_directive(number: int, target_items: int, templates: Array, settings: GameSettings) -> ContrabandDirectiveData:
	var next: ContrabandDirectiveData
	if settings != null and settings.is_secrets_enabled() and randf() < settings.get_secret_chance(&"secret_directive"):
		next = _build_secret_directive(number, target_items)
	else:
		var template: ContrabandDirectiveData = templates[number % templates.size()] as ContrabandDirectiveData
		next = template.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ContrabandDirectiveData
		next.id = StringName("arrival_security_%d" % (number + 1))
		next.code_name = "CIRCULAR #%02d-SEC" % (number + 5)
		next.date_str = "Inbound Shipment %02d · Terminal North" % (number + 2)
		_adjust_entry_count(next, target_items)
	next.time_remaining = next.duration_seconds
	return next


static func _adjust_entry_count(dir: ContrabandDirectiveData, target_count: int) -> void:
	while dir.entries.size() > target_count:
		dir.entries.pop_back()
	if dir.entries.size() >= target_count:
		return
	var used: Dictionary[StringName, bool] = {}
	for existing: ContrabandEntry in dir.entries:
		used[existing.item_id] = true
	var pool: Array[StringName] = FindItemRegistry.ALL_ITEM_IDS.duplicate()
	pool.shuffle()
	for item_id: StringName in pool:
		if dir.entries.size() >= target_count:
			break
		if used.has(item_id):
			continue
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		if data == null:
			continue
		var entry: ContrabandEntry = ContrabandEntry.new()
		entry.item_id = item_id
		entry.display_name = data.display_name
		entry.target_count = 1
		entry.reward_per_unit = maxi(35, int(round(float(data.base_value) * 0.65)))
		dir.entries.append(entry)
		used[item_id] = true


static func _build_secret_directive(number: int, target_count: int = 3) -> ContrabandDirectiveData:
	var d: ContrabandDirectiveData = ContrabandDirectiveData.new()
	d.id = StringName("arrival_secret_%d" % (number + 1))
	d.code_name = "CIRCULAR #%02d-X" % (number + 7)
	d.sender = "Special Anomalies Division"
	d.subject = "Classified: Unregistered Crossover Artifacts"
	d.date_str = "Special Transit %02d · Hangar 04" % (number + 2)
	d.memo_text = "CLASSIFIED NOTICE:\n\nCustoms intelligence detected unauthorized transit of anomalous artifacts from Black Mesa, the Exclusion Zone, and Vault-Tec.\n\nConfiscate flagged items into the RED sorting tube immediately."
	d.completion_bonus = 220
	var pool: Array[Array] = SECRET_POOL.duplicate()
	pool.shuffle()
	for i: int in range(mini(target_count, pool.size())):
		var spec: Array = pool[i]
		var entry: ContrabandEntry = ContrabandEntry.new()
		entry.item_id = spec[0] as StringName
		entry.display_name = String(spec[1])
		entry.target_count = 1
		entry.reward_per_unit = int(spec[2])
		d.entries.append(entry)
	return d
