class_name DirectiveEconomy
extends Node

## Global coordinator for command directives, notices, equipment orders, and player balance.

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
signal penalty_incurred(reason: StringName, amount: int, was_prohibited: bool)

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const EQUIPMENT_CATALOG = preload("res://resources/economy/equipment_catalog.tres")
const ARRIVAL_DIRECTIVES = preload("res://resources/economy/arrival_directives.tres")
const ACHIEVEMENT_CATALOG = preload("res://resources/economy/achievement_catalog.tres")
const MAX_LOOSE_FINDS: int = 12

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
var unlocked_endings: Dictionary[StringName, bool] = {}
var last_shift_stats: Dictionary = {}

var _loose_finds: LooseFindPool = LooseFindPool.new(MAX_LOOSE_FINDS)
var _circular_timer: Timer


func _init() -> void:
	if active_directives.is_empty():
		active_directives.append(DirectiveFactory.create_starter_directive())


func _ready() -> void:
	_circular_timer = Timer.new()
	_circular_timer.wait_time = 1.0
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


# --- Equipment & Mastery ---

func owns_equipment(id: StringName) -> bool:
	return owned_equipment.get(id, false)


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


func get_tool_experience(stat_key: StringName) -> int:
	return int(tool_experience.get(stat_key, 0))


func record_tool_experience(stat_key: StringName, amount: int = 1) -> void:
	if stat_key == &"" or amount <= 0:
		return
	var next_val: int = get_tool_experience(stat_key) + amount
	tool_experience[stat_key] = next_val
	tool_experience_changed.emit(stat_key, next_val)


func is_mastery_met(id: StringName) -> bool:
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null or product.required_stat_key == &"" or product.required_stat_count <= 0:
		return true
	return get_tool_experience(product.required_stat_key) >= product.required_stat_count


func get_missing_mastery_text(id: StringName) -> String:
	var product: EquipmentProduct = EQUIPMENT_CATALOG.find_product(id)
	if product == null or is_mastery_met(id):
		return ""
	var cur: int = get_tool_experience(product.required_stat_key)
	var label: String = product.required_stat_label if not product.required_stat_label.is_empty() else String(product.required_stat_key)
	return "%s (%d/%d)" % [label, cur, product.required_stat_count]


func are_all_requirements_met(id: StringName) -> bool:
	return get_missing_prerequisite(id) == null and is_mastery_met(id)


func set_equipment_available(available: bool) -> void:
	if equipment_available == available:
		return
	equipment_available = available
	equipment_availability_changed.emit()


func is_equipment_active(id: StringName) -> bool:
	if not owns_equipment(id):
		return false
	return not (String(id).begins_with("turtle") and owns_equipment(&"vacuum"))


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


# --- Directives, Sorting & Penalties ---

func get_sorting_streak_multiplier() -> float:
	if sorting_streak >= 25: return 2.0
	if sorting_streak >= 12: return 1.5
	if sorting_streak >= 5: return 1.25
	return 1.0


func _increment_sorting_streak() -> void:
	consecutive_errors = 0
	sorting_streak += 1
	sorting_streak_changed.emit(sorting_streak, get_sorting_streak_multiplier())


func _reset_sorting_streak() -> void:
	if sorting_streak != 0:
		sorting_streak = 0
		sorting_streak_changed.emit(0, 1.0)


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


func issue_arrival_directive() -> void:
	if not active_directives.is_empty() or ARRIVAL_DIRECTIVES.templates.is_empty():
		return
	var number: int = maxi(0, completed_directives.size() - 1)
	var target_items: int = mini(4, completed_directives.size() + 1)
	var settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	var next: ContrabandDirectiveData = DirectiveFactory.create_arrival_directive(number, target_items, ARRIVAL_DIRECTIVES.templates, settings)
	active_directives.clear()
	active_directives.append(next)
	directive_received.emit(next)
	var item_names: PackedStringArray = []
	for e: ContrabandEntry in next.entries:
		item_names.append(e.display_name)
	notification_posted.emit("DIRECTIVE UPDATED", "Prohibited: %s" % ", ".join(item_names), true)


func is_item_prohibited(item_id: StringName) -> bool:
	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id == item_id:
				return true
	return false


func confiscate_item(item_id: StringName, item_display_name: String) -> Dictionary:
	var result: Dictionary = {"success": false, "reward": 0, "directive_completed": false, "entry": null, "directive": null}
	for dir: ContrabandDirectiveData in active_directives:
		if dir.is_completed:
			continue
		for entry: ContrabandEntry in dir.entries:
			if entry.item_id != item_id:
				continue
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
			_log_transaction(item_id, item_display_name, reward)
			item_confiscated.emit(item_id, reward, item_display_name, "")
			balance_changed.emit(balance)
			notification_posted.emit("ITEM CONFISCATED", "%s (+%d CR)" % [item_display_name, reward], true)
			_evaluate_achievements()
			return result
	return result


