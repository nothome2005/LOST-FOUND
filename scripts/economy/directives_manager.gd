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
signal bestiary_updated
signal achievement_unlocked(achievement_id: StringName, title: String)
signal tool_experience_changed(stat_key: StringName, count: int)
signal sorting_streak_changed(streak: int, multiplier: float)
## Reports the charged credits and cause after the active streak is reset.
signal penalty_incurred(reason: StringName, amount: int, was_prohibited: bool)

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const EQUIPMENT_CATALOG = preload("res://resources/economy/equipment_catalog.tres")
const ARRIVAL_DIRECTIVES = preload("res://resources/economy/arrival_directives.tres")
const MAX_LOOSE_FINDS: int = 12

const ACHIEVEMENT_DEFS: Array[Dictionary] = [
	{"id": &"first_bag", "title": "First Shift", "desc": "Archive your first piece of luggage.", "cond": "Archive 1 bag", "target": 1},
	{"id": &"luggage_10", "title": "Cargo Handler", "desc": "Process 10 bags through the hangar.", "cond": "Archive 10 bags", "target": 10},
	{"id": &"luggage_25", "title": "Hangar Veteran", "desc": "Process 25 bags through the hangar.", "cond": "Archive 25 bags", "target": 25},
	{"id": &"first_confiscate", "title": "Contraband Hunter", "desc": "Seize your first prohibited item.", "cond": "Confiscate 1 item", "target": 1},
	{"id": &"confiscate_10", "title": "Zero Tolerance", "desc": "Seize 10 prohibited items for security.", "cond": "Confiscate 10 items", "target": 10},
	{"id": &"first_directive", "title": "By the Book", "desc": "Fulfill a complete AN-225 security circular.", "cond": "Complete 1 directive", "target": 1},
	{"id": &"credits_500", "title": "High Roller", "desc": "Hold at least 500 CR in hangar funds.", "cond": "Reach 500 CR", "target": 500},
	{"id": &"first_equip", "title": "Automation Begins", "desc": "Install your first piece of hangar equipment.", "cond": "Own 1 upgrade", "target": 1},
	{"id": &"equip_5", "title": "Full Workshop", "desc": "Install 5 different equipment upgrades.", "cond": "Own 5 upgrades", "target": 5},
	{"id": &"bestiary_10", "title": "Lost & Found Curator", "desc": "Catalog 10 unique items in the Bestiary.", "cond": "Discover 10 items", "target": 10},
	{"id": &"bestiary_all", "title": "Master Archivist", "desc": "Catalog all 23 standard passenger items.", "cond": "Discover 23 standard items", "target": 23},
	{"id": &"secret_item", "title": "Classified Anomaly", "desc": "Discover a classified crossover item.", "cond": "Discover 1 secret item", "target": 1},
]

var balance: int = 40
var peak_balance: int = 40
var active_directives: Array[ContrabandDirectiveData] = []
var completed_directives: Array[ContrabandDirectiveData] = []
var confiscation_log: Array[Dictionary] = []
var owned_equipment: Dictionary[StringName, bool] = {}
var discovered_items: Dictionary[StringName, bool] = {}
var unlocked_achievements: Dictionary[StringName, bool] = {}
var tool_experience: Dictionary[StringName, int] = {}
var sorting_streak: int = 0
var consecutive_errors: int = 0
var equipment_available: bool = true
var archived_luggage: int = 0
var _loose_finds_fifo: Array[Node] = []
var _circular_timer: Timer

func _init() -> void:
	if active_directives.is_empty():
		_init_default_directives()

func _ready() -> void:
	_circular_timer = Timer.new()
	_circular_timer.wait_time = 1.0
	_circular_timer.one_shot = false
	_circular_timer.autostart = true
	_circular_timer.timeout.connect(_on_circular_timer_timeout)
	add_child(_circular_timer)


