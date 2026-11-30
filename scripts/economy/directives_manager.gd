class_name DirectiveEconomy
extends Node

## Global coordinator for command directives, notices, and player balance.

signal directive_received(directive: ContrabandDirectiveData)
signal item_confiscated(item_id: StringName, reward: int, item_name: String, progress: String)
signal directive_completed(directive: ContrabandDirectiveData, total_bonus: int)
signal balance_changed(new_balance: int)
signal notification_posted(title: String, message: String, is_success: bool)
signal equipment_purchased(id: StringName)
signal equipment_availability_changed
signal luggage_archived(total: int)

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const EQUIPMENT_CATALOG = preload("res://resources/economy/equipment_catalog.tres")
const ARRIVAL_DIRECTIVES = preload("res://resources/economy/arrival_directives.tres")

var balance: int = 50
var active_directives: Array[ContrabandDirectiveData] = []
var completed_directives: Array[ContrabandDirectiveData] = []
var confiscation_log: Array[Dictionary] = []
var owned_equipment: Dictionary[StringName, bool] = {}
var equipment_available: bool = false
var archived_luggage: int = 0

func _init() -> void:
	if active_directives.is_empty():
		_init_default_directives()

func _ready() -> void:
	pass


## Returns whether an installation, consumable or tool has been ordered.
func owns_equipment(id: StringName) -> bool:
	return owned_equipment.get(id, false)


## Returns the prerequisite catalog entry missing for an equipment order, if any.
func get_missing_prerequisite(id: StringName) -> EquipmentProduct:
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null:
		return null
	if product.required_equipment != &"" and not owns_equipment(product.required_equipment):
		return EQUIPMENT_CATALOG.find_product(product.required_equipment)
	if id == &"vacuum" and not owns_equipment(&"conveyor"):
		return EQUIPMENT_CATALOG.find_product(&"conveyor")
	return null


## Enables orders and installations for the current shift after the cargo ramp opens.
func set_equipment_available(available: bool) -> void:
	if equipment_available == available:
		return
	equipment_available = available
	equipment_availability_changed.emit()


## Existing orders are kept while their installations wait for the next arrival.
func is_equipment_active(id: StringName) -> bool:
	if not equipment_available or not owns_equipment(id):
		return false
	if String(id).begins_with("turtle") and owns_equipment(&"vacuum"):
		return false
	return true


## Charges the catalog price and records ownership before dispatching signals.
func purchase_equipment(id: StringName) -> bool:
	if not equipment_available:
		return false
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null or owns_equipment(id) or get_missing_prerequisite(id) != null or balance < product.price:
		return false
	balance -= product.price
	owned_equipment[id] = true
	balance_changed.emit(balance)
	equipment_purchased.emit(id)
	if id == &"vacuum":
		notification_posted.emit("GROUND VACUUM INSTALLED", "Baggage Turtle dismantled for turbine parts.", false)
	return true


## Posts service credit for cleared baggage delivered to the archive.
func record_archived_luggage(count: int, reward_per_bag: int) -> void:
	if count <= 0:
		return
	var reward: int = count * reward_per_bag
	archived_luggage += count
	balance += reward
	balance_changed.emit(balance)
	luggage_archived.emit(archived_luggage)
	notification_posted.emit("ARCHIVE INTAKE", "%d bag(s) · +%d CR" % [count, reward], true)


## Dispatches a fresh circular when a later shipment arrives at an idle post.
func issue_arrival_directive() -> void:
	if not active_directives.is_empty() or ARRIVAL_DIRECTIVES.templates.is_empty():
		return
	var number: int = maxi(0, completed_directives.size() - 1)
	var settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	var next: ContrabandDirectiveData = null
	if settings != null and settings.is_secrets_enabled() and randf() < settings.get_secret_chance(&"secret_directive"):
		next = _build_secret_directive(number)
	else:
		var template: ContrabandDirectiveData = ARRIVAL_DIRECTIVES.templates[number % ARRIVAL_DIRECTIVES.templates.size()]
		next = template.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ContrabandDirectiveData
		next.id = StringName("arrival_security_%d" % (number + 1))
		next.code_name = "CIRCULAR #%02d-SEC" % (number + 5)
		next.date_str = "Inbound Shipment %02d · Terminal North" % (number + 2)
	active_directives.append(next)
	directive_received.emit(next)
	notification_posted.emit("NEW SECURITY CIRCULAR", next.subject, true)


func _build_secret_directive(number: int) -> ContrabandDirectiveData:
	var d: ContrabandDirectiveData = ContrabandDirectiveData.new()
	d.id = StringName("arrival_secret_%d" % (number + 1))
	d.code_name = "CIRCULAR #%02d-X" % (number + 7)
	d.sender = "Special Anomalies Division"
	d.subject = "Classified: Unregistered Crossover Artifacts"
	d.date_str = "Special Transit %02d · Hangar 04" % (number + 2)
	d.memo_text = "CLASSIFIED NOTICE:\n\nCustoms intelligence detected unauthorized transit of anomalous artifacts from Black Mesa, the Exclusion Zone, and Vault-Tec.\n\nConfiscate flagged items into the RED sorting tube immediately."
	d.completion_bonus = 220
	var pool: Array[Array] = [
		[&"crowbar", "Red Crowbar", 95],
		[&"portal_device", "Mini Portal Device", 130],
		[&"companion_cube", "Weighted Mini-Cube", 110],
		[&"nuka_flask", "Nuka Quantum Flask", 85],
		[&"anomaly_detector", "Echo Detector", 100],
		[&"pip_wrist", "Pip-Wrist Computer", 115],
		[&"pocket_ball", "Pocket Ball Container", 90],
	]
	pool.shuffle()
	for i: int in range(3):
		var spec: Array = pool[i]
		var entry: ContrabandEntry = ContrabandEntry.new()
		entry.item_id = spec[0] as StringName
		entry.display_name = String(spec[1])
		entry.target_count = 1
		entry.reward_per_unit = int(spec[2])
		d.entries.append(entry)
	return d