func get_board_entries(max_count: int = 4) -> Array[ContrabandEntry]:
	var list: Array[ContrabandEntry] = []
	for dir: ContrabandDirectiveData in active_directives:
		for entry: ContrabandEntry in dir.entries:
			list.append(entry)
			if list.size() >= max_count:
				return list
	return list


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
	_log_transaction(item_id, item_display_name + (" (Cataloged)" if first_catalog_bonus > 0 else " (Green Tube)"), total_payout)
	var suffix: String = " · ×%.2f STREAK" % mult if mult > 1.0 else ""
	if first_catalog_bonus > 0:
		notification_posted.emit("CATALOGED + SORTED", "%s (+%d CR incl. +%d catalog bonus%s)" % [item_display_name, total_payout, first_catalog_bonus, suffix], true)
	else:
		notification_posted.emit("GREEN TUBE SORT", "%s (+%d CR%s)" % [item_display_name, total_payout, suffix], true)
	_evaluate_achievements()
	return total_payout


func record_sorting_error(item_id: StringName, item_display_name: String, penalty: int, was_prohibited: bool) -> int:
	_reset_sorting_streak()
	consecutive_errors += 1
	var base_fine: int = maxi(35, penalty) if was_prohibited else maxi(15, penalty)
	var escalation: int = (consecutive_errors - 1) * (10 if was_prohibited else 5)
	var target_fine: int = mini(75 if was_prohibited else 45, base_fine + escalation)
	var applied_penalty: int = mini(balance, target_fine)
	balance -= applied_penalty
	balance_changed.emit(balance)
	_log_transaction(item_id, item_display_name + (" (Contraband Missed)" if was_prohibited else " (Wrong Tube)"), -applied_penalty)
	var title: String = "CONTRABAND MISSED!" if was_prohibited else "SORTING ERROR"
	var msg: String = "%s was prohibited — use Red Tube! (-%d CR · Streak reset)" % [item_display_name, applied_penalty] if was_prohibited else "%s is permitted — use Green Tube! (-%d CR · Streak reset)" % [item_display_name, applied_penalty]
	notification_posted.emit(title, msg, false)
	penalty_incurred.emit(&"wrong_tube", applied_penalty, was_prohibited)
	return applied_penalty


func record_contraband_archived_penalty(contraband_count: int) -> int:
	if contraband_count <= 0:
		return 0
	_reset_sorting_streak()
	consecutive_errors += 1
	var applied_penalty: int = mini(balance, contraband_count * 40)
	balance -= applied_penalty
	balance_changed.emit(balance)
	_log_transaction(&"security_breach", "Contraband Archived (%d)" % contraband_count, -applied_penalty)
	notification_posted.emit("SECURITY BREACH!", "%d prohibited item(s) sent to archive (-%d CR · Streak reset)" % [contraband_count, applied_penalty], false)
	penalty_incurred.emit(&"contraband_archived", applied_penalty, true)
	return applied_penalty


# --- Bestiary, Loose Finds & Achievements ---

func record_item_discovered(item_id: StringName) -> void:
	if item_id == &"" or discovered_items.has(item_id):
		return
	discovered_items[item_id] = true
	bestiary_updated.emit()
	_evaluate_achievements()


func is_item_discovered(item_id: StringName) -> bool:
	return discovered_items.get(item_id, false)


func register_extracted_find(find: Node) -> void:
	_loose_finds.register(find)


func unregister_extracted_find(find: Node) -> void:
	_loose_finds.unregister(find)


func enforce_loose_find_limit() -> void:
	_loose_finds.enforce_limit()


func get_achievement_entries() -> Array[Dictionary]:
	return AchievementTracker.get_entries(self, ACHIEVEMENT_CATALOG)


func get_confiscated_count() -> int:
	var hits: int = 0
	for entry: Dictionary in confiscation_log:
		if int(entry.get("reward", 0)) >= 0:
			hits += 1
	return hits


func record_ending_reached(ending_id: StringName) -> void:
	if ending_id == &"":
		return
	unlocked_endings[ending_id] = true
	_evaluate_achievements()


func capture_shift_stats(shift_seconds: float) -> Dictionary:
	const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
	last_shift_stats = {
		"archived_luggage": archived_luggage,
		"confiscated_items": get_confiscated_count(),
		"peak_balance": peak_balance,
		"bestiary_count": discovered_items.size(),
		"bestiary_total": FindItemRegistry.ALL_ITEM_IDS.size(),
		"equipment_count": owned_equipment.size(),
		"shift_seconds": shift_seconds,
	}
	return last_shift_stats


func reset_shift() -> void:
	balance = 40
	peak_balance = 40
	active_directives.clear()
	active_directives.append(DirectiveFactory.create_starter_directive())
	completed_directives.clear()
	confiscation_log.clear()
	owned_equipment.clear()
	discovered_items.clear()
	tool_experience.clear()
	sorting_streak = 0
	consecutive_errors = 0
	equipment_available = true
	archived_luggage = 0
	_loose_finds = LooseFindPool.new(MAX_LOOSE_FINDS)
	balance_changed.emit(balance)
	sorting_streak_changed.emit(0, 1.0)
	equipment_availability_changed.emit()
	bestiary_updated.emit()


func _evaluate_achievements() -> void:
	for entry: Dictionary in AchievementTracker.evaluate_new_unlocks(self, ACHIEVEMENT_CATALOG):
		var aid: StringName = entry["id"]
		var title: String = String(entry["title"])
		achievement_unlocked.emit(aid, title)
		notification_posted.emit("ACHIEVEMENT UNLOCKED", title, true)


func _log_transaction(item_id: StringName, entry_name: String, reward: int) -> void:
	confiscation_log.append({
		"item_id": item_id,
		"name": entry_name,
		"reward": reward,
		"time": Time.get_time_string_from_system(),
	})