func _on_circular_timer_timeout() -> void:
	if active_directives.is_empty():
		return
	var current: ContrabandDirectiveData = active_directives[0]
	current.time_remaining = maxf(0.0, current.time_remaining - 1.0)
	if current.time_remaining <= 0.0:
		current.is_completed = true
		active_directives.remove_at(0)
		completed_directives.append(current)
		directive_completed.emit(current, 0)
		issue_arrival_directive()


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
	if product.required_tool != &"" and not owns_equipment(product.required_tool):
		return EQUIPMENT_CATALOG.find_product(product.required_tool)
	return null


## Returns current accumulated usage count for a tool/sorting mastery stat.
func get_tool_experience(stat_key: StringName) -> int:
	return int(tool_experience.get(stat_key, 0))


## Records manual tool or sorting experience toward workbench automation mastery.
func record_tool_experience(stat_key: StringName, amount: int = 1) -> void:
	if stat_key == &"" or amount <= 0:
		return
	var next_val: int = get_tool_experience(stat_key) + amount
	tool_experience[stat_key] = next_val
	tool_experience_changed.emit(stat_key, next_val)


## Returns whether the product's usage-experience mastery requirement is satisfied.
func is_mastery_met(id: StringName) -> bool:
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null or product.required_stat_key == &"" or product.required_stat_count <= 0:
		return true
	return get_tool_experience(product.required_stat_key) >= product.required_stat_count


## Returns a short human-readable string describing the unmet mastery requirement, or empty if met.
func get_missing_mastery_text(id: StringName) -> String:
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null or is_mastery_met(id):
		return ""
	var cur: int = get_tool_experience(product.required_stat_key)
	var label: String = product.required_stat_label if not product.required_stat_label.is_empty() else String(product.required_stat_key)
	return "%s (%d/%d)" % [label, cur, product.required_stat_count]


## Returns whether all equipment, tool, and mastery requirements are met for ordering.
func are_all_requirements_met(id: StringName) -> bool:
	return get_missing_prerequisite(id) == null and is_mastery_met(id)


## Current payout multiplier for manual Green Tube sorting based on clean sorting streak.
func get_sorting_streak_multiplier() -> float:
	if sorting_streak >= 25:
		return 2.0
	if sorting_streak >= 12:
		return 1.5
	if sorting_streak >= 5:
		return 1.25
	return 1.0


func _increment_sorting_streak() -> void:
	consecutive_errors = 0
	sorting_streak += 1
	sorting_streak_changed.emit(sorting_streak, get_sorting_streak_multiplier())


func _reset_sorting_streak() -> void:
	if sorting_streak != 0:
		sorting_streak = 0
		sorting_streak_changed.emit(0, 1.0)


## Keeps compatibility with callers; equipment is always available for purchase and use.
func set_equipment_available(available: bool) -> void:
	if equipment_available == available:
		return
	equipment_available = available
	equipment_availability_changed.emit()


## Existing orders are kept; dismantled turtle upgrades are disabled once vacuum is installed.
func is_equipment_active(id: StringName) -> bool:
	if not owns_equipment(id):
		return false
	if String(id).begins_with("turtle") and owns_equipment(&"vacuum"):
		return false
	return true


## Charges the catalog price and records ownership before dispatching signals.
func purchase_equipment(id: StringName) -> bool:
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null or owns_equipment(id) or not are_all_requirements_met(id) or balance < product.price:
		return false
	balance -= product.price
	owned_equipment[id] = true
	balance_changed.emit(balance)
	equipment_purchased.emit(id)
	if id == &"vacuum":
		notification_posted.emit("GROUND VACUUM INSTALLED", "Baggage Turtle dismantled for turbine parts.", false)
	_evaluate_achievements()
	return true


## Posts service credit for cleared baggage delivered to the archive.
func record_archived_luggage(count: int, reward_per_bag: int) -> void:
	if count <= 0:
		return
	var reward: int = count * reward_per_bag
	archived_luggage += count
	balance += reward
	peak_balance = maxi(peak_balance, balance)
	balance_changed.emit(balance)
	luggage_archived.emit(archived_luggage)
	notification_posted.emit("ARCHIVE INTAKE", "%d bag(s) · +%d CR" % [count, reward], true)
	_evaluate_achievements()