## Creates starting dispatch from command with list of prohibited items.
func _init_default_directives() -> void:
	var d: ContrabandDirectiveData = ContrabandDirectiveData.new()
	d.id = &"dir_starter_security"
	d.code_name = "CIRCULAR #04-SEC"
	d.sender = "Aviation Security Service"
	d.subject = "Notice: Undeclared Contraband"
	d.date_str = "Shift 1 — Terminal North"
	d.memo_text = "Attention Sorting Shift Officer!\n\nIntelligence reports undeclared contraband items present within the incoming luggage intake.\n\nConduct luggage inspection on the workbench, confiscate the identified items, and deposit them into the sorting intake bin for secured storage.\nA service bonus is awarded for each recovered item."
	d.completion_bonus = 150

	# Item 1: Watch (electronics)
	var e1: ContrabandEntry = ContrabandEntry.new()
	e1.item_id = &"wristwatch"
	e1.display_name = "Wristwatch"
	e1.target_count = 1
	e1.reward_per_unit = 60
	d.entries.append(e1)

	# Item 2: Duck (concealed container)
	var e2: ContrabandEntry = ContrabandEntry.new()
	e2.item_id = &"toy_duck"
	e2.display_name = "Rubber Duck"
	e2.target_count = 1
	e2.reward_per_unit = 45
	d.entries.append(e2)

	# Item 3: Moon lamp (uninspected fixture)
	var e3: ContrabandEntry = ContrabandEntry.new()
	e3.item_id = &"moon_lamp"
	e3.display_name = "Moon Lamp"
	e3.target_count = 1
	e3.reward_per_unit = 80
	d.entries.append(e3)

	active_directives.append(d)


## Checks if an item is prohibited by any active directive.
func is_item_prohibited(item_id: StringName) -> bool:
	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id == item_id and not entry.is_fulfilled:
				return true
	return false


## Executes confiscation of a found prohibited item.
func confiscate_item(item_id: StringName, item_display_name: String) -> Dictionary:
	var result: Dictionary = {
		"success": false,
		"reward": 0,
		"directive_completed": false,
		"entry": null,
		"directive": null,
	}

	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id == item_id and not entry.is_fulfilled:
				entry.add_confiscated()
				var reward: int = entry.reward_per_unit
				balance += reward

				result["success"] = true
				result["reward"] = reward
				result["entry"] = entry
				result["directive"] = dir

				confiscation_log.append({
					"item_id": item_id,
					"name": item_display_name,
					"reward": reward,
					"time": Time.get_time_string_from_system()
				})

				item_confiscated.emit(item_id, reward, item_display_name, entry.get_progress_string())
				balance_changed.emit(balance)

				# Check directive completion
				if dir.check_completion():
					balance += dir.completion_bonus
					result["directive_completed"] = true
					result["bonus"] = dir.completion_bonus
					active_directives.erase(dir)
					completed_directives.append(dir)
					directive_completed.emit(dir, dir.completion_bonus)
					balance_changed.emit(balance)
					notification_posted.emit(
						"DIRECTIVE COMPLETED!",
						"Circular fulfilled: %s (+%d CR)" % [dir.code_name, dir.completion_bonus],
						true
					)
				else:
					notification_posted.emit(
						"ITEM CONFISCATED",
						"%s (+%d CR) [%s]" % [item_display_name, reward, entry.get_progress_string()],
						true
					)

				return result

	return result


## Returns active notices for display on the claims board.
func get_board_entries(max_count: int = 3) -> Array[ContrabandEntry]:
	var list: Array[ContrabandEntry] = []
	for dir: ContrabandDirectiveData in active_directives:
		for entry: ContrabandEntry in dir.entries:
			list.append(entry)
			if list.size() >= max_count:
				return list
	return list


## Accepts standard non-prohibited item (scrap/sorting intake).
func process_scrap_item(item_id: StringName, item_display_name: String, base_value: int) -> int:
	var payout: int = maxi(5, int(base_value * 0.5))
	balance += payout
	balance_changed.emit(balance)
	confiscation_log.append({
		"item_id": item_id,
		"name": item_display_name + " (Processed)",
		"reward": payout,
		"time": Time.get_time_string_from_system()
	})
	notification_posted.emit("RECYCLED DEPOSIT", "%s (+%d CR)" % [item_display_name, payout], false)
	return payout


## Records a sorting mistake when an item is vacuumed into the wrong tube.
func record_sorting_error(item_id: StringName, item_display_name: String, penalty: int, was_prohibited: bool) -> int:
	var applied_penalty: int = mini(balance, maxi(0, penalty))
	balance -= applied_penalty
	balance_changed.emit(balance)
	confiscation_log.append({
		"item_id": item_id,
		"name": item_display_name + " (Wrong Tube)",
		"reward": -applied_penalty,
		"time": Time.get_time_string_from_system()
	})
	var title: String = "CONTRABAND MISSED!" if was_prohibited else "SORTING ERROR"
	var msg: String = (
		"%s was prohibited — use Red Tube! (-%d CR)" % [item_display_name, applied_penalty]
		if was_prohibited else
		"%s is permitted — use Green Tube! (-%d CR)" % [item_display_name, applied_penalty]
	)
	notification_posted.emit(title, msg, false)
	return applied_penalty