## Dispatches a fresh circular when a later shipment arrives or the current circular rotates.
## Escalates active contraband count from 1 (starter) -> 2 -> 3 -> 4.
func issue_arrival_directive() -> void:
	if not active_directives.is_empty() or ARRIVAL_DIRECTIVES.templates.is_empty():
		return
	var number: int = maxi(0, completed_directives.size() - 1)
	var target_items: int = mini(4, completed_directives.size() + 1)
	var settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	var next: ContrabandDirectiveData = null
	if settings != null and settings.is_secrets_enabled() and randf() < settings.get_secret_chance(&"secret_directive"):
		next = _build_secret_directive(number, target_items)
	else:
		var template: ContrabandDirectiveData = ARRIVAL_DIRECTIVES.templates[number % ARRIVAL_DIRECTIVES.templates.size()]
		next = template.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ContrabandDirectiveData
		next.id = StringName("arrival_security_%d" % (number + 1))
		next.code_name = "CIRCULAR #%02d-SEC" % (number + 5)
		next.date_str = "Inbound Shipment %02d · Terminal North" % (number + 2)
		_adjust_directive_entry_count(next, target_items)
	next.time_remaining = next.duration_seconds
	active_directives.clear()
	active_directives.append(next)
	directive_received.emit(next)
	var item_names: PackedStringArray = []
	for e: ContrabandEntry in next.entries:
		item_names.append(e.display_name)
	notification_posted.emit("DIRECTIVE UPDATED", "Prohibited: %s" % ", ".join(item_names), true)


func _adjust_directive_entry_count(dir: ContrabandDirectiveData, target_count: int) -> void:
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


func _build_secret_directive(number: int, target_count: int = 3) -> ContrabandDirectiveData:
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
	for i: int in range(mini(target_count, pool.size())):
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
	d.completion_bonus = 120

	# Starter circular begins with 1 prohibited item (escalates to 4 over time)
	var e1: ContrabandEntry = ContrabandEntry.new()
	e1.item_id = &"wristwatch"
	e1.display_name = "Wristwatch"
	e1.target_count = 1
	e1.reward_per_unit = 45
	d.entries.append(e1)

	d.time_remaining = d.duration_seconds
	active_directives.append(d)


## Checks if an item is prohibited by any active directive.
func is_item_prohibited(item_id: StringName) -> bool:
	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id == item_id:
				return true
	return false


## Executes confiscation of a found prohibited item (valid for the circular's active duration).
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
			if entry.item_id == item_id:
				entry.confiscated_count += 1
				var reward: int = entry.reward_per_unit
				balance += reward
				peak_balance = maxi(peak_balance, balance)
				record_item_discovered(item_id)
				record_tool_experience(&"items_confiscated")
				_increment_sorting_streak()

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

				item_confiscated.emit(item_id, reward, item_display_name, "")
				balance_changed.emit(balance)
				notification_posted.emit(
					"ITEM CONFISCATED",
					"%s (+%d CR)" % [item_display_name, reward],
					true
				)

				_evaluate_achievements()
				return result

	return result


## Returns active notices for display on the claims board.
func get_board_entries(max_count: int = 4) -> Array[ContrabandEntry]:
	var list: Array[ContrabandEntry] = []
	for dir: ContrabandDirectiveData in active_directives:
		for entry: ContrabandEntry in dir.entries:
			list.append(entry)
			if list.size() >= max_count:
				return list
	return list


## Accepts standard non-prohibited item into the Green Tube with streak & first-catalog bonuses.
func process_scrap_item(item_id: StringName, item_display_name: String, base_value: int) -> int:
	_increment_sorting_streak()
	var mult: float = get_sorting_streak_multiplier()
	var base_payout: int = maxi(4, int(round(float(base_value) * 0.25)))
	var payout: int = int(round(float(base_payout) * mult))
	var first_catalog_bonus: int = 0
	if item_id != &"" and not is_item_discovered(item_id):
		first_catalog_bonus = 20
		record_item_discovered(item_id)
	var total_payout: int = payout + first_catalog_bonus
	balance += total_payout
	peak_balance = maxi(peak_balance, balance)
	balance_changed.emit(balance)
	record_tool_experience(&"green_sorted")
	confiscation_log.append({
		"item_id": item_id,
		"name": item_display_name + (" (Cataloged)" if first_catalog_bonus > 0 else " (Green Tube)"),
		"reward": total_payout,
		"time": Time.get_time_string_from_system()
	})
	var suffix: String = " · ×%.2f STREAK" % mult if mult > 1.0 else ""
	if first_catalog_bonus > 0:
		notification_posted.emit("CATALOGED + SORTED", "%s (+%d CR incl. +%d catalog bonus%s)" % [item_display_name, total_payout, first_catalog_bonus, suffix], true)
	else:
		notification_posted.emit("GREEN TUBE SORT", "%s (+%d CR%s)" % [item_display_name, total_payout, suffix], true)
	_evaluate_achievements()
	return total_payout


## Records a sorting mistake when an item is vacuumed into the wrong tube.
## Escalates on consecutive errors and resets the active sorting streak.
func record_sorting_error(item_id: StringName, item_display_name: String, penalty: int, was_prohibited: bool) -> int:
	_reset_sorting_streak()
	consecutive_errors += 1
	var base_fine: int = maxi(35, penalty) if was_prohibited else maxi(15, penalty)
	var escalation: int = (consecutive_errors - 1) * (10 if was_prohibited else 5)
	var cap: int = 75 if was_prohibited else 45
	var target_fine: int = mini(cap, base_fine + escalation)
	var applied_penalty: int = mini(balance, target_fine)
	balance -= applied_penalty
	balance_changed.emit(balance)
	confiscation_log.append({
		"item_id": item_id,
		"name": item_display_name + (" (Contraband Missed)" if was_prohibited else " (Wrong Tube)"),
		"reward": -applied_penalty,
		"time": Time.get_time_string_from_system()
	})
	var title: String = "CONTRABAND MISSED!" if was_prohibited else "SORTING ERROR"
	var msg: String = (
		"%s was prohibited — use Red Tube! (-%d CR · Streak reset)" % [item_display_name, applied_penalty]
		if was_prohibited else
		"%s is permitted — use Green Tube! (-%d CR · Streak reset)" % [item_display_name, applied_penalty]
	)
	notification_posted.emit(title, msg, false)
	penalty_incurred.emit(&"wrong_tube", applied_penalty, was_prohibited)
	return applied_penalty


## Fines the player if an uninspected suitcase containing active contraband is sent to the Archive Lift.
func record_contraband_archived_penalty(contraband_count: int) -> int:
	if contraband_count <= 0:
		return 0
	_reset_sorting_streak()
	consecutive_errors += 1
	var target_fine: int = contraband_count * 40
	var applied_penalty: int = mini(balance, target_fine)
	balance -= applied_penalty
	balance_changed.emit(balance)
	confiscation_log.append({
		"item_id": &"security_breach",
		"name": "Contraband Archived (%d)" % contraband_count,
		"reward": -applied_penalty,
		"time": Time.get_time_string_from_system()
	})
	notification_posted.emit(
		"SECURITY BREACH!",
		"%d prohibited item(s) sent to archive (-%d CR · Streak reset)" % [contraband_count, applied_penalty],
		false
	)
	penalty_incurred.emit(&"contraband_archived", applied_penalty, true)
	return applied_penalty


## Records an item as discovered in the Bestiary when inspected or confiscated.
func record_item_discovered(item_id: StringName) -> void:
	if item_id == &"" or discovered_items.has(item_id):
		return
	discovered_items[item_id] = true
	bestiary_updated.emit()
	_evaluate_achievements()


## Returns true if the given item ID has been cataloged in the Bestiary.
func is_item_discovered(item_id: StringName) -> bool:
	return discovered_items.get(item_id, false)


## Tracks loose extracted FindItems in FIFO order and evicts the oldest beyond MAX_LOOSE_FINDS.
func register_extracted_find(find: Node) -> void:
	if find == null or not is_instance_valid(find) or find.is_queued_for_deletion():
		return
	if find.is_in_group(&"intake_bin"):
		return
	if not _loose_finds_fifo.has(find):
		_loose_finds_fifo.append(find)
	enforce_loose_find_limit()


## Removes a FindItem from the loose FIFO pool (e.g. when placed into DisplayShelf).
func unregister_extracted_find(find: Node) -> void:
	_loose_finds_fifo.erase(find)


## Evicts the oldest loose FindItems beyond MAX_LOOSE_FINDS, skipping items in DisplayShelf or carried.
func enforce_loose_find_limit() -> void:
	var valid_pool: Array[Node] = []
	for item: Node in _loose_finds_fifo:
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			continue
		if _is_protected_find(item):
			continue
		valid_pool.append(item)
	_loose_finds_fifo = valid_pool

	var idx: int = 0
	while _loose_finds_fifo.size() > MAX_LOOSE_FINDS and idx < _loose_finds_fifo.size():
		var candidate: Node = _loose_finds_fifo[idx]
		var body: RigidBody3D = candidate as RigidBody3D
		if body != null and body.collision_layer == 0:
			idx += 1
			continue
		_loose_finds_fifo.remove_at(idx)
		candidate.queue_free()


func _is_protected_find(item: Node) -> bool:
	var p: Node = item.get_parent()
	while p != null:
		if p.is_in_group(&"display_shelf"):
			return true
		p = p.get_parent()
	return false


## Returns achievement definitions enriched with live progress and unlock state.
func get_achievement_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def: Dictionary in ACHIEVEMENT_DEFS:
		var aid: StringName = def["id"]
		var target: int = int(def["target"])
		var prog: int = mini(target, _get_achievement_progress(aid))
		var unlocked: bool = unlocked_achievements.get(aid, false) or prog >= target
		out.append({
			"id": aid,
			"title": def["title"],
			"desc": def["desc"],
			"cond": def["cond"],
			"progress": prog,
			"target": target,
			"unlocked": unlocked,
		})
	return out


func _get_achievement_progress(aid: StringName) -> int:
	match aid:
		&"first_bag", &"luggage_10", &"luggage_25":
			return archived_luggage
		&"first_confiscate", &"confiscate_10":
			var hits: int = 0
			for entry: Dictionary in confiscation_log:
				if int(entry.get("reward", 0)) >= 0:
					hits += 1
			return hits
		&"first_directive":
			return completed_directives.size()
		&"credits_500":
			return peak_balance
		&"first_equip", &"equip_5":
			return owned_equipment.size()
		&"bestiary_10":
			return discovered_items.size()
		&"bestiary_all":
			var std_count: int = 0
			for item_id: StringName in FindItemRegistry.ALL_ITEM_IDS:
				if discovered_items.has(item_id):
					std_count += 1
			return std_count
		&"secret_item":
			for item_id: StringName in FindItemRegistry.SECRET_ITEM_IDS:
				if discovered_items.has(item_id):
					return 1
			return 0
		_:
			return 0


func _evaluate_achievements() -> void:
	for def: Dictionary in ACHIEVEMENT_DEFS:
		var aid: StringName = def["id"]
		if unlocked_achievements.has(aid):
			continue
		var target: int = int(def["target"])
		if _get_achievement_progress(aid) >= target:
			unlocked_achievements[aid] = true
			var title: String = String(def["title"])
			achievement_unlocked.emit(aid, title)
			notification_posted.emit("ACHIEVEMENT UNLOCKED", title, true)
